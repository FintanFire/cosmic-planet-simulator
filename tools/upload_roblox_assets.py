"""
Upload local images (.png) and 3D models (.fbx) to Roblox Open Cloud Assets API.

Usage (in PowerShell where $env:ROBLOX_API_KEY is set):
    python tools/upload_roblox_assets.py
"""

import json
import os
import time
import uuid
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE_PATH = ROOT / "tools" / "uploaded_assets.json"
USER_ID = os.environ.get("ROBLOX_USER_ID", "734385521")
API_KEY = os.environ.get("ROBLOX_API_KEY", "").strip()

ASSETS_ENDPOINT = "https://apis.roblox.com/assets/v1/assets"
OPERATIONS_ENDPOINT = "https://apis.roblox.com/assets/v1/operations/"


def build_multipart(fields: dict[str, str], file_field: str, filename: str, file_bytes: bytes, mime: str):
    boundary = f"----RobloxBoundary{uuid.uuid4().hex}"
    chunks: list[bytes] = []
    for k, v in fields.items():
        chunks.append(f"--{boundary}\r\n".encode())
        chunks.append(f'Content-Disposition: form-data; name="{k}"\r\n\r\n'.encode())
        chunks.append(f"{v}\r\n".encode())

    chunks.append(f"--{boundary}\r\n".encode())
    chunks.append(
        f'Content-Disposition: form-data; name="{file_field}"; filename="{filename}"\r\n'.encode()
    )
    chunks.append(f"Content-Type: {mime}\r\n\r\n".encode())
    chunks.append(file_bytes)
    chunks.append(b"\r\n")
    chunks.append(f"--{boundary}--\r\n".encode())
    return b"".join(chunks), f"multipart/form-data; boundary={boundary}"


def upload_asset(file_path: Path, asset_type: str, display_name: str) -> str:
    mime = "image/png" if file_path.suffix.lower() == ".png" else "model/fbx"
    payload = {
        "assetType": asset_type,
        "displayName": display_name[:50],
        "description": f"Cosmic Planet Simulator asset: {file_path.name}",
        "creationContext": {"creator": {"userId": USER_ID}},
    }
    body, content_type = build_multipart(
        {"request": json.dumps(payload)},
        "fileContent",
        file_path.name,
        file_path.read_bytes(),
        mime,
    )
    req = urllib.request.Request(
        ASSETS_ENDPOINT,
        data=body,
        method="POST",
        headers={"x-api-key": API_KEY, "Content-Type": content_type},
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        op = json.loads(resp.read().decode("utf-8"))

    if op.get("done") and op.get("response", {}).get("assetId"):
        return str(op["response"]["assetId"])

    op_id = op.get("operationId") or op.get("path", "").split("/")[-1]
    if not op_id:
        raise RuntimeError(f"Unexpected response: {op}")

    for _ in range(30):
        time.sleep(2)
        poll_req = urllib.request.Request(
            OPERATIONS_ENDPOINT + op_id,
            headers={"x-api-key": API_KEY},
        )
        with urllib.request.urlopen(poll_req, timeout=30) as resp:
            status = json.loads(resp.read().decode("utf-8"))
        if status.get("done"):
            if "error" in status:
                raise RuntimeError(f"Upload failed: {status['error']}")
            asset_id = status.get("response", {}).get("assetId")
            if asset_id:
                return str(asset_id)
            raise RuntimeError(f"Completed without assetId: {status}")

    raise TimeoutError(f"Timed out waiting for operation {op_id}")


def main():
    if not API_KEY:
        print("ERROR: ROBLOX_API_KEY environment variable is not set.")
        print('Run:  $env:ROBLOX_API_KEY = "YOUR_KEY_HERE"')
        raise SystemExit(1)

    cache: dict[str, str] = {}
    if CACHE_PATH.exists():
        cache = json.loads(CACHE_PATH.read_text(encoding="utf-8"))

    targets: list[tuple[Path, str]] = []
    for p in sorted((ROOT / "assets" / "skybox").glob("*.png")):
        targets.append((p, "Image"))
    for p in sorted((ROOT / "assets" / "ui" / "vectors").glob("*.png")):
        targets.append((p, "Image"))
    for p in sorted((ROOT / "assets" / "models" / "studio_import").glob("*.fbx")):
        targets.append((p, "Model"))

    print(f"Found {len(targets)} assets to upload for User ID {USER_ID}...")
    for path, asset_type in targets:
        rel = path.relative_to(ROOT).as_posix()
        if rel in cache:
            print(f"SKIP (cached) {rel} -> {cache[rel]}")
            continue
        try:
            asset_id = upload_asset(path, asset_type, path.stem)
            rbx_url = f"rbxassetid://{asset_id}"
            cache[rel] = rbx_url
            CACHE_PATH.write_text(json.dumps(cache, indent=2), encoding="utf-8")
            print(f"OK   {rel} -> {rbx_url}")
        except urllib.error.HTTPError as e:
            err_body = e.read().decode("utf-8", errors="replace")
            print(f"FAIL {rel} ({e.code}): {err_body}")
        except Exception as e:
            print(f"FAIL {rel}: {e}")


if __name__ == "__main__":
    main()

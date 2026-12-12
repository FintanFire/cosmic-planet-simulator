"""
Upload local images (.png), 3D models (.fbx), and clean audio (.wav / .ogg)
to the Roblox Open Cloud Assets API, then automatically patch
src/shared/AssetManifest.luau with the newly uploaded cubemap & audio asset IDs.

Usage (in PowerShell where $env:ROBLOX_API_KEY is set):
    python tools/upload_roblox_assets.py
"""

import json
import os
import re
import time
import uuid
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE_PATH = ROOT / "tools" / "uploaded_assets.json"
MANIFEST_PATH = ROOT / "src" / "shared" / "AssetManifest.luau"
USER_ID = os.environ.get("ROBLOX_USER_ID", "734385521")
API_KEY = os.environ.get("ROBLOX_API_KEY", "").strip()

ASSETS_ENDPOINT = "https://apis.roblox.com/assets/v1/assets"
OPERATIONS_ENDPOINT = "https://apis.roblox.com/assets/v1/operations/"

MIME_MAP = {
    ".png": "image/png",
    ".fbx": "model/fbx",
    ".wav": "audio/wav",
    ".ogg": "audio/ogg",
}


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
    mime = MIME_MAP.get(file_path.suffix.lower(), "application/octet-stream")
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


def sync_asset_manifest(cache: dict[str, str]) -> None:
    if not MANIFEST_PATH.exists():
        return
    text = MANIFEST_PATH.read_text(encoding="utf-8")

    # 1. Patch Skybox cubemap faces if uploaded
    face_map = {
        "Bk": "assets/skybox/cubemap/skybox_bk.png",
        "Dn": "assets/skybox/cubemap/skybox_dn.png",
        "Ft": "assets/skybox/cubemap/skybox_ft.png",
        "Lf": "assets/skybox/cubemap/skybox_lf.png",
        "Rt": "assets/skybox/cubemap/skybox_rt.png",
        "Up": "assets/skybox/cubemap/skybox_up.png",
    }
    for key, rel in face_map.items():
        if rel in cache:
            text = re.sub(
                rf'(\t{key}\s*=\s*)"rbxassetid://\d+"',
                rf'\1"{cache[rel]}"',
                text,
            )

    # 2. Patch Audio cues if uploaded
    audio_map = {
        "UIClick": "assets/sfx/custom/ui_click.wav",
        "Purchase": "assets/sfx/custom/purchase_chime.wav",
        "CoinPickup": "assets/sfx/custom/purchase_chime.wav",
        "SpinTick": "assets/sfx/custom/spin_tick.wav",
        "SpinWin": "assets/sfx/custom/spin_win.wav",
        "LevelUp": "assets/sfx/custom/level_up.wav",
        "ClassEvolve": "assets/sfx/custom/class_evolve.wav",
        "ContractComplete": "assets/sfx/custom/contract_complete.wav",
        "ComboChime": "assets/sfx/custom/combo_chime.wav",
        "PortalLaunch": "assets/sfx/doorOpen_000.ogg",
        "BossWarning": "assets/sfx/custom/boss_klaxon.wav",
        "KillConfirmed": "assets/sfx/custom/contract_complete.wav",
        "LaserRapid": "assets/sfx/laserSmall_000.ogg",
        "LaserStandard": "assets/sfx/laserSmall_002.ogg",
        "LaserHeavy": "assets/sfx/laserLarge_000.ogg",
        "LaserSniper": "assets/sfx/laserLarge_004.ogg",
        "HitMarker": "assets/sfx/custom/hit_marker.wav",
        "ExplosionSmall": "assets/sfx/explosionCrunch_000.ogg",
        "ExplosionBig": "assets/sfx/explosionCrunch_004.ogg",
        "BoostWhoosh": "assets/sfx/custom/boost_whoosh.wav",
        "ThrusterLoop": "assets/sfx/thrusterFire_000.ogg",
        "SpaceAmbient": "assets/sfx/custom/space_ambient.wav",
    }
    for key, rel in audio_map.items():
        if rel in cache:
            text = re.sub(
                rf'(\t{key}\s*=\s*\{{\s*Id\s*=\s*)"rbxassetid://\d+"',
                rf'\1"{cache[rel]}"',
                text,
            )

    # 3. Patch Custom Texture Pack if uploaded
    tex_map = {
        "DroneBasic": "assets/textures/drone_hull_basic.png",
        "DroneRapid": "assets/textures/drone_hull_rapid.png",
        "DroneHeavy": "assets/textures/drone_hull_heavy.png",
        "DroneSniper": "assets/textures/drone_hull_sniper.png",
        "DroneSpread": "assets/textures/drone_hull_spread.png",
        "DroneTrapper": "assets/textures/drone_hull_trapper.png",
        "AsteroidRock": "assets/textures/asteroid_rock.png",
        "CrystalGeode": "assets/textures/crystal_geode.png",
        "RogueLava": "assets/textures/rogue_lava.png",
        "HubMetalGrid": "assets/textures/hub_metal_grid.png",
        "PlanetSurface": "assets/textures/planet_surface_detail.png",
        "UIForgeMetal": "assets/textures/ui_forge_metal.png",
    }
    for key, rel in tex_map.items():
        if rel in cache:
            text = re.sub(
                rf'(\t{key}\s*=\s*)"rbxassetid://[^"]*"',
                rf'\1"{cache[rel]}"',
                text,
            )

    MANIFEST_PATH.write_text(text, encoding="utf-8")
    print(f"SYNC updated {MANIFEST_PATH.relative_to(ROOT).as_posix()} from {len(cache)} cached assets.")


def main():
    if not API_KEY:
        print("ERROR: ROBLOX_API_KEY environment variable is not set.")
        print('Run:  $env:ROBLOX_API_KEY = "YOUR_KEY_HERE"')
        raise SystemExit(1)

    cache: dict[str, str] = {}
    if CACHE_PATH.exists():
        cache = json.loads(CACHE_PATH.read_text(encoding="utf-8"))

    targets: list[tuple[Path, str]] = []
    for p in sorted((ROOT / "assets" / "skybox" / "cubemap").glob("*.png")):
        targets.append((p, "Image"))
    for p in sorted((ROOT / "assets" / "skybox").glob("*.png")):
        targets.append((p, "Image"))
    for p in sorted((ROOT / "assets" / "ui" / "vectors").glob("*.png")):
        targets.append((p, "Image"))
    for p in sorted((ROOT / "assets" / "textures").glob("*.png")):
        targets.append((p, "Image"))
    for p in sorted((ROOT / "assets" / "sfx" / "custom").glob("*.wav")):
        targets.append((p, "Audio"))
    for p in sorted((ROOT / "assets" / "sfx").glob("*.ogg")):
        if "computernoise" in p.name.lower():
            continue  # Explicitly banned harsh noise files!
        targets.append((p, "Audio"))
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

    sync_asset_manifest(cache)


if __name__ == "__main__":
    main()

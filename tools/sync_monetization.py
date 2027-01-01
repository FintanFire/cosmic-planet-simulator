import json
import os
import re
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG_PATH = ROOT / "src" / "shared" / "PlanetConfig.luau"

API_KEY = os.environ.get("ROBLOX_API_KEY", "").strip()
UNIVERSE_ID = os.environ.get("ROBLOX_UNIVERSE_ID", "10776305201").strip()

if not API_KEY:
    raise SystemExit("ROBLOX_API_KEY env var is missing.")

GAMEPASSES = [
    ("DroneSlot3", "+1 Drone Slot (Slot #3)", "Permanently command a 3rd Orbital Weapon Drone simultaneously (3/4 Fleet Power)!", 249),
    ("DroneSlot4", "+1 Drone Slot (Slot #4 MAX)", "Unlock the ultimate 4th Orbital Drone Slot - command the maximum 4-Drone Flagship Armada!", 449),
    ("DoubleXP", "2x Permanent XP", "Earn DOUBLE XP from all shapes, kills, contracts & bosses forever!", 199),
    ("DoubleLoot", "2x Gems & Ore", "Permanently doubles all Star Gems & Minerals harvested across the galaxy!", 249),
    ("VIPCommander", "VIP Sovereign", "+15% Speed, +20% Max HP, +25% Overdrive Charge, [VIP] Gold Crown & +150 Gems on join!", 399),
    ("KeepLevelPass", "Core Preserver", "Keep 75% of your Level & Stat Points on death (instead of the standard 50% Diep.io drop)!", 299),
    ("FastHatchLuck", "2x Cosmic Luck", "2x Legendary & Mythic Drone Roll odds + 1.5x Gems from Shiny/Golden/Prismatic Shapes!", 199),
    ("CosmicAuraPack", "Prismatic Aura", "Equips Rainbow Prismatic slipstream trail in Space Arena + +25% faster Overdrive charge!", 149),
]

DEV_PRODUCTS = [
    ("StarterBundle", "Commander Pack", "Best Value! +750 Star Gems, +3 Lucky Spins & +1 Arena Revive Token!", 99),
    ("ReviveTokenPack", "2x Arena Revives", "Auto-triggers on Arena death: Keep 100% of your Level & respawn safely with 5s shield!", 49),
    ("Server2xXPEvent", "Server 2x XP (15m)", "Activate 2x XP & 2x Gems for the ENTIRE server for 15 minutes with global shoutout!", 149),
    ("GemPackSmall", "+500 Star Gems", "Instant pouch of 500 Star Gems for Stations, Drone Slot #2 & Mastery!", 49),
    ("GemPackMega", "+2,500 Star Gems", "Huge Vault of 2,500 Star Gems (Best Value + Bonus)!", 199),
    ("LuckySpinBundle", "+5 Lucky Spins", "5 instant spins for the Hub Lucky Wheel!", 99),
    ("SummonWorldBoss", "Summon World Boss", "Immediately summons a Cosmic World Boss for the whole server + 150 Gems!", 79),
]


def post_multipart(url: str, fields: dict[str, str]):
    boundary = f"----RBX{uuid.uuid4().hex}"
    chunks: list[bytes] = []
    for k, v in fields.items():
        chunks.append(f"--{boundary}\r\n".encode())
        chunks.append(f'Content-Disposition: form-data; name="{k}"\r\n\r\n'.encode())
        chunks.append(f"{v}\r\n".encode())
    chunks.append(f"--{boundary}--\r\n".encode())
    data = b"".join(chunks)
    req = urllib.request.Request(
        url,
        data=data,
        method="POST",
        headers={
            "x-api-key": API_KEY,
            "Content-Type": f"multipart/form-data; boundary={boundary}",
        },
    )
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.status, resp.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as err:
        return err.code, err.read().decode("utf-8", errors="replace")


def main():
    gp_ids: dict[str, int] = {}
    for key, name, desc, price in GAMEPASSES:
        url = f"https://apis.roblox.com/game-passes/v1/universes/{UNIVERSE_ID}/game-passes"
        st, body = post_multipart(url, {
            "name": name,
            "description": desc,
            "isForSale": "true",
            "price": str(price),
        })
        print(f"GP {key}: {st} {body}")
        if st in (200, 201):
            parsed = json.loads(body)
            gid = parsed.get("gamePassId") or parsed.get("id")
            if gid:
                gp_ids[key] = int(gid)
        time.sleep(0.35)

    dp_ids: dict[str, int] = {}
    for key, name, desc, price in DEV_PRODUCTS:
        url = f"https://apis.roblox.com/developer-products/v2/universes/{UNIVERSE_ID}/developer-products"
        st, body = post_multipart(url, {
            "name": name,
            "description": desc,
            "isForSale": "true",
            "price": str(price),
        })
        print(f"DP {key}: {st} {body}")
        if st in (200, 201):
            parsed = json.loads(body)
            pid = parsed.get("productId") or parsed.get("developerProductId") or parsed.get("id")
            if pid:
                dp_ids[key] = int(pid)
        time.sleep(0.45)

    # Patch PlanetConfig.luau with any newly created IDs
    src = CONFIG_PATH.read_text(encoding="utf-8")
    for key, gid in gp_ids.items():
        pattern = rf'(Id = "{re.escape(key)}",\s*\r?\n\s*PassId = )\d+,'
        src = re.sub(pattern, rf"\g<1>{gid},", src, count=1)
    for key, pid in dp_ids.items():
        pattern = rf'(Id = "{re.escape(key)}",\s*\r?\n\s*ProductId = )\d+,'
        src = re.sub(pattern, rf"\g<1>{pid},", src, count=1)
    CONFIG_PATH.write_text(src, encoding="utf-8")

    print("PATCHED_GP=" + json.dumps(gp_ids))
    print("PATCHED_DP=" + json.dumps(dp_ids))


if __name__ == "__main__":
    main()

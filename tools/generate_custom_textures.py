"""
Generate 12 seamless 512x512 sci-fi & cosmic PNG textures locally in assets/textures/
for drones, asteroids/shapes, planets, hub metal decks, and ForgeGUI panels.
"""

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT / "assets" / "textures"
SIZE = 512


def make_noise(seed: int, scale: float = 16.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    low = rng.random((max(4, int(SIZE // scale)), max(4, int(SIZE // scale))), dtype=np.float32)
    img = Image.fromarray((low * 255).astype(np.uint8), mode="L").resize((SIZE, SIZE), Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def build_drone_hull_texture(seed: int, base_rgb: tuple[int, int, int], trim_rgb: tuple[int, int, int], glow_rgb: tuple[int, int, int], pattern: str) -> Image.Image:
    n1 = make_noise(seed, 16.0)
    n2 = make_noise(seed + 101, 4.0)
    grain = (n1 * 0.65 + n2 * 0.35) * 34.0 - 17.0

    arr = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    for c in range(3):
        arr[:, :, c] = np.clip(base_rgb[c] + grain, 0, 255)
    img = Image.fromarray(arr.astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(img)

    dark_line = tuple(max(0, int(c * 0.42)) for c in base_rgb)
    hi_line = tuple(min(255, int(c + 45)) for c in trim_rgb)

    # Armor plate panel seams
    step = 128
    for x in range(0, SIZE, step):
        draw.line([(x, 0), (x, SIZE)], fill=dark_line, width=4)
        draw.line([(x + 3, 0), (x + 3, SIZE)], fill=hi_line, width=1)
    for y in range(0, SIZE, step):
        draw.line([(0, y), (SIZE, y)], fill=dark_line, width=4)
        draw.line([(0, y + 3), (SIZE, y + 3)], fill=hi_line, width=1)

    # Corner rivets per panel
    for gx in range(0, SIZE, step):
        for gy in range(0, SIZE, step):
            for rx, ry in [(gx + 14, gy + 14), (gx + step - 14, gy + 14), (gx + 14, gy + step - 14), (gx + step - 14, gy + step - 14)]:
                draw.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=dark_line, outline=hi_line)

    # Class-distinct sci-fi plasma circuit inlay
    glow_layer = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))
    gdraw = ImageDraw.Draw(glow_layer)
    if pattern == "rapid":
        for y in range(64, SIZE, 128):
            gdraw.line([(20, y), (SIZE - 20, y)], fill=glow_rgb, width=6)
    elif pattern == "heavy":
        for i in range(0, SIZE * 2, 96):
            gdraw.line([(i, 0), (i - 180, SIZE)], fill=glow_rgb, width=10)
    elif pattern == "sniper":
        for y in range(32, SIZE, 64):
            gdraw.rectangle([48, y - 3, SIZE - 48, y + 3], fill=glow_rgb)
    elif pattern == "spread":
        for cx in (128, 384):
            for cy in (128, 384):
                gdraw.polygon([(cx, cy - 36), (cx + 36, cy), (cx, cy + 36), (cx - 36, cy)], outline=glow_rgb, width=6)
    elif pattern == "trapper":
        for x in range(32, SIZE, 128):
            gdraw.rectangle([x, 32, x + 64, SIZE - 32], outline=glow_rgb, width=6)
    else:
        for cx in (128, 384):
            for cy in (128, 384):
                gdraw.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], outline=glow_rgb, width=6)

    glow_blurred = glow_layer.filter(ImageFilter.GaussianBlur(radius=4))
    out_arr = np.clip(np.asarray(img, dtype=np.float32) + np.asarray(glow_blurred, dtype=np.float32) * 0.85 + np.asarray(glow_layer, dtype=np.float32) * 0.45, 0, 255)
    return Image.fromarray(out_arr.astype(np.uint8), mode="RGB")


def build_rock_or_lava(seed: int, base_rgb: tuple[int, int, int], vein_rgb: tuple[int, int, int], cracked: bool = False) -> Image.Image:
    n1 = make_noise(seed, 32.0)
    n2 = make_noise(seed + 17, 10.0)
    n3 = make_noise(seed + 53, 3.0)
    height = n1 * 0.5 + n2 * 0.35 + n3 * 0.15

    arr = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    for c in range(3):
        arr[:, :, c] = base_rgb[c] * (0.55 + height * 0.9)

    mask = (np.abs(n2 - 0.5) < (0.045 if cracked else 0.032)).astype(np.float32)
    for c in range(3):
        arr[:, :, c] = arr[:, :, c] * (1.0 - mask) + vein_rgb[c] * mask

    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
    return img.filter(ImageFilter.SHARPEN)


def build_hub_metal_grid() -> Image.Image:
    return build_drone_hull_texture(777, (38, 48, 68), (78, 128, 178), (56, 215, 255), "basic")


def build_planet_surface() -> Image.Image:
    n1 = make_noise(314, 24.0)
    n2 = make_noise(628, 8.0)
    h = n1 * 0.65 + n2 * 0.35
    arr = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    arr[:, :, 0] = 200 + (h - 0.5) * 75
    arr[:, :, 1] = 212 + (h - 0.5) * 65
    arr[:, :, 2] = 228 + (h - 0.5) * 50
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")


def build_forge_metal() -> Image.Image:
    n1 = make_noise(991, 8.0)
    n2 = make_noise(992, 2.0)
    arr = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    val = 28 + n1 * 18 + n2 * 10
    arr[:, :, 0] = val * 0.92
    arr[:, :, 1] = val * 1.02
    arr[:, :, 2] = val * 1.24
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(img)
    draw.rectangle([6, 6, SIZE - 7, SIZE - 7], outline=(95, 165, 225), width=4)
    return img


def main():
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    specs = {
        "drone_hull_basic.png": build_drone_hull_texture(101, (38, 118, 175), (85, 205, 255), (110, 240, 255), "basic"),
        "drone_hull_rapid.png": build_drone_hull_texture(102, (28, 145, 215), (90, 235, 255), (140, 255, 255), "rapid"),
        "drone_hull_heavy.png": build_drone_hull_texture(103, (175, 48, 44), (255, 128, 52), (255, 205, 72), "heavy"),
        "drone_hull_sniper.png": build_drone_hull_texture(104, (98, 52, 185), (165, 108, 255), (218, 145, 255), "sniper"),
        "drone_hull_spread.png": build_drone_hull_texture(105, (215, 138, 28), (255, 212, 65), (255, 240, 120), "spread"),
        "drone_hull_trapper.png": build_drone_hull_texture(106, (34, 152, 92), (78, 238, 158), (130, 255, 190), "trapper"),
        "asteroid_rock.png": build_rock_or_lava(201, (108, 98, 86), (255, 188, 65), cracked=False),
        "crystal_geode.png": build_rock_or_lava(202, (64, 52, 138), (155, 95, 255), cracked=True),
        "rogue_lava.png": build_rock_or_lava(203, (46, 24, 52), (255, 82, 135), cracked=True),
        "hub_metal_grid.png": build_hub_metal_grid(),
        "planet_surface_detail.png": build_planet_surface(),
        "ui_forge_metal.png": build_forge_metal(),
    }
    for name, image in specs.items():
        out_path = TEX_DIR / name
        image.save(out_path, "PNG")
        print(f"Generated {out_path.relative_to(ROOT).as_posix()} ({image.size[0]}x{image.size[1]})")


if __name__ == "__main__":
    main()

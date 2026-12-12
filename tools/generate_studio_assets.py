"""
Generate seamless 6-face deep-space nebula skybox cubemap textures (1024x1024)
and studio-mixed, non-clipping custom .wav SFX for Cosmic Planet Simulator.

Outputs:
  assets/skybox/cubemap/skybox_{bk,dn,ft,lf,rt,up}.png
  assets/sfx/custom/*.wav

Usage:
  python tools/generate_studio_assets.py
"""

from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CUBEMAP_DIR = ROOT / "assets" / "skybox" / "cubemap"
CUSTOM_SFX_DIR = ROOT / "assets" / "sfx" / "custom"

FACE_SIZE = 1024
SAMPLE_RATE = 44100


# ============================================================================
# 1. SEAMLESS 6-FACE 3D CUBEMAP DEEP-SPACE NEBULA + STARFIELD GENERATOR
# ============================================================================

# Exact Roblox Sky cross-net orthonormal face bases: (forward, right_u, up_v)
# Matches:
#         [Up]
#   [Lf]  [Bk]  [Rt]  [Ft]
#         [Dn]
# with Bk = -Z, Ft = +Z, Lf = -X, Rt = +X, Up = +Y, Dn = -Y.
FACE_BASES: dict[str, tuple[np.ndarray, np.ndarray, np.ndarray]] = {
    "bk": (np.array([0.0, 0.0, -1.0]), np.array([1.0, 0.0, 0.0]), np.array([0.0, 1.0, 0.0])),
    "rt": (np.array([1.0, 0.0, 0.0]), np.array([0.0, 0.0, 1.0]), np.array([0.0, 1.0, 0.0])),
    "ft": (np.array([0.0, 0.0, 1.0]), np.array([-1.0, 0.0, 0.0]), np.array([0.0, 1.0, 0.0])),
    "lf": (np.array([-1.0, 0.0, 0.0]), np.array([0.0, 0.0, -1.0]), np.array([0.0, 1.0, 0.0])),
    "up": (np.array([0.0, 1.0, 0.0]), np.array([1.0, 0.0, 0.0]), np.array([0.0, 0.0, 1.0])),
    "dn": (np.array([0.0, -1.0, 0.0]), np.array([1.0, 0.0, 0.0]), np.array([0.0, 0.0, -1.0])),
}


def make_value_noise_3d(seed: int):
    rng = np.random.default_rng(seed)
    # Periodic 32^3 noise table wrapped seamlessly for continuous 3D sampling
    grid_n = 32
    table = rng.random((grid_n, grid_n, grid_n), dtype=np.float32)

    def sample(x: np.ndarray, y: np.ndarray, z: np.ndarray) -> np.ndarray:
        fx = np.floor(x).astype(np.int32)
        fy = np.floor(y).astype(np.int32)
        fz = np.floor(z).astype(np.int32)

        tx = x - fx
        ty = y - fy
        tz = z - fz

        # Smoothstep quintic interpolation for silky zero-grid nebula clouds
        ux = tx * tx * tx * (tx * (tx * 6.0 - 15.0) + 10.0)
        uy = ty * ty * ty * (ty * (ty * 6.0 - 15.0) + 10.0)
        uz = tz * tz * tz * (tz * (tz * 6.0 - 15.0) + 10.0)

        x0 = fx % grid_n
        y0 = fy % grid_n
        z0 = fz % grid_n
        x1 = (x0 + 1) % grid_n
        y1 = (y0 + 1) % grid_n
        z1 = (z0 + 1) % grid_n

        c000 = table[x0, y0, z0]
        c100 = table[x1, y0, z0]
        c010 = table[x0, y1, z0]
        c110 = table[x1, y1, z0]
        c001 = table[x0, y0, z1]
        c101 = table[x1, y0, z1]
        c011 = table[x0, y1, z1]
        c111 = table[x1, y1, z1]

        c00 = c000 * (1.0 - ux) + c100 * ux
        c10 = c010 * (1.0 - ux) + c110 * ux
        c01 = c001 * (1.0 - ux) + c101 * ux
        c11 = c011 * (1.0 - ux) + c111 * ux

        c0 = c00 * (1.0 - uy) + c10 * uy
        c1 = c01 * (1.0 - uy) + c11 * uy

        return c0 * (1.0 - uz) + c1 * uz

    return sample


def sample_fbm_3d(noise_fn, dx: np.ndarray, dy: np.ndarray, dz: np.ndarray, octaves: int = 5, base_freq: float = 2.2) -> np.ndarray:
    val = np.zeros_like(dx, dtype=np.float32)
    amp = 0.5
    freq = base_freq
    norm = 0.0
    for idx in range(octaves):
        val += amp * noise_fn(dx * freq + idx * 7.3, dy * freq + idx * 13.1, dz * freq + idx * 5.7)
        norm += amp
        amp *= 0.52
        freq *= 2.07
    return val / max(norm, 1e-6)


def generate_stars(num_stars: int = 4200, seed: int = 202612) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    rng = np.random.default_rng(seed)
    # Uniform points on unit sphere + extra bias near the galactic plane
    raw = rng.normal(size=(num_stars, 3)).astype(np.float32)
    # Tilt galactic band and pull 35% of stars gently toward band
    galactic_n = np.array([0.34, 0.88, -0.32], dtype=np.float32)
    galactic_n /= np.linalg.norm(galactic_n)
    band_count = int(num_stars * 0.38)
    proj = (raw[:band_count] @ galactic_n)[:, None] * galactic_n[None, :]
    raw[:band_count] = raw[:band_count] - 0.72 * proj

    norms = np.linalg.norm(raw, axis=1, keepdims=True)
    dirs = raw / np.maximum(norms, 1e-6)

    # Power-law brightness & size so most stars are pinpoint subtle and a few glow softly
    u = rng.random(num_stars, dtype=np.float32)
    radii = (0.0012 + np.power(u, 6.0) * 0.0055).astype(np.float32)
    brightness = (0.35 + np.power(u, 2.2) * 0.85).astype(np.float32)

    palette = np.array(
        [
            [255, 255, 255],  # Crisp white
            [205, 232, 255],  # Blue giant
            [175, 215, 255],  # Pale cyan
            [255, 238, 200],  # Warm sun star
            [255, 210, 175],  # Amber giant
            [232, 205, 255],  # Soft violet
        ],
        dtype=np.float32,
    ) / 255.0
    color_idx = rng.integers(0, len(palette), size=num_stars)
    colors = palette[color_idx] * brightness[:, None]
    return dirs, radii, colors, brightness


def verify_face_seams() -> None:
    """Sanity-check that opposite/shared cubemap basis directions align smoothly."""
    eps = 1.0 - 1.0 / FACE_SIZE
    # Check Bk (+u edge) == Rt (-u edge) at center row
    bk_f, bk_r, _ = FACE_BASES["bk"]
    rt_f, rt_r, _ = FACE_BASES["rt"]
    d1 = bk_f + 1.0 * bk_r
    d2 = rt_f - 1.0 * rt_r
    assert np.allclose(d1 / np.linalg.norm(d1), d2 / np.linalg.norm(d2), atol=1e-5), "Bk/Rt seam mismatch"

    bk_f, bk_r, bk_u = FACE_BASES["bk"]
    up_f, up_r, up_u = FACE_BASES["up"]
    d3 = bk_f + 1.0 * bk_u + 0.35 * bk_r
    d4 = up_f - 1.0 * up_u + 0.35 * up_r
    assert np.allclose(d3 / np.linalg.norm(d3), d4 / np.linalg.norm(d4), atol=1e-5), "Bk/Up seam mismatch"
    _ = eps


def render_skybox_cubemap() -> None:
    CUBEMAP_DIR.mkdir(parents=True, exist_ok=True)
    verify_face_seams()

    noise_a = make_value_noise_3d(101)
    noise_b = make_value_noise_3d(307)
    star_dirs, star_radii, star_colors, _ = generate_stars(num_stars=4600, seed=9091)

    galactic_n = np.array([0.34, 0.88, -0.32], dtype=np.float32)
    galactic_n /= np.linalg.norm(galactic_n)

    # Pixel center coordinates in [-1, 1]
    coords = (np.arange(FACE_SIZE, dtype=np.float32) + 0.5) / FACE_SIZE * 2.0 - 1.0
    uu, vv = np.meshgrid(coords, -coords)  # v = +1 top, -1 bottom

    for face_name, (fwd, right, up) in FACE_BASES.items():
        vx = fwd[0] + uu * right[0] + vv * up[0]
        vy = fwd[1] + uu * right[1] + vv * up[1]
        vz = fwd[2] + uu * right[2] + vv * up[2]
        inv_len = 1.0 / np.sqrt(vx * vx + vy * vy + vz * vz)
        dx = vx * inv_len
        dy = vy * inv_len
        dz = vz * inv_len

        # Subtle galactic band mask
        band_dot = dx * galactic_n[0] + dy * galactic_n[1] + dz * galactic_n[2]
        band_mask = np.exp(-(band_dot * band_dot) * 9.5)

        # Multi-layered 3D FBM domain-warped nebula clouds (smooth & atmospheric, not cluttered)
        warp = sample_fbm_3d(noise_a, dx + 1.5, dy - 0.8, dz + 2.1, octaves=4, base_freq=1.6)
        neb_cyan = sample_fbm_3d(noise_b, dx + warp * 0.55, dy + warp * 0.35, dz - warp * 0.45, octaves=5, base_freq=2.1)
        neb_mag = sample_fbm_3d(noise_a, dx - warp * 0.45 + 4.2, dy + 2.7, dz + warp * 0.65, octaves=4, base_freq=2.5)
        dust_lane = sample_fbm_3d(noise_b, dx * 1.4 - 3.1, dy * 1.4 + 1.9, dz * 1.4, octaves=4, base_freq=3.8)

        cyan_glow = np.power(np.clip((neb_cyan - 0.44) * 2.1, 0.0, 1.0), 1.65) * (0.38 + 0.72 * band_mask)
        mag_glow = np.power(np.clip((neb_mag - 0.47) * 2.2, 0.0, 1.0), 1.75) * (0.30 + 0.68 * band_mask)
        gold_core = np.power(np.clip((neb_cyan * neb_mag - 0.25) * 3.0, 0.0, 1.0), 2.1) * band_mask

        # Dark cosmic dust cuts across bright clouds for depth
        dust_atten = 1.0 - 0.42 * band_mask * np.power(np.clip((dust_lane - 0.50) * 2.4, 0.0, 1.0), 1.4)

        # Deep space base gradient (#03050c -> #070d20 along galactic band)
        r = 0.011 + 0.022 * band_mask
        g = 0.016 + 0.028 * band_mask
        b = 0.036 + 0.068 * band_mask

        # Blend nebula layers
        r += cyan_glow * 0.06 + mag_glow * 0.24 + gold_core * 0.16
        g += cyan_glow * 0.20 + mag_glow * 0.07 + gold_core * 0.11
        b += cyan_glow * 0.34 + mag_glow * 0.28 + gold_core * 0.05

        r *= dust_atten
        g *= dust_atten
        b *= dust_atten

        # Project all 3D stars cleanly onto this face (including slight bleed across edges for 100% seamless halos!)
        dots = star_dirs @ fwd
        in_front = np.where(dots > 0.42)[0]
        if len(in_front) > 0:
            sdirs = star_dirs[in_front]
            sdots = dots[in_front]
            su = (sdirs @ right) / sdots
            sv = (sdirs @ up) / sdots
            srad = star_radii[in_front]
            scol = star_colors[in_front]

            # Keep stars within [-1.05, 1.05] so border stars draw consistently on adjacent faces
            on_face = (np.abs(su) <= 1.04) & (np.abs(sv) <= 1.04)
            for idx in np.where(on_face)[0]:
                u_val = float(su[idx])
                v_val = float(sv[idx])
                # Map [-1, 1] -> pixel coords [0, FACE_SIZE)
                px = (u_val * 0.5 + 0.5) * FACE_SIZE - 0.5
                py = (-v_val * 0.5 + 0.5) * FACE_SIZE - 0.5

                # Scale radius slightly for face perspective foreshortening so angular size matches!
                persp = float(math.sqrt(1.0 + u_val * u_val + v_val * v_val))
                rad_px = max(0.85, float(srad[idx]) * (FACE_SIZE * 0.5) * persp * 1.15)
                reach = int(math.ceil(rad_px * 2.8)) + 1

                ix0 = max(0, int(math.floor(px)) - reach)
                ix1 = min(FACE_SIZE - 1, int(math.ceil(px)) + reach)
                iy0 = max(0, int(math.floor(py)) - reach)
                iy1 = min(FACE_SIZE - 1, int(math.ceil(py)) + reach)
                if ix0 > ix1 or iy0 > iy1:
                    continue

                gx = np.arange(ix0, ix1 + 1, dtype=np.float32)[None, :] - px
                gy = np.arange(iy0, iy1 + 1, dtype=np.float32)[:, None] - py
                dist2 = gx * gx + gy * gy
                sigma2 = (rad_px * 0.58) ** 2
                core = np.exp(-dist2 / max(sigma2, 0.18))
                halo = 0.22 * np.exp(-dist2 / max(sigma2 * 4.8, 0.75))
                inten = core + halo

                col = scol[idx]
                r[iy0 : iy1 + 1, ix0 : ix1 + 1] += inten * col[0]
                g[iy0 : iy1 + 1, ix0 : ix1 + 1] += inten * col[1]
                b[iy0 : iy1 + 1, ix0 : ix1 + 1] += inten * col[2]

        rgb = np.stack([np.clip(r, 0.0, 1.0), np.clip(g, 0.0, 1.0), np.clip(b, 0.0, 1.0)], axis=-1)
        # Subtle gamma polish for rich shadows and vivid highlights
        rgb = np.power(rgb, 0.94)
        img_u8 = (np.clip(rgb, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
        out_path = CUBEMAP_DIR / f"skybox_{face_name}.png"
        Image.fromarray(img_u8, mode="RGB").save(out_path, optimize=True)
        print(f"OK   cubemap face {out_path.name} ({FACE_SIZE}x{FACE_SIZE})")


# ============================================================================
# 2. STUDIO-MIXED CLEAN CUSTOM SFX GENERATOR (ZERO NOISE POLLUTION)
# ============================================================================

def write_wav(path: Path, samples: np.ndarray, peak: float = 0.72) -> None:
    max_val = float(np.max(np.abs(samples)))
    if max_val > 1e-6:
        samples = samples * (peak / max_val)
    pcm = np.clip(samples * 32767.0, -32767.0, 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(pcm.tobytes())


def smooth_env(t: np.ndarray, attack: float, decay_start: float | None = None) -> np.ndarray:
    dur = float(t[-1]) if len(t) > 0 else 0.0
    env = np.ones_like(t, dtype=np.float64)
    if attack > 0:
        env *= np.clip(t / attack, 0.0, 1.0)
    ds = decay_start if decay_start is not None else max(0.0, dur - 0.03)
    rem = max(1e-4, dur - ds)
    tail = np.clip((dur - t) / rem, 0.0, 1.0)
    env *= np.where(t >= ds, tail * tail, 1.0)
    return env


def synth_note(t: np.ndarray, freq: float, start: float, dur: float, harmonics: tuple[float, ...] = (1.0, 0.28, 0.08)) -> np.ndarray:
    mask = (t >= start) & (t <= start + dur)
    out = np.zeros_like(t, dtype=np.float64)
    lt = t[mask] - start
    env = np.clip(lt / 0.012, 0.0, 1.0) * np.exp(-lt * (3.6 / max(dur, 0.08)))
    sig = np.zeros_like(lt)
    for idx, h_amp in enumerate(harmonics, start=1):
        sig += h_amp * np.sin(2.0 * math.pi * (freq * idx) * lt)
    out[mask] = sig * env
    return out


def generate_custom_sfx() -> None:
    CUSTOM_SFX_DIR.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(4242)

    # 1. space_ambient.wav — Warm seamless 12s cosmic fifth pad (C2 + G2 + D3 + soft airy shimmer)
    dur = 12.0
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    # Periodic integer-cycle frequencies so loop seam is click-free!
    freqs = [65.0, 97.5, 130.0, 195.0, 292.5]
    amps = [0.42, 0.30, 0.20, 0.10, 0.05]
    pad = np.zeros_like(t)
    for idx, (f, a) in enumerate(zip(freqs, amps)):
        lfo = 0.72 + 0.28 * np.sin(2.0 * math.pi * (1.0 / 6.0) * t + idx * 1.1)
        pad += a * lfo * np.sin(2.0 * math.pi * f * t)
    write_wav(CUSTOM_SFX_DIR / "space_ambient.wav", pad, peak=0.35)

    # 2. boost_whoosh.wav — Clean smooth jet ignition + gentle air sweep
    dur = 0.45
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    noise = rng.normal(0.0, 1.0, size=len(t))
    # 2-pass moving-average low-pass for silky whoosh (zero harsh hiss)
    kernel = np.ones(48) / 48.0
    smooth_noise = np.convolve(np.convolve(noise, kernel, mode="same"), kernel, mode="same")
    sub = np.sin(2.0 * math.pi * (85.0 * t + 110.0 * t * t)) * 0.45
    sig = (smooth_noise * 1.8 + sub) * smooth_env(t, 0.05, 0.14)
    write_wav(CUSTOM_SFX_DIR / "boost_whoosh.wav", sig, peak=0.68)

    # 3. hit_marker.wav — Crisp clean muted tick
    dur = 0.075
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = synth_note(t, 1180.0, 0.0, 0.07, (1.0, 0.35)) + synth_note(t, 1760.0, 0.0, 0.04, (0.45,))
    write_wav(CUSTOM_SFX_DIR / "hit_marker.wav", sig, peak=0.55)

    # 4. combo_chime.wav — Bright ascending 2-note crystalline bell
    dur = 0.32
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = synth_note(t, 783.99, 0.0, 0.18, (1.0, 0.18)) + synth_note(t, 1046.50, 0.075, 0.24, (1.0, 0.15))
    write_wav(CUSTOM_SFX_DIR / "combo_chime.wav", sig, peak=0.62)

    # 5. level_up.wav — Uplifting Major-9th arpeggio fanfare
    dur = 0.90
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = (
        synth_note(t, 523.25, 0.00, 0.35, (1.0, 0.25, 0.08))
        + synth_note(t, 659.25, 0.09, 0.35, (1.0, 0.25, 0.08))
        + synth_note(t, 783.99, 0.18, 0.40, (1.0, 0.25, 0.08))
        + synth_note(t, 1046.50, 0.28, 0.60, (1.0, 0.22, 0.10))
        + synth_note(t, 1174.66, 0.30, 0.58, (0.55, 0.12))
    )
    write_wav(CUSTOM_SFX_DIR / "level_up.wav", sig, peak=0.72)

    # 6. class_evolve.wav — Heroic futuristic power chord swell
    dur = 1.15
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = (
        synth_note(t, 261.63, 0.00, 1.05, (0.9, 0.35, 0.15))
        + synth_note(t, 392.00, 0.05, 1.00, (0.8, 0.25))
        + synth_note(t, 523.25, 0.14, 0.95, (1.0, 0.28, 0.10))
        + synth_note(t, 783.99, 0.24, 0.85, (0.8, 0.20))
        + synth_note(t, 1046.50, 0.35, 0.78, (0.7, 0.15))
    )
    write_wav(CUSTOM_SFX_DIR / "class_evolve.wav", sig, peak=0.74)

    # 7. boss_klaxon.wav — Deep authoritative low cosmic warning pulse (2 clean bass swells)
    dur = 1.25
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    pulse1 = synth_note(t, 110.0, 0.02, 0.52, (1.0, 0.45, 0.22)) + synth_note(t, 164.81, 0.02, 0.48, (0.55, 0.18))
    pulse2 = synth_note(t, 98.0, 0.62, 0.60, (1.0, 0.45, 0.22)) + synth_note(t, 146.83, 0.62, 0.55, (0.55, 0.18))
    write_wav(CUSTOM_SFX_DIR / "boss_klaxon.wav", pulse1 + pulse2, peak=0.72)

    # 8. spin_tick.wav — Soft tactile wheel peg click
    dur = 0.045
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = synth_note(t, 880.0, 0.0, 0.042, (1.0, 0.2))
    write_wav(CUSTOM_SFX_DIR / "spin_tick.wav", sig, peak=0.52)

    # 9. spin_win.wav — Sparkling jackpot chord cascade
    dur = 0.95
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    notes = [(587.33, 0.0), (739.99, 0.07), (880.0, 0.14), (1174.66, 0.22), (1479.98, 0.31)]
    sig = np.zeros_like(t)
    for freq, start in notes:
        sig += synth_note(t, freq, start, 0.55, (1.0, 0.22))
    write_wav(CUSTOM_SFX_DIR / "spin_win.wav", sig, peak=0.72)

    # 10. ui_click.wav — Clean soft UI button pop
    dur = 0.045
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = np.sin(2.0 * math.pi * (620.0 * t - 2600.0 * t * t)) * np.exp(-t * 95.0)
    write_wav(CUSTOM_SFX_DIR / "ui_click.wav", sig, peak=0.50)

    # 11. purchase_chime.wav — Double metallic crystal coin chime
    dur = 0.36
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = synth_note(t, 987.77, 0.0, 0.16, (1.0, 0.15)) + synth_note(t, 1318.51, 0.09, 0.26, (1.0, 0.15))
    write_wav(CUSTOM_SFX_DIR / "purchase_chime.wav", sig, peak=0.62)

    # 12. contract_complete.wav — Satisfying 3-note triumph chord
    dur = 0.68
    t = np.linspace(0.0, dur, int(SAMPLE_RATE * dur), endpoint=False)
    sig = (
        synth_note(t, 523.25, 0.00, 0.28, (1.0, 0.20))
        + synth_note(t, 659.25, 0.09, 0.30, (1.0, 0.20))
        + synth_note(t, 1046.50, 0.19, 0.46, (1.0, 0.22, 0.08))
    )
    write_wav(CUSTOM_SFX_DIR / "contract_complete.wav", sig, peak=0.70)
    print(f"OK   generated 12 clean studio WAVs in {CUSTOM_SFX_DIR}")


def main() -> None:
    render_skybox_cubemap()
    generate_custom_sfx()


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Ternux Wallpaper Generator.

Produces 5 conceptual wallpaper compositions in the Green colorway
(WALLPAPER-002, 2026-12-23: replaces the earlier 15-concept × Green/Crimson
gallery now that Crimson is gone — THEME-002). This is the Generator
half of the wallpaper architecture only: it produces source artwork,
optimized WebP assets, thumbnails, and a manifest. It does not apply
wallpapers to a running desktop — that is the separate Wallpaper Apply
Manager's job (`lib/wallpaper.sh`), by design (the two must stay decoupled).

Output layout, per concept:
  lib/ternux-assets/wallpapers-v3/<id>/green-source.png   (1920x1080)
  lib/ternux-assets/wallpapers-v3/<id>/green.webp
  lib/ternux-assets/wallpapers-v3/<id>/green-preview.webp (480x270)
  lib/ternux-assets/wallpapers-v3/manifest.json

Note on alpha: plain PIL ImageDraw does not alpha-blend translucent
fills against whatever is already on the canvas — it writes the raw
RGBA values straight into the pixel buffer (overwriting, not
compositing). Every concept below therefore draws onto a transparent
RGBA overlay and alpha-composites that overlay onto the solid/gradient
base exactly once at the end, which is what actually produces the
intended soft/translucent look.
"""
import json
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ternux_palette import PALETTES as _BRAND_PALETTES, hex_to_rgb  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[1]
OUT_ROOT = REPO_ROOT / "lib/ternux-assets/wallpapers-v3"
SIZE = (1920, 1080)
PREVIEW_SIZE = (480, 270)

# Shared brand tokens (tools/ternux_palette.py) renamed to this module's
# existing field names (bg2 = surface, accent_dim = accent_dark) so the
# concepts below don't need to change.
PALETTES = {
    colorway: dict(
        bg=hex_to_rgb(p["bg"]), bg2=hex_to_rgb(p["surface"]), accent=hex_to_rgb(p["accent"]),
        accent_dim=hex_to_rgb(p["accent_dark"]), fg=hex_to_rgb(p["fg"]), muted=hex_to_rgb(p["muted"]),
    )
    for colorway, p in _BRAND_PALETTES.items()
}


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vertical_gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGB", size)
    draw = ImageDraw.Draw(img)
    for y in range(h):
        draw.line([(0, y), (w, y)], fill=lerp(top, bottom, y / max(h - 1, 1)))
    return img


def new_overlay():
    return Image.new("RGBA", SIZE, (0, 0, 0, 0))


def finish(base_rgb, overlay):
    """Composite the translucent overlay onto the opaque base exactly once."""
    return Image.alpha_composite(base_rgb.convert("RGBA"), overlay).convert("RGB")


def apply_radial_glow(base_rgb, center, radius, color, intensity=0.4):
    """Blend a soft radial glow of `color` into base_rgb (opaque result)."""
    w, h = SIZE
    cx, cy = center
    mask = Image.new("L", SIZE, 0)
    md = ImageDraw.Draw(mask)
    md.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=int(255 * intensity))
    mask = mask.filter(ImageFilter.GaussianBlur(radius / 2.5))
    glow = Image.new("RGB", SIZE, color)
    return Image.composite(glow, base_rgb, mask)


def starfield(draw, size, count, seed, color):
    rnd = random.Random(seed)
    w, h = size
    for _ in range(count):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        r = rnd.uniform(0.5, 2.2)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=color)


# --- 5 concept draw functions ---------------------------------------------
# Each returns a final RGB image. Each builds an opaque `base`, draws every
# translucent element onto a transparent `overlay`, then calls finish().

def c01_infinite_computing(p):
    base = vertical_gradient(SIZE, p["bg"], p["bg2"])
    ov = new_overlay()
    d = ImageDraw.Draw(ov)
    w, h = SIZE
    cx, cy = w * 0.5, h * 0.52
    n = 18
    for i in range(n, 0, -1):
        t = i / n
        size_w, size_h = w * 0.9 * t, h * 0.9 * t
        alpha = int(70 + 120 * (1 - t))
        d.rectangle((cx - size_w / 2, cy - size_h / 2, cx + size_w / 2, cy + size_h / 2),
                    outline=p["accent"] + (alpha,), width=2)
    d.ellipse((cx - 6, cy - 6, cx + 6, cy + 6), fill=p["accent"] + (255,))
    return finish(base, ov)


def c02_cosmic_perspective(p):
    base = Image.new("RGB", SIZE, p["bg"])
    base = apply_radial_glow(base, (int(SIZE[0] * 0.72), int(SIZE[1] * 0.32)), 420, p["accent_dim"], 0.5)
    ov = new_overlay()
    d = ImageDraw.Draw(ov)
    starfield(d, SIZE, 180, 4, p["fg"] + (210,))
    cx, cy = SIZE[0] * 0.72, SIZE[1] * 0.32
    d.ellipse((cx - 70, cy - 70, cx + 70, cy + 70), fill=p["accent"] + (255,))
    for r in (120, 170, 230):
        d.ellipse((cx - r, cy - r * 0.4, cx + r, cy + r * 0.4), outline=p["muted"] + (90,), width=1)
    return finish(base, ov)


def c03_digital_nature(p):
    base = Image.new("RGB", SIZE, p["bg"])
    ov = new_overlay()
    d = ImageDraw.Draw(ov)
    w, h = SIZE

    def grow(x, y, angle, length, depth, rnd):
        if depth == 0:
            return
        x2 = x + length * math.cos(angle)
        y2 = y + length * math.sin(angle)
        d.line((x, y, x2, y2), fill=p["accent"] + (190,), width=max(1, depth))
        if depth <= 2:
            d.ellipse((x2 - 2, y2 - 2, x2 + 2, y2 + 2), fill=p["fg"] + (160,))
        for _ in range(2):
            grow(x2, y2, angle + rnd.uniform(-0.5, 0.5), length * 0.74, depth - 1, rnd)

    rnd = random.Random(8)
    for bx in (w * 0.15, w * 0.45, w * 0.7, w * 0.92):
        grow(bx, h * 1.0, -math.pi / 2, h * 0.38, 7, rnd)
    return finish(base, ov)


def c04_workstation_in_pocket(p):
    base = Image.new("RGB", SIZE, p["bg"])
    cx, cy = SIZE[0] * 0.5, SIZE[1] * 0.5
    base = apply_radial_glow(base, (int(cx), int(cy)), 300, p["accent"], 0.22)
    ov = new_overlay()
    d = ImageDraw.Draw(ov)
    dw, dh = 260, 460
    d.rounded_rectangle((cx - dw / 2, cy - dh / 2, cx + dw / 2, cy + dh / 2), radius=28,
                         outline=p["fg"] + (230,), width=3, fill=p["bg2"] + (255,))
    inset = 16
    d.rounded_rectangle((cx - dw / 2 + inset, cy - dh / 2 + inset, cx + dw / 2 - inset, cy + dh / 2 - inset),
                         radius=10, fill=tuple(p["bg"]) + (255,))
    rnd = random.Random(14)
    rows = 6
    for i in range(rows):
        y = cy - dh / 2 + inset + 26 + i * 48
        bar_w = rnd.uniform(60, dw - 2 * inset - 20)
        d.rounded_rectangle((cx - dw / 2 + inset + 10, y, cx - dw / 2 + inset + 10 + bar_w, y + 14),
                             radius=6, fill=p["accent_dim"] + (200,))
    return finish(base, ov)


def c05_connected_world(p):
    base = Image.new("RGB", SIZE, p["bg"])
    ov = new_overlay()
    d = ImageDraw.Draw(ov)
    w, h = SIZE
    cx, cy = w * 0.5, h * 0.52
    r = min(w, h) * 0.3
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=p["fg"] + (200,), width=2)
    for i in range(1, 5):
        rr = r - (r / 5) * i
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), outline=p["muted"] + (100,), width=1)
    for i in range(7):
        x0 = cx - r + (2 * r / 6) * i
        d.arc((x0, cy - r, x0 + 2, cy + r), 0, 360, fill=p["muted"] + (100,))
    rnd = random.Random(12)
    for _ in range(10):
        angle = rnd.uniform(0, math.tau)
        x2, y2 = cx + (r + rnd.uniform(60, 220)) * math.cos(angle), cy + (r + rnd.uniform(40, 150)) * math.sin(angle)
        ex, ey = cx + r * math.cos(angle), cy + r * math.sin(angle)
        d.line((ex, ey, x2, y2), fill=p["accent"] + (190,), width=1)
        d.ellipse((x2 - 4, y2 - 4, x2 + 4, y2 + 4), fill=p["accent"] + (230,))
    return finish(base, ov)


CONCEPTS = [
    ("01-infinite-computing", "Infinite Computing",
     "Nested diminishing frames converging toward a vanishing point, evoking recursive, boundless computation.",
     c01_infinite_computing),
    ("02-cosmic-perspective", "Cosmic Perspective",
     "A distant glowing body set against a quiet starfield, framed by faint orbital rings.",
     c02_cosmic_perspective),
    ("03-digital-nature", "Digital Nature",
     "Circuit-like branches growing upward in place of trees, nature rendered in the language of technology.",
     c03_digital_nature),
    ("04-workstation-in-your-pocket", "Workstation in Your Pocket",
     "A handheld device rendered as a glowing, structured screen — the literal tagline, illustrated.",
     c04_workstation_in_pocket),
    ("05-connected-world", "Connected World",
     "A globe traced with latitude lines and reaching connection arcs, mapping a networked planet.",
     c05_connected_world),
]


def generate_all():
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    manifest = {"schema": "ternux.wallpapers/v1", "wallpapers": []}
    for wid, name, description, draw_fn in CONCEPTS:
        concept_dir = OUT_ROOT / wid
        concept_dir.mkdir(parents=True, exist_ok=True)
        entry = {
            "id": wid,
            "concept": name,
            "description": description,
            "resolution": f"{SIZE[0]}x{SIZE[1]}",
            "colorways": {},
        }
        for colorway, palette in PALETTES.items():
            img = draw_fn(palette)
            source_path = concept_dir / f"{colorway}-source.png"
            asset_path = concept_dir / f"{colorway}.webp"
            preview_path = concept_dir / f"{colorway}-preview.webp"
            img.save(source_path, optimize=True)
            img.save(asset_path, "WEBP", quality=88)
            img.resize(PREVIEW_SIZE, Image.LANCZOS).save(preview_path, "WEBP", quality=80)
            entry["colorways"][colorway] = {
                "source_path": str(source_path.relative_to(REPO_ROOT)),
                "asset_path": str(asset_path.relative_to(REPO_ROOT)),
                "preview_path": str(preview_path.relative_to(REPO_ROOT)),
            }
        manifest["wallpapers"].append(entry)
        print(f"generated {wid}")
    (OUT_ROOT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"wrote manifest with {len(manifest['wallpapers'])} wallpapers")


if __name__ == "__main__":
    generate_all()

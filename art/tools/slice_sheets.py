"""Slice Nano Banana sprite sheets into clean pixel-art PNGs for Godot.

For each cell of a sheet:
  1. crop the cell (with a small inset so divider lines and corner marks are skipped),
  2. find the fake "pixel" size of the AI image and sample one color per pixel block,
     which brings the sprite back to its true low-res grid,
  3. flood-fill the magenta (or white) background from the border and make it transparent,
  4. trim to the sprite and save.

Usage:  python slice_sheets.py <sheet_dir> <godot_project_dir> [--preview <png>]
Needs Pillow and numpy. The sheet list (file -> grid -> names) is in SHEETS below.
"""
from __future__ import annotations

import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

# file, columns, rows, output folder (under assets/pixel), names (row-major; None = skip),
# background ("magenta" or "magenta+white"), inset as a fraction of the cell, square canvas or None.
SHEETS = [
    ("7.webp", 2, 2, "card_art", ["beef", "chicken", "fish", "egg"], "magenta", 0.02, True),
    ("2.webp", 2, 2, "card_art", ["bread", "pasta", "rice", "stock"], "magenta", 0.02, True),
    ("13.webp", 2, 2, "card_art", ["tomato", "onion", "mushroom", "butter"], "magenta", 0.02, True),
    ("5.webp", 4, 4, "dishes", [
        "toast", "omelette", "freshSalad", "classicSteak",
        "skewers", "mixedGrill", "arrabbiata", "hotWings",
        "warmSoup", "macAndCheese", "mushroomRisotto", "burger",
        "sandwich", "plate_empty", "cloche", "burnt_dish"], "magenta", 0.0, True),
    ("6.webp", 2, 2, "icons", ["method_fry", "method_grill", "method_boil", "method_raw"],
     "magenta+white", 0.03, True),
    ("9.webp", 3, 3, "icons", ["heat", "hype", "composure", "confidence", "pressure", "quality",
                               "serve", "draw", "discard"], "magenta", 0.02, True),
    ("10.webp", 3, 3, "icons", ["spicy", "flustered", "rattled", "burnt", "focus", "inspired",
                                "buff", "taunt", "sweat"], "magenta", 0.075, True),
    ("11.webp", 3, 3, "icons", ["PROTEIN", "CARB", "VEGGIE", "FAT", "DAIRY", "SPICE", "SAUCE",
                                "technique", "salt"], "magenta", 0.03, True),
    ("12.webp", 3, 3, "icons", ["check", "crown", "arrow", "book", "tips", "settings", "lock",
                                "close", "play"], "magenta", 0.02, True),
    ("3.webp", 1, 1, "cards", ["frame_signature"], "magenta", 0.0, False),
    ("4.webp", 1, 1, "cards", ["frame_technique"], "magenta", 0.0, False),
    ("8.webp", 1, 1, "cards", ["card_back"], "magenta", 0.0, False),
    ("14.webp", 1, 1, "modifiers", ["pick_card"], "magenta", 0.0, False),
    ("18.webp", 2, 2, "modifiers", ["chip_common", "chip_rare", "chip_common_b", "chip_rare_b"],
     "magenta", 0.0, True),
    # Common emblems come from two takes; each name is taken from the take that reads best.
    ("17.webp", 3, 3, "modifiers", ["hot_pan", "steady_hands", "encore", None,
                                    "prep_cook", None, None,
                                    None, "spare_spoon"], "magenta", 0.02, True),
    ("19.webp", 3, 3, "modifiers", [None, None, None, "extra_burner",
                                    None, "crowd_favorite", "spice_whisperer",
                                    "free_move", None], "magenta", 0.02, 30),
    ("16.webp", 2, 2, "modifiers", ["mise_master", "plating_pro", "spare_gold_hat",
                                    "spare_gem"], "magenta", 0.0, True),
]


def is_magenta(px: np.ndarray, strict: bool = False) -> np.ndarray:
    r, g, b = (px[..., i].astype(int) for i in range(3))
    if strict:
        return (r > 180) & (b > 170) & (g < 70)
    return (r > 150) & (b > 150) & (g < 120) & (abs(r - b) < 90)


def is_white(px: np.ndarray) -> np.ndarray:
    return np.all(px.astype(int) > 235, axis=-1)


def fit_grid(img: np.ndarray) -> tuple[float, float, float]:
    """Return (pixel size, x offset, y offset) of the fake pixel grid.

    Looks at the color edges: in true pixel art upscaled by s, edges only fall on multiples of s.
    """
    f = img.astype(int)
    ex = (np.abs(np.diff(f, axis=1)).sum(-1) > 60).sum(0)  # edge count per column boundary
    ey = (np.abs(np.diff(f, axis=0)).sum(-1) > 60).sum(1)  # per row boundary
    fits = []
    for s in np.arange(3.0, 48.0, 0.05):
        score = 0.0
        offs = []
        for e in (ex, ey):
            pos = np.arange(len(e)) + 1.0  # boundary between i and i+1 sits at i+1
            # phase of every boundary relative to the grid; edges should cluster at one phase.
            ang = 2 * np.pi * pos / s
            z = (e * np.exp(1j * ang)).sum() / max(e.sum(), 1)
            score += abs(z)
            offs.append((np.angle(z) / (2 * np.pi) * s) % s)
        fits.append((score, s, offs[0], offs[1]))
    # s/2, s/3 ... fit the edges just as well as the true size s, while 2s does not.
    # So take the largest size that scores close to the best one.
    top = max(f[0] for f in fits)
    score, s, ox, oy = max((f for f in fits if f[0] >= top * 0.85), key=lambda f: f[1])
    return s, ox, oy


def resample(img: np.ndarray, s: float, ox: float, oy: float) -> np.ndarray:
    h, w = img.shape[:2]
    xs = np.arange(ox + s / 2, w, s)
    ys = np.arange(oy + s / 2, h, s)
    xs = xs[xs < w].astype(int)
    ys = ys[ys < h].astype(int)
    # Take the median of a small window around each block center to beat webp noise.
    rad = max(1, int(s * 0.2))
    out = np.zeros((len(ys), len(xs), 3), np.uint8)
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            win = img[max(0, y - rad):y + rad + 1, max(0, x - rad):x + rad + 1].reshape(-1, 3)
            out[j, i] = np.median(win, axis=0)
    return out


def knock_out(low: np.ndarray, bg: str) -> np.ndarray:
    h, w = low.shape[:2]
    loose = is_magenta(low)
    if "white" in bg:
        loose |= is_white(low)
    alpha = np.full((h, w), 255, np.uint8)
    seen = np.zeros((h, w), bool)
    q = deque((y, x) for y in range(h) for x in (0, w - 1))
    q.extend((y, x) for x in range(w) for y in (0, h - 1))
    while q:
        y, x = q.popleft()
        if seen[y, x] or not loose[y, x]:
            continue
        seen[y, x] = True
        alpha[y, x] = 0
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not seen[ny, nx]:
                q.append((ny, nx))
    alpha[is_magenta(low, strict=True)] = 0  # enclosed holes (gear center, etc.)
    return np.dstack([low, alpha])


def trim(rgba: np.ndarray) -> np.ndarray:
    ys, xs = np.nonzero(rgba[..., 3])
    if len(xs) == 0:
        return rgba
    return rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def main() -> None:
    src = Path(sys.argv[1])
    godot = Path(sys.argv[2])
    preview = Path(sys.argv[sys.argv.index("--preview") + 1]) if "--preview" in sys.argv else None
    results = []
    for fname, cols, rows, folder, names, bg, inset, square in SHEETS:
        sheet = np.asarray(Image.open(src / fname).convert("RGB"))
        H, W = sheet.shape[:2]
        cw, ch = W / cols, H / rows
        sprites = []
        for k, name in enumerate(names):
            if name is None:
                continue
            c, r = k % cols, k // cols
            x0, y0 = int(c * cw + cw * inset), int(r * ch + ch * inset)
            x1, y1 = int((c + 1) * cw - cw * inset), int((r + 1) * ch - ch * inset)
            cell = sheet[y0:y1, x0:x1]
            s, ox, oy = fit_grid(cell)
            low = resample(cell, s, ox, oy)
            sprite = trim(knock_out(low, bg))
            sprites.append((name, sprite, s))
        if square:  # one square canvas per sheet so sprites line up in the game
            # `square` may also be a minimum side, so sprites from different sheets share one size.
            side = max(max(max(sp.shape[:2]) for _, sp, _ in sprites), int(square))
            padded = []
            for name, sp, s in sprites:
                canvas = np.zeros((side, side, 4), np.uint8)
                y = (side - sp.shape[0]) // 2
                x = (side - sp.shape[1]) // 2
                canvas[y:y + sp.shape[0], x:x + sp.shape[1]] = sp
                padded.append((name, canvas, s))
            sprites = padded
        out_dir = godot / "assets" / "pixel" / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        for name, sp, s in sprites:
            Image.fromarray(sp, "RGBA").save(out_dir / f"{name}.png")
            results.append((folder, name, sp, s))
            print(f"{folder}/{name}.png  {sp.shape[1]}x{sp.shape[0]}  (grid {s:.2f}px)")
    if preview:
        make_preview(results, preview)


def make_preview(results, path: Path, scale: int = 4) -> None:
    tiles = []
    for _, _, sp, _ in results:
        im = Image.fromarray(sp, "RGBA")
        im = im.resize((sp.shape[1] * scale, sp.shape[0] * scale), Image.NEAREST)
        tiles.append(im)
    per_row = 8
    cell = max(max(t.size) for t in tiles) + 8
    rows = (len(tiles) + per_row - 1) // per_row
    sheet = Image.new("RGBA", (per_row * cell, rows * cell), (60, 70, 80, 255))
    for i, t in enumerate(tiles):
        x, y = (i % per_row) * cell + 4, (i // per_row) * cell + 4
        sheet.alpha_composite(t, (x, y))
    sheet.save(path)


if __name__ == "__main__":
    main()

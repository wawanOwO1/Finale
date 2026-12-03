"""Draw the layout template for the three card frames (Ingredient, Technique, Signature).

The template is uploaded to Nano Banana with the §2.1 prompt in art/prompts/NANO_BANANA_2D.md so the
three frames share one layout that matches card_view.tscn: each card is a 47x66 pixel grid,
which is exactly 141x198 (the CardView size) at x3.

Usage:  python make_frame_template.py <out.png>
"""
from __future__ import annotations

import sys

from PIL import Image, ImageDraw

W, H = 47, 66        # card grid in art pixels
SCALE = 9            # template pixel size (fake pixels the slicer can find again)
GAP = 2              # art pixels between cards and around the sheet

MAGENTA = "#ff00ff"
INK = "#1e1410"
RIM = "#d9cdb8"
RIM_GOLD = "#f2d27a"
BODY = "#241d19"
TEAL = "#2f6f7a"
BANNER = "#e9dcc6"
GOLD = "#f2b632"
PURPLE = "#7c63b5"
BOX = "#2e2420"

# Regions in card pixels, inclusive (x0, y0, x1, y1). card_view.tscn reads the same numbers.
# Rim: ink line 0, rim 1-2, ink line 3, body from 4.
COST = (5, 5, 12, 12)
BANNER_R = (14, 6, 41, 11)
ART_TRIM = (5, 14, 41, 37)
ART = (7, 16, 39, 35)        # magenta = cut-out hole, Godot draws the art behind it
TEXT_ING = (5, 43, 41, 55)
TEXT_TECH = (5, 43, 41, 60)
QUALITY = (7, 58, 39, 60)


def rect(d: ImageDraw.ImageDraw, ox: int, r, fill: str | None, outline: str | None = INK) -> None:
    x0, y0, x1, y1 = r
    d.rectangle((ox + x0, y0 + GAP, ox + x1, y1 + GAP), fill=fill, outline=outline)


def card(d: ImageDraw.ImageDraw, ox: int, kind: str) -> None:
    rect(d, ox, (0, 0, W - 1, H - 1), RIM_GOLD if kind == "signature" else RIM)
    rect(d, ox, (3, 3, W - 4, H - 4), BODY)
    rect(d, ox, COST, TEAL)
    rect(d, ox, BANNER_R, GOLD if kind == "signature" else BANNER)
    trim = {"ingredient": RIM, "technique": PURPLE, "signature": GOLD}[kind]
    rect(d, ox, ART_TRIM, trim)
    rect(d, ox, ART, MAGENTA)
    if kind == "technique":
        rect(d, ox, TEXT_TECH, BOX)
    else:
        rect(d, ox, TEXT_ING, BOX)
        rect(d, ox, QUALITY, INK, RIM)
    if kind == "signature":  # a small crown on the top rim and two corner sparkles
        cx = W // 2
        rect(d, ox, (cx - 4, 0, cx + 4, 3), GOLD)
        for x in (cx - 3, cx, cx + 3):
            d.point((ox + x, 0 + GAP), fill=GOLD)
        for x, y in ((1, 1), (W - 2, H - 2)):
            d.point((ox + x, y + GAP), fill="#ffffff")


def main() -> None:
    out = sys.argv[1]
    sheet_w = 3 * W + 4 * GAP
    sheet_h = H + 2 * GAP
    img = Image.new("RGB", (sheet_w, sheet_h), MAGENTA)
    d = ImageDraw.Draw(img)
    for i, kind in enumerate(("ingredient", "technique", "signature")):
        card(d, GAP + i * (W + GAP), kind)
    img = img.resize((sheet_w * SCALE, sheet_h * SCALE), Image.NEAREST)
    img.save(out)
    print(out, img.size)


if __name__ == "__main__":
    main()

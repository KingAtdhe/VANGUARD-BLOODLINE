"""D-173c: procedural flame flipbook atlas (owner: "the flames look like flat photo sprites on cards").

Writes assets/vfx/fire/flame_atlas.png: 4 flame variants (rows) x 8 looping frames (columns), 128 px cells.
Each cell is a soft white flame (RGB = A = heat) that fades to fully transparent well inside the cell, so no
card edge can ever show; the shader colours it (white-yellow core -> orange -> deep red -> smoke) over the
particle's life. The frames loop: the flicker is a sum of travelling waves whose time terms are whole cycles.

    python3 tools/art/make_flame_atlas.py
"""
import math
import os

import numpy as np
from PIL import Image

CELL, COLS, ROWS = 128, 8, 4
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "vfx", "fire", "flame_atlas.png")


def cell(variant: int, frame: int) -> np.ndarray:
    rng = np.random.default_rng(1000 + variant)
    t = frame / COLS
    ys, xs = np.mgrid[0:CELL, 0:CELL].astype(np.float64)
    x = (xs + 0.5) / CELL * 2.0 - 1.0          # -1..1
    y = 1.0 - (ys + 0.5) / CELL                 # 0 bottom .. 1 top
    # sway: travelling waves, whole cycles per loop
    sway = np.zeros_like(x)
    for k in range(4):
        a = rng.uniform(0.04, 0.12) / (k + 1)
        fy = rng.uniform(2.0, 5.0) * (k + 1)
        m = rng.integers(1, 3)
        ph = rng.uniform(0, 2 * math.pi)
        sway += 0.6 * a * np.sin(fy * y - 2 * math.pi * m * t + ph)
    xw = x - sway * (0.3 + 1.2 * y)
    # teardrop body: wide low, narrow tip; each variant its own width and height
    width = (0.62 + 0.05 * variant) * np.power(np.clip(1.0 - y / (0.80 + 0.04 * variant), 0.0, 1.0), 0.55)
    body = np.clip(1.0 - np.abs(xw) / np.maximum(width, 1e-3), 0.0, 1.0)
    body = np.power(body, 0.9)
    # broken-up turbulence rising through it
    turb = np.zeros_like(x)
    for k in range(5):
        fx, fy = rng.uniform(2.0, 7.0), rng.uniform(3.0, 9.0)
        m = rng.integers(1, 4)
        ph = rng.uniform(0, 2 * math.pi)
        turb += np.sin(fx * xw + fy * y - 2 * math.pi * m * t + ph) / (k + 1.5)
    turb = 0.5 + 0.5 * turb / 1.6
    heat = 1.35 * body * (0.55 + 0.6 * turb) * np.power(np.clip(1.0 - y, 0.0, 1.0), 0.3)
    # detached flicker tongues near the top
    tongue = np.clip(1.0 - np.hypot(xw * 3.2, (y - (0.72 + 0.1 * math.sin(2 * math.pi * t + variant))) * 5.0), 0, 1)
    heat = np.maximum(heat, tongue * 0.45 * turb)
    # soft window: fully transparent well inside the cell borders
    win = np.clip((1.0 - np.abs(x)) / 0.22, 0, 1) * np.clip(y / 0.10, 0, 1) * np.clip((1.0 - y) / 0.14, 0, 1)
    heat = np.clip(heat * win, 0.0, 1.0)
    heat[:3, :] = heat[-3:, :] = 0.0
    heat[:, :3] = heat[:, -3:] = 0.0
    return heat


def main() -> None:
    atlas = np.zeros((ROWS * CELL, COLS * CELL), np.float64)
    for v in range(ROWS):
        for f in range(COLS):
            atlas[v * CELL:(v + 1) * CELL, f * CELL:(f + 1) * CELL] = cell(v, f)
    a8 = (atlas * 255.0 + 0.5).astype(np.uint8)
    rgba = np.dstack([a8, a8, a8, a8])
    Image.fromarray(rgba, "RGBA").save(OUT)
    # every cell border is fully transparent
    for v in range(ROWS):
        for f in range(COLS):
            c = atlas[v * CELL:(v + 1) * CELL, f * CELL:(f + 1) * CELL]
            assert c[0, :].max() == 0 and c[-1, :].max() == 0 and c[:, 0].max() == 0 and c[:, -1].max() == 0
    print("wrote", os.path.normpath(OUT))


if __name__ == "__main__":
    main()

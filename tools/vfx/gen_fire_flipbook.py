#!/usr/bin/env python3
"""D-174l: bake a looping fire flipbook from a small 2D fluid simulation (the way EmberGen-style fire is made).

Owner: "the fire still does not look alive, it looks like an image/gif, it needs to be a professional animation
fire" (chose: simulated flipbook). A stable-fluids solver (semi-Lagrangian advection, pressure projection,
buoyancy from temperature, vorticity confinement for the curling licks) burns a fuel source at the bottom;
temperature is mapped through a blackbody-style ramp (deep red -> orange -> yellow -> white core) to colour and
alpha. N frames are recorded and made to loop seamlessly by cross-fading the first K frames with the K frames
that follow the loop (each output frame is a real simulated frame; only the seam is blended).

    python3 tools/vfx/gen_fire_flipbook.py assets/vfx/fire/fire_flipbook.png [--preview out.gif]

Output: an 8 x 8 atlas of 128 x 256 frames (1024 x 2048 RGBA, straight alpha), rows top to bottom, read by
assets/vfx/fire/flame_flipbook.gdshader.
"""
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter

NX, NY = 72, 144              # simulation grid (x across, y up)
OUT_W, OUT_H = 128, 256       # frame size in the atlas
COLS = ROWS = 8
N = COLS * ROWS               # frames in the loop
K = 20                        # seam cross-fade frames
DT = 1.0
rng = np.random.default_rng(11)


def advect(f, u, v):
    y, x = np.mgrid[0:NY, 0:NX].astype(float)
    return map_coordinates(f, [y - v * DT, x - u * DT], order=1, mode="nearest")


def project(u, v, iters=50):
    div = np.zeros_like(u)
    div[1:-1, 1:-1] = -0.5 * (u[1:-1, 2:] - u[1:-1, :-2] + v[2:, 1:-1] - v[:-2, 1:-1])
    p = np.zeros_like(u)
    for _ in range(iters):
        p[1:-1, 1:-1] = (div[1:-1, 1:-1] + p[1:-1, 2:] + p[1:-1, :-2] + p[2:, 1:-1] + p[:-2, 1:-1]) / 4.0
        p[:, 0] = p[:, 1]; p[:, -1] = p[:, -2]; p[0, :] = p[1, :]; p[-1, :] = p[-2, :]
    u[1:-1, 1:-1] -= 0.5 * (p[1:-1, 2:] - p[1:-1, :-2])
    v[1:-1, 1:-1] -= 0.5 * (p[2:, 1:-1] - p[:-2, 1:-1])
    return u, v


def vorticity(u, v, eps):
    w = np.zeros_like(u)
    w[1:-1, 1:-1] = 0.5 * (v[1:-1, 2:] - v[1:-1, :-2] - u[2:, 1:-1] + u[:-2, 1:-1])
    aw = np.abs(w)
    gx = np.zeros_like(u); gy = np.zeros_like(u)
    gx[1:-1, 1:-1] = 0.5 * (aw[1:-1, 2:] - aw[1:-1, :-2])
    gy[1:-1, 1:-1] = 0.5 * (aw[2:, 1:-1] - aw[:-2, 1:-1])
    n = np.sqrt(gx * gx + gy * gy) + 1e-6
    gx /= n; gy /= n
    return u + eps * gy * w * DT, v - eps * gx * w * DT


def step(u, v, T, t):
    # fuel at the bottom: a flickering, wandering bed of heat
    x = np.arange(NX)
    cx = NX * 0.5 + 3.0 * np.sin(t * 0.07) + 2.0 * np.sin(t * 0.19)
    width = NX * 0.27 * (1.0 + 0.15 * np.sin(t * 0.11))
    bed = np.exp(-((x - cx) / width) ** 2)
    flick = 0.75 + 0.5 * gaussian_filter(rng.random(NX), 2.0) * 2.0
    for r in range(3, 9):
        T[r, :] = np.maximum(T[r, :], bed * flick * (1.0 - (r - 3) * 0.06))
    v[3:9, :] += bed * 0.45
    u[3:12, :] += gaussian_filter(rng.standard_normal(NX), 3.0)[None, :] * 0.6   # side gusts: the flame sways
    v += 0.22 * T                                    # buoyancy: hot gas rises
    u, v = vorticity(u, v, 0.42)                     # curling licks
    u, v = project(u, v)
    u, v = advect(u, u, v), advect(v, u, v)
    T = advect(T, u, v)
    # cooling: faster toward the top and the sides, so tongues tear off and fade
    yy = np.arange(NY)[:, None] / NY
    T *= 0.972 - 0.035 * yy
    T = gaussian_filter(T, 0.35)
    u *= 0.995; v *= 0.995
    return u, v, T


RAMP = np.array([  # temperature -> (r, g, b, a); blackbody-style, deep red at the cool edge
    # D-174q (owner, v6: "sharp straight edges ... like paper shards"): alpha rises slowly over the cool edge
    # (it went 0 -> 0.75 by T 0.25, a hard cut-out silhouette); now 0.5 only at T 0.45
    (0.00, 0.10, 0.00, 0.00, 0.00),
    (0.10, 0.35, 0.03, 0.00, 0.08),
    (0.25, 0.70, 0.10, 0.01, 0.28),
    (0.45, 0.95, 0.32, 0.03, 0.55),
    (0.65, 1.00, 0.58, 0.12, 0.82),
    (0.85, 1.00, 0.82, 0.40, 0.95),
    (1.00, 1.00, 0.95, 0.75, 1.00),
])


def shade(T):
    t = np.clip(T * 1.15, 0.0, 1.0)
    out = np.zeros(T.shape + (4,))
    for c in range(4):
        out[..., c] = np.interp(t, RAMP[:, 0], RAMP[:, c + 1])
    return out


def to_frame(T):
    img = shade(T[::-1, :])                           # row 0 = top of the image
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").resize((OUT_W, OUT_H), Image.BICUBIC)
    a = np.asarray(im).astype(float) / 255.0
    # soften the frame border so no particle ever shows a cut edge
    yy, xx = np.mgrid[0:OUT_H, 0:OUT_W]
    edge = np.clip(np.minimum.reduce([xx, OUT_W - 1 - xx, OUT_H - 1 - yy]) / 10.0, 0, 1)
    a[..., 3] *= edge
    # D-174q: the outline blurred (~2 px at 128 px): no crisp silhouette corners even on small cards
    a[..., 3] = gaussian_filter(a[..., 3], 2.0)
    return a


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--preview")
    a = ap.parse_args()
    u = np.zeros((NY, NX)); v = np.zeros((NY, NX)); T = np.zeros((NY, NX))
    t = 0
    for _ in range(160):                              # warm up: a fully developed flame
        u, v, T = step(u, v, T, t); t += 1
    frames = []
    for _ in range(N + K):
        u, v, T = step(u, v, T, t); t += 1
        frames.append(to_frame(T))
    loop = []
    for i in range(N):
        if i < K:
            w = i / K                                  # frame N-1 -> 0 continues from N -> N+K
            # blended premultiplied (straight-alpha blending greyed the seam frames), then un-premultiplied
            pa = frames[N + i][..., 3:] * (1.0 - w) + frames[i][..., 3:] * w
            pc = frames[N + i][..., :3] * frames[N + i][..., 3:] * (1.0 - w) + frames[i][..., :3] * frames[i][..., 3:] * w
            loop.append(np.concatenate([pc / np.maximum(pa, 1e-4), pa], -1))
        else:
            loop.append(frames[i])
    # D-174q: fire colours always run red >= green >= blue; the seam cross-fade's un-premultiply left a few faint
    # grey-green pixels at the base
    for f in loop:
        f[..., 0] = np.maximum(f[..., 0], f[..., 1])
        f[..., 2] = np.minimum(f[..., 2], f[..., 1] * 0.8)
    atlas = np.zeros((ROWS * OUT_H, COLS * OUT_W, 4))
    for i, f in enumerate(loop):
        r, c = divmod(i, COLS)
        atlas[r * OUT_H:(r + 1) * OUT_H, c * OUT_W:(c + 1) * OUT_W] = f
    Image.fromarray((np.clip(atlas, 0, 1) * 255).astype(np.uint8), "RGBA").save(a.out, optimize=True)
    if a.preview:
        bg = np.zeros((OUT_H, OUT_W, 3)) + 0.08
        gif = [Image.fromarray(((f[..., :3] * f[..., 3:] + bg * (1 - f[..., 3:])) * 255).astype(np.uint8)) for f in loop]
        gif[0].save(a.preview, save_all=True, append_images=gif[1:], duration=33, loop=0)
    print(f"wrote {a.out}: {N} frames {OUT_W}x{OUT_H}, loop cross-fade {K}")


if __name__ == "__main__":
    main()

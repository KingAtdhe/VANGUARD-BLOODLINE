#!/usr/bin/env python3
"""D-174e: lay a pose render over the owner's reference picture and measure the joints.

    python3 overlay_reference.py --ref <picture.png> --ref-joints <joints.json> \
        --render <render.png> --render-log <pose_match stdout> --bg 0,1,0 \
        --out-side <side_by_side.png> --out-overlay <overlay.png> [--height 1.80]

- `joints.json`: the picture's joints in its pixels, {"LeftHand": [x, y], ...}, names as the rig's bones
  (Left/Right = the FIGHTER's own side). Read off the picture by eye (zoom in on a grid).
- `render-log`: what tools/godot/pose_match.gd printed ("<Bone> fwd .. side .. up .. px <x> <y>").
- The render is fitted onto the picture with one scale and one shift (no rotation, no stretch), least squares
  over the joints both have, so a pose that matches lines up everywhere and one that does not cannot be
  "fitted" into matching.
- Prints each joint's miss as a share of the fighter's standing height (`--height`, metres; the scale from
  metres to pixels is taken from the render's least foreshortened bones). Pass mark: 3 %.
- Also prints each limb's direction on the image against the picture (degrees): proportion-free, so a stylised
  picture's short trunk or wide pads do not count as a pose miss.
- Writes the picture and the render side by side at the same size, and the overlay (render at 50 % over the
  picture, background keyed out) with both sets of joints drawn (picture: cyan, render: yellow).
"""
import argparse
import json
import math
import re

import numpy as np
from PIL import Image, ImageDraw

BONES = ["Head", "Neck", "Hips", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftHandMiddle2", "RightUpperArm",
         "RightLowerArm", "RightHand", "RightHandMiddle2", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
         "RightUpperLeg", "RightLowerLeg", "RightFoot"]
LINKS = [("Head", "Neck"), ("Neck", "Hips"), ("Neck", "LeftUpperArm"), ("LeftUpperArm", "LeftLowerArm"),
         ("LeftLowerArm", "LeftHand"), ("LeftHand", "LeftHandMiddle2"), ("Neck", "RightUpperArm"),
         ("RightUpperArm", "RightLowerArm"), ("RightLowerArm", "RightHand"), ("RightHand", "RightHandMiddle2"),
         ("Hips", "LeftUpperLeg"), ("LeftUpperLeg", "LeftLowerLeg"), ("LeftLowerLeg", "LeftFoot"),
         ("Hips", "RightUpperLeg"), ("RightUpperLeg", "RightLowerLeg"), ("RightLowerLeg", "RightFoot")]


def read_log(path):
    px, p3 = {}, {}
    pat = re.compile(r"^(\w+) fwd (-?[\d.]+) side (-?[\d.]+) up (-?[\d.]+) px (-?[\d.]+) (-?[\d.]+)")
    for line in open(path):
        m = pat.match(line.strip())
        if m:
            px[m.group(1)] = np.array([float(m.group(5)), float(m.group(6))])
            p3[m.group(1)] = np.array([float(m.group(2)), float(m.group(3)), float(m.group(4))])
    return px, p3


def fit(src, dst):
    """scale s and shift t minimising |s*src + t - dst|^2"""
    a, b = np.array(src), np.array(dst)
    ma, mb = a.mean(0), b.mean(0)
    s = float(np.sum((a - ma) * (b - mb)) / np.sum((a - ma) ** 2))
    return s, mb - s * ma


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", required=True)
    ap.add_argument("--ref-joints", required=True)
    ap.add_argument("--render", required=True)
    ap.add_argument("--render-log", required=True)
    ap.add_argument("--bg", default="0,1,0")
    ap.add_argument("--height", type=float, default=1.80)
    ap.add_argument("--out-side", required=True)
    ap.add_argument("--out-overlay", required=True)
    ap.add_argument("--json", default="")
    a = ap.parse_args()

    ref = Image.open(a.ref).convert("RGB")
    rj = {k: np.array(v, float) for k, v in json.load(open(a.ref_joints)).items() if not k.startswith("_")}
    ren = Image.open(a.render).convert("RGB")
    px, p3 = read_log(a.render_log)
    names = [n for n in BONES if n in rj and n in px]
    s, t = fit([px[n] for n in names], [rj[n] for n in names])

    # metres -> picture pixels at the body's depth, from the render's own trunk
    # (the least foreshortened bones give it: a bone pointing at the camera would shrink the scale)
    ratios = sorted((np.linalg.norm(px[u] - px[v]) / max(1e-6, np.linalg.norm(p3[u] - p3[v]))
                     for u, v in LINKS if u in px and v in px and np.linalg.norm(p3[u] - p3[v]) > 0.15), reverse=True)
    m_px = float(np.median(ratios[:3])) * s
    body_px = a.height * m_px
    rows, worst = [], 0.0
    for n in names:
        q = px[n] * s + t
        miss = float(np.linalg.norm(q - rj[n])) / body_px * 100.0
        worst = max(worst, miss)
        rows.append((n, miss, q))
    print("fit: scale %.3f shift (%.0f, %.0f); body height %.0f px in the picture" % (s, t[0], t[1], body_px))
    for n, miss, q in rows:
        print("  %-17s miss %4.1f %% of height %s" % (n, miss, "OK" if miss <= 3.0 else "OVER"))
    print("WORST %.1f %%  MEAN %.1f %%  (pass: every joint <= 3 %%)" % (worst, sum(r[1] for r in rows) / len(rows)))
    # the same pose drawn with other proportions (a stylised picture: short trunk, wide shoulder pads) misses on
    # joint positions but not on limb DIRECTIONS - each limb's angle on the image, render vs picture
    angs = {}
    for u, v in LINKS:
        if u in rj and v in rj and u in px and v in px:
            d1, d2 = rj[v] - rj[u], px[v] - px[u]
            da = math.degrees(math.atan2(d1[1], d1[0]) - math.atan2(d2[1], d2[0]))
            angs["%s-%s" % (u, v)] = abs((da + 180.0) % 360.0 - 180.0)
    print("limb directions (deg off the picture): " + ", ".join("%s %.0f" % (k, d) for k, d in angs.items()))
    print("LIMB WORST %.0f deg  MEAN %.0f deg" % (max(angs.values()), sum(angs.values()) / len(angs)))
    if a.json:
        json.dump({"worst": worst, "joints": {n: m for n, m, _ in rows}, "limb_deg": angs}, open(a.json, "w"), indent=1)

    # the render scaled and shifted onto the picture's canvas
    W, H = ref.size
    big = ren.resize((max(1, round(ren.width * s)), max(1, round(ren.height * s))), Image.LANCZOS)
    canvas = Image.new("RGB", (W, H), (0, 0, 0))
    mask = Image.new("L", (W, H), 0)
    bg = np.array([float(c) * 255.0 for c in a.bg.split(",")])
    arr = np.asarray(big).astype(float)
    key = (np.linalg.norm(arr - bg, axis=2) > 60).astype(np.uint8) * 255
    ox, oy = round(t[0]), round(t[1])
    canvas.paste(big, (ox, oy))
    mask.paste(Image.fromarray(key, "L"), (ox, oy))

    # side by side: the picture, and the render on a dark ground in the same frame
    dark = Image.new("RGB", (W, H), (24, 20, 20))
    dark.paste(canvas, (0, 0), mask)
    side = Image.new("RGB", (W * 2 + 20, H), (255, 255, 255))
    side.paste(ref, (0, 0))
    side.paste(dark, (W + 20, 0))
    d = ImageDraw.Draw(side)
    d.text((14, 12), "REFERENCE", fill=(255, 255, 255))
    d.text((W + 34, 12), "RIG (same camera)", fill=(255, 255, 255))
    side.save(a.out_side)

    over = ref.copy()
    blend = Image.blend(ref, canvas, 0.5)
    over.paste(blend, (0, 0), mask)
    d = ImageDraw.Draw(over)
    for u, v in LINKS:
        if u in rj and v in rj:
            d.line([tuple(rj[u]), tuple(rj[v])], fill=(0, 255, 255), width=3)
        if u in px and v in px:
            d.line([tuple(px[u] * s + t), tuple(px[v] * s + t)], fill=(255, 230, 0), width=3)
    for n, miss, q in rows:
        r = 7
        d.ellipse([rj[n][0] - r, rj[n][1] - r, rj[n][0] + r, rj[n][1] + r], outline=(0, 255, 255), width=3)
        d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], outline=(255, 230, 0), width=3)
    d.rectangle([0, 0, 520, 44], fill=(0, 0, 0))
    d.text((10, 6), "cyan = reference joints, yellow = rig joints, render at 50%", fill=(255, 255, 255))
    d.text((10, 24), "worst joint miss %.1f%% of body height (pass <= 3%%)" % worst, fill=(255, 255, 255))
    over.save(a.out_overlay)


if __name__ == "__main__":
    main()

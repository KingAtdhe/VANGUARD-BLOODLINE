#!/usr/bin/env python3
"""D-174e: how far each joint of a keyed pose is from the owner's reference picture.

The reference joints are marked by hand on her picture (REF below, pixels on
docs/reference/kairo_powerup_reference.png, 1038 x 1516). The rig's joints come from
tools/godot/pose_match.gd's printout ("<Bone> fwd F side S up U ..."). The script finds the camera
(turn round him, height, aim height, distance; 32 deg lens) plus a framing offset/zoom that best
lays the rig's joints on hers, then prints each joint's miss in pixels and as a share of his body
height (the owner's pass mark: every joint within ~3 %), and the camera to render the overlay with.

    python3 tools/godot/pose_fit.py <pose_match_output.txt> [--fix yaw,cam_h,aim_h,dist]

MediaPipe Pose could not be used here (its model download is blocked in the cloud workspace),
so the reference joints were marked by eye on zoomed crops; expect ~1 % marking error.
"""
import math
import re
import sys

import numpy as np
from scipy.optimize import least_squares

W, H = 1038, 1516
FOV = 32.0
STATURE = 1.80          # m, Kairo standing (head top), for the % figures
# his own left/right: Left* = his left = the picture's right-hand side
REF = {
    "Head": (585, 455),            # the rig's Head joint projects at the brow from the front
    # (the chin was tried for the Neck joint: they only coincide with the head level, so it is left out)
    "RightUpperArm": (353, 493), "LeftUpperArm": (707, 533),     # shoulder joints (inside the pauldrons)
    "RightLowerArm": (333, 640), "LeftLowerArm": (700, 667),     # elbows
    "RightHand": (233, 687), "LeftHand": (820, 720),             # wrists (the wraps)
    "RightUpperLeg": (442, 842), "LeftUpperLeg": (605, 842),     # hip joints
    "RightLowerLeg": (283, 1015), "LeftLowerLeg": (860, 1024),   # knees
    "RightFoot": (133, 1296), "LeftFoot": (751, 1278),           # ankles
}


def read_rig(path):
    J = {}
    for line in open(path):
        m = re.match(r"(\w+) fwd (-?[\d.]+) side (-?[\d.]+) up (-?[\d.]+)", line.strip())
        if m:
            f, s, u = (float(m.group(i)) for i in (2, 3, 4))
            J[m.group(1)] = np.array([f, u, -s])          # Godot world: x fwd, y up, z = -side
    return J


def project(P, yaw, ch, ah, dist, zoom, ox, oy):
    """pose_match.gd's camera: from (d cos yaw, ch, -d sin yaw) looking at (0, ah, 0)."""
    y = math.radians(yaw)
    C = np.array([dist * math.cos(y), ch, -dist * math.sin(y)])
    A = np.array([0.0, ah, 0.0])
    f = A - C
    f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0])
    r /= np.linalg.norm(r)
    u = np.cross(r, f)
    v = P - C
    x, yy, z = v @ r, v @ u, v @ f
    fpx = (H / 2) / math.tan(math.radians(FOV / 2))   # Godot keeps the vertical fov
    return np.stack([W / 2 + zoom * fpx * x / z + ox, H / 2 - zoom * fpx * yy / z + oy], axis=-1)


def main():
    J = read_rig(sys.argv[1])
    names = [n for n in REF if n in J]
    P = np.array([J[n] for n in names])
    Q = np.array([REF[n] for n in names], float)
    fix = None
    if "--fix" in sys.argv:
        fix = [float(v) for v in sys.argv[sys.argv.index("--fix") + 1].split(",")]

    def res(p):
        cam = fix if fix else p[:4]
        q = project(P, *cam, *p[-3:])
        return (q - Q).ravel()

    p0 = ([] if fix else [-20.0, 1.0, 0.8, 3.0]) + [1.0, 0.0, 0.0]
    lo = ([] if fix else [-70, 0.4, 0.4, 2.2]) + [0.3, -600, -600]
    hi = ([] if fix else [70, 1.9, 1.3, 6.0]) + [3.0, 600, 600]
    best = None
    for yaw0 in ([0] if fix else (-40, -20, 0, 20)):
        if not fix:
            p0[0] = yaw0
        r = least_squares(res, p0, bounds=(lo, hi))
        if best is None or r.cost < best.cost:
            best = r
    p = best.x
    cam = fix if fix else list(p[:4])
    q = project(P, *cam, *p[-3:])
    # pixels per metre at his body (distance to the hips), for the % figures
    ppm = abs(project(np.array([[0, 1.0, 0], [0, 0.0, 0]]), *cam, *p[-3:])[1][1]
              - project(np.array([[0, 1.0, 0], [0, 0.0, 0]]), *cam, *p[-3:])[0][1])
    body_px = ppm * STATURE
    print(f"camera yaw {cam[0]:.1f} cam_h {cam[1]:.2f} aim_h {cam[2]:.2f} dist {cam[3]:.2f}  framing zoom {p[-3]:.3f} "
          f"offset {p[-2]:.0f},{p[-1]:.0f}  body height {body_px:.0f} px")
    worst = 0.0
    for n, a, b in zip(names, q, Q):
        d = float(np.linalg.norm(a - b))
        pct = 100 * d / body_px
        worst = max(worst, pct)
        print(f"  {n:14s} rig {a[0]:6.0f} {a[1]:6.0f}  ref {b[0]:5.0f} {b[1]:5.0f}  miss {d:5.0f} px = {pct:4.1f} %"
              f"  (dx {a[0]-b[0]:+.0f}, dy {a[1]-b[1]:+.0f}){'  <-- over 3 %' if pct > 3 else ''}")
    print(f"worst {worst:.1f} %  mean {100 * np.mean(np.linalg.norm(q - Q, axis=1)) / body_px:.1f} %")
    print(f"FIT {cam[0]:.2f} {cam[1]:.3f} {cam[2]:.3f} {cam[3]:.3f} {p[-3]:.4f} {p[-2]:.1f} {p[-1]:.1f}")


if __name__ == "__main__":
    main()

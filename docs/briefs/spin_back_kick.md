# Brief — Kairo's Forward + Heavy SPINNING BACK KICK (rev. 29 Nov 2026)

Rebuild state: D-154 (commit 01d8690). Owner's verdict on D-154: the still frames read,
the motion does not; the leg deforms badly. This brief adds the owner's corrections of
29 Nov 2026 to the D-154 brief (6-phase spec, pass/fail checks, deliverables).

## Score the motion, not the stills
- The turn takes at least 8 frames, led in this order: head -> shoulders -> hips.
- The torso and arms visibly move during the spin and the kick.
- The landing stays upright (no near-kneel collapse).

## What is wrong in D-154 (owner, from the video)
- Chamber (~4.6 s in the review video): the knee turns to mush - thigh and shin fold
  into a shapeless lump with no clear knee joint, as if the leg is crushed into the hip.
- Full extension (~4.7 s): the hip twists like a candy wrapper - the top of the thigh
  pinches thin at the hip, the glute bulges, the leg seems to come out of the side of
  the hip rather than the hip joint; the thigh is thin near the hip and fat near the
  knee (rubbery).
- Landing (~4.85 s): the lower leg bends at an odd angle, with a near-kneel collapse.
- Cause: the thigh bone is rotated far past what a hip can do because the pelvis does
  not turn enough; the mesh cannot follow and pinches/collapses. The hip and knee
  skinning has no twist bones or corrective shapes. (D-154's own check agrees: the
  kicking thigh/shin/foot roll jumped 95-170 deg in one frame on 8 frames.)

## Task (owner's words)
"Fix the leg deformation on the kick. The knee collapses into a blob at the chamber, and
the hip pinches like a candy wrapper at extension. First turn the pelvis more, so the
thigh never rotates past natural hip limits (about 120 deg flexion, 45 deg abduction,
minimal twist). Then fix the skin weights at the hip, glute and knee, and add thigh
twist bones or corrective shape keys if needed. Render close-ups of the hip and knee
from the front, side and back at the chamber and impact frames. Look for pinching,
volume loss, mesh poking through and rubbery limbs, and fix them before sending the
video."

## Add to the checks (print the numbers)
- Hip angles of the kicking leg relative to the PELVIS every frame: flexion <= ~120,
  abduction <= ~45, thigh twist (roll about its length) small and continuous.
- No bone rolls more than 25 deg in one frame (D-154 fails this on the kicking leg).
- Turn order and length: frames where head, chest and pelvis each start turning
  (head first, then shoulders, then hips) and the turn spans >= 8 frames.
- Landing: standing and landing knees stay above ~120 deg, trunk upright.

## Unchanged from the D-154 brief
6 phases (anticipation, spin, chamber, extension/impact + 3-4 frame hold, retraction,
recovery into guard facing the target, full 360 turn); all section-5 checks; videos at
real and half speed from 3/4 front and side with no titles, takes >= 3 s; old/new side
by side; inspection stills; honest score; APK as a GitHub release link. Model and other
moves unchanged unless the skin/twist-bone fix requires a rig change (then say exactly
what changed). Owner's pose-quality brief (memory: pose-quality-prompt) still applies.

## Notes from D-154 for whoever continues
- tools/godot/spin_checks.gd prints all checks; tools/godot/foot_trace.gd, spin_audit.gd.
- Keyed pelvis reads ~31 deg more on the model (measure, do not trust the key).
- The game rig has no toe bone and no twist bones (48 deform bones).
- Data now: startup 18 / active 3 / recovery 24 (45 frames).

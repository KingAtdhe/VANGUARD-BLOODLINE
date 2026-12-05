# Case history: the owner's words, what they meant, what fixed it

Read this before interpreting new feedback. The owner is consistent: the same
words have meant the same faults each time. Add a row whenever she corrects
or approves a move (in the same commit as the change).

Contents: How she gives feedback · Phrase book · Rounds per move · What
approval looked like · Process failures (ours).

## How she gives feedback

- Short, in screen terms, about what she sees on the phone or in the review
  video. "The other leg" means the other one on screen.
- She judges at game distance and at real speed. Subtle is the same as
  unchanged.
- "Wrong" without detail means the shape is not the move she has in mind:
  she has a specific picture. Ask for it.
- She notices arms and the upper body as much as the kicking leg.
- When it is right she says so plainly ("its good now, continue") and moves
  on.
- She has asked not to be asked for recordings or device tests, and not to
  be asked permission for requested work. A request for a reference picture
  is the one question she has asked for.

## Phrase book

| She said | It meant | What fixed it | Where |
|---|---|---|---|
| "they look unnatural and don't look like fighters" | generic captured motion, even timing, no wind-up, no hold | research (`docs/ANIMATION_RESEARCH.md`); retimed strikes; Kairo keyed pose to pose | D-083, D-084 |
| "keep improving" / "still not there yet" | faults that sampled frames hid | render **every** frame; measure wrists per frame: invisible wind-ups, 11-frame standstill, bent-arm jab | D-085, D-086, D-088 |
| "his ultimate does nothing, one hit and then nothing" | the sequence kept punching air after one hit | four real hits ten frames apart | D-087 |
| (phone recording) strikes are a twitch | fist out and gone in 50 ms | hold the last active pose 2–5 frames (moving hold) | D-089 |
| "still a bit robotic" | every part stops at every key and leaves on the same frame; frozen hold | keys passed through; recovery lag by body part; moving hold; living stance | D-090 |
| "he should move a bit while holding his stance" | idle too still (2 mm per frame) | breathing turns the chest, hands float, deeper sink | D-088, D-090 |
| "his fists don't seem fully closed" | finger curl too loose, thumb out | higher finger and thumb angles (`FIST`), checked close up | D-091 |
| "I saw some kick glitches" | one-frame pops: knee flipping, foot snapping at lift-off | `GLITCH_SCAN`; knee bends in the leg's plane; turn-out near the floor | D-092 |
| "walking and crouching look unnatural" | feet meeting under him, standing up out of the stance; crouch bowed forward | shuffle walk with the stance kept open; crouch sits on the rear heel | D-092 |
| "he needs to extend his leg more, also improve motion" | ankle stopped mid-hitbox with a bent leg and hips shoved forward | chamber, snap over two frames, leg 0.95–0.97, lean back | D-096 |
| "the foot is straight like a ballerina, not a kick" | pointed foot on a front kick | toes pulled back: `point` < 0 (ball of the foot) | D-097 |
| "the jump kick looks bad" | generic air attack: square to camera, legs hanging, arms frozen | his own flying side kick | D-098 |
| "his other leg gets deformed … leg needs to be fully extended" | non-kicking leg folded to 0.28 (mesh pinched); kicking leg bent | leg unfolded (keep folds above ~0.33); ankle target out of reach | D-099 |
| "walking looks like it's sliding on ice" | planted feet moving 0.7 m against the floor per step | planted travel = walk speed; loop length from step length; `foot_slide.gd` | D-106 |
| "arm inside the body" (stance) | rear forearm sunk in the armoured trunk | less side-on, rear fist to the cheek line; clearance measured | D-107 |
| "face slightly deformed sideways" | face vertices weighted to the neck, sheared by a 43° neck turn | head weights above the jaw; neck turn 28° | D-107 |
| "walks too fast" | walk speed (gameplay data) | 2.6 → 1.8 m/s in `kairo_movement.tres`; loop re-fitted | D-107 |
| "jump doesn't look like a fighter", "crouch squashed" | no crouch before take-off, legs hanging; legs folded flat | real take-off crouch, knees tucked, landing dip; shallower crouch | D-107 |
| "his body doesn't turn with the kick, also his arm goes sideways" | chest 27° behind the hips; arm 33 cm out to the side | chest turns over with the hips; arm to his own hip | D-108 |
| "his legs still move too fast" (walk) | each leg swung through in ~6 frames | foot planted 55 % of the loop: ~11-frame swing | D-108 |
| "he needs to lean with that kick, check how it's done in Street Fighter" | no counter-lean; the lean keyed was sideways, invisible from the side | lean **back** ~36° along the fighting line, head over the bent standing leg | D-109 |
| (picture) "like this" | hips fully turned over, hard lean away, leg reaching far, standing knee bent | pelvis −74, bolder everything; guard hand made head-relative | D-110 |
| "the hands swing totally wrong" | kicking-side arm thrown up and back behind the head | that arm reaches forward and down along the kick at chest height | D-111 |
| "its good now, continue" | **Low Kick approved** | — | D-112 |
| "his leg isn't fully extended" | 11° knee on the game skeleton though the log said 1.00 | solver `reach` 0.9995 for kicking feet; `knee_angles.gd` | D-114 |
| "they look bad, need big improvement, robotic and unnatural" (Rift Break, Flying Side Kick) | Rift Break glided 1.4 m on a planted foot; flying kick's other leg hung like a kneeling man | skip axe kick; leg tucked under | D-115 |
| "do they look good?" / "you did the other moves, why not now" | D-115's changes were correct and too small to see | bold shapes aimed like the Low Kick | D-116 |
| "nope still wrong, look at fighting games on web and learn" | still no picture: shape was a guess | tried recorded motion (D-117); it was the missing reference, not the method | D-117 |
| "no bro u got it wrong again" + Ryu art | the pose is specific: leg level, body compact | keyed to the picture | D-118 |
| "his upper body stays straight, that's wrong, also he is using the wrong leg" | picture read with trunk upright and the far leg | rear leg kicks; trunk leans back and away and curls | D-119 |
| (axe-kick sequence) "then he strikes with foot down" | the strike is the heel coming down, leg straight up first, body upright, compact guard | keyed to the sequence; wide arms and big lean removed | D-120 |
| "it needs to be with the other leg and the leg needs to be fully straight" | wrong leg; knee not locked through the swing | other leg; every target on an arc beyond the leg's length | D-121 |
| "he needs to use the other leg, also the movement is too fast and unnatural" → "the leg nearer the camera" | leg named in screen terms; phases had too few frames | asked which leg; rear leg; startup 16 → 22, recovery 22 → 26 (balance change) | D-122 |

| (an eight-step written axe-kick sequence) "lift the kicking leg straight upward ... keeping the knee relatively extended ... Do NOT ... chamber ... heel as the striking point ... retract the leg, lower it naturally" | no knee-up at all; straight leg up and down; heel first; no hanging leg after the hit. She will write the motion out when pictures have not got her what she wants: treat it as the reference and follow it step by step | chamber removed, leg locked from lift to floor, flexed foot, peak vertical, `_hold` 1 | D-126 |

| "Whats better" (the skip forward or kicking on the spot), then "Do it" | she wants a recommendation, not a list of options; give one, with the cost in a sentence | a step in instead of the hop; travel 1.4 → 0.7 m, named as a balance change | D-127 |

| "Does it look right to u", then "Fix all you just said" | she wants the honest list of what is still weak, not reassurance; she will then ask for all of it. Say only what the frames show, and say that motion cannot be watched here | five faults named from the strip and `body_angles.gd`, all fixed | D-128 |

| (a working rule) "inspect the rig ... verify their rotation axes. Do not guess bone orientations. Test ... with a small number of poses ... Preview ... from the side view ... Do not report ... complete until ... previewed and validated" | a standing rule for every animation, not only this move | `rig_inspect.gd`, `leg_check.gd`, `leg_report.py`; the validation found a thigh rolling half a turn when a bent leg is overhead | D-129 |
| (a full specification: six phases, biomechanics, a list to avoid, thirteen checks) | the knee rises first and the leg extends progressively; not locked; impact pose with recoil. Her newest text replaces older ones where they differ: this reverses "do not chamber" from the day before | re-keyed by phase as direction plus extension; each of her thirteen checks answered with a number | D-129 |
| "Check all his skills, look for maximum improvement in animation and motion, do not stop until everything is flawless, do trial and error" | go through the whole set yourself and fix what the checks show, round after round, without asking; approved and pending moves stay | every move audited; frozen recoveries, bent kicking legs and rolled thighs fixed | D-130 |
| "These need to be fixed" + another AI's written critique of the video (foot sliding, weight, recoil, twinning, linear easing) | she will get second opinions on the video and pass them on; measure each claim first, fix the true ones, and tell her plainly which ones the numbers do not support | `weight_report.py`; stepping feet lift, dashes, recoil, crouch clips, landing, knockdown | D-131 |
| "Fix all that u didn't fix and send me the video of all moves fixed again" | when a report lists things left undone, she wants them done, including the ones that need a balance change or touch an approved move; say plainly afterwards what changed in the game's numbers | both kicks over their foot (Front Kick hitbox 0.60 -> 0.78 m), jab trunk, axe-kick hands | D-132 |
| a second outside critique (foot skid, root midway, crouch, arm punches, no recoil, rigid head, twinning, flat knockdown, floaty jump) | as before: measure each point; this time the worst fault (the ultimate's feet skating 1.3 m) was real and had been hidden by measuring in body space | step planner, punch hip drive, crouch heel roll, head lag, knockdown arc, jump hang (a feel change), review video with travel and hit freeze | D-133 |
| a third outside critique (slides against the floor marks, flat landings, pelvis not over the foot, rigid spine, twinning, arm punches, uniform freeze, snappy recoveries) | three of nine were the review video's own doing (loop repeats snapping back, cuts, no camera shake): a reviewer judges the video, so the video must show what the game shows | `curl` channel, `hips_x`, ball-first landings, stance forearms, hand drag; camera-follow video with title cards and hit shake | D-134 |
| a 21-point review of the D-134 video (shaking after the dash, crouch snaps, block snaps, ultimate stall, knockdown/get-up pop, dash twitch, open guard, jab pulls back, three punches one pose, walk on the spot, weak low block, flex special, uppercut a raised arm) | five were the renderer (its clock during the crouch clip, a camera that followed him all the way, the long freeze on the wrong hit); the rest real: targets inside reach left arms bent, the cross over-turned, the counter was a copy of the cross, the anti-air aimed from the hitbox | renderer fixed; targets beyond reach, chest stops near square, a lead hook, aim from the body not the box; timing changes in data | D-135 |
| eight points after D-135: uppercut never above the chin, front kick leans back and hits low, palm arm like a wing, knockdown a stiff plank, stance barely moves and the back foot slides, landing on straight legs, down + heavy a standing kick, block high like the stance | her taste overrides my critique (D-135 had lowered the uppercut on my own say-so); the 'sliding' foot was the heel bounce; the wing was a hip chamber with the chest side-on | above-head uppercut with leg drive; one move for 2 and 7 (a rising kick out of the crouch); fist kept at the guard; buckle before the fall; weight shift without heel bounce; hips sinking at touch-down | D-136 |
| "front kick (Kick) hasn't changed", "stance moves the same as before", "uppercut body stays upright" | she called the Low Kick a front kick (asked: keep it low, less lean); the stance's life channels had never reached the chest since D-090 (measure the angles over the loop, not the code); a 3-frame dip is invisible | lean halved with the leg still locked; life shaped from the living channels, 2 s loop; uppercut startup 5 -> 7 | D-137 |
| "Front kick (13.4 s) still unchanged ... lift the knee first, kick at chest height, hold it" (third time, after choosing 'keep it low') | she means the Kick button, whatever it is called; a low kick will never read as the front kick she describes | the Kick button became a lead-leg chest-high front kick with a held extension; the low moved to the sweep. Map her timestamps to the clip label before answering | D-138 |
| "the back foot still shifts a few pixels per cycle" (after the solver held the ankle still) | the skin, not the animation: boot soles weighted to the shin moved with the knee bend | soles onto the foot bone in the importer; measure the skinned mesh, not the joints | D-139 |

Faults found by the checks before she had to name them:

| Found | Fix | Where |
|---|---|---|
| The thigh bone rolled half a turn about its length when the bent leg was overhead: the mesh knee bent backwards though every joint position was right | `<key>_hinge` in `fit_stance` / `retarget` | D-129 |
| Uppercut, Leg Sweep and fireball held a pose and popped home: recovery keys later than `_recover` plays | the way home keyed inside the reachable time | D-130 |
| Origin Break's roundhouse and the Leg Sweep bent the mesh knee backwards (thigh roll, as in D-129) | `_hinge` on every raised kick, as a weight | D-130 |
| Rift Break's leg snapped to vertical in one frame and waited eight at the top (likely what "too fast and unnatural" still meant) | the rise re-spaced over seven frames on a growing radius; no frame data change | D-125 |

## Rounds per move

| Move | Rounds | Why |
|---|---|---|
| Low Kick | 4 (D-108 … D-111), 2 after the picture | first two were guesses from words |
| Front Kick | 2 (D-096, D-097) | each a named, measured fault |
| Flying Side Kick | 8 entries so far (D-098, 099, 112, 115–119) | no picture until D-118; then misread (leg, trunk) |
| Rift Break | 13 entries so far (D-112, 114–117, 120–122, 125–129) | no picture until D-120; leg misread twice; timing; then her written sequence |

The pattern: with a picture and a careful reading, one or two rounds. Without,
any number.

## What approval looked like (Low Kick)

Big, aimed changes matching a picture: hips turned over ~90°, trunk leaning
back 29° and away 30° (measured), standing leg sunk, kicking-side arm along the kick, guard hand at
the face, leg near straight reaching far. Checked from the side, the front
and in the arena camera.

## Process failures (ours), so they are not repeated

- Reworked a move without a reference picture (several times).
- Read "the other leg" anatomically instead of on screen.
- Sent changes too small to see, then defended the video as "correct".
- Trusted the build log's limb extension instead of the game skeleton.
- Judged from six sampled frames, or from the three-quarter view.
- Pushed before the test run had finished; the push failed a test that
  named the striking limb (D-121).
- Godot's import cache can keep the old model after a `.glb` is swapped
  (HANDOFF: delete `.godot/imported/<id>.glb-*` before `--import`);
  `build_fighter.sh` does it every time.
- A share.google link was retried instead of asking for the image.
- Changed timing without at first calling it a balance change.
- Measured feet in body space on moves the game carries forward: the
  ultimate's feet skated 1.3 m and every check said OK (D-133). Add the travel.
- Filmed walks and dashes on the spot: planted feet then look like sliding.
- Filmed loops by repeating the same frames (he snapped back 0.8 m each
  repeat) and cut between clips without a break: both read as foot slides.
- Sent a video called "all moves" that left out five of them (the default
  list in `tools/review_video.py`); check the list against the move table.
- D-159 (owner, correction pass 3): "the sole renders white" was the MATERIAL (sole roughness
  0.31-0.39 = a flat specular mirror), not normals or texture - test with an unshaded and a matte
  override before guessing. "He faces the camera / kicks to the side" was FighterView's 78 deg
  profile yaw: every strike keyed toward +Z lands 12 deg toward the camera; measure against the
  real opponent direction. The Head bone's rest forward is the rest SHAPE's face (turned ~31 deg
  in Kairo's model), not +Z. A "face visible" check must use the fist (7 cm past the wrist) and
  project from the opponent's eye height. A full 360 cannot end in the same guard with both feet
  planted and no crossing: it needs a step (she chose a switch hop).

- D-160 (owner, correction pass 4): "hip pinch" was mostly the OTHER thigh's weight on the glute
  (measure per side of the ring with CPU skinning before touching the pose); "kneepad stretches" = pad
  split thigh/shin, weight it to the shin; "head sinks" = neck craned toward the target behind a raised
  shoulder, turn it back instead; "frozen arm" = hand target out of reach (elbow pinned at the IK limit).
  Hand targets are relative to the head: changing the neck moves them.
- D-161 (owner, "floating at the chamber", 4th time): measure contact on the SKINNED MESH (foot_mesh.gd),
  never on a bone-offset point - Kairo's feet are turned out at rest, so "ball = 16 cm along +Z" was a point
  beside the foot and the pivot was tuned around it (the real foot skated 30 cm); the runtime FootLock had the
  same phantom ball and lifted the foot with its catch-up step. Check the move IN THE GAME too
  (gameplay_audit.gd AUDIT_SOLE). A back-kick chamber with the knee up in front cannot reach the impact in
  10 frames at <= 15 deg/frame; knee-down chamber + straight heel line keyed in model space works.
- D-162 (owner, "head tucked into the shoulder, kick too high, hip crease"): with no clavicle in the rig a
  chest turned past the pelvis and leaning away TIPS the shoulder line - level it (level_shoulders) before
  touching the head. Judge kick height against the target's sternum/shoulder bones AND look at it against
  his own body (a 44-deg lean makes chest height read as head height). Keep the line target through the
  hold; fade it while the knee is already folding, not while the leg is straight.
- D-166 (owner, "landing foot clips the standing foot"): after a spinning kick the hips KEEP turning -
  key the way down WITH them (an arc round the standing foot), never across against them: against the
  turn the thigh rolled 30-40 deg/frame and any rate limiter dragged the foot onto the standing foot.
  Rate-limit in OUTPUT frames after a re-timing, not in the source. "Toes to the floor, square to the
  shin" flips half a turn when the shin passes vertical - hand over to the planted foot's line first.
- D-167 (owner, "idle almost frozen", after several idle passes): amplitude tweaks never show if the
  RHYTHM is wrong - a single slow sine over the whole loop reads as a still pose. Give the idle a beat
  (1.2-1.6 s bounce), offset secondary waves, keep the head steadier than the hips, let the hands trail.
  Measure the idle as the game plays it (gameplay_audit.gd csv) before assuming the clip is not used.
- D-168 (owner's full checklist): a grounded keyed move stands on its LOWEST foot - a sweeping or kicking foot
  near the floor (or pointed toes) takes over and bounces the body; set `_air` for such moves. A standing foot
  that turns must pivot on its ball (`<key>_toe_pivot`). Fists placed relative to the head move with every trunk
  recoil (`_impact`) - holds that "drift" are usually the recoil, not the hand keys. A follow-up fired from
  inside another move starts on that move's pose (`_blend_in=0`), not the guard.
- D-169 (owner: "continue" - move-quality pass 2): a STRAIGHT limb whose IK target leaves the reach and comes back inside
  it snaps: the solver holds it locked, then folds it 30-75 deg in one frame (sweep knee 7 -> 36, cross elbow 66 -> 11).
  Key the reach so it shrinks/grows a few percent a frame (knee/elbow 10-15 deg a frame; 0.997 ~10 deg, 0.95 ~36 deg);
  measure with tools/godot/limb_trace.gd. Hands placed from the head (`<key>_hand`) instead of model space removed every
  100+ deg arm roll. An uppercut needs the elbow forward under the fist (`<key>_elbow_fwd`), or the fist scoops out in
  front. A move generated from another move's keys (the One-Two from the cross) must keep its own copy when the source is
  rebuilt. A speed limiter sitting at its cap for 4+ frames reads as robotic to the reviewer: give the raw keys the
  speed profile, use the limiter only as a guard.
- D-170 (owner: "the kick sweep should be a proper leg kick with the leg on the side, not straight; he should not
  crouch"; "the uppercut needs to lift his hand higher"): "sweep" to her is a standing kickboxing leg kick (rear-leg
  low roundhouse to the calf), not a floor sweep. From the game's side camera a long, nearly locked leg reads as a
  push/stamp kick: keep the knee bent 40-60 deg through contact and point it at the target's knee (`<key>_line_hint`),
  chamber it round from the rear side. A calf-height shin at standing height is steep (55-60 deg) - accept it; don't
  crouch to flatten it. On one leg the hips must be over the standing foot BEFORE the other foot leaves (Kairo: model
  -x is the lead side for hips_x). "Higher" for an uppercut meant the fist clearly over the head with the arm near
  straight - and it must stay a little in front, not pulled back over the head.
- D-171 (owner: "leg isn't fully straightened"; "the uppercut needs to extend more forward then up; improve the
  jumping; the head needs to follow / look up"): her "not straight" in D-170 meant the PATH (from the side), not the
  knee - a kick she asks to be "straight" locks at the hit. Ask, or read both notes together. An uppercut for her
  drives OUT at the chin first, then up. A "jump" reads only when the knees tuck (feet rise more than the hips) and
  the feet flatten; a chin lift that starts from a tucked guard reads only past ~30 deg, and only from the side.
- D-172 (owner's frame-by-frame list for the uppercut): she wants a boxer's rear uppercut, not a jump: fist at the
  opponent's chin (about his own eye line) 20-30 cm in front of the face, elbow ~90 and BELOW the shoulder, palm to
  his own face (key the palm - "auto" gives a vertical fist), chin down the whole time, legs -> hips -> chest -> arm
  one frame apart, feet planted (only the rear heel up; drop the game travel, or it skates). A hand keyed out of
  reach straightens the arm. A guard hand capped at 15 deg/frame while the chest turns 20 deg/frame gets dragged
  across the face and snaps back - give the guard arm the same window as the chest turn. Fist centre at the eye line
  reads as brow height from the opponent's camera; 7 cm below reads right.
- D-173h -> D-174b -> D-174c (power-up pose from her picture, three rounds): D-173h spread the fists wide and LOW
  beside the hips with straight-ish arms; she called it "downright" and asked for the hands "upright". D-174b took
  that literally and threw the fists over the head - wrong: she re-sent the SAME picture with "exactly this pose, do
  not do any other pose". "Upright" meant the forearms raised (elbows bent ~90, fists at the belt/lower ribs a hand's
  width outside the hips, pushed a little forward), not the arms up. When she re-sends a picture, the picture wins
  over any word she used. Measure the reference against a render from the SAME angle, side by side
  (`tools/godot/pose_match.gd` + crop), and go straight into the pose and out of it - no extra hand pose on the way
  ("do not do any other pose"). A lead wrist keyed close to a turned trunk gets pushed out by keep_hands_out (the
  wrist jitters 4-8 cm frame to frame in the KEYED_DEBUG log): open that elbow (lead_elbow 0.4) instead.
- D-174d (same power-up, round 4: "arms and hands are wrong, the fists are looking down instead of up"): zoom into
  the reference's HANDS before keying - the fist's own direction is part of the pose. Her fists stood upright on
  level forearms (knuckles up, curled fingers to the camera); keying only the wrist position left the hand along
  the forearm (pointing out/down). Use `<key>_fingers` (hand direction) and check a close-up render of the fist.
- D-174e (same power-up, round 5: "match the reference EXACTLY ... fists at belt, forearm looks twisted/detached,
  torso upright, head looks at the floor"): "detached forearm" was the WRIST taking all the roll. Kairo has no twist
  or clavicle bones, and the retarget only swings UpperArm/LowerArm, so a set palm rolled the hand -77 deg against
  the forearm. Measure the roll per bone first (tools/godot/arm_axes.gd section 3), then use `<key>_arm_hinge`
  (elbow on its real hinge, palm roll shared with the forearm). "Wrists straight" = no `_fingers`. `chin`/`neck` are
  ABSOLUTE head/neck tilts, so a forward trunk lean plus chin 16 had him staring at the floor. Overlay her picture
  with the same camera and score it (overlay_reference.py: joint miss % and limb directions). A stylised picture's
  proportions (short torso, pads above the chin) set a floor on the joint score. Say so with the numbers; do not
  claim a match.
- D-174f (same power-up, round 5, merged onto the parallel D-174e: "match the reference pose EXACTLY", with her method spelled out): her
  "forearms look twisted/detached" was the HAND. D-174d's upright fist bent the wrist 50-60 deg and twisted
  it 77 deg on a rig with no forearm twist bones, so the forearm mesh showed past the fist. For a fist on the
  belt, keep the wrist straight (palm "auto", no `_fingers`) and pose the fist with the forearm instead.
  Measure wrist bend and twist with `tools/godot/powerup_check.gd`. Judge a pose against a picture with
  `tools/godot/pose_fit.py`: mark her joints on zoomed crops at the rig's equivalent points (the rig's Head
  joint projects at the brow), fit the camera, and read each joint's miss in % of body height. An
  illustration usually needs a LONG lens (weak perspective), and its proportions (pauldrons, a short neck) can
  leave a joint over 3 % that only a model change would fix; say so. When her text and her picture disagree
  (toe-out 40/25 vs the picture's ~30/40; knees 100-110 vs the picture's straighter right leg), the overlay
  is her acceptance test, so follow the picture and name the difference in the report. Feet keyed with
  `_feet_abs` came out 24-26 deg toe-up: use `<key>_floor_flat`.
- D-174k -> D-174m (ultimate roundhouse, "his leg is backward", then "the heel, it's backwards ... that was what I
  told you"): she meant the FOOT, not the knee. D-174k measured knee bend direction, found the bones right and
  fixed a groin skin fold instead: a wasted round. For any kick complaint, measure the foot's ROLL first: which
  way the instep (top of the foot) and the kneecap face against the direction the leg travels. A roundhouse
  coming round from the lead side must show the instep (and kneecap) toward the centre line; the solver leaves
  the roll to chance unless it is keyed (`<key>_instep`, `<key>_hinge_vec`). When forcing a hinge vector, let
  the BENT leg's own plane decide its sign, or the knee folds the wrong way. And she does not want the other
  leg touched when one is fixed: prove it with `tools/godot/leg_compare.gd` against the previous build.
- D-174s (batch 2 redo, found in the game view, not by her): the uppercut's hit froze with the arm straight up
  over his head - the hit can land on ANY active frame (here f11, after the travel brought him into range), so
  every active frame's fist must sit at the target, not only the "contact" frame. The `lead_hand`/`rear_hand`
  offsets in `kairo_keys` are from the head and scaled by H = height/1.8 (0.1 = 18 cm at Kairo's height): read
  them as metres and the arm over-reaches into a straight line. `test_kairo_model.gd::test_hitboxes_align_with_striking_limb`
  checks the fist against the hitbox on every active frame.
- D-174t: "feet must leave the ground" although the clip lifted them 30 cm - the in-game planted-foot lock
  (FootLockModifier3D) held them down. A move whose clip hops needs `clip_air_frames` in its MoveData. And
  `_recover`/automatic `_hold` stretch the recovery: an extended leg keyed to come back on f12 stood out until f15
  ("held ~0.2 s looks stiff") - set `_hold=0, _recover=1.0` when the way back is keyed frame by frame.
- D-174u ("frame-for-frame the same as the previous video"): the build WAS in the game, but the hit pause froze
  the uppercut on its contact frame with the feet still down, and the hop afterwards lasted 8 frames - invisible
  at game speed. Whatever must read has to be true ON the contact frame (it is held for the whole hit pause).
  Prove a change reached the game with an in-game probe (`FOOT_PROBE=1`) and a before/after frame grid from the
  two videos, not only the Blender log.

# Handoff — continue from here in a new session

Branch: `arena-severed-line`, last work: D-173d (2026-12-03). Read `CLAUDE.md` first (it now has a standing rule: every animation
change goes to the owner with a real-speed review video).

## Latest (2026-12-06, D-174w): batch 3 v1 - Flying Side Kick leans back further, NEW Jumping Punch (L/H in the air, kairo_jump_punch, AIR_PUNCH), heavy straight with load/step/drive, Origin Palm is now a two-hand push. Her brief text for batch 3 is not in the repo (built from the move names). Waiting for her feedback.
## Latest (2026-12-06, D-174v): batch 2 approved; polish - uppercut peak +50 % (feet 52-55 cm up), camera rises only 0.3x with a launched fighter, rising kick +5 cm drive. Batch 3 (M9 air kick, M10 jumping punch, M13 heavy straight, M15 two-hand push): asked her to confirm which moves these are and to paste her brief text (not in the repo) - build nothing until she answers.
## Latest (2026-12-05, D-174u): batch 2 v3 - uppercut takes off before the contact (airborne through the hit pause, feet 35-38 cm up at the peak), rising kick rises to 9 cm above standing, hit pause 7 -> 4, pushback 0.55 + victim recoil tilt; whoosh/shout start on the contact tick. In-game probe: FOOT_PROBE=1 (FighterView). Waiting for her feedback.
## Latest (2026-12-05, D-174t): batch 2 v2 - Mobile-renderer look matched to the approved (Compatibility-rendered) videos at runtime (GraphicsQuality._match_approved_look; scene environments untouched), DustHaze 0.1; whoosh peaks on contact, shout 20 ms after, 30 ms pre-roll; uppercut: deeper dip, foot lock released for the hop (MoveData.clip_air_frames), contact at head height rising; rising kick rises into the kick, no auto hold, victim heavy reaction (MoveData.heavy_reaction); fireball lower wind-up and full-body drive, 1.5x projectile, trail rides with the ball. Waiting for her feedback.
## Latest (2026-12-05, D-174r/s): v7 - the "haze" was the arena light-shaft cones, ~35x stronger in the Mobile renderer than in the Compatibility renderer every video before v6 used (light_shaft.gdshader x0.03; environment untouched); power-up sound fades out over 0.15 s before the first ultimate blow. Batch 2 redone: uppercut fist rises in front of the face through the active frames (was overhead at the hit), fireball drive over three frames (no hand past the face) and a new fireball (soft heart + flipbook flames + trail; tools/godot/fireball_shot.gd), rising kick snap over two frames, soft plain strike smear (smear_trail.gdshader). Waiting for her batch 2 feedback.
## Latest (2026-12-05, D-174p/q): graphics pass - Low/Medium/High setting (scripts/app/graphics_quality.gd: MSAA, aniso, render scale, shadows, glow, rim, fire particle count; Settings > Audio & Video), arena shadow map tightened to 14 m, fighter material pass (baked AO + roughness/metallic per colour class in import_rigged.py), contact shadow dropped. Renders now use the real Mobile renderer (VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json); every earlier render was Compatibility. v6: no hard flame edges (no alpha clip, radial falloff, soft particles, softer baked alpha, ribbon pieces fade at their ends), hit flash is a rim again (geometric normal). Next: redo batch 2 (M11 uppercut, M14 fireball, M6 rising kick).
## Latest (2026-12-05, D-174n/o): batch 1 v5 - fire on the limbs only (no column/haze/floor fire; burning fists with trails; local-space limb flames); sound: two hit-pause bugs fixed (whooshes re-fired every paused tick; next whoosh started on the previous contact), fire_loop -16, power-up -6 and ends at the combo, music duck -8 verified (AUDIO_LOG). Next: graphics pass, then redo batch 2.
## Latest (2026-12-04, D-174m): ultimate roundhouse strikes with the instep (new `<key>_instep`, `<key>_hinge_vec`; the heel/sole had led); lead guard kept in front of the chin on the finisher (was inside the chest); MSAA 4x + anisotropic 4x in project.godot. Bigger graphics pass proposed, not started.
## Latest (2026-12-04, D-174k/l): ultimate roundhouse re-keyed (rib height, leaning away: the groin skin fold read as a backward knee; knee_dir.gd); fire is now a baked fluid-sim flipbook (tools/vfx/gen_fire_flipbook.py -> fire_flipbook.png) on many CPUParticles3D flames (FireFX.fire_emitter): power-up column + body emitters through the whole ultimate, nothing at the face.
## Latest (2026-12-04, D-174j): power-up column is one continuous wall of rising fire (flame_wall.gdshader, generated flame_noise.png), body fire = the mesh overlay only during the ultimate (no separate cards); Origin Break finisher throws the opponent 4 m back through the air (MoveData finisher_push / finisher_air_frames).
## Latest (2026-12-04, D-174i): ultimate fire engulfs his body (body_fire.gdshader overlay on his mesh, face masked) from the ignite until the ultimate ends; translucent body/limb flame cards while engulfed (no white cores); column speed variety + heat haze. Research sources in DECISION_LOG D-174i.
## Latest (2026-12-04, D-174g/h): power-up fire column rebuilt (new flame_column.gdshader: blended, red-orange, behind his body; lights dimmed; torso burn smaller, limb fire bigger during the power-up; brighter floor cracks); head tucked to glare up (face 17 deg down), fists cocked ~18 deg.
## Latest (2026-12-04, D-174f, merged onto the parallel D-174e: its `_arm_hinge` kept): power-up pose fitted to her reference on the rig: straight wrists (the D-174d "detached forearm" was a 50-60 deg wrist bend + 77 deg twist), fists at the belt outside the hips, elbows bent and out, wide flat-footed stance, rounded back, face forward. Checked with a same-camera overlay (tools/godot/pose_fit.py: 12/13 joints within 3 %, right shoulder 4.3 % = model proportions) and tools/godot/powerup_check.gd. New channels `<key>_knee_out`, `<key>_floor_flat`.
## Latest (2026-12-04, D-174e): power-up pose re-keyed on the rig against an overlay of her picture (belt-height fists on level forearms, straight wrists via the new `<key>_arm_hinge`, centred 0.87 m stance, toes out 28/37, head up). Overlay misses: mean 4.5 %, worst 7.8 % (target 3 %, not met: the picture's torso/shoulder proportions). Tools: tools/godot/arm_axes.gd, pose_match.gd (PM_* env), skill script overlay_reference.py.
## Latest (2026-12-04, D-174d): power-up fists stand upright on level forearms (new `<key>_fingers` channel), arms from a close crop of her picture.
## Latest (2026-12-04, D-174c): power-up pose copied from the owner's picture (fists at the belt, elbows bent, wide bent-knee stance), straight in and out. Tool: tools/godot/pose_match.gd.
## Latest (2026-12-04, D-174/D-174b): sound pack v7 installed (audio/kairo_v7, peaks.json, buses with limiter and music ducking, hits on the contact frame, whooshes/shouts timed by measured peaks, credits in Settings). Kairo has no Surge any more: a full meter + one Ultimate press goes straight into the power-up and Origin Break (also for the dummy/Warden/Sentinel that share his kit; AI keeps a two-step go/no-go window). Power-up pose: fists raised in a wide V. Battle theme A is the default until the owner picks A or B. Not verified on a phone.
## Latest (2026-12-03, D-173d): batch 2 - uppercut to her sheet with an airborne peak, fireball with charge/release/smoke and particle projectile, rising kick guard fixed. Stopped for her feedback before batch 3.
## Latest (2026-12-03, D-173c): batch 1 v2 fixes - ultimate hits land on the body (lock_spacing), effects at the contact point (strike_points), fire rebuilt (soft atlas flames, smoke, flicker light), leg kick is a side-view roundhouse, axe kick keeps a step of space. Then batch 2.
## Latest (2026-12-03, D-173b): batch 1 fixed from her feedback (short fiery power-up, rim hit flash, full-body finisher shot, leg kick staggers instead of knocking down, axe kick chops straight down and crumples the victim). Her fixes are standing rules (memory: fighting-game-brief). Next: batch 2 after her OK.
## Latest (2026-12-02, D-173): owner's full move-set brief (main brief from now on, in memory as fighting-game-brief) - batch 1 done: ultimate rebuilt as a cinematic (super freeze + power-up clip, staged camera, 5 blows, burning finisher), leg kick (roundhouse-style, bent knee), axe kick (chops straight down). Stopped for her feedback before batch 2 (uppercut, fireball, rising kick). Sheet-uppercut WIP is on branch arena-severed-line-uppercut-sheet-wip. See DECISION_LOG D-173.
## Latest (2026-12-02, D-172): rising uppercut rebuilt from the owner's frame-by-frame list - real rear uppercut (fist at chin/eye line 23 cm in front of the face, elbow ~95, palm to his face), chin down, legs-hips-chest-arm one frame apart, feet planted (no hop, travel removed: move_distance 0), dip 6 / snap 3 / hold 4. Reviewer 8.8, DONE. New: tools/godot/uppercut_probe.gd. See DECISION_LOG D-172.
## Latest (2026-12-01, D-171): owner corrections 2 - leg kick locks fully straight at the hit (still standing, from the side; 8.2), uppercut drives forward then up, bigger jump with knees tucked, head looks up after the fist (8.3). Both not yet 8.5 - see DECISION_LOG D-171 for what is left.
## Latest (2026-12-01, D-170): owner corrections - leg sweep is now a STANDING rear-leg low roundhouse to the calf (no crouch, knee bent, leg comes round from the side; 8.5), rising uppercut fist goes higher (1.95 m, arm straight overhead; 8.5). New: `<key>_line_hint` used on the sweep, RATE_LIMIT "smooth". See DECISION_LOG D-170.
## Latest (2026-12-01, D-169): move-quality pass 2 - leg sweep finished (8.5, done), rising uppercut rebuilt (3.5 -> 8.5, done), heavy punch rebuilt (4.0 -> 8.5, done); only those three clips changed (move_audit before/after). New: tools/godot/limb_trace.gd (per-frame reach and joint bend: a straight limb whose target leaves the reach snaps), `<key>_elbow_fwd` channel. Next (owner says "continue"): rising front kick (ATTACK_BODY_HOOK_01, 4.0) and ultimate (4.0). Status table: docs/MOVE_QUALITY_PASS.md.
## Latest (2026-12-01, D-168): move-quality pass 1 - audit of all 37 Kairo clips (worst-first table in DECISION_LOG D-168); counter hook rebuilt (8.5, done), leg sweep rebuilt (8.0, in progress). Tools: tools/godot/move_audit.gd. Next: finish the sweep, then rising uppercut + heavy punch.
## Latest (2026-11-30, D-167): Kairo idle rebuilt - 2.8 s loop, two 1.4 s bounces, weight shift, breathing, fists closed and trailing the body, head steadier than the hips. Check tools/godot/idle_check.gd (pose, motion, seam, every move end vs idle frame 1). See DECISION_LOG D-167.
## Latest (2026-11-30, D-166): spin kick polish - folded-spring chamber, toes straight down at impact, landing foot goes round the standing foot with the hips and lands flat behind it (boots >= 21 cm apart). Output-frame rate limit RATE_LIMIT_OUT; check tools/godot/spin_polish.gd. See DECISION_LOG D-166.
## Latest (2026-11-30, D-162): spin kick impact - shoulders levelled (level_shoulders channel), face shows over the shoulder, heel at 1.20 m (chest), knee folds on the line after the hold, glute weights follow the thigh. New check tools/godot/ear_check.gd. See DECISION_LOG D-162.
## Latest (2026-11-29, D-161): spin kick chamber - the standing foot pivots on its REAL ball (old checks and the runtime foot lock used a phantom ball beside Kairo's turned-out feet: the foot skated 30 cm and the lock lifted it 6 cm), pelvis level and over the foot, knee-down chamber on the kicking line, straight heel drive. New tools foot_mesh.gd, body_top.gd, foot_side.gd; FighterDefinition.foot_ball_offsets. See DECISION_LOG D-161.
## Latest (2026-11-29, D-160): owner's correction pass 4 on the spin kick and idle (startup 23, plant straight into the guard, rigid kneepads, glute/cross-leg weights, collar to chest, head turned back not craned, rear arm inside reach). New checks: tools/godot/kick_body.gd, transition_check.gd, neck_check.gd. See DECISION_LOG D-160.
## Latest (2026-11-29, D-159): owner's correction pass 3 on the spin kick and idle (items 1-6: white sole = glossy roughness on the sole, matte now; standing heel/pelvis dip in the chamber; recovery = plant ahead, pivot on both balls, switch hop with 0.38 m travel; head looks over the rear shoulder; fists off the face, 3.8 cm breathing; Kairo turned 90 deg to the real opponent). Checks: tools/godot/spin_items.gd (per item), spin_checks.gd (SPIN_HOP=39,42), boot_turntable.gd, feet_top.gd, target_view.gd. See DECISION_LOG D-159.
## Latest (2026-11-29, D-158): spin kick hip crease reduced (pelvis tilts with an arched back: hip extension 74 -> 57 deg peak; hip/knee skin hand-over smoothed, import_rigged.py JOINT_BLEND); new tools joint_closeup.gd, sole_contact.gd (real mesh floor contact). See DECISION_LOG D-158.
## Latest (2026-11-29, D-157): spin back kick and idle stance reworked to the owner's 29 Nov fix list; checks: tools/godot/spin_checks.gd, stance_check.gd, idle_seam.gd. See DECISION_LOG D-157.
## Latest (2026-11-28, D-145, D-146: counter hook rebuilt, walk-start foot drag fixed): runtime foot lock + impact recoil modifiers (scripts/fighters/foot_lock_modifier.gd, hit_react_modifier.gd), gameplay audit tool (tools/godot/gameplay_audit.gd), jab and cross rebuilt. See DECISION_LOG D-145 for what is still to do.

## Latest (2026-11-25, D-107 … D-122) — read this first

- Kairo fixes from the owner's in-game test (D-107): stance arm, face shear,
  slower walk (1.8 m/s), jump/crouch, fire shader, fighter edge lights.
  Walk legs calmer (D-108).
- Low Kick approved by the owner after D-111 (Street Fighter low roundhouse
  reference: hips turned over, lean back, kicking-side arm along the kick).
- One-Two string L, L, K (D-113), max 3 normals per chain; throw escape
  L+K for everyone (D-114; CPU does not use it yet).
- Flying Side Kick: keyed to the owner's Ryu art, right leg, body leaning
  and curled (D-118/119). Not yet confirmed by the owner.
- Rift Break: keyed to the owner's taekwondo axe-kick sequence, the leg
  nearer the camera (right/rear, measured), locked straight on an arc,
  skip forward for the 1.4 m travel, slower: startup 22 / recovery 26
  (D-120…D-122, a balance change). Not yet confirmed by the owner.
- Lesson: ask the owner for a reference picture before reworking a move;
  small careful changes do not show at game distance; share.google links
  cannot be opened (ask for the image itself). Recorded-mocap versions of
  both kicks stay behind KAIRO_MOCAP_RIFT=1 / KAIRO_MOCAP_AIR=1.
- Tools: `tools/godot/knee_angles.gd` (knee bend per frame in Godot),
  `face_shot.gd`, `foot_slide.gd`, `scene_video.gd`. After swapping a glb,
  delete `.godot/imported/kairo.glb-*` before `--import` (stale cache).
- Next ideas offered: CPU throw escape, crouching jab, more strings.
- **Move animation skill (D-124):** `.claude/skills/fighter-move-animation/`.
  Use it for any change to how a move looks: it has the order of work, the
  owner's phrase book, the checks with pass marks, a table of Kairo's moves,
  and scripts (`build_fighter.sh`, `motion_report.py`, `frame_strip.py`,
  `compare_reference.py`, `before_after_video.sh`). New tool
  `tools/godot/body_angles.gd` (hips, chest, lean, knees per frame). Owner
  pictures go into `docs/images/references/`.
- D-126: Rift Break re-keyed to the owner's written axe-kick sequence
  (`docs/images/references/kairo_rift_break_axe_kick.md`): no chamber, a
  straight leg swung up in front, vertical peak above the head, heel-first
  chop driven to the floor. It replaces D-120/D-125's knee-up rise.
- D-127: the hop is replaced by one step in (her choice); travel 1.4 → 0.7 m,
  frames 4–18 (a balance change).
- D-128: Rift Break stands tall at the peak, the body drives the chop, the
  leg is drawn back and set down behind, then one step into the stance.
- D-144: audit of all attacks (`weight_report.py`): punches pass; kicks were leg-led — now hip-led with weight over the standing foot; spin-kick pivot keeps the ball planted. Gameplay recording confirms each input hits.
- D-143: outside critique of D-142 measured: spin kick drives off one foot and unwinds slowly, uppercut travel moved into its hop (balance: frames 12-17), stance sways more than it bobs, throw hands meet, launch whiplash + trailing legs, kip-up load and landing squat. Not changed: approved jumping kick; front kick / Rift Break balance (measured fine).
- D-142: front kicks with the upper body working (lean back 14, arm swing); **Spinning Back Kick on forward + Heavy** (new `CMD_FORWARD_HEAVY`, falls back to Heavy). Still to do from the quality brief: crumple / wall bounce, intro / taunt / win / lose, hair and sash bones.
- D-141: strike trails (all fighters), ultimate wind-up push-in, Kairo launch reaction + kip-up (every other wake-up; definition fields `anim_launched`, `anim_getup_alt`). Next: hair/sash spring bones, crumple/wall bounce, spinning kick (owner to choose input), intro/taunt/win/lose.
- D-140: first batch of the owner's "top-mobile quality" brief (counter stance 8-frame blend, heels bounce, uppercut hop, continuous review take). **Planned next, one batch at a time:** (2) spring bones for hair and sash (needs new bones in the owner's rig + weights; SpringBoneSimulator3D), (3) smear/trail on fast strikes, (4) more reactions: launch-and-fall, crumple, wall/ground bounce, kip-up, (5) spinning kick (needs an input: ask the owner), (6) intro, taunt, new win/lose poses, (7) ultimate wind-up and camera push-in. Stance energy and timing per the brief's targets are partly done.
- D-139: ultimate recovery, uppercut top held, deeper breath, **sole weight fix in `import_rigged.py`** (boot soles on the foot bone: planted feet no longer shift with the knees), front kick weight over the standing foot. Owner approved: front kick, uppercut dip/rise, air take-off, special, knockdown, rising front kick, block high.
- D-138: **Kick button = chest-high lead Front Kick (MID; balance)** — the owner's front-kick complaints were about the Kick button; his low is the Leg Sweep now (tests moved to it). Counter stance eases in; uppercut startup 9 (balance); deeper breath; air-attack preview with take-off.
- D-137: the stance's chest/pelvis/trunk life was never applied (shaping read the fixed stance) — fixed, 2 s loop, weight shift; uppercut wind-up (**balance:** startup 5 -> 7, invuln 1-7); Low Kick lean halved (her choice: keep it low) — needs her OK again.
- D-136: owner's eight points: uppercut finishes above the head, **Rising Front Kick** (down + heavy now starts from the crouch, chest height; hitbox 1.25 m: balance), palm's rear arm tucked, knees buckle in the knockdown, living stance (weight shift, no heel bounce), landing absorb (`jump_landing_ticks` 6: feel), clear high block.
- D-135: the 21-point review of the D-134 video. Video renderer fixes (crouch shake was the renderer's clock; camera follows half the travel; hit freeze on the last hit). Kairo: real guard, jab and cross lock out, Counter strike is a lead hook, palm with hikite, bent-arm uppercut, deeper counter stance and low block, longer throw reach, eased blocks and crouch. **Feel/balance:** ultimate last-hit freeze 60 -> 30, knockdown 39 / wake-up 26 (same total), Kairo dashes 17 / 21 ticks. Open question to the owner: down + heavy is still the standing Front Kick (keep it, or move it and add a crouching attack).
- D-134: `curl` pose channel (the back bends), `hips_x` over the standing foot on kicks, ball-first landings, stance forearms 60 deg apart, sagging hand returns. Review video: camera follows, loops run on, title cards, camera shake on hits (the earlier video invented foot slides at loop repeats and cuts).
- D-133: step planner for moves the game carries (ultimate, uppercut), punch hip drive, crouch heel roll, head lag on hits, knockdown arc, new guard hands; **feel change**: `jump_arc_power` 2.6 for Kairo (hang time). Review video shows travel, floor marks and hit freeze.
- D-132: Front Kick and Low Kick stand over their foot. **Balance change:** Front Kick hitbox centre 0.60 -> 0.78 m. The Low Kick keeps its approved shape, carried 16 cm forward; it needs the owner's OK again.
- D-131: an outside critique of the review video measured point by point (`weight_report.py`): stepping feet now lift, dashes hold their feet on the floor, every strike has a recoil (`_impact`), keyed crouch-down / stand-up clips (animator + two optional definition fields), landing absorb, knockdown impact. The review video list now has all moves.
- D-130: every Kairo move audited on the owner's request ("check all his skills"); recoveries of the uppercut, sweep, fireball, throw re-keyed, Front Kick and sweep legs locked, the knee hinge (`_hinge`, now a weight) on every raised kick. Low Kick, Rift Break and Flying Side Kick untouched and waiting for her verdict.
- D-129: Rift Break re-keyed to the owner's full specification
  (`docs/images/references/kairo_rift_break_axe_kick_spec.md`): knee up,
  progressive extension, peak not locked, vertical strike, impact, recovery.
  Her standing rule since then: inspect the rig, test poses, preview from
  the side and validate before reporting. Tools: `tools/godot/rig_inspect.gd`,
  `tools/godot/leg_check.gd`, the skill's `leg_report.py`. New pose keys
  `<key>_reach` (knee bend) and `<key>_hinge` (stops the thigh rolling when a
  bent leg is overhead; only Rift Break uses it so far). Not yet confirmed by
  the owner.
- Found by the new checks, not yet changed: the Front Kick's knee is bent 34°
  at contact; the Flying Side Kick leans 13° back, not the 20–24° keyed; the
  Leg Sweep's right hand is inside the torso on frame 25. Offered to the
  owner as the next fixes.
- D-123: Godot and game-design agent skills installed in `.claude/skills/`.

## Where things stand (2026-11-23, after D-095)

1. **Crouch shake: found and fixed (D-095), not yet seen on a phone.** It
   was the touch stick: a thumb resting a short way down flipped down on and
   off. Down now lets go much later (`RELEASE_FACTOR_DOWN`). The earlier
   trace tool had been running the versus scene; `hold_trace.gd` now loads
   training, and `touch_trace.gd` drives the real stick with a trembling
   thumb. If the owner still sees a shake, run `touch_trace.gd` with other
   thumb positions before anything else.
2. **Robotic look: owner chose the keyed moves (D-096)** over recorded
   karate (D-095 trial, still behind `KAIRO_RECORDED=1`, not used), and
   asked for the leg extended more and better motion. Front Kick redone
   (D-096, D-097 ball of the foot); Flying Side Kick redone (D-098, D-099).
   Ultimate redone and stance/walk made livelier (D-100). Fire: Fireball
   (down + special), burning fists/feet in the ultimate, ignite (D-101);
   see effects with `tools/godot/scene_video.gd`. Hit/block/knockdown
   effects redone (D-102). New moves: Knee Throw (L+K), Leg Sweep (down+K),
   Rising Uppercut (down+L) (D-103). Throws can hold their victim until a
   release frame (D-104; Kairo's knee); the victim is drawn into a clinch and
   tipped forward (D-105). Walk loop timed to the walk speed: planted feet
   (D-106; `tools/godot/foot_slide.gd` measures it). D-107 fixed the owner's
   in-game list: stance arm, face shear (head weights; `face_shot.gd`),
   slower walk (1.8 m/s), fighter jump/crouch, Rift Guard, fire shader
   (`flame_particles.gdshader`), fighter edge lights. Other fighters still
   slide until rebuilt. Still missing for Kairo: crouching
   jab, a second air attack, more strings (D-113 added the One-Two), CPU use of the throw escape (D-114). Next: the same
   kind of pass on his other kicks (Low Kick, Rift Break, the Flying Side
   Kick) if the owner likes this one; check `legext` in `KEYED_DEBUG`.

## Kairo as built

- Stance and style: `STYLES["kairo"]` in `tools/blender/mocap_actions.py`
  (blueprint in `docs/POSE_BLUEPRINTS.md`); moves in `kairo_keys()`;
  crouch / jump / jumping attack in the generic block of `build()`.
- Inputs and frame data of his normals are unchanged since D-062; what the
  moves ARE changed in D-087 (see `docs/FIGHTER_COMBAT_DESIGN.md`).
- Only Kairo has: strike holds, overlap, springs, the living stance, his own
  block, the shuffle walk tuning as inspected, the tighter fists as
  inspected. The other five get the shared parts (fists, jump arms, walk,
  kick knee fix) at their next build and must be looked at then.
- Drakon and Ryuen are still on unfitted stances (rough jump and crouch).

## How to work on a fighter (build machine)

- Build: `python3 tools/blender/import_rigged.py --src assets/characters/_source/<id>/<id>.fbx --fighter <id> --moves /root/work/moves_<id>.json --out /root/work/out --mocap-dir /root/tools/cmu_mocap`
  (about 4 minutes; export the moves json first with
  `godot --headless --path . --script res://tools/blender/export_move_timing.gd -- /root/work/moves_<id>.json <id>`),
  copy `out/<id>/<id>.glb` to `assets/characters/<id>/`, then
  `godot --headless --path . --import`.
- Env switches on a build: `STANCE_ONLY=1` (idle only, fast),
  `KEYED_DEBUG=1` (wrists, feet, head per frame of keyed clips),
  `GLITCH_SCAN=1` (joints that pop on one frame).
- Look: `tools/godot/move_shot.gd` (every frame of a move with its hit box),
  `anim_shot.gd`, `pose_views.gd`, `hand_shot.gd` (a hand close up),
  `jump_shot.gd` (a jump in the real scene), `clip_trace.gd`,
  `hold_trace.gd`.
- Video for the owner: `python3 tools/review_video.py <fighter> out.mp4`
  (needs xvfb-run, ffmpeg, Pillow). Say it was sampled, not watched.
- Tests: `godot --headless --path . --script res://tests/run_tests.gd`
  (206 at D-095).
- APK: every push builds a release `apk-0.0.8-m7-<shortsha>`; give the
  owner the direct download link and remind them to uninstall the previous
  test app.

## Not verified by anyone but the owner

Everything on a phone.

---

# Earlier handoff (before 2026-11-22), kept for reference

Branch: `arena-severed-line`. Last task done: Ryuen's move set (D-068) —
all six fighters now have their own sets.
Hit feel (D-069: counter-hits, reactions by height, effects, KO slow
motion) is built on top of that.
Dashes (D-071) followed.
**Next task: the owner chooses.** Remaining from the Tekken / Street Fighter
comparison of 2026-11-21, in the order offered: a throw and throw escape
for every fighter; multi-hit ultimates. Do not start one without the owner's choice.

## State

- Own move sets built: Kairo (D-062), Drakon (D-063), Seraphina (D-064),
  Nox (D-065), Vexa (D-066), Ryuen (D-068).
- Engine mechanics in place: low block and hit levels, direction + button
  inputs (D-061), counter stances (D-062), throws, armour, per-fighter chip
  (D-063), launch/juggle, invulnerable frames, backward moves (D-064),
  pass-through moves (D-065), projectiles and parries (D-066: a parry is a
  counter stance without a follow-up; projectiles are never countered, so
  "projectiles beat Returning Wave" already holds), multi-hit moves,
  side-switching counters, a counter-stance ultimate and a deflecting block
  (D-068). New keyed moves should use the `Kit` class in `mocap_actions.py`
  (`ryuen_set` is the example; check which side the fighter leads with).
- Tests: 196 passing with D-071 (189 after hit feel, 183 after Ryuen) (146 before Vexa, 168 before
  Ryuen). A full run takes about 10 minutes on 2 cores, a first asset
  import about 12.
- D-067 (owner feedback): raised stages are lowered to the fighters' feet
  (`ArenaConfig.stage_height`), Kairo and Vexa have reshaped stances
  (`STYLES` + `shape_stance()`; preview a stance on the real skeleton before
  a 5-minute rebuild by measuring knee angles and foot spacing). The
  other four followed in D-070; all six stances now match the design doc
  except for the idle motion described there.
- D-074: the owner approved a reference per fighter (Steve Fox, Zangief,
  Hwoarang, Raven, Sagat, Leroy Smith) and all six stances were re-posed
  after them (`pose` in `STYLES`, new keys `shoulders`, `knees`, `*_toe`).
  Posed from the names only; the owner has not yet said whether they are
  good enough. If not, ask for screenshots of the exact stance wanted.
- D-075 (owner's pose quality brief): the rest-shape and proportion bugs
  behind the bad poses are fixed in the pipeline, there is a pose checker
  (`tools/blender/pose_check.py`, `pose_report.json` per build) and a
  five-view render (`tools/godot/pose_views.gd`). **Kairo, Vexa, Seraphina and Nox
  are done (D-075 to D-079); Drakon and Ryuen are not** (`docs/POSE_BLUEPRINTS.md` says how to do the next one,
  KI-050 lists their faults). One fighter per task, then stop for the owner.
  A full reimport after replacing all six models takes about seven minutes.
- D-080 to D-083 (owner's phone tests): arms are tested against each mesh's
  real width and depth, backs are straightened, the idle loops, the walk is
  a real step cycle, feet pivot on the boot's contact points, captured
  strikes are retimed. **Read `docs/ANIMATION_RESEARCH.md` first**: the
  owner still finds the fighting unnatural, and the next real gain is better
  source motion (the owner must download a fight pack), then eased timing
  for the script-keyed moves, then Ryuen and Drakon.
- D-084: Kairo's nine attacks are hand-keyed on his stance blueprint
  (`kairo_keys()`, `curve()`), as a trial the owner will judge on the phone.
  If approved, write the same kind of function per fighter, in that
  fighter's own style; if not, the owner needs to supply fight clips.
- Unverified by anyone: everything on a real phone (look, feel, frame rate
  with 48-bone skeletons) and balance. The owner had not yet given feedback
  on Kairo, Drakon, Seraphina or Nox when this was written.

## Test builds go to GitHub (owner's request, 2026-11-21)

The owner wants every test APK from GitHub, not as a file in the chat.
`.github/workflows/android.yml` builds on every push to this branch and
publishes a release named `Test build <version> (<short sha>, <branch>)`
with the APK attached: https://github.com/KingAtdhe/vanguard-bloodline/releases
After pushing, wait for that run, check it is green, and send the owner the
release link. Each run signs with a fresh debug key, so the owner must
uninstall the previous test app every time; a fixed key would need the owner
to add a keystore as a repository secret.

## How a fighter gets its own set (pattern to follow)

1. `data/moves/<id>_*.tres`, `data/fighters/<id>_movement.tres`, edit
   `data/fighters/<id>.tres` (keep `kairo_origin_surge.tres`).
2. `tools/blender/mocap_actions.py`: add `<id>_set(c)` to `OWN_SETS`
   (see `drakon_set`, `seraphina_set`, `nox_set`; helpers `track`, `sink`,
   `turn`, `hump`, `strike(aim=, lift=)`), hand shapes in `HANDS_BY_ACTION`.
   `vexa_set` is the most accurate model to copy for keyed moves: it aims
   wrists, elbows and knees in model space through `ctx["joints"]`
   (`wrist_src`, `elbow_src`, `knee_src`, `bend_to`, `point_hand`), and
   `mirrored(clip)` turns a right-sided capture into a left-sided one.
3. Export timings and rebuild that fighter:
   `godot --headless --path . --script res://tools/blender/export_move_timing.gd -- /tmp/moves_<id>.json <id>`
   `python tools/blender/import_rigged.py --src assets/characters/_source/<id>/<id>.fbx --fighter <id> --moves /tmp/moves_<id>.json --out <dir> --mocap-dir <clips>`
   then copy `<dir>/<id>/<id>.glb` over `assets/characters/<id>/<id>.glb`.
4. Render the moves from at least two angles and look at them; measure
   stretched edges:
   `xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/move_shot.gd -- <id> <out_dir> 320`
   (add `<move> 7,9,15,...` for chosen frames of one move) and
   `python tools/blender/stretch_check.py assets/characters/<id>/<id>.glb ATTACK SPECIAL ULTIMATE`.
   Reactions, idles and walks: `tools/godot/anim_shot.gd -- <id> <out.png> HIT_BODY,HIT_LOW 6`.
   Reference for "normal" on these models: Vexa's idle has 9 stretched
   edges at worst, her worst new move 25 (of 21,217).
5. `tests/unit/test_<id>_moves.gd` (copy `test_vexa_moves.gd`), then
   `godot --headless --path . --import` and the full suite. While working,
   `... --script res://tests/run_tests.gd -- <id>` runs only that file.
6. DECISION_LOG entry, CHANGELOG, KNOWN_ISSUES KI-049, this file.

## Tools a fresh machine needs (none of this is in the repo)

- Godot **4.7.2-stable** Linux binary and its export templates
  (`~/.local/share/godot/export_templates/4.7.2.stable`).
- Python with `bpy` 5.3 (Blender as a module), `numpy`, `pillow`.
- Motion capture: `tools/mocap/fetch_clips.sh <dir>` (falls back to a
  second mirror; the first returned 404 on 2026-11-21).
- For renders: `xvfb-run` with Mesa (software OpenGL is enough).
- Android export: an Android SDK path in Godot's editor settings
  (`export/android/android_sdk_path`, plus `java_sdk_path`) containing
  `build-tools/<version>/apksigner` and `platform-tools/adb`. Google's SDK
  download was not reachable from the last two machines, so `apksigner` was
  a small shell wrapper around the uber-apk-signer jar (GitHub release) that
  maps `sign --ks --ks-pass pass:… --ks-key-alias … <apk>` and `verify <apk>`
  onto it; export with `--export-release "Android" <apk>` and a keystore passed through
  `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD`. **The test keystore is
  never committed.** A new machine signs with a new key, so the owner must
  uninstall the old test app before installing a new build.
- Full test run takes 10 to 17 minutes; a first asset import 6 to 12.

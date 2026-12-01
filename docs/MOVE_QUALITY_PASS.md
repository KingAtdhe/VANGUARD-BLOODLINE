# Kairo move-quality pass (owner's brief, D-168 onward) - handover

This file carries the owner's brief and the state of the pass so a new session can continue it.
Read CLAUDE.md, this file, docs/DECISION_LOG.md (D-166..D-168) and
.claude/skills/fighter-move-animation/SKILL.md (+ references/case-history.md) first. Also read the
user's memory files /topics/pose-quality-prompt.md and /areas/vanguard-bloodline.md.

## The task (owner, 30 Nov 2026)
Bring ALL of Kairo's other moves to the quality of his spinning back kick (DONE, don't change it). The
idle (D-167) is DONE. Every move must start from and end in the idle's exact first-frame pose.
Style: karate-kickboxing hybrid with fire; target Shadow Fight / MK Mobile quality without copying moves.

Process: audit first (done, table below) -> fix worst-first, 2 moves per pass, one at a time. For each
move: write the root cause of each problem -> fix pose and technique -> then timing and weight -> then
deformation. After each move a SEPARATE REVIEWER AGENT (one that did not make the changes) checks the
every-frame sheets and close-ups against the checklist and scores it; a move is DONE only at >= 8.5.
After 2 moves STOP, deliver, and wait for the owner to say "continue".

Per move proof: FIXED / NOT FIXED table for every audit problem with proof; printed anticipation / snap
/ hold / recovery frame counts, frames to full extension, pelvis dip and landing compression, max
planted-foot slide, min boot distance, largest per-frame bone change, move-end-to-idle difference,
frame data before vs after; close-ups of hips, knees, shoulders, neck at key frames next to the rest
pose; the reviewer's score and notes. Never claim something is validated unless rendered and every
frame looked at.

Deliverables after every 2 moves: per move a real-speed video from the opponent, side and 3/4 cameras
(the move 3 times, idle between), then the same at half speed, no title cards, 1080 px; the proof; the
APK as a GitHub release link; an updated table of ALL moves (DONE / IN PROGRESS / NOT STARTED + scores).
Frame data may change if the total stays within +-3 frames of the current length; all tests must pass.

## Checklist (owner)'s move checklist (VANGUARD: BLOODLINE, Kairo — karate–kickboxing hybrid with fire; target Shadow Fight / MK Mobile quality)

Reference for quality: KICK_SPIN_01 (spinning back kick) is DONE and is the quality bar. IDLE_A is DONE. Every move must start from and end in the idle's first-frame pose.

## CORRECT TECHNIQUE
- Correct martial-arts technique, not just "a limb going out".
- Power from the ground up: feet → hips → torso → shoulder → arm/leg, each part 1–3 frames behind the previous (overlapping action). Nothing moves as a rigid block.
- Eyes and head on the target during every attack (head leads in spins).
- The non-striking arm always does something: guards the face or counterbalances. Never frozen straight, never still for more than 3 frames.
- Fists fully closed on every frame (except open-hand moves: Origin Palm, Fireball).

## FEET AND BALANCE
- Planted feet flat (heel within 3 cm of the floor unless pivoting on the ball), never slide more than 1 cm.
- Centre of mass over the support foot/feet. No floating, no hopping unless it is a jump.
- Feet never cross, touch or clip; at least 15 cm between the boots.
- Landings flat-footed (no tiptoe landings), compress into the knees (pelvis drops 4–8 cm over 6–10 frames).
- Nothing sinks into or floats above the floor.

## TIMING AND WEIGHT
- Anticipation: readable wind-up (light 3–6 frames, heavy 8–12) with ease-in. Before heavy moves the pelvis dips 3–6 cm.
- Snap: end of anticipation → full extension in 2–4 frames, no ease-in on the strike.
- Hold: extension held 3–6 frames (light fewer, heavy more), with a 1–2 frame overshoot then settle.
- Recovery: ease out and settle into the idle's exact first-frame pose. No snap (< 10° per bone, < 2 cm per foot).
- No bone changes more than 15° in a single frame, anywhere.

## DEFORMATION (close-ups vs rest pose)
- No hip pinch / candy-wrapper twist; thigh keeps rest thickness within 10%.
- No knee collapse or kink; kneepads stay round (rigid).
- No elbow or shoulder collapse; shoulder armour doesn't ride up into the jaw.
- Neck length constant; head never sinks into the shoulders.
- No clipping of hands into the body, limbs into each other, armour into skin.

## GAMEPLAY SAFETY
- Animation in sync with the move's frame data (startup, active, recovery) and hitboxes.

## TECHNIQUE RULES
- PUNCHES (jab, cross, hooks): start from the rear-foot pivot and hip rotation. Fist travels straight (jab/cross) or in a horizontal arc (hook), rotates palm-down at impact. Chin behind the lead shoulder, the other hand guards the face, the arm retracts on the same line it went out.
- UPPERCUT (approved shape: dip and rise): knee dip, then drive up through legs and hips; fist rises close to the body, palm toward the face.
- FRONT KICK (approved: upright, chest height, knee lifted first, extension held): chamber the knee high first, snap the foot out with the toes pulled back (ball of the foot), hips push forward slightly, re-chamber before setting the foot down.
- ROUNDHOUSE / SIDE KICKS: standing foot pivots, hips turn over, shin/instep (roundhouse) or heel/blade (side kick) strikes, the leg re-chambers.
- RISING FRONT KICK (approved: down + heavy): drive up from the crouch through the legs, kicking knee leading, foot snapping upward.
- AIR ATTACKS AND JUMPS (approved: air-attack take-off; SF-style jumps): crouch dip before take-off, legs tuck at the peak, strike snaps out at the right point of the arc, flat landing with knee compression, no landing slide.
- SPECIAL (approved: back arm in guard) / FIREBALL: clear wind-up gathering energy, projectile launches from the hands at full extension, body weight drives forward behind it, rear foot planted.
- ULTIMATE: big readable anticipation, fire on fists/legs timed to the strikes, every strike follows the punch/kick rules, powerful finishing pose before recovery.
- BLOCKS (approved: high block): guard snaps in 2–3 frames, body braces (small knee bend), head tucks behind the guard, holds without freezing (small breathing).
- WALK / DASH: fighting-stance footwork; lead foot steps first forward, rear foot first back; keeps stance width and blade; no crossing, no sliding; small bounce matching the idle rhythm.
- CROUCH: knees over the toes, back fairly straight, guard up, heels down.
- HIT REACTIONS / KNOCKDOWN (approved: knee-buckle knockdown) / GET-UP: reaction starts where the hit lands (head snaps back high, torso folds body), weight thrown realistically, fall broken with the arms, get-up readable and returns to idle.
- APPROVED MOVES (front kick, uppercut dip and rise, air-attack take-off, special with back arm in guard, knee-buckle knockdown, down + heavy rising front kick, high block): keep their key idea and shape; improve quality.


## Status after pass 2 (D-169)

| Move (clip) | Status | Score |
|---|---|---|
| Spin kick (KICK_SPIN_01), idle (IDLE_A) | DONE | ~8.5 |
| Counter hook (ATTACK_COUNTER_HOOK_01) | DONE (pass 1) | 8.5 |
| Leg sweep (KICK_SWEEP_01) | DONE (pass 2) | 8.5 |
| Rising uppercut (ATTACK_RISING_UPPERCUT_01, approved dip+rise) | DONE (pass 2) | 8.5 |
| Heavy punch (ATTACK_HEAVY_01) | IN PROGRESS (owner decision needed) | 8.2 |
| Rising front kick, down+heavy (ATTACK_BODY_HOOK_01, approved) | NOT STARTED | 4.0 |
| Ultimate (ULTIMATE_ORIGIN_BREAK) | NOT STARTED | 4.0 |
| Knee throw (THROW_KNEE_01) | NOT STARTED | 4.5 |
| Surge activation (SURGE_ACTIVATE) | NOT STARTED | 4.5 |
| Dash forward (DASH_FORWARD) | NOT STARTED | 4.5 |
| Launched (LAUNCHED) | NOT STARTED | 4.5 |
| Cross (ATTACK_STRING_CROSS_01) | NOT STARTED | 5.0 |
| Rift Break axe kick (SPECIAL_RIFT_BREAK) | NOT STARTED | 5.0 |
| Jump attack (JUMP_ATTACK, approved take-off) | NOT STARTED | 5.0 |
| Dash back (DASH_BACK) | NOT STARTED | 5.0 |
| Walk forward / back (WALK_FORWARD / WALK_BACKWARD) | NOT STARTED | 5.0 / 5.0 |
| Get-up / kip-up (GETUP / GETUP_KIPUP) | NOT STARTED | 5.0 / 5.0 |
| Victory / defeat (VICTORY / DEFEAT) | NOT STARTED | 5.0 / 5.0 |
| Jump (JUMP) | NOT STARTED | 5.5 |
| Slip counter (SPECIAL_SLIP_COUNTER) | NOT STARTED | 5.5 |
| Jab (ATTACK_LIGHT_01) | NOT STARTED | 6.0 |
| Fireball (SPECIAL_FIREBALL) | NOT STARTED | 6.0 |
| Low block (BLOCK_LOW) | NOT STARTED | 6.0 |
| Hit low (HIT_LOW) | NOT STARTED | 6.0 |
| Knockdown (KNOCKDOWN, approved knee-buckle) | NOT STARTED | 6.0 |
| Front kick (KICK_LOW_01, approved) | NOT STARTED | 6.5 |
| Crouch / crouch down (CROUCH / CROUCH_DOWN) | NOT STARTED | 6.5 / 6.5 |
| Hit light / heavy / body (HIT_LIGHT / HIT_HEAVY / HIT_BODY) | NOT STARTED | 6.5 each |
| Crouch up (CROUCH_UP) | NOT STARTED | 7.0 |
| Origin Palm (SPECIAL_ORIGIN_PALM, approved) | NOT STARTED | 7.0 |
| High block (BLOCK_HIGH, approved) | NOT STARTED | 7.5 |

Pass 1 (commit dfd7a6a): counter hook 2.0 -> 8.5, leg sweep 3.5 -> 8.0. Pass 2 (D-169): leg sweep 8.0 -> 8.5,
rising uppercut 3.5 -> 8.5, heavy punch 4.0 -> 8.2.

Audit problems per move (frame numbers) are in the pass-1 report; regenerate them with the tools
below. The most common problems: forearm/wrist roll flips of 100-177 deg in one frame on most attacks,
thigh pinch (thigh volume 0.84-0.89) and legs touching in kicks, frozen holds, floating / tiptoe /
skating feet.

### Heavy punch - what remains (reviewer 8.2)
- The strike eases in: fist travel 6/7/11/19/16 cm over f8-f12 (audit snap 8 frames). Contact is fixed on f12
  by the tests (12/3/19) and the punching arm turns ~140 deg from guard to lock at <= 30 deg/frame. Owner
  decision: +1 startup frame (balance change: tests/unit/test_attacks.gd, COMBAT_FRAME_DATA) or allow
  40 deg/frame for 2 frames. Tried without effect: elbow forward in the load, earlier chest turn (+1 cm).
- Gloves brush at f10; a 1.3 cm dip as the arm starts home (f17-f18: the locked arm follows the shoulder - fix
  in the chest/shoulder or bend the elbow 3-5 deg from f17); lead foot 0.5 cm above its idle height f10-f18;
  nose-to-sleeve gap at f12-f18 not measured (close-up near plane may be cutting the nose).
### Leg sweep / uppercut - minor items left (both DONE at 8.5)
- Sweep: lowest sole -0.4 cm at f12 (pivoting lead toe), shin 20 deg/frame at f13 as it starts to fold.
- Uppercut: rear ball 1.3 cm up on f10; glove over the rear eye on f16-f17 (opponent view).

### Recorded exceptions (owner may object)
- The striking limb may turn up to 30 deg/frame during its own 3-5 frame strike (counter-hook arm,
  sweeping leg) - 15 deg/frame cannot fit the snap rule.
- Counter hook: centre of mass 12.5 cm off the support on f2 only (leaving the slip's sit-back).
- Rising uppercut (D-169): the striking arm up to 28 deg/frame over f7-f11; the lead foot slides 1.3 cm on the
  landing frame (f17) and the rear foot creeps 1.7 cm over f17-f23 (the landing is on the last frame of the
  game's 25 cm travel; not measured in the running game); the fist drifts 4 cm forward as the eased return starts.
- Heavy punch (D-169): the punching arm 30 deg/frame on f8, f9, f11, f12.

## Tools
- Build: `bash .claude/skills/fighter-move-animation/scripts/build_fighter.sh kairo` (~50 s, check the
  build log for "Traceback"). Keys: `kairo_keys()` in tools/blender/mocap_actions.py (FOLLOWUP = counter
  hook, DOWN_KICK = sweep, ...); per-clip RATE_LIMIT configs next to RATE_LIMIT["KAIRO_KICK_SPIN_01"].
- Audit numbers: `godot --headless --path . --script res://tools/godot/move_audit.gd -- KAIRO_<CLIP>[,..]|all [csv_dir]`
- Deformation: `godot --headless --path . --script res://tools/godot/kick_body.gd -- KAIRO_<CLIP> kairo`
- Every-frame sheets (3 cameras) + joint close-ups at key frames: `tools/review/move_proof.sh <CLIP> <f,f,f> <tag>`
  (writes to $PROOF_DIR, default /root/work/fix); `tools/review/compose_sheets.py` composes sheets from
  clip_frames output ($AUDIT_DIR).
- Idle: tools/godot/idle_check.gd. Spin kick: spin_checks.gd, spin_polish.gd.
- Videos: CLIP_INDEXED=1 CLIP_VIEW_YAW=<0|-90|-45> clip_frames.gd -- kairo <dir> "IDLE_A,<CLIP>,IDLE_A,..." 1080,
  then ffmpeg at 60 fps (real) and 30 fps retimed to 60 (half). Entries SUFFIX@N render only N frames.
  Drop the last frame of each full clip when concatenating (it equals the next clip's first frame).
- Tests: `godot --headless --path . --script res://tests/run_tests.gd` (223 passing).
- D-169 keying aids: `<key>_elbow_fwd` (elbow forward-down, uppercuts), `<key>_hinge_pelvis` may be keyed
  (on where the leg is straight), RATE_LIMIT[clip]["smooth"] = {bone: [(lo, hi, passes)]} eases a limited span.
- Rebuilding on a fresh machine gives the committed clips within 0.1 deg (checked with move_audit all).
- Commit with the attribution lines, push with `git -c push.negotiate=true push`; CI builds the APK at
  release tag apk-0.0.8-m7-<sha7> (`gh api repos/KingAtdhe/VANGUARD-BLOODLINE/releases/tags/...`).

## Owner's standing rules (from the sessions)
Don't ask permission before doing requested work; APKs only as GitHub release links; never ask her for
recordings or on-device tests; remind her to uninstall the previous test app; say "not verified on a
phone"; review videos real speed + half speed, 3 cameras, 1080 px, no text, and say they were checked
frame by frame, not watched; give an honest score; report FIXED / NOT FIXED with proof.

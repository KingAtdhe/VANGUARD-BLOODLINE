extends SceneTree
## Every frame of some animations of a fighter as separate pictures, seen
## from the side as the game shows them (D-091). tools/review_video.py turns
## them into a real-speed video for the owner to judge motion, which a
## contact sheet cannot show.
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/clip_frames.gd \
##         -- <fighter_id> <out_dir> <SUFFIX,SUFFIX,...> [size_px]
## Writes <out_dir>/<SUFFIX>/0001.png ... one per 60 Hz frame. The jump and
## the jumping attack are lifted along the fighter's own jump arc, as the
## game does. The fighter faces +X, as P1 does in a match. Needs a display.

const CAM_DISTANCE: float = 5.9
const CAM_HEIGHT: float = 1.5
## Share of his travel the camera follows (the game frames both fighters).
const CAM_FOLLOW: float = 0.5


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0]
	var out_dir: String = a[1]
	var names: PackedStringArray = a[2].split(",")
	var size: int = int(a[3]) if a.size() > 3 else 520
	root.size = Vector2i(size, size)
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.38, 0.42)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.75
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 4)                 # D-139: long enough for a whole video without position resets
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.22, 0.23, 0.26)
	floor_mesh.material_override = floor_mat
	root.add_child(floor_mesh)
	# marks on the floor every half metre (D-133): without them a planted foot
	# and a sliding one look the same
	for i: int in range(-80, 81):
		var mark := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.03, 0.004, 0.22)       # short ticks: long lines fan out in perspective and read as slanted
		mark.mesh = bx
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.32, 0.33, 0.37)
		mark.material_override = mm
		mark.position = Vector3(i * 0.5, 0.002, 0.42)
		root.add_child(mark)
	var model: Node3D = def.model_scene.instantiate()
	ModelUtil.prepare(model)
	model.rotation.y = deg_to_rad(90.0 + float(OS.get_environment("CLIP_VIEW_YAW")))       # faces +X, like P1 in a match; CLIP_VIEW_YAW turns him for front (-90) / rear (90) checks (D-149)
	root.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.make_current()
	cam.position = Vector3(0.25, CAM_HEIGHT, CAM_DISTANCE)
	cam.look_at(Vector3(0.25, CAM_HEIGHT, 0.0), Vector3.UP)
	if OS.get_environment("CLIP_VIEW_TOP") != "":
		# D-154: a top view: the fighter is tipped onto his back toward the camera (his up
		# pointing at it, the target still to the right) and raised to the camera's height
		model.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)) * Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(0.0, CAM_HEIGHT, 0.0))
	await process_frame
	var m: FighterMovementProfile = def.movement
	# D-139: one continuous take. He keeps the ground he covered from one clip to
	# the next and the camera eases after him (as the game's does), instead of
	# both snapping back to the start at every clip: a reviewer read those
	# resets as pops into the next move. Clips are rendered in the video's order.
	var world_x: float = 0.0
	var cam_x: float = 0.25
	var first: bool = true
	var entry_i: int = 0
	for entry: String in names:
		entry_i += 1
		# SUFFIX or SUFFIX:reps (D-134): a loop is rendered `reps` times in one go, so
		# the ground it covers runs on instead of snapping back at every repeat
		# D-167: SUFFIX@N renders only the first N frames (a few seconds of the idle after each move)
		var cap: int = int(entry.get_slice("@", 1)) if entry.contains("@") else 0
		var ent: String = entry.get_slice("@", 0)
		var suffix: String = ent.get_slice(":", 0)
		var reps: int = maxi(1, int(ent.get_slice(":", 1))) if ent.contains(":") else 1
		model.position = Vector3(world_x, CAM_HEIGHT if OS.get_environment("CLIP_VIEW_TOP") != "" else 0.0, 0.0)
		if first:
			cam_x = 0.25 + world_x + _frame_shift(suffix)
			first = false
		cam.position.x = cam_x
		if suffix == "CROUCH_TRANSITION":
			# stance -> crouch -> stance with the game's own blend time
			await _transition(ap, model, fighter.to_upper(), out_dir, size)
			continue
		var anim: StringName = StringName("%s_%s" % [fighter.to_upper(), suffix])
		if ap == null or not ap.has_animation(anim):
			push_error("MISSING %s" % anim)
			continue
		ap.play(anim)
		ap.pause()
		var clip_n: int = int(round(ap.get_animation(anim).length * 60.0))
		var frames: int = clip_n * reps + 1
		if cap > 0:
			frames = mini(frames, cap)
		# CLIP_INDEXED=1 (D-159): each entry in its own folder <n>_<SUFFIX>, so one take can show
		# the same clip several times (three kicks with the idle between) without overwriting
		var sub: String = ("%02d_%s" % [entry_i, suffix]) if OS.get_environment("CLIP_INDEXED") != "" else suffix
		DirAccess.make_dir_recursive_absolute("%s/%s" % [out_dir, sub])
		# the ground the game covers on each frame (D-133): filmed on the spot, a
		# walk or a dash looks like feet sliding over the floor. The camera goes
		# with him (D-134), as the game's does: the floor marks pass under a
		# planted foot at exactly his speed.
		var travel: Array[float] = _travel(def, suffix, frames)
		# D-138: the air attack is pressed 14 frames into a jump; shown on its own it
		# went from the floor to high in the air in one frame. The take-off and the
		# first part of the jump are rendered in front of it, as the game plays them.
		var pre: int = 0
		var jump_anim: StringName = StringName("%s_JUMP" % fighter.to_upper())
		if suffix == "JUMP_ATTACK" and ap.has_animation(jump_anim):
			pre = FighterAnimator.JUMP_CLIP_PREJUMP + 14
			ap.play(jump_anim)
			ap.pause()
			for j: int in pre:
				model.position = Vector3(world_x, _arc(m, float(j - FighterAnimator.JUMP_CLIP_PREJUMP) / FighterAnimator.JUMP_CLIP_AIR) if j >= FighterAnimator.JUMP_CLIP_PREJUMP else 0.0, 0.0)
				ap.seek(j / 60.0, true)
				for _f: int in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				var pshot: Image = root.get_texture().get_image()
				var pside: int = mini(pshot.get_width(), pshot.get_height())
				pshot = pshot.get_region(Rect2i((pshot.get_width() - pside) / 2, (pshot.get_height() - pside) / 2, pside, pside))
				pshot.resize(size, size, Image.INTERPOLATE_LANCZOS)
				pshot.save_png("%s/%s/%04d.png" % [out_dir, sub, j + 1])
			ap.play(anim)
			ap.pause()
		for i: int in frames:
			model.position.x = world_x + travel[i]
			# D-135: the game's camera tracks the MIDPOINT of the two fighters, so
			# it moves half as far as he does (here: it eases after him; D-139)
			cam_x = lerpf(cam_x, 0.25 + world_x + travel[i] + _frame_shift(suffix), 0.06)   # eases after him: he moves on screen, nothing jumps
			cam.position.x = cam_x
			ap.seek((i % clip_n if reps > 1 else i) / 60.0, true)
			# the game lifts a jumping fighter; the clip only poses the body
			var lift: float = 0.0
			if suffix == "JUMP":
				lift = _arc(m, float(i - FighterAnimator.JUMP_CLIP_PREJUMP) / FighterAnimator.JUMP_CLIP_AIR)
			elif suffix == "JUMP_ATTACK":
				lift = _arc(m, (14.0 + i) / m.jump_air_ticks)
			model.position.y = lift + (CAM_HEIGHT if OS.get_environment("CLIP_VIEW_TOP") != "" else 0.0)
			for _f: int in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var shot: Image = root.get_texture().get_image()
			var side: int = mini(shot.get_width(), shot.get_height())
			shot = shot.get_region(Rect2i((shot.get_width() - side) / 2, (shot.get_height() - side) / 2, side, side))
			shot.resize(size, size, Image.INTERPOLATE_LANCZOS)
			shot.save_png("%s/%s/%04d.png" % [out_dir, sub, i + 1 + pre])
		print("frames ", suffix, " ", frames + pre)
		world_x += travel[frames - 1] if frames > 0 else 0.0
	quit()


## Lying clips reach back past the left edge of the frame; the camera moves
## back with them so the whole body stays in view (D-135).
static func _frame_shift(suffix: String) -> float:
	return -0.55 if suffix in ["KNOCKDOWN", "GETUP", "GETUP_KIPUP", "DEFEAT"] else 0.0


## Metres the game has moved the fighter (+ = toward the opponent) when frame
## i (0-based) of a clip is shown.
static func _travel(def: FighterDefinition, suffix: String, frames: int) -> Array[float]:
	var out: Array[float] = []
	var m: FighterMovementProfile = def.movement
	var mv: MoveData = null
	for x: MoveData in def.moves:
		if x != null and String(x.animation).ends_with("_" + suffix):
			mv = x
	var acc: float = 0.0
	for i: int in frames:
		if suffix == "WALK_FORWARD":
			acc = m.walk_forward_speed * i / 60.0
		elif suffix == "WALK_BACKWARD":
			acc = -m.walk_backward_speed * i / 60.0
		elif suffix == "DASH_FORWARD" or suffix == "DASH_BACK":
			var fw: bool = suffix == "DASH_FORWARD"
			acc = 0.0
			for k: int in range(1, mini(i + 1, m.dash_ticks(fw)) + 1):
				acc += m.dash_step(fw, k) * (1.0 if fw else -1.0)
		elif mv != null and mv.move_distance != 0.0:
			acc = 0.0
			for k: int in range(1, i + 2):
				if mv.moves_on_frame(k):
					acc += mv.move_step()
		out.append(acc)
	return out


func _transition(ap: AnimationPlayer, model: Node3D, token: String, out_dir: String, size: int) -> void:
	var idle: StringName = StringName(token + "_IDLE_A")
	var crouch: StringName = StringName(token + "_CROUCH")
	for n: StringName in [idle, crouch]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	DirAccess.make_dir_recursive_absolute("%s/CROUCH_TRANSITION" % out_dir)
	model.position.y = 0.0
	# D-135: the player must only move when advance() says so. Left on its own
	# process callback it also ran on the real (uneven) time between the
	# rendered frames, so the stance and the crouch shook and the drop went
	# by in a frame or two in the review video. The game seeks every frame
	# from the simulation and never showed this.
	var mode: int = ap.callback_mode_process
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.play(idle)
	var down: StringName = StringName(token + "_CROUCH_DOWN")
	var up: StringName = StringName(token + "_CROUCH_UP")
	var keyed: bool = ap.has_animation(down) and ap.has_animation(up)
	var down_n: int = int(round(ap.get_animation(down).length * 60.0)) if keyed else 0
	var up_n: int = int(round(ap.get_animation(up).length * 60.0)) if keyed else 0
	for i: int in 110:
		if keyed:                                  # as FighterAnimator plays it (D-131)
			if i == 20:
				ap.play(down, FighterAnimator.BLEND_ATTACK)
			elif i == 20 + down_n:
				ap.play(crouch, FighterAnimator.BLEND_ATTACK)
			elif i == 70:
				ap.play(up, FighterAnimator.BLEND_ATTACK)
			elif i == 70 + up_n:
				ap.play(idle, FighterAnimator.BLEND_ATTACK)
		elif i == 20:
			ap.play(crouch, FighterAnimator.BLEND_CROUCH)
		elif i == 70:
			ap.play(idle, FighterAnimator.BLEND_CROUCH)
		ap.advance(1.0 / 60.0)
		for _f: int in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		var side: int = mini(shot.get_width(), shot.get_height())
		shot = shot.get_region(Rect2i((shot.get_width() - side) / 2, (shot.get_height() - side) / 2, side, side))
		shot.resize(size, size, Image.INTERPOLATE_LANCZOS)
		shot.save_png("%s/CROUCH_TRANSITION/%04d.png" % [out_dir, i + 1])
	ap.pause()
	ap.callback_mode_process = mode
	print("frames CROUCH_TRANSITION 110")


static func _arc(m: FighterMovementProfile, u: float) -> float:
	return m.jump_height * m.arc_at(u)

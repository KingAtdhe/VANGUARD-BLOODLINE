extends SceneTree
## Joint close-up sheet (D-158): one bone's joint of a fighter at chosen frames of a clip,
## seen close from the front, side, back and three-quarter, to judge skinning (pinching,
## volume loss, mesh poking through, rubbery limbs) at the hip, glute, knee or neck.
## Columns = views turned with the pelvis (front of the hips, his right side, back, rear
## three-quarter of the kicking side); rows = the frames asked for (1-based, 60 Hz).
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/joint_closeup.gd \
##         -- <fighter_id> <out.png> <SUFFIX> <bone> <frame,frame,...> [dist_m] [cell_px]
## e.g. ... -- kairo /root/work/hip.png KICK_SPIN_01 RightUpperLeg 12,18,22 1.1 420
## The camera aims at the bone's head (the joint); the views turn with the Hips bone so the
## same side of the joint is seen in every row. Needs a display.

const VIEWS: Array = [["front", 0.0], ["side", 90.0], ["back", 180.0], ["rear 3/4", 225.0]]


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0]
	var out: String = a[1]
	var suffix: String = a[2]
	var bone: String = a[3]
	var frames: PackedStringArray = a[4].split(",")
	var dist: float = float(a[5]) if a.size() > 5 else 1.1
	var cell: int = int(a[6]) if a.size() > 6 else 420
	root.size = Vector2i(cell, cell)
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
	var model: Node3D = def.model_scene.instantiate()
	if model == null:
		push_error("no model")
		quit(1)
		return
	ModelUtil.prepare(model)
	root.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.make_current()
	await process_frame
	var anim: StringName = StringName("%s_%s" % [fighter.to_upper(), suffix])
	var bi: int = sk.find_bone(bone)
	if ap == null or not ap.has_animation(anim) or bi < 0:
		push_error("MISSING %s or bone %s" % [anim, bone])
		quit(1)
		return
	ap.play(anim)
	ap.pause()
	var hips: int = sk.find_bone("Hips")
	var sheet := Image.create(cell * VIEWS.size(), cell * frames.size(), false, Image.FORMAT_RGBA8)
	for row: int in frames.size():
		ap.seek((int(frames[row]) - 1) / 60.0, true)
		sk.force_update_all_bone_transforms()
		var gt: Transform3D = sk.global_transform
		var at: Vector3 = gt * sk.get_bone_global_pose(bi).origin
		# the pelvis' forward, flattened: views turn with the hips
		var hb: Basis = gt.basis * sk.get_bone_global_pose(hips).basis * sk.get_bone_global_rest(hips).basis.inverse()
		var fwd: Vector3 = hb * Vector3(0, 0, 1)
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 1e-3 else Vector3(0, 0, 1)
		for col: int in VIEWS.size():
			var d: Vector3 = fwd.rotated(Vector3.UP, deg_to_rad(float(VIEWS[col][1])))
			cam.position = at + d * dist + Vector3(0, 0.12, 0)
			cam.look_at(at, Vector3.UP)
			for _f: int in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var shot: Image = root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			var side: int = mini(shot.get_width(), shot.get_height())
			shot = shot.get_region(Rect2i((shot.get_width() - side) / 2, (shot.get_height() - side) / 2, side, side))
			shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i(col * cell, row * cell))
	sheet.save_png(out)
	print("saved ", out)
	quit()

extends SceneTree
## D-159: what the opponent sees. The fighter at chosen frames, the camera standing where the
## opponent stands in a match (model-space yaw 90 - FighterView.profile_yaw_degrees from +Z,
## `dist` metres out, at head height), aimed at a bone (Head for "is his face visible at the
## impact"). Review lighting.
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/target_view.gd \
##         -- <fighter> <out.png> <SUFFIX> <frame,frame,...> [bone] [dist_m] [fov] [cell_px]

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0]
	var out: String = a[1]
	var suffix: String = a[2]
	var frames: PackedStringArray = a[3].split(",")
	var bone: String = a[4] if a.size() > 4 else "Head"
	var dist: float = float(a[5]) if a.size() > 5 else 2.0
	var fov: float = float(a[6]) if a.size() > 6 else 22.0
	var cell: int = int(a[7]) if a.size() > 7 else 400
	root.size = Vector2i(cell, cell)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.38, 0.42)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.75
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 180, 0)          # from behind the camera (the opponent's side)
	root.add_child(sun)
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var model: Node3D = def.model_scene.instantiate()
	ModelUtil.prepare(model)
	root.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var fvn := FighterView.new()
	var prof: float = def.profile_yaw_degrees if def.profile_yaw_degrees > 0.0 else float(fvn.profile_yaw_degrees)
	var opp: float = deg_to_rad(90.0 - prof)
	fvn.free()
	var opp_dir := Vector3(sin(opp), 0.0, cos(opp))
	sun.look_at_from_position(opp_dir * 3.0 + Vector3(0, 3.0, 0), Vector3(0, 1.0, 0), Vector3.UP)
	var cam := Camera3D.new()
	cam.fov = fov
	root.add_child(cam)
	cam.make_current()
	await process_frame
	ap.play(StringName("%s_%s" % [fighter.to_upper(), suffix]))
	ap.pause()
	var sheet := Image.create(cell * frames.size(), cell, false, Image.FORMAT_RGBA8)
	for i: int in frames.size():
		ap.seek((int(frames[i]) - 1) / 60.0, true)
		sk.force_update_all_bone_transforms()
		var at: Vector3 = sk.get_bone_global_pose(sk.find_bone(bone)).origin
		# TARGET_EYE=<m>: the camera at the opponent's own eye height (an upright opponent), not the fighter's
		var eye_y: float = float(OS.get_environment("TARGET_EYE")) if OS.get_environment("TARGET_EYE") != "" else at.y + 0.05
		cam.position = Vector3(0, eye_y, 0) + opp_dir * dist
		cam.look_at(at, Vector3.UP)
		for _f: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		var sz: int = mini(shot.get_width(), shot.get_height())
		shot = shot.get_region(Rect2i((shot.get_width() - sz) / 2, (shot.get_height() - sz) / 2, sz, sz))
		shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i(i * cell, 0))
	sheet.save_png(out)
	print("saved ", out)
	quit()

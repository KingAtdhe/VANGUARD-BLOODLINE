extends SceneTree
## D-161: the whole fighter from straight above at chosen frames, the fight line drawn on the floor
## (red: through his start position toward the opponent, who is to the right, +X), with markers
## drawn over the body: both hip joints (white), the kicking (right) knee (orange), the right heel
## (red), the standing (left) ankle (blue). Tells at a glance whether the chamber is lined up
## behind him on the line to the target or swung across his body.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/body_top.gd \
##         -- <fighter> <out.png> <SUFFIX> <frame,frame,...> [cell_px]

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.no_depth_test = true
	m.render_priority = 10
	return m


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0]
	var out: String = a[1]
	var suffix: String = a[2]
	var frames: PackedStringArray = a[3].split(",")
	var cell: int = int(a[4]) if a.size() > 4 else 420
	root.size = Vector2i(cell, cell)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.80, 0.81, 0.83)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.8
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-70, 30, 0)
	root.add_child(sun)
	for i: int in range(-20, 21):
		var mk := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.006, 0.001, 0.05 if i % 5 != 0 else 0.12)
		mk.mesh = bx
		mk.material_override = _mat(Color(0.5, 0.2, 0.2))
		mk.position = Vector3(i * 0.1, 0.001, 0.0)
		root.add_child(mk)
	var line := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(4.0, 0.001, 0.012)
	line.mesh = lb
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.85, 0.1, 0.1)
	line.material_override = lm
	root.add_child(line)
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var model: Node3D = def.model_scene.instantiate()
	root.add_child(model)
	var prof: float = def.profile_yaw_degrees if def.profile_yaw_degrees > 0.0 else 78.0
	model.rotation.y = deg_to_rad(prof)               # as FighterView turns him: the opponent toward +X
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.9
	cam.near = 0.05
	cam.far = 5.0
	root.add_child(cam)
	cam.make_current()
	var marks: Dictionary = {}
	var spec := {"LeftUpperLeg": Color(1, 1, 1), "RightUpperLeg": Color(1, 1, 1), "RightLowerLeg": Color(1.0, 0.55, 0.0),
		"heel": Color(1, 0.1, 0.1), "LeftFoot": Color(0.15, 0.4, 1.0)}
	for k: String in spec:
		var dot := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.028
		sp.height = 0.056
		dot.mesh = sp
		dot.material_override = _mat(spec[k])
		root.add_child(dot)
		marks[k] = dot
	await process_frame
	ap.play(StringName("%s_%s" % [fighter.to_upper(), suffix]))
	ap.pause()
	var cols: int = mini(frames.size(), 6)
	var rows: int = (frames.size() + cols - 1) / cols
	var sheet := Image.create(cell * cols, cell * rows, false, Image.FORMAT_RGBA8)
	var fi: int = sk.find_bone("RightFoot")
	var rest_f: Transform3D = sk.get_bone_global_rest(fi)
	for i: int in frames.size():
		var fr: int = int(frames[i])
		ap.seek((fr - 1) / 60.0, true)
		sk.force_update_all_bone_transforms()
		for k: String in spec:
			var p: Vector3
			if k == "heel":
				# the right heel: the mesh heel patch centre (foot_mesh.gd SOLE_OFFSETS Right)
				p = model.global_transform * (sk.get_bone_global_pose(fi) * rest_f.affine_inverse() * (rest_f.origin + Vector3(-0.005, -0.109, -0.057)))
			else:
				p = model.global_transform * sk.get_bone_global_pose(sk.find_bone(k)).origin
			(marks[k] as MeshInstance3D).position = p
		var hp: Vector3 = model.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
		cam.position = Vector3(hp.x + 0.2, 3.0, 0.0)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		for _f: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		var sz: int = mini(shot.get_width(), shot.get_height())
		shot = shot.get_region(Rect2i((shot.get_width() - sz) / 2, (shot.get_height() - sz) / 2, sz, sz))
		shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * cell))
		var kn: Vector3 = (marks["RightLowerLeg"] as MeshInstance3D).position
		var he: Vector3 = (marks["heel"] as MeshInstance3D).position
		print("TOP f%d knee across %+.3f along %+.3f h %.3f | heel across %+.3f along %+.3f h %.3f | hips along %+.3f" % [fr, kn.z, kn.x, kn.y, he.z, he.x, he.y, hp.x])
	sheet.save_png(out)
	print("saved ", out)
	quit()

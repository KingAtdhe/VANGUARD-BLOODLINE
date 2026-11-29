extends SceneTree
## D-159: the feet seen from straight above, one picture per frame (item 3 of the owner's
## correction pass: "a top-down render of the feet for every frame from impact to idle").
## An orthographic camera 0.45 m above the floor looking down: everything higher (knees up)
## is behind it, so only the boots and shins show. The fight line runs left -> right (the
## opponent to the right), floor marks every 10 cm; the game's travel (move_distance) is
## applied, so the picture is the floor as it is in a match. The left boot is tinted blue,
## the right boot red, so they can be told apart.
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/feet_top.gd \
##         -- <fighter> <out.png> <SUFFIX> <first_frame> <last_frame> [cols] [cell_px]

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0]
	var out: String = a[1]
	var suffix: String = a[2]
	var f0: int = int(a[3])
	var f1: int = int(a[4])
	var cols: int = int(a[5]) if a.size() > 5 else 7
	var cell: int = int(a[6]) if a.size() > 6 else 260
	root.size = Vector2i(cell, cell)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.82, 0.83, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 1.0
	root.add_child(env)
	# floor marks: the fight line and a tick every 10 cm
	for i: int in range(-30, 31):
		var mk := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.004, 0.001, 0.06 if i % 5 != 0 else 0.14)
		mk.mesh = bx
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = Color(0.45, 0.45, 0.5)
		mk.material_override = mm
		mk.position = Vector3(i * 0.1, 0.0, 0.0)
		root.add_child(mk)
	var line := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(6.0, 0.001, 0.004)
	line.mesh = lb
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.3, 0.3, 0.35)
	line.material_override = lm
	root.add_child(line)
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var model: Node3D = def.model_scene.instantiate()
	root.add_child(model)
	model.rotation.y = deg_to_rad(90.0)               # faces +X (the opponent to the right)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var mv: MoveData = null
	for m: MoveData in def.moves:
		if String(m.animation) == "%s_%s" % [fighter.to_upper(), suffix]:
			mv = m
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.6
	cam.near = 0.01
	cam.far = 2.0
	root.add_child(cam)
	cam.make_current()
	# markers on the two ankles' floor points (the boots are dark: these say which is which)
	var dots: Dictionary = {}
	for sd: String in ["Left", "Right"]:
		var dot := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.025
		cyl.bottom_radius = 0.025
		cyl.height = 0.002
		dot.mesh = cyl
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.albedo_color = Color(0.15, 0.4, 1.0) if sd == "Left" else Color(1.0, 0.15, 0.15)
		dot.material_override = dm
		root.add_child(dot)
		dots[sd] = dot
	await process_frame
	ap.play(StringName("%s_%s" % [fighter.to_upper(), suffix]))
	ap.pause()
	var n: int = f1 - f0 + 1
	var rows: int = (n + cols - 1) / cols
	var sheet := Image.create(cell * cols, cell * rows, false, Image.FORMAT_RGBA8)
	for i: int in n:
		var fr: int = f0 + i
		var travel: float = 0.0
		if mv != null and mv.move_distance != 0.0:
			for k: int in range(1, fr + 1):
				if mv.moves_on_frame(k):
					travel += mv.move_distance / float(mv.move_end_frame - mv.move_start_frame + 1)
		model.position = Vector3(travel, 0.0, 0.0)
		ap.seek((fr - 1) / 60.0, true)
		sk.force_update_all_bone_transforms()
		for sd: String in ["Left", "Right"]:
			var an: Vector3 = model.global_transform * sk.get_bone_global_pose(sk.find_bone(sd + "Foot")).origin
			(dots[sd] as MeshInstance3D).position = Vector3(an.x, 0.44, an.z)       # just under the camera: always seen
			print("FEET f%d %s ankle x %.3f (along the fight line) z %.3f (across) h %.3f" % [fr, sd, an.x, an.z, an.y])
		cam.position = Vector3(0.35, 0.48, 0.0)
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
	sheet.save_png(out)
	print("saved ", out)
	quit()

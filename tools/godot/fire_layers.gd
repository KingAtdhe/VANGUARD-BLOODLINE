extends SceneTree
## D-174q check: the engulfed ultimate at one frame, rendered three ways (all / no ribbon trails / no flame
## particles) so a hard-edged shape in the fire can be traced to the layer that draws it.
##   VK_ICD_FILENAMES=... xvfb-run -a godot --path . --rendering-method mobile --script res://tools/godot/fire_layers.gd -- out_dir frame bone dist

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = a[0]
	var frame: int = int(a[1])
	var bone: String = a[2]
	var dist: float = float(a[3])
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 960)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.45, 0.35)
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	env.environment.ambient_light_energy = 0.8
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	root.add_child(sun)
	var view: FighterView = (load("res://scenes/fighters/placeholder_fighter.tscn") as PackedScene).instantiate()
	root.add_child(view)
	await process_frame
	var def: FighterDefinition = load("res://data/fighters/kairo.tres")
	view.setup(def)
	view.set_engulf(true)
	var cam := Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.current = true
	var s := FighterState.new()
	s.action = FighterState.Action.ATTACK
	s.facing = 1
	s.move = def.move_for_id(&"kairo_origin_break")
	for f: int in range(1, frame + 1):
		s.move_frame = f
		view.sync(s, s, 0.0, false, 1.0 / 60.0)
		await process_frame
	var sk: Skeleton3D = view.skeleton
	var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
	cam.position = p + Vector3(0.0, 0.1, dist)
	cam.look_at(p)
	var trails: Array = view.find_children("Trail_*", "", true, false)
	var parts: Array = view.find_children("*", "CPUParticles3D", true, false)
	for mode: String in ["all", "notrail", "noflame"]:
		for t: Node in trails:
			(t as Node3D).visible = mode != "notrail"
		for q: Node in parts:
			(q as Node3D).visible = mode != "noflame"
		for _i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [out, bone, frame, mode])
	quit(0)

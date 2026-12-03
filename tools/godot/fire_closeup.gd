extends SceneTree
## D-173f: close-up stills of Kairo's limb fire (the burning fist and the kicking foot) in the ultimate, to
## judge the flame look.
##   xvfb-run -a godot --path . --rendering-method mobile --script res://tools/godot/fire_closeup.gd -- out_dir
## Writes fist.png (rear fist, ultimate frame 16), foot.png (lead foot at the head kick, frame 32) and
## wide.png (the whole body at frame 40).

const SHOTS := [["fist", 16, "RightHand", 0.6], ["foot", 33, "LeftFoot", 0.9], ["wide", 40, "Hips", 2.4]]


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1080, 1080)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.08, 0.09)
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 0.8
	root.add_child(sun)
	var view: FighterView = (load("res://scenes/fighters/placeholder_fighter.tscn") as PackedScene).instantiate()
	root.add_child(view)
	await process_frame
	view.setup(load("res://data/fighters/kairo.tres"))
	var cam := Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.current = true
	var def: FighterDefinition = load("res://data/fighters/kairo.tres")
	var s := FighterState.new()
	s.action = FighterState.Action.ATTACK
	s.facing = 1
	s.move = def.move_for_id(&"kairo_origin_break")
	for shot: Array in SHOTS:
		# play up to the frame so the fire has burned for a while
		for t: Node in view.find_children("Trail_*", "", true, false):
			(t as StrikeTrail).clear()
		for f: int in range(maxi(1, int(shot[1]) - 20), int(shot[1]) + 1):
			s.move_frame = f
			view.sync(s, s, 0.0, false, 1.0 / 60.0)
			await process_frame
		var sk: Skeleton3D = view.skeleton
		var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(shot[2])).origin
		cam.position = p + Vector3(0.0, 0.05, float(shot[3]))
		cam.look_at(p + Vector3(0.0, 0.05 if shot[0] != "wide" else 0.15, 0.0))
		for t: Node in view.find_children("Trail_*", "", true, false):
			(t as Node3D).visible = false
		for _i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, shot[0]])
	quit(0)

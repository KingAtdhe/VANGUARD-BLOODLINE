extends SceneTree
## A clean portrait of Kairo in his guard (studio light, dark backdrop).
##   xvfb-run -a godot --path . --rendering-method mobile --script res://tools/godot/portrait_shot.gd -- out.png

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.07, 0.06, 0.08)
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.light_energy = 1.3
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_energy = 1.0
	rim.light_color = Color(1.0, 0.45, 0.3)
	root.add_child(rim)
	var view: FighterView = (load("res://scenes/fighters/placeholder_fighter.tscn") as PackedScene).instantiate()
	root.add_child(view)
	await process_frame
	view.setup(load("res://data/fighters/kairo.tres"))
	var s := FighterState.new()
	s.facing = 1
	for _i: int in 10:
		view.sync(s, s, 0.0, false, 1.0 / 60.0)
		await process_frame
	var cam := Camera3D.new()
	cam.fov = 32.0
	root.add_child(cam)
	cam.current = true
	cam.position = Vector3(1.9, 1.2, 3.4)
	cam.look_at(Vector3(0.0, 0.98, 0.0))
	for _i: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit(0)

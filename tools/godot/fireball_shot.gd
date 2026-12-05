extends SceneTree
## D-174s: close-up stills of Kairo's fireball in flight (EffectsManager, real flipbook flames), to check its
## look without a whole fight recording.
##   VK_ICD_FILENAMES=... xvfb-run -a godot --path . --rendering-method mobile --script res://tools/godot/fireball_shot.gd -- out_dir

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.3, 0.22)
	root.add_child(env)
	var fx := EffectsManager.new()
	root.add_child(fx)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.position = Vector3(0.0, 1.2, 3.0)
	root.add_child(cam)
	cam.current = true
	
	var ps := ProjectileState.new()
	ps.id = 1
	ps.move = load("res://data/moves/kairo_fireball.tres")
	ps.direction = 1
	ps.position_x = -2.2
	ps.previous_x = -2.2
	var shots: Array[ProjectileState] = [ps]
	for f: int in 40:
		ps.previous_x = ps.position_x
		ps.position_x += 0.09
		fx.sync_projectiles(shots, 1.0)
		await process_frame
		if OS.get_environment("FB_ONLY") != "":
			for n: Node in fx.find_children("*", "Node3D", true, false):
				if n.name in ["Fireball", "Core", "Tail", "Embers", "Sparks"]:
					(n as Node3D).visible = false
		if f == 20 or f == 32:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/fireball_%d.png" % [out, f])
	quit(0)

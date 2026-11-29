extends SceneTree
## D-161: the standing (left) foot from the side, close, at chosen frames: the camera level with the
## floor and square to the fight line (as the game camera looks), a grey floor slab with a white
## line at floor height and a tick every 1 cm up to 5 cm, so heel and ball contact can be read off
## the picture. Markers on the boot: the real heel (red) and ball (blue) of the sole
## (foot_mesh.gd SOLE_OFFSETS). Prints both heights per frame.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/foot_side.gd \
##         -- <fighter> <out.png> <SUFFIX> <frame,frame,...> [cell_px]

const HEEL := Vector3(-0.0435, -0.109, -0.0345)
const BALL := Vector3(0.1199, -0.109, 0.0487)


func _mat(c: Color, top: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if top:
		m.no_depth_test = true
		m.render_priority = 10
	return m


func _box(size: Vector3, pos: Vector3, c: Color, top: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(c, top)
	mi.position = pos
	root.add_child(mi)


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
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 20, 0)
	root.add_child(sun)
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var model: Node3D = def.model_scene.instantiate()
	root.add_child(model)
	var prof: float = def.profile_yaw_degrees if def.profile_yaw_degrees > 0.0 else 78.0
	model.rotation.y = deg_to_rad(prof)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	# floor: a slab under y = 0, a white line on its top edge, 1 cm ticks drawn over everything
	_box(Vector3(4.0, 0.2, 2.0), Vector3(0, -0.1, -0.6), Color(0.35, 0.36, 0.4))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.42
	cam.near = 0.05
	cam.far = 6.0
	root.add_child(cam)
	cam.make_current()
	var marks: Array[MeshInstance3D] = []
	for c: Color in [Color(1, 0.1, 0.1), Color(0.15, 0.35, 1.0)]:
		var dot := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.008
		sp.height = 0.016
		dot.mesh = sp
		dot.material_override = _mat(c, true)
		root.add_child(dot)
		marks.append(dot)
	await process_frame
	ap.play(StringName("%s_%s" % [fighter.to_upper(), suffix]))
	ap.pause()
	var fb: int = sk.find_bone("LeftFoot")
	var rest_f: Transform3D = sk.get_bone_global_rest(fb)
	var cols: int = mini(frames.size(), 6)
	var rows: int = (frames.size() + cols - 1) / cols
	var sheet := Image.create(cell * cols, cell * rows, false, Image.FORMAT_RGBA8)
	var ticks: Array[Node] = []
	for i: int in frames.size():
		var fr: int = int(frames[i])
		ap.seek((fr - 1) / 60.0, true)
		sk.force_update_all_bone_transforms()
		var g: Transform3D = model.global_transform * sk.get_bone_global_pose(fb) * rest_f.affine_inverse()
		var he: Vector3 = g * (rest_f.origin + HEEL)
		var ba: Vector3 = g * (rest_f.origin + BALL)
		marks[0].position = he
		marks[1].position = ba
		for t: Node in ticks:
			t.queue_free()
		ticks.clear()
		var cx: float = (he.x + ba.x) * 0.5
		# the floor line and 1 cm ticks, in front of the foot (toward the camera, +Z)
		for k: int in 6:
			var tk := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = Vector3(0.40 if k == 0 else 0.03, 0.0015, 0.001)
			tk.mesh = bx
			tk.material_override = _mat(Color(1, 1, 1) if k == 0 else Color(1, 0.85, 0.2), true)
			tk.position = Vector3(cx - (0.0 if k == 0 else 0.17), k * 0.01, 0.5)
			root.add_child(tk)
			ticks.append(tk)
		cam.position = Vector3(cx, 0.08, 3.0)
		cam.rotation_degrees = Vector3(0, 0, 0)
		for _f: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		var sz: int = mini(shot.get_width(), shot.get_height())
		shot = shot.get_region(Rect2i((shot.get_width() - sz) / 2, (shot.get_height() - sz) / 2, sz, sz))
		shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * cell))
		print("FOOTSIDE f%d heel %.3f ball %.3f" % [fr, he.y, ba.y])
	sheet.save_png(out)
	print("saved ", out)
	quit()

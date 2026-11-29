extends SceneTree
## Boot turntable (D-159): one boot of a fighter at one frame of a clip, rendered close under
## the GAME lighting (the arena scene's environment, sky reflections and lights, plus the
## fighter key / rim / edge lights that FighterView adds, values from the ArenaConfig) or
## under the review-video lighting, with the fighter turned in 45-degree steps (8 views).
## Proves whether a sole keeps its colour from every side (the "white sole" check).
##
##   xvfb-run -a godot --path . --rendering-method mobile --script res://tools/godot/boot_turntable.gd \
##         -- <fighter> <out.png> <SUFFIX> <frame> <Left|Right> [game|review] [arena_id] [cell_px]
## Also prints the mean colour of the sole pixels per view (SOLE_RGB lines).

const ANGLES: int = 8


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0]
	var out: String = a[1]
	var suffix: String = a[2]
	var frame: int = int(a[3])
	var side: String = a[4]
	var mode: String = a[5] if a.size() > 5 else "game"
	var arena_id: String = a[6] if a.size() > 6 else "neon"
	var cell: int = int(a[7]) if a.size() > 7 else 360
	root.size = Vector2i(cell, cell)
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var holder := Node3D.new()
	root.add_child(holder)
	if mode == "game":
		var cfg: ArenaConfig = load("res://data/arenas/%s_arena.tres" % arena_id)
		var arena: Node = (load(cfg.scene_path) as PackedScene).instantiate()
		root.add_child(arena)
		# the fighter lights, as FighterView.set_fighter_lighting places them (view space: +Z = camera side)
		var specs: Array = [["key", Vector3(0.0, 1.7, 2.4), 4.5, 0.8, 0.35, cfg.fighter_key_color, cfg.fighter_key_energy],
			["rim", Vector3(0.0, 2.1, -1.6), 3.6, 1.2, 0.8, cfg.fighter_rim_color, cfg.fighter_rim_energy],
			["edgeL", Vector3(-1.35, 1.9, -0.9), 3.0, 1.0, 1.0, cfg.fighter_rim_color.lerp(Color.WHITE, 0.5), cfg.fighter_rim_energy * 1.1],
			["edgeR", Vector3(1.35, 1.9, -0.9), 3.0, 1.0, 1.0, cfg.fighter_rim_color.lerp(Color.WHITE, 0.5), cfg.fighter_rim_energy * 1.1]]
		for s: Array in specs:
			var l := OmniLight3D.new()
			l.position = s[1]
			l.omni_range = s[2]
			l.omni_attenuation = s[3]
			l.light_specular = s[4]
			l.light_color = s[5]
			l.light_energy = s[6]
			l.light_cull_mask = FighterView.FIGHTER_LAYER
			holder.add_child(l)
	else:
		# clip_frames.gd / review video lighting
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
	ModelUtil.prepare(model)
	holder.add_child(model)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.layers |= FighterView.FIGHTER_LAYER
		# BOOT_DEBUG=albedo: the texture alone (unshaded); =matte: no specular, roughness 1
		var dbg: String = OS.get_environment("BOOT_DEBUG")
		if dbg != "" and mi.mesh != null:
			for s_: int in mi.mesh.get_surface_count():
				var m := (mi.mesh.surface_get_material(s_) as StandardMaterial3D)
				if m == null:
					continue
				m = m.duplicate()
				if dbg == "albedo":
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				else:
					m.roughness_texture = null
					m.roughness = 1.0
					m.metallic = 0.0
					m.metallic_specular = 0.0
				mi.set_surface_override_material(s_, m)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.make_current()
	await process_frame
	var anim: StringName = StringName("%s_%s" % [fighter.to_upper(), suffix])
	ap.play(anim)
	ap.pause()
	ap.seek((frame - 1) / 60.0, true)
	sk.force_update_all_bone_transforms()
	var sheet := Image.create(cell * 4, cell * 2, false, Image.FORMAT_RGBA8)
	var fb: int = sk.find_bone(side + "Foot")
	for i: int in ANGLES:
		model.rotation.y = deg_to_rad(45.0 * i)
		await process_frame
		var foot: Vector3 = model.global_transform * sk.get_bone_global_pose(fb).origin
		var tip: Vector3 = model.global_transform * (sk.get_bone_global_pose(fb) * Vector3(0, -0.06, 0.12))
		var at: Vector3 = (foot + tip) * 0.5
		# the game camera looks from the +Z side, a little above
		cam.position = at + Vector3(0.0, 0.25, 1.15)
		cam.look_at(at, Vector3.UP)
		for _f: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		var tw: int = shot.get_width()
		var th: int = shot.get_height()
		var sz: int = mini(tw, th)
		shot = shot.get_region(Rect2i((shot.get_width() - sz) / 2, (shot.get_height() - sz) / 2, sz, sz))
		shot.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		# the sole's own pixels: a patch round the projected middle of the sole, read only when
		# the sole faces the camera (its normal, ankle -> sole, toward the camera)
		# offsets in the foot's REST frame (model space at rest), as spin_checks.gd: under the arch;
		# the sole normal is model-space down at rest, carried by the bone
		var rest: Transform3D = sk.get_bone_global_rest(fb)
		var pose: Transform3D = sk.get_bone_global_pose(fb)
		var sole: Vector3 = model.global_transform * (pose * (rest.affine_inverse() * (rest.origin + Vector3(0, -0.10, 0.06))))
		var nrm: Vector3 = (model.global_transform.basis * pose.basis * rest.basis.inverse() * Vector3.DOWN).normalized()
		var facing: float = nrm.dot((cam.global_position - sole).normalized())
		if facing > 0.25:
			# unproject works in the viewport's own (stretched) size; map it onto the captured texture
			var vr: Vector2 = root.get_visible_rect().size
			var sp: Vector2 = cam.unproject_position(sole) / vr * Vector2(tw, th) * (float(cell) / float(sz))
			sp -= Vector2((tw - sz) / 2.0, (th - sz) / 2.0) * (float(cell) / float(sz))
			var acc := Color(0, 0, 0)
			var cnt: int = 0
			for dy: int in range(-4, 5):
				for dx: int in range(-4, 5):
					var px := Vector2i(int(sp.x) + dx, int(sp.y) + dy)
					if px.x >= 0 and px.y >= 0 and px.x < cell and px.y < cell:
						acc += shot.get_pixel(px.x, px.y)
						cnt += 1
			acc /= float(maxi(1, cnt))
			print("SOLE_RGB angle %d facing %.2f sole %.2f %.2f %.2f luminance %.2f (px %d,%d n %d)" % [45 * i, facing, acc.r, acc.g, acc.b, acc.get_luminance(), int(sp.x), int(sp.y), cnt])
		else:
			print("SOLE_RGB angle %d facing %.2f sole not facing the camera" % [45 * i, facing])
		sheet.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i((i % 4) * cell, (i / 4) * cell))
	sheet.save_png(out)
	print("saved ", out)
	quit()

extends SceneTree
## Real mesh contact of each boot with the floor (D-158): the skinned mesh is baked at each
## frame and, per foot, the lowest vertex near that foot is reported (negative = through the
## floor) and how many vertices lie within 1 cm of the floor (0 = the foot floats).
## The point checks in spin_checks.gd use fixed offsets from the ankle; this is the mesh.
##
##   godot --headless --path . --script res://tools/godot/sole_contact.gd -- <fighter> <SUFFIX> [frame,frame,...]
## (no frames = every frame). Prints "SOLE f<n> L low <m> touch <n> | R low <m> touch <n>".

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0]
	var suffix: String = a[1]
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var model: Node3D = def.model_scene.instantiate()
	root.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	await process_frame
	var anim: StringName = StringName("%s_%s" % [fighter.to_upper(), suffix])
	if ap == null or not ap.has_animation(anim):
		push_error("MISSING %s" % anim)
		quit(1)
		return
	ap.play(anim)
	ap.pause()
	var skinned: Array = []
	for mi: MeshInstance3D in meshes:
		if mi.skin == null or mi.mesh == null:
			continue
		var binds: Array = []
		for bi: int in mi.skin.get_bind_count():
			var bone: int = mi.skin.get_bind_bone(bi)
			if bone < 0:
				bone = sk.find_bone(mi.skin.get_bind_name(bi))
			binds.append([bone, mi.skin.get_bind_pose(bi)])
		for sf: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(sf)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			if b.is_empty() or v.is_empty():
				continue
			skinned.append({"mi": mi, "v": v, "b": b, "w": w, "k": b.size() / v.size(), "binds": binds})
	var n: int = int(round(ap.get_animation(anim).length * 60.0)) + 1
	var frames: Array = []
	if a.size() > 2:
		for s: String in a[2].split(","):
			frames.append(int(s))
	else:
		for f: int in n:
			frames.append(f + 1)
	var worst := {"Left": 9.0, "Right": 9.0}
	for fr: int in frames:
		ap.seek((fr - 1) / 60.0, true)
		sk.force_update_all_bone_transforms()
		var feet := {}
		for side: String in ["Left", "Right"]:
			feet[side] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Foot")).origin
		var low := {"Left": 9.0, "Right": 9.0}
		var touch := {"Left": 0, "Right": 0}
		var pose: Array = []
		for b: int in sk.get_bone_count():
			pose.append(sk.global_transform * sk.get_bone_global_pose(b))
		for e: Dictionary in skinned:
			# CPU skinning (headless has no skin registration for the mesh bake)
			var mi: MeshInstance3D = e["mi"]
			var verts: PackedVector3Array = e["v"]
			var bones: PackedInt32Array = e["b"]
			var wts: PackedFloat32Array = e["w"]
			var k: int = e["k"]
			var binds: Array = e["binds"]
			for i: int in verts.size():
				var w := Vector3.ZERO
				for j: int in k:
					var wt: float = wts[i * k + j]
					if wt <= 0.0:
						continue
					var bi: int = bones[i * k + j]
					w += (pose[binds[bi][0]] * binds[bi][1] * verts[i]) * wt
				if w.y > 0.25:
					continue
				# the nearer ankle (flat distance) owns the vertex
				var dl: float = Vector2(w.x - feet["Left"].x, w.z - feet["Left"].z).length()
				var dr: float = Vector2(w.x - feet["Right"].x, w.z - feet["Right"].z).length()
				var side: String = "Left" if dl < dr else "Right"
				if minf(dl, dr) > 0.35:
					continue
				low[side] = minf(low[side], w.y)
				if w.y < 0.01:
					touch[side] += 1
		for side: String in ["Left", "Right"]:
			worst[side] = minf(worst[side], low[side])
		print("SOLE f%d L low %.4f touch %d | R low %.4f touch %d" % [fr, low["Left"], touch["Left"], low["Right"], touch["Right"]])
	print("SOLE worst L %.4f R %.4f" % [worst["Left"], worst["Right"]])
	quit()

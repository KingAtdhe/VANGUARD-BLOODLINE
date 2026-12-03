extends SceneTree
## D-173c: how far in front of the hips (model forward +Z, metres) a clip's striking point is on given frames,
## and its height - for spacing the victim so a blow lands on the body.
##   godot --headless --path . --script res://tools/godot/strike_reach.gd -- CLIP frame:Bone:offset [...]
## offset = metres past the bone's joint along the bone (a fist ~0.07, the ball of the foot ~0.12, a knee 0).

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var m: Node3D = (load("res://assets/characters/kairo/kairo.glb") as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	ap.play(a[0])
	ap.pause()
	ap.seek(0.0, true)
	sk.force_update_all_bone_transforms()
	var hips0: Vector3 = sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	for spec: String in a.slice(1):
		var p: PackedStringArray = spec.split(":")
		var f: int = int(p[0])
		ap.seek((f - 1) / 60.0, true)
		sk.force_update_all_bone_transforms()
		var g: Transform3D = sk.get_bone_global_pose(sk.find_bone(p[1]))
		var pt: Vector3 = g.origin + g.basis.y.normalized() * float(p[2])
		print("f%d %s forward %.3f (from frame-1 hips) height %.3f" % [f, p[1], pt.z - hips0.z, pt.y])
	quit(0)

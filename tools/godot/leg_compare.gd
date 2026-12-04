extends SceneTree
## D-174m (owner: "don't bend or deform the other leg in the process"): compares one leg of a clip between two
## builds of a fighter's .glb (loaded straight from the files, no import): per frame the knee angle in each and
## how far the knee and ankle moved between them (metres, model space).
##   godot --headless --path . --script res://tools/godot/leg_compare.gd -- <a.glb> <b.glb> <CLIP> <Side> [from] [to]


func legs(path: String, clip: String, side: String, f0: int, f1: int) -> Dictionary:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("cannot read %s" % path)
		return {}
	var scene: Node = doc.generate_scene(st)
	root.add_child(scene)
	var sk: Skeleton3D = scene.find_child("Skeleton3D", true, false) as Skeleton3D
	var ap: AnimationPlayer = scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var out := {}
	await process_frame
	ap.play(StringName(clip))
	ap.pause()
	for fr: int in range(f0, f1 + 1):
		ap.seek(float(fr - 1) / 60.0, true)
		await process_frame
		var hip: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "UpperLeg")).origin
		var knee: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "LowerLeg")).origin
		var ank: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "Foot")).origin
		out[fr] = [knee, ank, rad_to_deg((hip - knee).angle_to(ank - knee))]
	scene.queue_free()
	return out


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var f0: int = int(a[4]) if a.size() > 4 else 1
	var f1: int = int(a[5]) if a.size() > 5 else 60
	var A: Dictionary = await legs(a[0], a[2], a[3], f0, f1)
	var B: Dictionary = await legs(a[1], a[2], a[3], f0, f1)
	var worst: float = 0.0
	for fr: int in A.keys():
		if not B.has(fr):
			continue
		var dk: float = (A[fr][0] - B[fr][0]).length()
		var da: float = (A[fr][1] - B[fr][1]).length()
		worst = maxf(worst, maxf(dk, da))
		print("f%d knee angle %.0f vs %.0f | knee moved %.3f m, ankle moved %.3f m" % [fr, 180.0 - A[fr][2], 180.0 - B[fr][2], dk, da])
	print("WORST %.3f m" % worst)
	quit(0)

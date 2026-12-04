extends SceneTree
## D-174k (owner: "look at his leg when kicking, it's backward"): per frame of a clip, which way each knee
## bends. The kneecap's direction is the thigh bone's local axis that points forward (+Z) in the rest pose;
## a real knee folds the shin toward the BACK of the thigh (away from the kneecap). Prints the bend (deg) and
## "OK" or "BACKWARD" (the shin swung toward the kneecap side: a knee bending the wrong way).
##   godot --headless --path . --script res://tools/godot/knee_dir.gd -- <fighter> <CLIP_SUFFIX> [from] [to]

var sk: Skeleton3D


func gb(b: String) -> Transform3D:
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % a[0])
	var model: Node3D = def.model_scene.instantiate()
	ModelUtil.prepare(model)
	root.add_child(model)
	sk = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var anim := StringName("%s_%s" % [a[0].to_upper(), a[1]])
	var n: int = int(round(ap.get_animation(anim).length * 60.0)) + 1
	var f0: int = int(a[2]) if a.size() > 2 else 1
	var f1: int = int(a[3]) if a.size() > 3 else n
	# the kneecap axis in each thigh's local frame, from the rest pose (model forward = +Z)
	var cap_local: Dictionary = {}
	for s: String in ["Left", "Right"]:
		var rb: Basis = (sk.global_transform * sk.get_bone_global_rest(sk.find_bone(s + "UpperLeg"))).basis.orthonormalized()
		cap_local[s] = rb.inverse() * Vector3(0, 0, 1)
	ap.play(anim)
	ap.pause()
	for fr: int in range(f0, f1 + 1):
		ap.seek(float(fr - 1) / 60.0, true)
		await process_frame
		var line := "f%d" % fr
		for s: String in ["Left", "Right"]:
			var hip: Vector3 = gb(s + "UpperLeg").origin
			var knee: Vector3 = gb(s + "LowerLeg").origin
			var ank: Vector3 = gb(s + "Foot").origin
			var thigh: Vector3 = (knee - hip).normalized()
			var shin: Vector3 = (ank - knee).normalized()
			var bend: float = rad_to_deg(thigh.angle_to(shin))
			var cap: Vector3 = (gb(s + "UpperLeg").basis.orthonormalized() * cap_local[s]).normalized()
			var side: Vector3 = shin - thigh * shin.dot(thigh)
			var wrong: bool = bend > 8.0 and side.dot(cap) > 0.0
			line += "  %s %3.0f %s" % [s, bend, "BACKWARD" if wrong else "ok"]
		print(line)
	quit(0)

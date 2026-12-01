extends SceneTree
## D-169: per-frame trace of one limb on the imported game model (model space: +Z = opponent, +Y = up).
##   godot --headless --path . --script res://tools/godot/limb_trace.gd -- KAIRO_<CLIP> <Left|Right> <leg|arm>
## Prints, per frame: the limb root (hip / shoulder), the end (ankle / wrist), the root-to-end distance as a
## fraction of the full limb length (1.00 = straight), the middle joint's bend (knee / elbow, 0 = straight) and
## its change from the previous frame. A straight limb whose bend jumps by tens of degrees in one frame is a
## target that left the reach and came back inside it (the solver holds the limb straight while the target is
## out of reach) - shrink the reach gradually instead.

var sk: Skeleton3D


func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0]
	var side: String = a[1] if a.size() > 1 else "Right"
	var limb: String = a[2] if a.size() > 2 else "leg"
	var names: Array = [side + "UpperLeg", side + "LowerLeg", side + "Foot"] if limb == "leg" else [side + "UpperArm", side + "LowerArm", side + "Hand"]
	var m: Node3D = (load("res://assets/characters/kairo/kairo.glb") as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	ap.play(clip)
	var n: int = int(round(ap.get_animation(clip).length * 60.0)) + 1
	var prev_bend: float = -1.0
	print("%s %s %s   f | root x/y/z | end x/y/z | reach | bend (d)" % [clip, side, limb])
	for f in n:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var p0: Vector3 = _o(names[0])
		var p1: Vector3 = _o(names[1])
		var p2: Vector3 = _o(names[2])
		var full: float = (p1 - p0).length() + (p2 - p1).length()
		var bend: float = 180.0 - rad_to_deg((p0 - p1).angle_to(p2 - p1))
		var d: float = 0.0 if prev_bend < 0.0 else bend - prev_bend
		prev_bend = bend
		print("  f%2d | %5.2f %5.2f %5.2f | %5.2f %5.2f %5.2f | %4.2f | %5.1f (%+5.1f)" % [f + 1, p0.x, p0.y, p0.z, p2.x, p2.y, p2.z,
			(p2 - p0).length() / full, bend, d])
	quit(0)

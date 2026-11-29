extends SceneTree
## D-157: the idle loop's seam. For every bone: the rotation (deg) and position (cm)
## difference between the first and the last frame, and between the step into the
## last frame and the step out of the first (a tangent mismatch reads as a hitch).
## Usage: -- <clip> [glb]
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = args[0] if args.size() > 0 else "KAIRO_IDLE_A"
	var glb: String = args[1] if args.size() > 1 else "res://assets/characters/kairo/kairo.glb"
	var m: Node3D = (load(glb) as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	ap.play(clip); ap.pause()
	var a: Animation = ap.get_animation(clip)
	var n: int = int(round(a.length * 60.0))
	print("clip %s: %d frames (%.2f s), loop mode %d" % [clip, n + 1, a.length, a.loop_mode])
	var poses: Array = []
	for f in [0, 1, n - 1, n]:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var d: Dictionary = {}
		for b in sk.get_bone_count():
			d[b] = sk.get_bone_global_pose(b)
		poses.append(d)
	var worst_r: float = 0.0
	var worst_p: float = 0.0
	var worst_t: float = 0.0
	var at_r: String = ""
	var at_t: String = ""
	for b in sk.get_bone_count():
		var t0: Transform3D = poses[0][b]
		var t1: Transform3D = poses[1][b]
		var tn1: Transform3D = poses[2][b]
		var tn: Transform3D = poses[3][b]
		var dr: float = rad_to_deg(t0.basis.get_rotation_quaternion().angle_to(tn.basis.get_rotation_quaternion()))
		var dp: float = (t0.origin - tn.origin).length() * 100.0
		# tangent: the step out of frame 0 against the step into the last frame (seam continuity)
		var v_out: Vector3 = t1.origin - t0.origin
		var v_in: Vector3 = tn.origin - tn1.origin
		var dt: float = (v_out - v_in).length() * 100.0
		if OS.get_environment("SEAM_ALL") != "":
			print("BONE %-20s rot %.3f deg  pos %.3f cm  tangent %.3f cm/frame" % [sk.get_bone_name(b), dr, dp, dt])
		if dr > worst_r:
			worst_r = dr
			at_r = sk.get_bone_name(b)
		worst_p = maxf(worst_p, dp)
		if dt > worst_t:
			worst_t = dt
			at_t = sk.get_bone_name(b)
	print("%s seam: largest first-vs-last rotation %.3f deg (%s), position %.3f cm; tangent mismatch %.3f cm/frame (%s)" % ["PASS" if worst_r < 0.5 and worst_p < 0.3 and worst_t < 0.3 else "FAIL", worst_r, at_r, worst_p, worst_t, at_t])
	quit(0)

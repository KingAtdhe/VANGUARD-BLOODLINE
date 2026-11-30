extends SceneTree
## Pass/fail checks for Kairo's spinning back kick (D-154, owner's brief section 5).
## Measures the clip on the game model (model space: target = +Z, his left = +X, up = +Y)
## and prints every value. Optional CSV of the pelvis yaw per frame for the plot.
##   godot --headless --path . --script res://tools/godot/spin_checks.gd -- <clip> <impact frame 1-based> [csv] [glb]

const SEG_MASS := {"Hips": 0.142, "Spine": 0.15, "Chest": 0.17, "Neck": 0.02, "Head": 0.07,
	"LeftUpperArm": 0.028, "RightUpperArm": 0.028, "LeftLowerArm": 0.016, "RightLowerArm": 0.016,
	"LeftHand": 0.006, "RightHand": 0.006, "LeftUpperLeg": 0.10, "RightUpperLeg": 0.10,
	"LeftLowerLeg": 0.0465, "RightLowerLeg": 0.0465, "LeftFoot": 0.0145, "RightFoot": 0.0145}

var sk: Skeleton3D
var ap: AnimationPlayer


func _initialize() -> void:
	_go()


func _pt(bone: String, local_from_rest: Vector3) -> Vector3:
	## a point fixed to a bone, given in the bone's REST frame offset from its rest origin (model space at rest)
	var i: int = sk.find_bone(bone)
	var rest: Transform3D = sk.get_bone_global_rest(i)
	return sk.get_bone_global_pose(i) * (rest.affine_inverse() * (rest.origin + local_from_rest))


func _o(bone: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin


func _dir(bone: String, rest_dir: Vector3) -> Vector3:
	## a direction fixed to the bone, given in model space at rest
	var i: int = sk.find_bone(bone)
	return (sk.get_bone_global_pose(i).basis * sk.get_bone_global_rest(i).basis.inverse() * rest_dir).normalized()


func _yaw_from_target(v: Vector3) -> float:
	return rad_to_deg(atan2(v.x, v.z))       # 0 = toward the target (+Z)


func _child(bone: String) -> String:
	var i: int = sk.find_bone(bone)
	for c in sk.get_bone_children(i):
		return sk.get_bone_name(c)
	return ""


func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0]
	var impact: int = int(a[1])
	var csv_path: String = a[2] if a.size() > 2 else ""
	var glb: String = a[3] if a.size() > 3 else "res://assets/characters/kairo/kairo.glb"
	var m: Node3D = (load(glb) as PackedScene).instantiate()
	root.add_child(m)
	ap = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	ap.play(clip)
	ap.pause()
	await process_frame
	var n: int = int(round(ap.current_animation_length * 60.0)) + 1
	# D-161: the real sole points (foot_mesh.gd SOLE_OFFSETS: patch centres of the boot's sole, offsets
	# from the Foot bone in model axes at rest). The old ones (0,-0.11,-0.05 / 0.16 / 0.26) assumed the
	# foot pointed straight along +Z at rest; Kairo's feet are turned out (left ~58 deg), so "ball" was
	# a point 13-16 cm beside the real ball and the pivot was tuned around it: the real foot skated.
	var heel_offL := Vector3(-0.0435, -0.109, -0.0345)
	var ball_offL := Vector3(0.1199, -0.109, 0.0487)
	var tip_offL := Vector3(0.1754, -0.109, 0.1032)
	var heel_offR := Vector3(-0.0049, -0.109, -0.0570)
	var ball_offR := Vector3(-0.0407, -0.109, 0.1206)
	var tip_offR := Vector3(-0.0254, -0.109, 0.1981)
	var prev_rot: Dictionary = {}
	var yaw_unwrapped: float = 0.0
	var prev_yaw: float = NAN
	var max_jump: float = 0.0
	var max_jump_at: String = ""
	var min_sole: float = 9.0
	var min_sole_at: String = ""
	var float_bad: float = 0.0
	var float_at: String = ""
	# D-159: SPIN_HOP=first,last - output frames of the switch hop (both feet in the air on purpose,
	# the game carries him forward): left out of the standing-foot float and ball checks
	var hop: PackedStringArray = OS.get_environment("SPIN_HOP").split(",") if OS.get_environment("SPIN_HOP") != "" else PackedStringArray()
	var lead_ball0 := Vector3.ZERO
	var lead_ball_max: float = 0.0
	var knee_max: Dictionary = {"Left": 0.0, "Right": 0.0}
	var knee_min: Dictionary = {"Left": 999.0, "Right": 999.0}
	var csv: FileAccess = FileAccess.open(csv_path, FileAccess.WRITE) if csv_path != "" else null
	if csv:
		csv.store_line("frame,pelvis_yaw_unwrapped,chest_yaw,head_yaw")
	var res: Dictionary = {}
	for f in n:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var fr: int = f + 1
		# pelvis yaw (the hips' forward), unwrapped so a full turn reads 360
		var yaw: float = _yaw_from_target(_dir("Hips", Vector3(0, 0, 1)))
		if is_nan(prev_yaw):
			yaw_unwrapped = yaw
		else:
			yaw_unwrapped += wrapf(yaw - prev_yaw, -180.0, 180.0)
		prev_yaw = yaw
		var chest_yaw: float = _yaw_from_target(_dir("Chest", Vector3(0, 0, 1)))
		var head_yaw: float = _yaw_from_target(_dir("Head", Vector3(0, 0, 1)))
		if OS.get_environment("SPIN_HIP") != "":
			# D-155: the kicking hip relative to the PELVIS (natural limits ~120 flexion,
			# ~45 abduction, ~20 extension, small twist). Pelvis axes from the posed Hips bone.
			var hb: Basis = sk.get_bone_global_pose(sk.find_bone("Hips")).basis * sk.get_bone_global_rest(sk.find_bone("Hips")).basis.inverse()
			var pf: Vector3 = hb * Vector3(0, 0, 1)
			var pu: Vector3 = hb * Vector3(0, 1, 0)
			var pl: Vector3 = hb * Vector3(1, 0, 0)
			var ti: int = sk.find_bone("RightUpperLeg")
			var dth: Vector3 = (_o("RightLowerLeg") - _o("RightUpperLeg")).normalized()
			var flex: float = rad_to_deg(atan2(dth.dot(pf), -dth.dot(pu)))
			var abd: float = rad_to_deg(atan2(-dth.dot(pl), Vector2(dth.dot(pf), -dth.dot(pu)).length()))
			# twist: the thigh's pose relative to the pelvis, minus the pure swing of its rest direction
			var rel: Basis = hb.inverse() * (sk.get_bone_global_pose(ti).basis * sk.get_bone_global_rest(ti).basis.inverse())
			var rest_dir: Vector3 = (sk.get_bone_global_rest(sk.find_bone("RightLowerLeg")).origin - sk.get_bone_global_rest(ti).origin).normalized()
			var now_dir: Vector3 = rel * rest_dir
			var swing := Quaternion(rest_dir, now_dir) if rest_dir.cross(now_dir).length() > 1e-5 else Quaternion()
			var tw_q: Quaternion = Quaternion(Basis(swing).inverse() * rel)
			var tw: float = rad_to_deg(tw_q.get_angle()) * signf(Vector3(tw_q.x, tw_q.y, tw_q.z).dot(rest_dir))
			# D-158: the pelvis' own tilt from upright (its up axis against world up)
			print("HIP f%d flex %.0f abd %.0f twist %.0f pelvis_tilt %.0f" % [fr, flex, abd, tw, rad_to_deg(pu.angle_to(Vector3.UP))])
		if OS.get_environment("SPIN_DIAG") != "":
			# D-157 diagnosis row: trunk lean (away +), hips height, knees, feet distance in the
			# pelvis' sideways axis (+ = not crossed), neck length
			var upv: Vector3 = _o("Neck") - _o("Hips")
			var hb2: Basis = sk.get_bone_global_pose(sk.find_bone("Hips")).basis * sk.get_bone_global_rest(sk.find_bone("Hips")).basis.inverse()
			var lat: Vector3 = hb2 * Vector3(1, 0, 0)
			var sep: float = (_o("LeftFoot") - _o("RightFoot")).dot(Vector3(lat.x, 0, lat.z).normalized())
			var kl: float = rad_to_deg((_o("LeftUpperLeg") - _o("LeftLowerLeg")).angle_to(_o("LeftFoot") - _o("LeftLowerLeg")))
			var kr: float = rad_to_deg((_o("RightUpperLeg") - _o("RightLowerLeg")).angle_to(_o("RightFoot") - _o("RightLowerLeg")))
			var fy: float = _yaw_from_target(_dir("LeftFoot", Vector3(0, 0, 1)))
			print("FOOTYAW f%d %.0f" % [fr, fy])
			var low_r: float = minf(_pt("RightFoot", heel_offR).y, _pt("RightFoot", tip_offR).y)
			if low_r < 0.15:
				res["min_sep_floor"] = minf(res.get("min_sep_floor", 9.0), sep)
			else:
				res["min_sep_air"] = minf(res.get("min_sep_air", 9.0), sep)
			res["lean_" + str(fr)] = rad_to_deg(atan2(-upv.z, upv.y))
			res["yaw_" + str(fr)] = yaw_unwrapped
			print("D f%d yaw %.0f lean %.0f hips_h %.2f kneeL %.0f kneeR %.0f feet_sep %.2f neck %.3f head_h %.2f" % [fr, yaw_unwrapped, rad_to_deg(atan2(-upv.z, upv.y)), _o("Hips").y, kl, kr, sep, (_o("Head") - _o("Neck")).length(), _o("Head").y])
		if OS.get_environment("SPIN_VERBOSE") != "":
			print("F %d pelvis %.0f chest %.0f head %.0f" % [fr, yaw_unwrapped, chest_yaw, head_yaw])
		if csv:
			csv.store_line("%d,%.2f,%.2f,%.2f" % [fr, yaw_unwrapped, chest_yaw, head_yaw])
		if fr == 1:
			res["start_yaw"] = yaw_unwrapped
			res["stand_chest"] = _o("Chest").y          # D-162: the sternum bone itself (owner: heel between the sternum and the shoulder)
			res["stand_shoulder"] = (_o("LeftUpperArm").y + _o("RightUpperArm").y) * 0.5
		res["end_yaw"] = yaw_unwrapped
		# per-bone rotation jump between frames
		for b in sk.get_bone_count():
			var q: Quaternion = sk.get_bone_pose_rotation(b)
			if prev_rot.has(b):
				var d: float = rad_to_deg((prev_rot[b] as Quaternion).angle_to(q))
				if OS.get_environment("SPIN_HIPSROT") != "" and sk.get_bone_name(b) == "Hips":
					print("HIPSROT f%d %.1f" % [fr, d])
				if d > 15.0 and OS.get_environment("SPIN_JUMPS") != "":
					print("JUMPLIST %s f%d %.0f" % [sk.get_bone_name(b), fr, d])
				if d > max_jump:
					max_jump = d
					max_jump_at = "%s f%d" % [sk.get_bone_name(b), fr]
			prev_rot[b] = q
		# soles: penetration, floats, the standing foot's ball
		for side in ["Left", "Right"]:
			for nm in ["heel", "tip", "ball"]:
				var p: Vector3 = _pt(side + "Foot", ({"heel": heel_offL, "tip": tip_offL, "ball": ball_offL} if side == "Left" else {"heel": heel_offR, "tip": tip_offR, "ball": ball_offR})[nm])
				if p.y < min_sole:
					min_sole = p.y
					min_sole_at = "%s %s f%d" % [side, nm, fr]
		var lb: Vector3 = _pt("LeftFoot", ball_offL)
		if fr == 1:
			lead_ball0 = lb
		var in_hop: bool = hop.size() == 2 and fr >= int(hop[0]) and fr <= int(hop[1])
		if not in_hop:
			lead_ball_max = maxf(lead_ball_max, Vector2(lb.x - lead_ball0.x, lb.z - lead_ball0.z).length())
		if OS.get_environment("SPIN_BALL") != "":
			# D-158: the pivot ball's offset from its first-frame spot (model x, z), to re-measure SPIN_DRIFT
			print("BALL f%d %.4f %.4f" % [fr, lb.x - lead_ball0.x, lb.z - lead_ball0.z])
			var rb: Vector3 = _pt("RightFoot", ball_offR)
			print("RBALL f%d %.4f %.4f %.4f" % [fr, rb.x, rb.z, rb.y])
		# support frames: the standing foot all clip, the kicking foot at the start and after it lands
		var lowest_l: float = minf(_pt("LeftFoot", heel_offL).y, minf(_pt("LeftFoot", tip_offL).y, lb.y))
		if OS.get_environment("SPIN_DIAG") != "":
			print("RANK f%d ankle %.3f %.3f %.3f hipR %.3f %.3f %.3f knee %.3f %.3f %.3f" % [fr, _o("RightFoot").x, _o("RightFoot").z, _o("RightFoot").y, _o("RightUpperLeg").x, _o("RightUpperLeg").z, _o("RightUpperLeg").y, _o("RightLowerLeg").x, _o("RightLowerLeg").z, _o("RightLowerLeg").y])
			print("LROLL f%d %.1f" % [fr, rad_to_deg(asin(clampf(_dir("LeftFoot", Vector3(1, 0, 0)).y, -1.0, 1.0)))])
			print("LFOOT f%d heel %.3f ball %.3f tip %.3f | R heel %.3f ball %.3f tip %.3f" % [fr, _pt("LeftFoot", heel_offL).y, lb.y, _pt("LeftFoot", tip_offL).y, _pt("RightFoot", heel_offR).y, _pt("RightFoot", ball_offR).y, _pt("RightFoot", tip_offR).y])
		if lowest_l > 0.01 and lowest_l > float_bad and not in_hop:
			float_bad = lowest_l
			float_at = "Left f%d" % fr
		# knees
		for side in ["Left", "Right"]:
			var hp: Vector3 = _o(side + "UpperLeg")
			var kn: Vector3 = _o(side + "LowerLeg")
			var an: Vector3 = _o(side + "Foot")
			var ang: float = rad_to_deg((hp - kn).angle_to(an - kn))     # 180 = straight
			knee_max[side] = maxf(knee_max[side], ang)
			knee_min[side] = minf(knee_min[side], ang)
		if fr == impact:
			res["impact_yaw"] = yaw_unwrapped
			# D-159: the pelvis as the eye sees it - the hip joints' line (the Hips bone's +Z is not
			# the pelvis' forward: the rest shape is turned ~35 deg, and at a 60 deg tilt its flattened
			# yaw reads ~30 deg short)
			var hl: Vector3 = _o("LeftUpperLeg") - _o("RightUpperLeg")
			var pf_: Vector3 = Vector3.UP.cross(hl) * -1.0
			res["impact_yaw_joints"] = rad_to_deg(atan2(pf_.x, pf_.z))
			var heel: Vector3 = _pt("RightFoot", heel_offR)
			var best_z: float = -9.0
			var best: String = ""
			for b in sk.get_bone_count():
				var bn: String = sk.get_bone_name(b)
				var o: Vector3 = sk.get_bone_global_pose(b).origin
				if o.z > best_z:
					best_z = o.z
					best = bn
			for nm in ["heel", "tip", "ball"]:
				var p: Vector3 = _pt("RightFoot", {"heel": heel_offR, "tip": tip_offR, "ball": ball_offR}[nm])
				if p.z > best_z:
					best_z = p.z
					best = "RightFoot " + nm
			res["closest"] = best
			res["heel"] = heel
			var toe_dir: Vector3 = (_pt("RightFoot", tip_offR) - _pt("RightFoot", heel_offR)).normalized()
			res["toe_dir"] = toe_dir
			res["chest_h"] = res["stand_chest"]          # the TARGET's chest/shoulder: standing heights (frame 1)
			res["shoulder_h"] = res["stand_shoulder"]
			res["knee"] = rad_to_deg((_o("RightUpperLeg") - _o("RightLowerLeg")).angle_to(_o("RightFoot") - _o("RightLowerLeg")))
			var up: Vector3 = _o("Neck") - _o("Hips")
			res["lean_away"] = rad_to_deg(atan2(-up.z, up.y))         # + = away from the target (-Z)
			var hf: Vector3 = _dir("Head", Vector3(0, 0, 1))
			res["head_off_target"] = absf(rad_to_deg(Vector2(hf.x, hf.z).angle_to(Vector2(0, 1))))
			res["stand_heel_h"] = _pt("LeftFoot", heel_offL).y
			res["stand_tip_h"] = _pt("LeftFoot", tip_offL).y
			# centre of mass from segment masses at segment midpoints
			var com := Vector3.ZERO
			var mt: float = 0.0
			for bn in SEG_MASS:
				var c: String = _child(bn)
				var mid: Vector3 = _o(bn) if c == "" else (_o(bn) + _o(c)) * 0.5
				com += mid * SEG_MASS[bn]
				mt += SEG_MASS[bn]
			com /= mt
			var h_: Vector3 = _pt("LeftFoot", heel_offL)
			var t_: Vector3 = _pt("LeftFoot", tip_offL)
			var seg := Vector2(t_.x - h_.x, t_.z - h_.z)
			var rel := Vector2(com.x - h_.x, com.z - h_.z)
			var u: float = clampf(rel.dot(seg) / seg.length_squared(), 0.0, 1.0)
			res["com_off"] = (rel - seg * u).length()
			print("COMVEC x %.3f z %.3f  hips x %.3f z %.3f  foot_mid x %.3f z %.3f" % [(rel - seg * u).x, (rel - seg * u).y, _o("Hips").x, _o("Hips").z, (h_.x + t_.x) * 0.5, (h_.z + t_.z) * 0.5])
			res["com"] = com
			res["foot_mid"] = (h_ + t_) * 0.5
	var ok := func(b: bool) -> String: return "PASS" if b else "FAIL"
	print("== %s, impact frame %d (of %d)" % [clip, impact, n])
	var away: float = absf(wrapf(res["impact_yaw_joints"], -180.0, 180.0))
	print("%s pelvis yaw at impact (hip-joint line): %.0f deg from facing the target (need >= 160)" % [ok.call(away >= 160.0), away])
	var td: Vector3 = res["toe_dir"]
	print("%s closest point to the target: %s; toes point %s (toe dir y %.2f, z %.2f)" % [ok.call(String(res["closest"]).begins_with("RightFoot heel") and td.y < 0.3), res["closest"],
		"down" if td.y < -0.3 else ("to the side/level" if td.y < 0.3 else "UP"), td.y, td.z])
	var hh: float = (res["heel"] as Vector3).y
	print("%s heel height %.2f m (chest %.2f .. shoulder %.2f)" % [ok.call(hh >= res["chest_h"] and hh <= res["shoulder_h"] + 0.02), hh, res["chest_h"], res["shoulder_h"]])
	print("%s kicking knee %.0f deg (need 165-178)" % [ok.call(res["knee"] >= 165.0 and res["knee"] <= 178.0), res["knee"]])
	print("%s upper body leans %.0f deg away from the kick (need 30-45)" % [ok.call(res["lean_away"] >= 30.0 and res["lean_away"] <= 45.0), res["lean_away"]])
	print("%s head %.0f deg off the target line (looking over the shoulder; need <= 75)" % [ok.call(res["head_off_target"] <= 75.0), res["head_off_target"]])
	print("%s standing foot flat: heel %.3f m, toe %.3f m (need both <= 0.01)" % [ok.call(res["stand_heel_h"] <= 0.01 and res["stand_tip_h"] <= 0.01 and res["stand_heel_h"] >= -0.01), res["stand_heel_h"], res["stand_tip_h"]])
	print("%s centre of mass %.3f m from the standing foot (need <= 0.05)" % [ok.call(res["com_off"] <= 0.05), res["com_off"]])
	print("%s standing foot ball travels at most %.1f cm from its spot (need < 2)" % [ok.call(lead_ball_max < 0.02), lead_ball_max * 100.0])
	print("%s lowest sole point %.3f m at %s (no foot through the floor: >= -0.01)" % [ok.call(min_sole >= -0.01), min_sole, min_sole_at])
	print("%s standing foot never floats over 1 cm (worst %.3f m %s)" % [ok.call(float_bad <= 0.01), float_bad, float_at])
	print("%s knees: left %.0f-%.0f deg, right %.0f-%.0f deg (natural: 20-180, no hyperextension past 180)" % [ok.call(knee_max["Left"] <= 180.5 and knee_max["Right"] <= 180.5), knee_min["Left"], knee_max["Left"], knee_min["Right"], knee_max["Right"]])
	print("%s largest single-frame bone rotation %.1f deg (%s; need <= 15)" % [ok.call(max_jump <= 15.0), max_jump, max_jump_at])
	var total: float = res["end_yaw"] - res["start_yaw"]
	if res.has("min_sep_floor"):
		print("%s feet never cross while the kicking foot is near the floor: least separation %.2f m (need >= 0); in the air %.2f m (the heel passes over the standing foot's line)" % [ok.call(res["min_sep_floor"] >= 0.0), res["min_sep_floor"], res.get("min_sep_air", 0.0)])
	if res.has("yaw_1"):
		# phases from the measured pelvis yaw and lean: spin out = frames from the first 3-deg turn to the
		# impact; turn back = frames from the last frame within 3 deg of the impact yaw to the end yaw
		# within 3 deg; recovery = frames from the impact to the first frame leaning under 5 deg
		var nf: int = 0
		while res.has("yaw_" + str(nf + 1)):
			nf += 1
		var y0: float = res["yaw_1"]
		var s0: int = 1
		while s0 < nf and absf(res["yaw_" + str(s0)] - y0) < 3.0:
			s0 += 1
		var imp: int = impact
		var yi: float = res["yaw_" + str(imp)]
		var t0: int = imp
		while t0 < nf and absf(res["yaw_" + str(t0 + 1)] - yi) < 3.0:
			t0 += 1
		var ye: float = res["yaw_" + str(nf)]
		var t1: int = nf
		while t1 > t0 and absf(res["yaw_" + str(t1 - 1)] - ye) < 3.0:
			t1 -= 1
		var r1: int = imp
		while r1 < nf and absf(res["lean_" + str(r1)]) >= 5.0:
			r1 += 1
		print("%s spin out %d frames (f%d-f%d; need >= 8)" % [ok.call(imp - s0 >= 8), imp - s0, s0, imp])
		print("%s turn back %d frames (f%d-f%d; need >= 8)" % [ok.call(t1 - t0 >= 8), t1 - t0, t0, t1])
		print("%s recovery to upright %d frames (lean under 5 deg at f%d; need >= 10)" % [ok.call(r1 - imp >= 10), r1 - imp, r1])
	print("%s total pelvis rotation %.0f deg (start %.0f, end %.0f; need ~360)" % [ok.call(absf(absf(total) - 360.0) <= 20.0), total, res["start_yaw"], res["end_yaw"]])
	print("COM %s  standing foot middle %s" % [res["com"], res["foot_mid"]])
	print("IMPACT_DATA yaw %.1f heel %.3f %.3f %.3f" % [res["impact_yaw"], (res["heel"] as Vector3).x, (res["heel"] as Vector3).y, (res["heel"] as Vector3).z])
	quit()

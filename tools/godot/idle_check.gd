extends SceneTree
## D-167: Kairo's idle against the owner's idle brief, measured on the imported game model
## (model space: the opponent is +Z, the fighting line is Z, up is Y), frame by frame over the loop.
##   godot --headless --path . --script res://tools/godot/idle_check.gd -- [clip] [glb]
## Pose (frame 1): chest angle to the opponent, feet apart vs shoulder width, foot directions,
## knee-over-toe offsets, lead fist ahead of / beside / level with the chin, the face seen from the
## opponent, rear fist to the jaw, elbows, fists closed.
## Motion (the loop): pelvis bounce (amplitude, beats, period), heel lift and ball travel, weight
## shift between the feet, chest breathing and shoulder roll, guard hands (travel and lag behind the
## hips), head travel vs pelvis travel, loop seam.
## Then every clip that hands back to the stance: last frame vs idle frame 1 (deg per bone, cm per foot).

const HEAD_TO_CHIN: float = -0.045
const HEAD_TO_EYES: float = 0.065
const HEAD_TO_JAW: float = -0.02
## clips that end in the stance (the animator blends them into the idle)
const RETURNS: Array[String] = ["ATTACK_LIGHT_01", "ATTACK_HEAVY_01", "ATTACK_BODY_HOOK_01", "ATTACK_COUNTER_HOOK_01",
	"ATTACK_RISING_UPPERCUT_01", "ATTACK_STRING_CROSS_01", "KICK_LOW_01", "KICK_SPIN_01", "KICK_SWEEP_01",
	"SPECIAL_FIREBALL", "SPECIAL_ORIGIN_PALM", "SPECIAL_RIFT_BREAK", "SPECIAL_SLIP_COUNTER", "SURGE_ACTIVATE",
	"THROW_KNEE_01", "ULTIMATE_ORIGIN_BREAK", "DASH_FORWARD", "DASH_BACK", "CROUCH_UP",
	"HIT_LIGHT", "HIT_HEAVY", "HIT_BODY", "HIT_LOW", "GETUP", "GETUP_KIPUP", "JUMP"]
## not ended into the stance by the game: held poses (the block is let go of from wherever it is),
## loops (the walk), and the air attack (the jump carries on after it)
const NOT_RETURNS: Array[String] = ["BLOCK_HIGH", "BLOCK_LOW", "WALK_FORWARD", "WALK_BACKWARD", "JUMP_ATTACK"]

var sk: Skeleton3D
var ap: AnimationPlayer


func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin


func _fist(side: String) -> Vector3:
	# the middle of the closed fist: 7 cm on from the wrist along the forearm (D-159)
	return _o(side + "Hand") + (_o(side + "Hand") - _o(side + "LowerArm")).normalized() * 0.07


func _pose_at(clip: String, f: int) -> void:
	ap.play(clip)
	ap.seek(f / 60.0, true)
	sk.force_update_all_bone_transforms()


func _snapshot() -> Dictionary:
	var d: Dictionary = {}
	for b in sk.get_bone_count():
		d[b] = sk.get_bone_pose_rotation(b)
	d["LeftFoot"] = _o("LeftFoot")
	d["RightFoot"] = _o("RightFoot")
	d["Hips"] = sk.get_bone_pose_position(sk.find_bone("Hips"))
	return d


func _curl(side: String) -> float:
	# bend summed over the three joints of each finger (index..pinky), averaged: a closed fist ~ 200+ deg
	var tot: float = 0.0
	for fn in ["Index", "Middle", "Ring", "Pinky"]:
		var pts: Array[Vector3] = [_o(side + "Hand"), _o(side + "Hand" + fn + "1"), _o(side + "Hand" + fn + "2"), _o(side + "Hand" + fn + "3")]
		var tip: Vector3 = pts[3] + (pts[3] - pts[2]).normalized() * 0.02
		pts.append(tip)
		for k in range(1, 4):
			tot += rad_to_deg((pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k]))
	return tot / 4.0


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_IDLE_A"
	var glb: String = a[1] if a.size() > 1 else "res://assets/characters/kairo/kairo.glb"
	var m: Node3D = (load(glb) as PackedScene).instantiate()
	root.add_child(m)
	ap = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	var length: float = ap.get_animation(clip).length
	var n: int = int(round(length * 60.0))
	print("IDLE clip %s: %d frames (%.2f s loop)" % [clip, n, length])

	# ---- the pose, frame 1
	_pose_at(clip, 0)
	var sl: Vector3 = _o("LeftUpperArm") - _o("RightUpperArm")
	var hl: Vector3 = _o("LeftUpperLeg") - _o("RightUpperLeg")
	print("POSE chest (shoulder line) %.0f deg side-on to the opponent, hips %.0f deg (brief 30-45)" % [
		rad_to_deg(atan2(absf(sl.z), absf(sl.x))), rad_to_deg(atan2(absf(hl.z), absf(hl.x)))])
	var la: Vector3 = _o("LeftFoot")
	var ra: Vector3 = _o("RightFoot")
	var shoulder_w: float = Vector2(sl.x, sl.z).length() / cos(atan2(absf(sl.z), absf(sl.x))) if false else sl.length()
	print("POSE feet (ankles) %.2f m apart on the floor, %.2f m along the fighting line; shoulder width %.2f m" % [
		Vector2(la.x - ra.x, la.z - ra.z).length(), absf(la.z - ra.z), shoulder_w])
	var heel_pts: PackedVector3Array = PackedVector3Array([Vector3(-0.0435, -0.109, -0.0345), Vector3(-0.0049, -0.109, -0.0570)])
	var tip_pts: PackedVector3Array = PackedVector3Array([Vector3(0.1754, -0.109, 0.1032), Vector3(-0.0254, -0.109, 0.1981)])
	var kk: int = 0
	for side in ["Left", "Right"]:
		var fb: int = sk.find_bone(side + "Foot")
		var rest: Transform3D = sk.get_bone_global_rest(fb)
		var g: Transform3D = sk.get_bone_global_pose(fb) * rest.affine_inverse()
		var fy: Vector3 = (g * (rest.origin + tip_pts[kk])) - (g * (rest.origin + heel_pts[kk]))
		var ang: float = rad_to_deg(atan2(fy.x, fy.z))
		print("POSE %s foot (sole heel->tip) points %.0f deg from the opponent direction (%s; brief %s)" % [side, ang, "lead" if side == "Left" else "rear", "~0" if side == "Left" else "~45"])
		kk += 1
	var mid: Vector3 = (la + ra) * 0.5
	for side in ["Left", "Right"]:
		var i: int = sk.find_bone(side + "Foot")
		var ank: Vector3 = _o(side + "Foot")
		var toe: Vector3 = ank + sk.get_bone_global_pose(i).basis.y * 0.15
		var kn: Vector3 = _o(side + "LowerLeg")
		var dd := Vector2(toe.x - ank.x, toe.z - ank.z).normalized()
		var nrm := Vector2(-dd.y, dd.x)
		if nrm.dot(Vector2(ank.x - mid.x, ank.z - mid.z)) < 0.0:
			nrm = -nrm
		var kneeang: float = rad_to_deg((_o(side + "UpperLeg") - kn).angle_to(ank - kn))
		print("POSE %s knee %.0f deg, %+.3f m from over the toes (- caving in, + bowed out; need within 0.03)" % [side, kneeang, Vector2(kn.x - ank.x, kn.z - ank.z).dot(nrm)])
	var head: Vector3 = _o("Head")
	var chin: Vector3 = head + Vector3(0, HEAD_TO_CHIN, 0.06)       # the chin sits ~6 cm in front of the head bone
	var lf: Vector3 = _fist("Left")
	var rf: Vector3 = _fist("Right")
	print("POSE lead fist vs chin: %.3f m in front (toward the opponent; brief 0.25-0.30), %+.3f m up, %+.3f m to the side" % [lf.z - chin.z, lf.y - chin.y, lf.x - chin.x])
	var face_c := Vector2(head.x, head.y + (HEAD_TO_CHIN + HEAD_TO_EYES) * 0.5)
	print("POSE face from the opponent: lead fist %.3f m, rear fist %.3f m from the face centre (under 0.09 covers it)" % [
		(Vector2(lf.x, lf.y) - face_c).length(), (Vector2(rf.x, rf.y) - face_c).length()])
	var jaw: Vector3 = head + Vector3(0, HEAD_TO_JAW, 0.0)
	print("POSE rear fist vs jaw: %+.3f m up, %+.3f m forward, %+.3f m side (%.3f m)" % [rf.y - jaw.y, rf.z - jaw.z, rf.x - jaw.x, (rf - jaw).length()])
	for side in ["Left", "Right"]:
		var el: Vector3 = _o(side + "LowerArm")
		var sh: Vector3 = _o(side + "UpperArm")
		var ch: Vector3 = _o("Chest")
		print("POSE %s elbow %.0f deg, %.3f m below the shoulder, %.3f m from the chest centre line (sideways)" % [side,
			rad_to_deg((sh - el).angle_to(_o(side + "Hand") - el)), sh.y - el.y, Vector2(el.x - ch.x, el.z - ch.z).length()])
	print("POSE fingers bent %.0f / %.0f deg (lead / rear; closed fist >= 200)" % [_curl("Left"), _curl("Right")])

	# ---- the motion over the loop
	var hy: PackedFloat32Array = []
	var hz: PackedFloat32Array = []
	var lhy: PackedFloat32Array = []
	var rhy: PackedFloat32Array = []
	var lhp: Array[Vector3] = []
	var rhp: Array[Vector3] = []
	var headp: Array[Vector3] = []
	var hipsp: Array[Vector3] = []
	var chest_rot: Array[Quaternion] = []
	var sh_y: PackedFloat32Array = []
	var heel: Dictionary = {"Left": [99.0, -99.0], "Right": [99.0, -99.0]}
	var ball0: Dictionary = {}
	var ball_move: float = 0.0
	var share: PackedFloat32Array = []
	var offs: Dictionary = {"Left": [99.0, -99.0], "Right": [99.0, -99.0]}
	var balls: PackedVector3Array = PackedVector3Array([Vector3(0.1199, -0.109, 0.0487), Vector3(-0.0407, -0.109, 0.1206)])
	var heels: PackedVector3Array = PackedVector3Array([Vector3(-0.0435, -0.109, -0.0345), Vector3(-0.0049, -0.109, -0.0570)])
	for f in n + 1:
		_pose_at(clip, f)
		var hp: Vector3 = _o("Hips")
		hy.append(hp.y)
		hz.append(hp.z)
		hipsp.append(hp)
		lhp.append(_fist("Left"))
		rhp.append(_fist("Right"))
		lhy.append(_fist("Left").y)
		rhy.append(_fist("Right").y)
		headp.append(_o("Head"))
		chest_rot.append(sk.get_bone_global_pose(sk.find_bone("Chest")).basis.get_rotation_quaternion())
		sh_y.append((_o("LeftUpperArm").y + _o("RightUpperArm").y) * 0.5)
		var k: int = 0
		for side in ["Left", "Right"]:
			var fb: int = sk.find_bone(side + "Foot")
			var rest: Transform3D = sk.get_bone_global_rest(fb)
			var g: Transform3D = sk.get_bone_global_pose(fb) * rest.affine_inverse()
			var bl: Vector3 = g * (rest.origin + balls[k])
			var he: Vector3 = g * (rest.origin + heels[k])
			heel[side] = [minf(heel[side][0], he.y), maxf(heel[side][1], he.y)]
			if f == 0:
				ball0[side] = bl
			else:
				ball_move = maxf(ball_move, (bl - ball0[side]).length())
			k += 1
		# weight on the lead foot: where the hips sit between the ankles along the fighting line (0 rear .. 1 lead)
		var lz: float = _o("LeftFoot").z
		var rz: float = _o("RightFoot").z
		share.append((hp.z - rz) / (lz - rz))
		var mid2: Vector3 = (_o("LeftFoot") + _o("RightFoot")) * 0.5
		for side in ["Left", "Right"]:
			var i: int = sk.find_bone(side + "Foot")
			var ank: Vector3 = _o(side + "Foot")
			var toe: Vector3 = ank + sk.get_bone_global_pose(i).basis.y * 0.15
			var kn: Vector3 = _o(side + "LowerLeg")
			var dd := Vector2(toe.x - ank.x, toe.z - ank.z).normalized()
			var nrm := Vector2(-dd.y, dd.x)
			if nrm.dot(Vector2(ank.x - mid2.x, ank.z - mid2.z)) < 0.0:
				nrm = -nrm
			var o: float = Vector2(kn.x - ank.x, kn.z - ank.z).dot(nrm)
			offs[side] = [minf(offs[side][0], o), maxf(offs[side][1], o)]
	var ymin: float = 99.0
	var ymax: float = -99.0
	for v in hy:
		ymin = minf(ymin, v)
		ymax = maxf(ymax, v)
	# beats = local maxima of the hips height over the loop (cyclic)
	var peaks: int = 0
	for f in n:
		var p: float = hy[(f - 1 + n) % n]
		var q: float = hy[(f + 1) % n]
		if hy[f] > p and hy[f] >= q and hy[f] - ymin > (ymax - ymin) * 0.5:
			peaks += 1
	print("MOTION pelvis bounce %.1f cm (brief 3-5), %d beats in %.2f s = %.2f s a beat (brief 1.2-1.6)" % [
		(ymax - ymin) * 100.0, peaks, length, length / maxf(1, peaks)])
	for side in ["Left", "Right"]:
		print("MOTION %s heel %.3f..%.3f m (lifts %.1f cm)" % [side, heel[side][0], heel[side][1], (heel[side][1] - heel[side][0]) * 100.0])
		print("MOTION %s knee over the toes over the loop %+.3f..%+.3f m" % [side, offs[side][0], offs[side][1]])
	print("MOTION balls of the feet move at most %.1f cm (planted: under 1)" % (ball_move * 100.0))
	var smin: float = 9.0
	var smax: float = -9.0
	for v in share:
		smin = minf(smin, v)
		smax = maxf(smax, v)
	var zmin: float = 9.0
	var zmax: float = -9.0
	for v in hz:
		zmin = minf(zmin, v)
		zmax = maxf(zmax, v)
	print("MOTION weight shift: hips %.1f cm along the fighting line, %.0f-%.0f %% of the way to the lead foot" % [(zmax - zmin) * 100.0, smin * 100.0, smax * 100.0])
	# phase of the weight shift against the bounce: frame of the highest hips vs most forward hips
	var f_up: int = 0
	var f_fw: int = 0
	for f in n:
		if hy[f] > hy[f_up]:
			f_up = f
		if hz[f] > hz[f_fw]:
			f_fw = f
	print("MOTION highest hips at f%d, most forward at f%d (offset %d frames)" % [f_up + 1, f_fw + 1, (f_fw - f_up + n) % n])
	var ch_ang: float = 0.0
	for f in n:
		ch_ang = maxf(ch_ang, rad_to_deg(chest_rot[0].angle_to(chest_rot[f])))
	var smn: float = 99.0
	var smx: float = -99.0
	for v in sh_y:
		smn = minf(smn, v)
		smx = maxf(smx, v)
	# shoulders relative to the hips (breathing, not the bounce)
	var rel_mn: float = 99.0
	var rel_mx: float = -99.0
	for f in n:
		rel_mn = minf(rel_mn, sh_y[f] - hy[f])
		rel_mx = maxf(rel_mx, sh_y[f] - hy[f])
	print("MOTION chest turns up to %.1f deg over the loop; shoulders rise %.1f cm against the hips (breathing)" % [ch_ang, (rel_mx - rel_mn) * 100.0])
	for pair in [["lead fist", lhp], ["rear fist", rhp], ["head", headp], ["hips", hipsp]]:
		var pts: Array = pair[1]
		var lo := Vector3(99, 99, 99)
		var hi := Vector3(-99, -99, -99)
		var rel_lo := Vector3(99, 99, 99)
		var rel_hi := Vector3(-99, -99, -99)
		for f in n:
			lo = lo.min(pts[f])
			hi = hi.max(pts[f])
			var r: Vector3 = pts[f] - hipsp[f]
			rel_lo = rel_lo.min(r)
			rel_hi = rel_hi.max(r)
		var tr: Vector3 = hi - lo
		var rt: Vector3 = rel_hi - rel_lo
		print("MOTION %-9s travels x %.1f y %.1f z %.1f cm (%.1f overall); against the hips %.1f cm" % [pair[0], tr.x * 100, tr.y * 100, tr.z * 100, tr.length() * 100, rt.length() * 100])
	# lag of each fist's height behind the hips' height: the shift with the best correlation
	for pair in [["lead fist", lhp], ["rear fist", rhp]]:
		var lo2 := Vector3(99, 99, 99)
		var hi2 := Vector3(-99, -99, -99)
		for f in n:
			var r2: Vector3 = (pair[1][f] as Vector3) - headp[f]
			lo2 = lo2.min(r2)
			hi2 = hi2.max(r2)
		print("MOTION %s moves %.1f cm against the head (brief: guard hands 2-4 cm)" % [pair[0], (hi2 - lo2).length() * 100.0])
	for pair in [["lead fist", lhy], ["rear fist", rhy]]:
		var best: int = 0
		var bestc: float = -9.0
		for lag in range(-10, 11):
			var c: float = 0.0
			for f in n:
				c += (hy[f] - (ymin + ymax) * 0.5) * (pair[1][(f + lag + n) % n])
			if c > bestc:
				bestc = c
				best = lag
		print("MOTION %s height follows the hips %d frames late (brief 2-4)" % [pair[0], best])
	# seam: frame 0 vs the last frame (= frame 0 of the next loop) and the tangents across it
	_pose_at(clip, 0)
	var s0: Dictionary = _snapshot()
	_pose_at(clip, 1)
	var s1: Dictionary = _snapshot()
	_pose_at(clip, n)
	var sn: Dictionary = _snapshot()
	_pose_at(clip, n - 1)
	var sm: Dictionary = _snapshot()
	var seam_r: float = 0.0
	var tan_r: float = 0.0
	for b in sk.get_bone_count():
		seam_r = maxf(seam_r, rad_to_deg((s0[b] as Quaternion).angle_to(sn[b])))
		var v_in: float = rad_to_deg((sm[b] as Quaternion).angle_to(sn[b]))
		var v_out: float = rad_to_deg((s0[b] as Quaternion).angle_to(s1[b]))
		tan_r = maxf(tan_r, absf(v_in - v_out))
	print("SEAM first vs last frame: %.3f deg (largest bone), hips %.2f cm; speed into vs out of the seam differs by %.2f deg/frame at most" % [
		seam_r, ((s0["Hips"] as Vector3) - (sn["Hips"] as Vector3)).length() * 100.0, tan_r])

	# ---- every clip that hands back to the stance
	var worst_r: float = 0.0
	var worst_f: float = 0.0
	for c in RETURNS:
		var name: String = "KAIRO_" + c
		if not ap.has_animation(name):
			print("END %-34s (missing)" % name)
			continue
		var cl: float = ap.get_animation(name).length
		_pose_at(name, int(round(cl * 60.0)))
		var e: Dictionary = _snapshot()
		var r: float = 0.0
		var rb: String = ""
		for b in sk.get_bone_count():
			var d: float = rad_to_deg((s0[b] as Quaternion).angle_to(e[b]))
			if d > r:
				r = d
				rb = sk.get_bone_name(b)
		var fl: float = ((s0["LeftFoot"] as Vector3) - (e["LeftFoot"] as Vector3)).length() * 100.0
		var fr: float = ((s0["RightFoot"] as Vector3) - (e["RightFoot"] as Vector3)).length() * 100.0
		worst_r = maxf(worst_r, r)
		worst_f = maxf(worst_f, maxf(fl, fr))
		print("END %-34s %5.1f deg (%s)  feet %4.1f / %4.1f cm  %s" % [name, r, rb, fl, fr, "PASS" if r < 10.0 and fl < 2.0 and fr < 2.0 else "FAIL"])
	print("END worst %.1f deg, %.1f cm (need < 10 deg, < 2 cm)" % [worst_r, worst_f])
	quit(0)

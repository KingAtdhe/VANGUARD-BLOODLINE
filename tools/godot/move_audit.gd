extends SceneTree
## D-168: per-move audit of Kairo's clips against the owner's move checklist, measured on the
## imported game model, every frame (model space: the opponent is +Z, up is +Y).
##   godot --headless --path . --script res://tools/godot/move_audit.gd -- [CLIP,CLIP,...|all] [csv_dir]
## One block per clip:
##   timing    clip frames vs the move's frame data; the striking point (a fist or a foot: the one that
##             reaches furthest toward the opponent past its frame-1 place) and its phases: wind-up
##             (first move -> start of the strike), snap (10 -> 90 % of the reach), hold (>= 95 %),
##             return; pelvis dip before the strike
##   feet      planted feet (ball AND heel under 3 cm): worst slide per frame; heel lifted on a planted
##             ball; least gap between the boots; lowest sole point (sinking); both feet off the floor
##   balance   centre of mass outside the support (planted feet's sole lines, or the line between them)
##   rotation  largest per-frame bone change (fingers excluded), frames over 15 deg
##   arms      fists closed (finger bend), longest run of frames a wrist is still (< 0.5 cm a frame
##             against the chest) - the arm that is not striking
##   head      head aim off the target line at the strike; head height above the shoulder line
##             (sinking into the shoulders) against idle frame 1
##   ends      frame 1 and the last frame against idle frame 1 (deg per bone, cm per foot)
## [csv_dir]: one csv per clip with the per-frame numbers.

const SEG_MASS := {"Hips": 0.142, "Spine": 0.15, "Chest": 0.17, "Neck": 0.02, "Head": 0.07,
	"LeftUpperArm": 0.028, "RightUpperArm": 0.028, "LeftLowerArm": 0.016, "RightLowerArm": 0.016,
	"LeftHand": 0.006, "RightHand": 0.006, "LeftUpperLeg": 0.10, "RightUpperLeg": 0.10,
	"LeftLowerLeg": 0.0465, "RightLowerLeg": 0.0465, "LeftFoot": 0.0145, "RightFoot": 0.0145}
const CHILD := {"Hips": "Spine", "Spine": "Chest", "Chest": "Neck", "Neck": "Head", "LeftUpperArm": "LeftLowerArm",
	"RightUpperArm": "RightLowerArm", "LeftLowerArm": "LeftHand", "RightLowerArm": "RightHand",
	"LeftUpperLeg": "LeftLowerLeg", "RightUpperLeg": "RightLowerLeg", "LeftLowerLeg": "LeftFoot", "RightLowerLeg": "RightFoot"}
## real sole points (D-161), offsets from the Foot bone at rest in model axes
const HEEL := {"Left": Vector3(-0.0435, -0.109, -0.0345), "Right": Vector3(-0.0049, -0.109, -0.0570)}
const BALL := {"Left": Vector3(0.1199, -0.109, 0.0487), "Right": Vector3(-0.0407, -0.109, 0.1206)}
const TIP := {"Left": Vector3(0.1754, -0.109, 0.1032), "Right": Vector3(-0.0254, -0.109, 0.1981)}
const FACE_REST_YAW: float = 31.5
const PLANT: float = 0.03
## move clip -> move resource (frame data); clips without one are reactions / movement
const MOVES := {"KAIRO_ATTACK_LIGHT_01": "kairo_light_punch", "KAIRO_ATTACK_HEAVY_01": "kairo_heavy_punch",
	"KAIRO_ATTACK_BODY_HOOK_01": "kairo_body_hook", "KAIRO_ATTACK_COUNTER_HOOK_01": "kairo_counter_hook",
	"KAIRO_ATTACK_RISING_UPPERCUT_01": "kairo_rising_uppercut", "KAIRO_ATTACK_STRING_CROSS_01": "kairo_string_cross",
	"KAIRO_KICK_LOW_01": "kairo_low_kick", "KAIRO_KICK_SPIN_01": "kairo_spin_kick", "KAIRO_KICK_SWEEP_01": "kairo_leg_sweep",
	"KAIRO_SPECIAL_FIREBALL": "kairo_fireball", "KAIRO_SPECIAL_ORIGIN_PALM": "kairo_origin_palm",
	"KAIRO_SPECIAL_RIFT_BREAK": "kairo_rift_break", "KAIRO_SPECIAL_SLIP_COUNTER": "kairo_slip_counter",
	"KAIRO_SURGE_ACTIVATE": "kairo_origin_surge", "KAIRO_THROW_KNEE_01": "kairo_knee_throw",
	"KAIRO_ULTIMATE_ORIGIN_BREAK": "kairo_origin_break", "KAIRO_JUMP_ATTACK": "kairo_jump_attack"}

var sk: Skeleton3D
var ap: AnimationPlayer


func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin


func _pt(bone: String, off: Vector3) -> Vector3:
	var i: int = sk.find_bone(bone)
	var rest: Transform3D = sk.get_bone_global_rest(i)
	return sk.get_bone_global_pose(i) * (rest.affine_inverse() * (rest.origin + off))


func _fist(side: String) -> Vector3:
	return _o(side + "Hand") + (_o(side + "Hand") - _o(side + "LowerArm")).normalized() * 0.07


func _curl(side: String) -> float:
	var tot: float = 0.0
	for fn in ["Index", "Middle", "Ring", "Pinky"]:
		var pts: Array[Vector3] = [_o(side + "Hand"), _o(side + "Hand" + fn + "1"), _o(side + "Hand" + fn + "2"), _o(side + "Hand" + fn + "3")]
		pts.append(pts[3] + (pts[3] - pts[2]).normalized() * 0.02)
		for k in range(1, 4):
			tot += rad_to_deg((pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k]))
	return tot / 4.0


func _seg_dist(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> float:
	var best: float = 99.0
	for i in 9:
		var p: Vector3 = a0.lerp(a1, i / 8.0)
		var d: Vector3 = b1 - b0
		var t: float = clampf((p - b0).dot(d) / maxf(d.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, (p - (b0 + d * t)).length())
	return best


func _boot_gap() -> float:
	var segs := {}
	for s in ["Left", "Right"]:
		segs[s] = [[_pt(s + "Foot", HEEL[s]), _pt(s + "Foot", BALL[s])], [_pt(s + "Foot", BALL[s]), _pt(s + "Foot", TIP[s])],
			[_o(s + "Foot"), _pt(s + "Foot", HEEL[s])]]
	var best: float = 99.0
	for a in segs["Left"]:
		for b in segs["Right"]:
			best = minf(best, minf(_seg_dist(a[0], a[1], b[0], b[1]), _seg_dist(b[0], b[1], a[0], a[1])))
	return best - 0.10        # centre lines minus the boots' width (D-166)


func _snap() -> Dictionary:
	var d: Dictionary = {}
	for b in sk.get_bone_count():
		d[b] = sk.get_bone_pose_rotation(b)
	d["LeftFoot"] = _o("LeftFoot")
	d["RightFoot"] = _o("RightFoot")
	return d


func _diff(a: Dictionary, b: Dictionary) -> Array:
	var r: float = 0.0
	var rb: String = ""
	for i in sk.get_bone_count():
		var dd: float = rad_to_deg((a[i] as Quaternion).angle_to(b[i]))
		if dd > r:
			r = dd
			rb = sk.get_bone_name(i)
	return [r, rb, ((a["LeftFoot"] as Vector3) - (b["LeftFoot"] as Vector3)).length() * 100.0,
		((a["RightFoot"] as Vector3) - (b["RightFoot"] as Vector3)).length() * 100.0]


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var m: Node3D = (load("res://assets/characters/kairo/kairo.glb") as PackedScene).instantiate()
	root.add_child(m)
	ap = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	var clips: PackedStringArray = ap.get_animation_list()
	if a.size() > 0 and a[0] != "all":
		clips = a[0].split(",")
	var csv_dir: String = a[1] if a.size() > 1 else ""
	ap.play("KAIRO_IDLE_A")
	ap.seek(0.0, true)
	sk.force_update_all_bone_transforms()
	var idle0: Dictionary = _snap()
	var idle_head_rise: float = _o("Head").y - (_o("LeftUpperArm").y + _o("RightUpperArm").y) * 0.5
	var finger_bones: Dictionary = {}
	for b in sk.get_bone_count():
		var bn: String = sk.get_bone_name(b)
		if bn.contains("Hand") and (bn.contains("Index") or bn.contains("Middle") or bn.contains("Ring") or bn.contains("Pinky") or bn.contains("Thumb")):
			finger_bones[b] = true
	for clip in clips:
		if not ap.has_animation(clip) or clip == "KAIRO_IDLE_A":
			continue
		ap.play(clip)
		var n: int = int(round(ap.get_animation(clip).length * 60.0)) + 1
		var csv: FileAccess = null
		if csv_dir != "":
			csv = FileAccess.open("%s/%s.csv" % [csv_dir, clip], FileAccess.WRITE)
			csv.store_line("frame,max_rot,max_rot_bone,hips_y,lheel,lball,rheel,rball,boot_gap,com_off,lcurl,rcurl,lfist_z,rfist_z,lfoot_z,rfoot_z,lfist_y,rfist_y,head_aim,head_rise,lwrist_v,rwrist_v")
		var prev_rot: Dictionary = {}
		var prev_ball: Dictionary = {}
		var prev_wrist: Dictionary = {}
		var rows: Array = []
		var worst_rot: float = 0.0
		var worst_rot_at: String = ""
		var over15: Array = []
		var slide: float = 0.0
		var slide_at: String = ""
		var gap_min: float = 99.0
		var gap_at: int = 0
		var low: float = 99.0
		var low_at: int = 0
		var com_worst: float = 0.0
		var com_at: int = 0
		var curl_min: Dictionary = {"Left": 999.0, "Right": 999.0}
		var still: Dictionary = {"Left": 0, "Right": 0}
		var still_max: Dictionary = {"Left": 0, "Right": 0}
		var both_off: int = 0
		var head_sink: float = 0.0
		var first: Dictionary = {}
		var last: Dictionary = {}
		var reach0: Dictionary = {}
		for f in n:
			ap.seek(f / 60.0, true)
			sk.force_update_all_bone_transforms()
			var fr: int = f + 1
			if f == 0:
				first = _snap()
			if f == n - 1:
				last = _snap()
			# rotations
			var mr: float = 0.0
			var mb: String = ""
			for b in sk.get_bone_count():
				if finger_bones.has(b):
					continue
				var q: Quaternion = sk.get_bone_pose_rotation(b)
				if prev_rot.has(b):
					var d: float = rad_to_deg((prev_rot[b] as Quaternion).angle_to(q))
					if d > mr:
						mr = d
						mb = sk.get_bone_name(b)
				prev_rot[b] = q
			if mr > worst_rot:
				worst_rot = mr
				worst_rot_at = "%s f%d" % [mb, fr]
			if mr > 15.0:
				over15.append("f%d %s %.0f" % [fr, mb, mr])
			# feet
			var hh := {}
			var support: Array = []
			for s in ["Left", "Right"]:
				var he: Vector3 = _pt(s + "Foot", HEEL[s])
				var bl: Vector3 = _pt(s + "Foot", BALL[s])
				var tp: Vector3 = _pt(s + "Foot", TIP[s])
				hh[s] = [he.y, bl.y]
				low = minf(low, minf(he.y, minf(bl.y, tp.y)))
				if minf(he.y, minf(bl.y, tp.y)) == low:
					low_at = fr
				var planted: bool = bl.y < PLANT and he.y < PLANT
				if bl.y < PLANT:
					support.append([he, tp] if he.y < PLANT else [bl, tp])
				if planted and prev_ball.has(s) and prev_ball[s] != null:
					var sl: float = Vector2(bl.x - prev_ball[s].x, bl.z - prev_ball[s].z).length()
					if sl > slide:
						slide = sl
						slide_at = "%s f%d" % [s, fr]
				prev_ball[s] = bl if planted else null
			if support.is_empty():
				both_off += 1
			var gap: float = _boot_gap()
			if gap < gap_min:
				gap_min = gap
				gap_at = fr
			# centre of mass against the support
			var com := Vector3.ZERO
			var mt: float = 0.0
			for bn in SEG_MASS:
				var mid: Vector3 = (_o(bn) + _o(CHILD[bn])) * 0.5 if CHILD.has(bn) else _o(bn)
				com += mid * SEG_MASS[bn]
				mt += SEG_MASS[bn]
			com /= mt
			var co: float = -1.0
			if not support.is_empty():
				var pts: Array = []
				for sgm in support:
					pts.append(sgm[0])
					pts.append(sgm[1])
				# distance from the COM to the support: the nearest of the segments between any two support points
				co = 99.0
				for i in pts.size():
					for j in range(i, pts.size()):
						var p0 := Vector2(pts[i].x, pts[i].z)
						var p1 := Vector2(pts[j].x, pts[j].z)
						var dd := p1 - p0
						var c2 := Vector2(com.x, com.z)
						var t: float = clampf((c2 - p0).dot(dd) / maxf(dd.length_squared(), 1e-9), 0.0, 1.0)
						co = minf(co, (c2 - (p0 + dd * t)).length())
				if co > com_worst:
					com_worst = co
					com_at = fr
			# arms
			var curl := {}
			for s in ["Left", "Right"]:
				curl[s] = _curl(s)
				curl_min[s] = minf(curl_min[s], curl[s])
				var w: Vector3 = _o(s + "Hand") - _o("Chest")
				var v: float = 0.0
				if prev_wrist.has(s):
					v = (w - prev_wrist[s]).length()
					if v < 0.005:
						still[s] += 1
					else:
						still[s] = 0
					still_max[s] = maxi(still_max[s], still[s])
				prev_wrist[s] = w
				curl[s + "_v"] = v
			# head
			var i_h: int = sk.find_bone("Head")
			var hf: Vector3 = (sk.get_bone_global_pose(i_h).basis * sk.get_bone_global_rest(i_h).basis.inverse() * Vector3(sin(deg_to_rad(FACE_REST_YAW)), 0, cos(deg_to_rad(FACE_REST_YAW)))).normalized()
			var aim: float = rad_to_deg(Vector2(hf.x, hf.z).angle_to(Vector2(0, 1)))
			var rise: float = _o("Head").y - (_o("LeftUpperArm").y + _o("RightUpperArm").y) * 0.5
			head_sink = maxf(head_sink, idle_head_rise - rise)
			var lfz: float = _fist("Left").z
			var rfz: float = _fist("Right").z
			var lft: float = _pt("LeftFoot", TIP["Left"]).z
			var rft: float = _pt("RightFoot", TIP["Right"]).z
			if f == 0:
				reach0 = {"LF": Vector3(_fist("Left")), "RF": Vector3(_fist("Right")), "LK": _pt("LeftFoot", TIP["Left"]), "RK": _pt("RightFoot", TIP["Right"])}
			var row := {"fr": fr, "hips": _o("Hips").y, "LF": _fist("Left"), "RF": _fist("Right"), "LK": _pt("LeftFoot", TIP["Left"]), "RK": _pt("RightFoot", TIP["Right"]), "aim": absf(aim)}
			rows.append(row)
			if csv:
				csv.store_line("%d,%.1f,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.0f,%.0f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.0f,%.3f,%.4f,%.4f" % [fr, mr, mb, _o("Hips").y,
					hh["Left"][0], hh["Left"][1], hh["Right"][0], hh["Right"][1], gap, co, curl["Left"], curl["Right"], lfz, rfz, lft, rft,
					_fist("Left").y, _fist("Right").y, absf(aim), rise, curl["Left_v"], curl["Right_v"]])
		if csv:
			csv.close()
		# striking point: the one that travels furthest from its frame-1 place (forward weighted)
		var best_k: String = ""
		var best_r: float = 0.0
		for k in ["LF", "RF", "LK", "RK"]:
			for r in rows:
				var dv: Vector3 = (r[k] as Vector3) - (reach0[k] as Vector3)
				var reach: float = dv.length() + maxf(0.0, dv.z)
				if reach > best_r:
					best_r = reach
					best_k = k
		var dist: Array[float] = []
		for r in rows:
			dist.append(((r[best_k] as Vector3) - (reach0[best_k] as Vector3)).length())
		var peak_i: int = 0
		for i in dist.size():
			if dist[i] > dist[peak_i]:
				peak_i = i
		var pk: float = dist[peak_i]
		var onset: int = 0
		while onset < peak_i and dist[onset] < 0.02:
			onset += 1
		var s10: int = peak_i
		while s10 > 0 and dist[s10 - 1] >= pk * 0.10:
			s10 -= 1
		var s90: int = peak_i
		while s90 > 0 and dist[s90 - 1] >= pk * 0.90:
			s90 -= 1
		var h0: int = peak_i
		while h0 > 0 and dist[h0 - 1] >= pk * 0.95:
			h0 -= 1
		var h1: int = peak_i
		while h1 < dist.size() - 1 and dist[h1 + 1] >= pk * 0.95:
			h1 += 1
		var dip: float = 0.0
		for i in range(0, s90 + 1):
			dip = maxf(dip, (rows[0]["hips"] as float) - (rows[i]["hips"] as float))
		var names := {"LF": "lead fist", "RF": "rear fist", "LK": "lead foot", "RK": "rear foot"}
		print("== %s  (%d frames)" % [clip, n])
		if MOVES.has(clip):
			var mv: Resource = load("res://data/moves/%s.tres" % MOVES[clip])
			var s_: int = mv.get("startup_frames")
			var a_: int = mv.get("active_frames")
			var r_: int = mv.get("recovery_frames")
			print("  frame data %d/%d/%d: active f%d-f%d, clip should be %d frames (is %d)" % [s_, a_, r_, s_, s_ + a_ - 1, s_ + a_ - 1 + r_, n])
		print("  strike: %s travels %.2f m; first move f%d, wind-up %d fr, snap (10-90%%) f%d-f%d = %d fr, peak f%d, hold (>=95%%) f%d-f%d = %d fr, return %d fr; pelvis dip before it %.1f cm" % [
			names[best_k], pk, onset + 1, s10 - onset, s10 + 1, s90 + 1, s90 - s10 + 1, peak_i + 1, h0 + 1, h1 + 1, h1 - h0 + 1, n - 1 - h1, dip * 100.0])
		print("  head aim at the peak %.0f deg (need < 30); head sinks toward the shoulders by %.1f cm at most vs idle" % [rows[peak_i]["aim"], head_sink * 100.0])
		print("  feet: planted slide %.1f cm (%s), boots closest %.3f m (f%d), lowest sole point %.3f m (f%d), %d frames with no foot down" % [
			slide * 100.0, slide_at, gap_min, gap_at, low, low_at, both_off])
		print("  balance: centre of mass up to %.3f m outside the support (f%d)" % [com_worst, com_at])
		print("  rotation: largest %.0f deg/frame (%s); over 15 deg: %d frames %s" % [worst_rot, worst_rot_at, over15.size(), str(over15)])
		print("  arms: fingers bent at least %.0f / %.0f deg (lead / rear; closed >= 200); longest still run %d / %d frames" % [curl_min["Left"], curl_min["Right"], still_max["Left"], still_max["Right"]])
		var ds: Array = _diff(first, idle0)
		var de: Array = _diff(last, idle0)
		print("  ends vs idle frame 1: start %.1f deg (%s) feet %.1f/%.1f cm; end %.1f deg (%s) feet %.1f/%.1f cm" % [ds[0], ds[1], ds[2], ds[3], de[0], de[1], de[2], de[3]])
	quit(0)

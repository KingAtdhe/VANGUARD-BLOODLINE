extends SceneTree
## D-159: the owner's correction pass 3 on the spinning back kick, measured item by item on the
## game model, every frame. Directions are measured against the REAL opponent direction:
## in a match FighterView turns the model by profile_yaw_degrees (78), not 90, so in model
## space the opponent is at yaw 90 - 78 = +12 deg from +Z (toward the model's +X).
##
##   godot --headless --path . --script res://tools/godot/spin_items.gd -- [clip] [impact] [glb]
## Rows per frame (F): pelvis / chest / head yaw from the opponent direction, head aim (3D angle
## between the face's forward and the line from the head to the target), trunk lean in the
## body's own plane (+ = toward his chest, - = backward), standing (left) heel and ball height,
## pelvis height, both ankles (x, z in the opponent's frame: along = toward the opponent,
## across = to the camera side), feet distance and their separation across the pelvis
## (+ = right foot on his right: not crossed). Then the item summaries.

var sk: Skeleton3D
var opp_yaw: float = 12.0
## The face's own forward in the rest shape: the whole model is modelled turned ~35 deg (D-075),
## head included; measured from the head's mirror symmetry (tools/blender/face_rest_yaw.py): the
## face looks 31.5 deg from +Z toward +X at rest. The Head bone carries this direction.
const FACE_REST_YAW: float = 31.5


func _initialize() -> void:
	_go()


func _o(bone: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin


func _pt(bone: String, local_from_rest: Vector3) -> Vector3:
	var i: int = sk.find_bone(bone)
	var rest: Transform3D = sk.get_bone_global_rest(i)
	return sk.get_bone_global_pose(i) * (rest.affine_inverse() * (rest.origin + local_from_rest))


func _dir(bone: String, rest_dir: Vector3) -> Vector3:
	var i: int = sk.find_bone(bone)
	return (sk.get_bone_global_pose(i).basis * sk.get_bone_global_rest(i).basis.inverse() * rest_dir).normalized()


func _yaw_rel(v: Vector3) -> float:
	## yaw of a direction from the opponent direction, degrees (+ = turned toward model -X)
	return wrapf(opp_yaw - rad_to_deg(atan2(v.x, v.z)), -180.0, 180.0)


func _fight(p: Vector3) -> Vector2:
	## (along toward the opponent, across) of a model-space point
	var a: float = deg_to_rad(opp_yaw)
	var along := Vector3(sin(a), 0, cos(a))
	var across := Vector3(cos(a), 0, -sin(a))
	return Vector2(p.dot(along), p.dot(across))


func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_KICK_SPIN_01"
	var impact: int = int(a[1]) if a.size() > 1 else 18
	var glb: String = a[2] if a.size() > 2 else "res://assets/characters/kairo/kairo.glb"
	# FighterView.profile_yaw_degrees (no scene overrides it; read from the class default)
	var fvn := FighterView.new()
	var profile: float = float(fvn.profile_yaw_degrees)
	fvn.free()
	var kdef: FighterDefinition = load("res://data/fighters/kairo.tres")
	if kdef.profile_yaw_degrees > 0.0:
		profile = kdef.profile_yaw_degrees          # D-159: per-fighter turn (Kairo 90)
	opp_yaw = 90.0 - profile
	var m: Node3D = (load(glb) as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	ap.play(clip)
	ap.pause()
	await process_frame
	var n: int = int(round(ap.current_animation_length * 60.0)) + 1
	print("OPPONENT model-space yaw %.1f deg from +Z (profile_yaw_degrees %.1f)" % [opp_yaw, profile])
	var oa: float = deg_to_rad(opp_yaw)
	var opp_dir := Vector3(sin(oa), 0, cos(oa))
	# the target: the opponent's chest where the kick's hitbox is (data: 0.95 m out, 1.2 m up)
	var target: Vector3 = opp_dir * 0.95 + Vector3(0, 1.2, 0)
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
	var hips0: float = 0.0
	var prev: Dictionary = {}
	var worst_step: float = 0.0
	var worst_at: String = ""
	var min_dist: float = 9.0
	var min_sep: float = 9.0
	var min_at: String = ""
	var arm_prev := Vector3.INF
	var still_run: int = 0
	var still_max: int = 0
	var elbow_max: float = 0.0
	var stats := {"heel_max": 0.0, "hips_dip": 0.0, "lean_min": 99.0, "hips_min": 9.0}
	for f: int in n:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var fr: int = f + 1
		# facing from the joint lines (what the eye sees): forward = up x (left - right)
		var pel: float = _yaw_rel(Vector3.UP.cross(_o("LeftUpperLeg") - _o("RightUpperLeg")) * -1.0)
		var che: float = _yaw_rel(Vector3.UP.cross(_o("LeftUpperArm") - _o("RightUpperArm")) * -1.0)
		var hf: Vector3 = _dir("Head", Vector3(sin(deg_to_rad(FACE_REST_YAW)), 0, cos(deg_to_rad(FACE_REST_YAW))))
		var hd: float = _yaw_rel(hf)
		var aim: float = rad_to_deg(hf.angle_to(target - _o("Head")))
		# lean in the body's own plane: the hips' forward, flattened
		var pf: Vector3 = _dir("Hips", Vector3(0, 0, 1))
		pf.y = 0.0
		pf = pf.normalized()
		var up: Vector3 = _o("Neck") - _o("Hips")
		var lean: float = rad_to_deg(atan2(up.dot(pf), up.y))
		var lheel: float = _pt("LeftFoot", heel_offL).y
		var lball: float = _pt("LeftFoot", ball_offL).y
		var hy: float = _o("Hips").y
		if fr == 1:
			hips0 = hy
		var la: Vector2 = _fight(_o("LeftFoot"))
		var ra: Vector2 = _fight(_o("RightFoot"))
		var lat: Vector3 = _dir("Hips", Vector3(1, 0, 0))
		lat.y = 0.0
		lat = lat.normalized()
		var sep: float = (_o("LeftFoot") - _o("RightFoot")).dot(lat)
		var dist: float = Vector2(_o("LeftFoot").x - _o("RightFoot").x, _o("LeftFoot").z - _o("RightFoot").z).length()
		var rlow: float = minf(_pt("RightFoot", heel_offR).y, _pt("RightFoot", ball_offR).y)
		# D-159 item 5: is the face visible to the opponent? Fist centres and the face centre (between
		# the eyes) projected onto the plane the opponent sees; gap = distance - fist radius - face radius
		var face_c: Vector3 = _o("Head") + hf * 0.09 + Vector3(0, 0.07, 0)
		var gaps: Array = []
		for sd: String in ["Left", "Right"]:
			var fist: Vector3 = _o(sd + "Hand") + (_o(sd + "Hand") - _o(sd + "LowerArm")).normalized() * 0.07
			var d2: Vector3 = (fist - face_c)
			d2 -= opp_dir * d2.dot(opp_dir)
			gaps.append(d2.length() - 0.05 - 0.075)
		if fr == 1 or OS.get_environment("ITEM_FIST") != "":
			print("FIST f%d lead gap %+.3f rear gap %+.3f m (>= 0: the face is clear)" % [fr, gaps[0], gaps[1]])
		print("F %2d pel %4.0f che %4.0f head %4.0f aim %3.0f pitch %+3.0f lean %4.0f heelL %.3f ballL %.3f hips %.3f (%+.3f) L %+.2f/%+.2f R %+.2f/%+.2f h %.2f dist %.2f sep %+.2f" % [fr, pel, che, hd, aim, rad_to_deg(asin(clampf(hf.y, -1.0, 1.0))) - rad_to_deg(asin(clampf((target - _o("Head")).normalized().y, -1.0, 1.0))), lean, lheel, lball, hy, hy - hips0, la.x, la.y, ra.x, ra.y, rlow, dist, sep])
		# D-160 item 4: the rear (right) arm from the impact on - wrist path, elbow angle, still frames
		if fr >= impact:
			var wr: Vector3 = _o("RightHand")
			var el: float = rad_to_deg((_o("RightUpperArm") - _o("RightLowerArm")).angle_to(wr - _o("RightLowerArm")))
			var mv: float = 0.0 if arm_prev == Vector3.INF else (wr - arm_prev).length()
			if arm_prev != Vector3.INF:
				still_run = still_run + 1 if mv < 0.005 else 0
				still_max = maxi(still_max, still_run)
			elbow_max = maxf(elbow_max, el)
			print("ARM f%d wrist %+.3f %+.3f %+.3f moved %.1f cm elbow %.0f deg" % [fr, wr.x, wr.y, wr.z, mv * 100.0, el])
			arm_prev = wr
		if fr <= impact:
			stats["heel_max"] = maxf(stats["heel_max"], lheel)
			stats["hips_min"] = minf(stats["hips_min"], hy)
			if fr >= 6:
				stats["lean_min"] = minf(stats["lean_min"], lean)
		if rlow < 0.15 and fr > impact:
			if dist < min_dist:
				min_dist = dist
				min_at = "f%d" % fr
			min_sep = minf(min_sep, sep)
		if fr == impact:
			stats["aim_impact"] = aim
			var heel: Vector3 = _pt("RightFoot", heel_offR)
			var kd: Vector3 = heel - _o("RightUpperLeg")
			kd.y = 0.0
			stats["kick_yaw"] = _yaw_rel(kd)
			stats["pel_impact"] = pel
		if fr == 12:
			stats["aim_chamber"] = aim
		if fr == impact + 8:
			stats["aim_retract"] = aim
		if fr == 1:
			stats["idle_pel"] = pel
			stats["idle_che"] = che
		for b: int in sk.get_bone_count():
			var q: Quaternion = sk.get_bone_pose_rotation(b)
			if prev.has(b):
				var d: float = rad_to_deg((prev[b] as Quaternion).angle_to(q))
				if d > worst_step:
					worst_step = d
					worst_at = "%s f%d" % [sk.get_bone_name(b), fr]
			prev[b] = q
	print("ITEM2 standing heel max %.3f m before impact (need <= 0.03); pelvis dip %.3f m (need <= 0.03); least lean f6-f%d %.0f deg (need >= -3: no backward lean)" % [stats["heel_max"], hips0 - stats["hips_min"], impact, stats["lean_min"]])
	print("ITEM3 after impact, kicking foot near the floor: least feet distance %.2f m at %s (need >= 0.15), least separation across the pelvis %+.2f (need > 0: never swap sides)" % [min_dist, min_at, min_sep])
	print("ITEM4 head aim at the target: chamber f12 %.0f, impact f%d %.0f (need < 30), retraction f%d %.0f deg" % [stats.get("aim_chamber", -1.0), impact, stats.get("aim_impact", -1.0), impact + 8, stats.get("aim_retract", -1.0)])
	print("ITEM6 opponent direction 0 (model yaw %.0f); idle pelvis %.0f, idle chest %.0f deg from it (blade 30-45); kick direction %.0f deg from it (need within 10); pelvis at impact %.0f" % [opp_yaw, stats["idle_pel"], stats["idle_che"], stats.get("kick_yaw", 0.0), stats.get("pel_impact", 0.0)])
	print("ITEM4ARM rear arm from the impact: elbow at most %.0f deg (locked = 180), longest still run %d frames (wrist moving < 0.5 cm a frame; need <= 3)" % [elbow_max, still_max])
	print("STEP largest single-frame bone rotation %.1f deg (%s; need <= 15)" % [worst_step, worst_at])
	quit()

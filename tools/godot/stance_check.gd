extends SceneTree
## D-157: Kairo's guard measured on the game model, frame by frame over the idle
## loop: how side-on the hips are, whether each knee stays over its foot (not
## caving in), where the fists sit against the chin, jaw and eyes, whether the
## lead fist hides the face from the opponent, and how much he bounces.
## Usage: -- [clip] [glb]
const HEAD_TO_CHIN: float = -0.045    # chin below the Head bone origin (skull top ~1.76 m under the hair, head bone 1.586: D-157)
const HEAD_TO_EYES: float = 0.065     # eye line above it
const HEAD_TO_JAW: float = -0.02

var sk: Skeleton3D

func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin

func _pt(n: String, local_model: Vector3) -> Vector3:
	var i: int = sk.find_bone(n)
	var rest: Transform3D = sk.get_bone_global_rest(i)
	return sk.get_bone_global_pose(i) * (rest.affine_inverse() * local_model)

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_IDLE_A"
	var glb: String = a[1] if a.size() > 1 else "res://assets/characters/kairo/kairo.glb"
	var m: Node3D = (load(glb) as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	ap.play(clip); ap.pause()
	await process_frame
	var n: int = int(round(ap.current_animation_length * 60.0)) + 1
	var worst_valgus: Dictionary = {"Left": 99.0, "Right": 99.0}
	var worst_varus: Dictionary = {"Left": -99.0, "Right": -99.0}
	var side_on: Array = [999.0, -999.0]
	var hips_y: Array = [99.0, -99.0]
	var lead_rel: Array = [99.0, -99.0]
	var rear_rel: Array = [99.0, -99.0]
	var cover_min: float = 99.0
	var foot0: Dictionary = {}
	var foot_move: float = 0.0
	for f in n:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var hl: Vector3 = _o("LeftUpperLeg") - _o("RightUpperLeg")
		var so: float = rad_to_deg(atan2(absf(hl.z), absf(hl.x)))
		side_on = [minf(side_on[0], so), maxf(side_on[1], so)]
		hips_y = [minf(hips_y[0], _o("Hips").y), maxf(hips_y[1], _o("Hips").y)]
		var mid: Vector3 = (_o("LeftFoot") + _o("RightFoot")) * 0.5
		for side in ["Left", "Right"]:
			var i: int = sk.find_bone(side + "Foot")
			var rest: Transform3D = sk.get_bone_global_rest(i)
			var ank: Vector3 = _o(side + "Foot")
			# D-160: the foot's own line - the Foot bone points from the ankle to the toes (the old offset
			# added the rest origin twice and gave a point off the foot)
			var toe: Vector3 = ank + sk.get_bone_global_pose(i).basis.y * 0.15
			var kn: Vector3 = _o(side + "LowerLeg")
			# knee's horizontal offset from the ankle->toe line, + = away from the other foot (out)
			var d := Vector2(toe.x - ank.x, toe.z - ank.z).normalized()
			var nrm := Vector2(-d.y, d.x)
			var out := Vector2(ank.x - mid.x, ank.z - mid.z)
			if nrm.dot(out) < 0.0:
				nrm = -nrm
			var off: float = Vector2(kn.x - ank.x, kn.z - ank.z).dot(nrm)
			worst_valgus[side] = minf(worst_valgus[side], off)
			worst_varus[side] = maxf(worst_varus[side], off)
			if f == 0:
				foot0[side] = toe
			else:
				foot_move = maxf(foot_move, Vector2(toe.x - foot0[side].x, toe.z - foot0[side].z).length())
		var head: Vector3 = _o("Head")
		# D-159: the FIST (the middle of the closed hand, 7 cm on from the wrist along the forearm),
		# not the wrist: with the forearm upright the fist sits ~8 cm above the Hand bone's origin
		var lh: Vector3 = _o("LeftHand") + (_o("LeftHand") - _o("LeftLowerArm")).normalized() * 0.07
		var rh: Vector3 = _o("RightHand") + (_o("RightHand") - _o("RightLowerArm")).normalized() * 0.07
		lead_rel = [minf(lead_rel[0], lh.y - head.y), maxf(lead_rel[1], lh.y - head.y)]
		rear_rel = [minf(rear_rel[0], rh.y - head.y), maxf(rear_rel[1], rh.y - head.y)]
		# from the opponent (+Z, looking back along -Z): does the lead fist sit over the face?
		var face_c := Vector2(head.x, head.y + (HEAD_TO_CHIN + HEAD_TO_EYES) * 0.5)
		cover_min = minf(cover_min, (Vector2(lh.x, lh.y) - face_c).length())
	print("side-on (hip line to the fighting line): %.0f-%.0f deg (brief 30-45)" % side_on)
	for side in ["Left", "Right"]:
		# D-160: both ways - caving in (negative) and bowing out (positive), over the toes = within 3 cm over the whole breathing loop
		print("%s knee over the foot: offset %+.3f..%+.3f m (%s; negative = caving in, positive = bowed out)" % [side, worst_valgus[side], worst_varus[side], "PASS" if worst_valgus[side] >= -0.03 and worst_varus[side] <= 0.03 else "FAIL"])
	print("lead fist %.3f..%.3f m from the Head bone (chin %.3f, eyes %.3f): %s" % [lead_rel[0], lead_rel[1], HEAD_TO_CHIN, HEAD_TO_EYES, "PASS" if lead_rel[0] >= HEAD_TO_CHIN - 0.04 and lead_rel[1] <= HEAD_TO_EYES else "FAIL"])
	print("rear fist %.3f..%.3f m from the Head bone (jaw %.3f): %s" % [rear_rel[0], rear_rel[1], HEAD_TO_JAW, "PASS" if absf((rear_rel[0] + rear_rel[1]) * 0.5 - HEAD_TO_JAW) <= 0.04 else "FAIL"])
	print("lead fist from the face centre seen from the opponent: at least %.3f m (%s; under 0.09 it hides the face)" % [cover_min, "PASS" if cover_min >= 0.09 else "FAIL"])
	print("bounce (hips height range): %.1f cm; feet move at most %.1f cm (%s)" % [(hips_y[1] - hips_y[0]) * 100.0, foot_move * 100.0, "PASS" if foot_move < 1.0 else "FAIL"])
	quit(0)

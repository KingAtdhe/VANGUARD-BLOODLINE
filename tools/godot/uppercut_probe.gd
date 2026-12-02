extends SceneTree
## D-172: per-frame proof numbers for a punch clip on the imported game model (model space: forward +Z, up +Y).
##   godot --headless --path . --script res://tools/godot/uppercut_probe.gd -- KAIRO_<CLIP> [Right|Left]
## Columns per frame:
##   elbow       inner elbow angle of the punching arm (180 = straight, 90 = right angle)
##   fist_y      height of the fist (7 cm past the wrist along the forearm)
##   fist-eye    fist height minus eye height (eyes = head joint + EYE_UP along the head's up axis)
##   fist-face   how far the fist is in front of the face (forward, m; face = eyes + EYE_FWD forward)
##   above_head  fist height minus the top of the head (head joint + HEAD_TOP)
##   head_pitch  head tilt from frame 1, degrees: + = chin further down / forward, - = tipped back (looking up)
##   elb-sh      elbow height minus shoulder height (m; negative = elbow below the shoulder)
##   lead_h      lead-foot sole: heel / ball height (m) on the skinned bone points used by move_audit
##   rear_heel   rear heel height (m)

const EYE_UP: float = 0.075
const EYE_FWD: float = 0.09
const HEAD_TOP: float = 0.20
const HEEL := {"Left": Vector3(-0.0435, -0.109, -0.0345), "Right": Vector3(-0.0049, -0.109, -0.0570)}
const BALL := {"Left": Vector3(0.1199, -0.109, 0.0487), "Right": Vector3(-0.0407, -0.109, 0.1206)}

var sk: Skeleton3D


func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin


func _pt(bone: String, off: Vector3) -> Vector3:
	var i: int = sk.find_bone(bone)
	var rest: Transform3D = sk.get_bone_global_rest(i)
	return sk.get_bone_global_pose(i) * (rest.affine_inverse() * (rest.origin + off))


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0]
	var side: String = a[1] if a.size() > 1 else "Right"
	var m: Node3D = (load("res://assets/characters/kairo/kairo.glb") as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	ap.play(clip)
	ap.pause()
	var n: int = int(round(ap.get_animation(clip).length * 60.0)) + 1
	var hi: int = sk.find_bone("Head")
	var pitch0: float = 0.0
	print("%s  side %s  (eyes = head joint + %.3f up, face = eyes + %.2f forward)" % [clip, side, EYE_UP, EYE_FWD])
	print("  f | elbow elb-sh | fist_y fist-eye fist-face above_head | head_pitch | lead heel/ball | rear_heel")
	for f: int in n:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var sh: Vector3 = _o(side + "UpperArm")
		var el: Vector3 = _o(side + "LowerArm")
		var wr: Vector3 = _o(side + "Hand")
		var fist: Vector3 = wr + (wr - el).normalized() * 0.07
		var elbow: float = rad_to_deg((sh - el).angle_to(wr - el))
		var hb: Basis = sk.get_bone_global_pose(hi).basis.orthonormalized()
		var up: Vector3 = hb.y
		var eye: Vector3 = _o("Head") + up * EYE_UP
		var pitch: float = rad_to_deg(atan2(up.z, up.y))
		if f == 0:
			pitch0 = pitch
		var lh: Vector3 = _pt("LeftFoot", HEEL["Left"])
		var lb: Vector3 = _pt("LeftFoot", BALL["Left"])
		var rh: Vector3 = _pt("RightFoot", HEEL["Right"])
		print("%3d | %5.0f %+6.3f | %6.3f %+8.3f %+9.3f %+10.3f | %+10.1f | %6.3f/%6.3f | %6.3f" % [f + 1, elbow, el.y - sh.y, fist.y, fist.y - eye.y,
			fist.z - (eye.z + EYE_FWD), fist.y - (_o("Head").y + HEAD_TOP), pitch - pitch0, lh.y, lb.y, rh.y])
	quit(0)

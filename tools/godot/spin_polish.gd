extends SceneTree
## D-166: the three polish items of the spinning back kick, per frame, on the real boot points
## (foot_mesh.gd SOLE_OFFSETS: heel / ball / tip of each sole, offsets from the Foot bone at rest):
##   knee   - kicking (right) knee angle, hip-knee-ankle (180 = straight; < 60 = folded tight)
##   toe    - right foot heel->tip direction: angle from straight DOWN, and its sideways part
##   ankle  - angle between the right foot (heel->tip) and the shin (ankle->knee); ~90 = flexed square
##   boots  - least distance between the two boots (heel-ball-tip polylines, minus 2 x 5 cm boot
##            half-width), and each foot's heel / ball height above the floor
##   godot --headless --path . --script res://tools/godot/spin_polish.gd -- [clip] [first] [last]

var sk: Skeleton3D
const SOLE := {
	"Left": [Vector3(-0.0435, -0.109, -0.0345), Vector3(0.1199, -0.109, 0.0487), Vector3(0.1754, -0.109, 0.1032)],
	"Right": [Vector3(-0.0049, -0.109, -0.0570), Vector3(-0.0407, -0.109, 0.1206), Vector3(-0.0254, -0.109, 0.1981)],
}


func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin


func _pts(sd: String) -> Array:
	var i: int = sk.find_bone(sd + "Foot")
	var r: Transform3D = sk.get_bone_global_rest(i)
	var g: Transform3D = sk.get_bone_global_pose(i) * r.affine_inverse()
	var out: Array = []
	for off: Vector3 in SOLE[sd]:
		out.append(g * (r.origin + off))
	# the ankle top of the boot too (the shafts clip as well as the soles)
	out.append(sk.get_bone_global_pose(i).origin)
	return out


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_KICK_SPIN_01"
	var def: FighterDefinition = load("res://data/fighters/kairo.tres")
	var m: Node3D = def.model_scene.instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	ap.play(StringName(clip))
	ap.pause()
	var n: int = int(round(ap.get_animation(StringName(clip)).length * 60.0)) + 1
	var f0: int = int(a[1]) if a.size() > 1 else 1
	var f1: int = int(a[2]) if a.size() > 2 else n
	var least: float = 9.0
	var least_at: int = 0
	for f: int in range(f0 - 1, f1):
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var hip: Vector3 = _o("RightUpperLeg")
		var kn: Vector3 = _o("RightLowerLeg")
		var an: Vector3 = _o("RightFoot")
		var knee: float = rad_to_deg((hip - kn).angle_to(an - kn))
		var R: Array = _pts("Right")
		var L: Array = _pts("Left")
		var toe: Vector3 = (R[2] - R[0]).normalized()
		var from_down: float = rad_to_deg(toe.angle_to(Vector3.DOWN))
		var ankle: float = rad_to_deg(toe.angle_to(kn - an))
		# boots: segments heel-ball, ball-tip, ankle-heel on each foot
		var segs := func(p: Array) -> Array:
			return [[p[0], p[1]], [p[1], p[2]], [p[3], p[0]]]
		var d: float = 9.0
		for s1: Array in segs.call(R):
			for s2: Array in segs.call(L):
				var pr: PackedVector3Array = Geometry3D.get_closest_points_between_segments(s1[0], s1[1], s2[0], s2[1])
				d = minf(d, (pr[0] - pr[1]).length() - 0.10)
		if d < least:
			least = d
			least_at = f + 1
		if OS.get_environment("POLISH_PTS") != "":
			print("PTS f%d R heel %s ball %s tip %s ank %s | L heel %s ball %s tip %s ank %s" % [f + 1, R[0], R[1], R[2], R[3], L[0], L[1], L[2], L[3]])
		print("P f%2d knee %3.0f | toe %3.0f deg from down (toe dir %+.2f %+.2f %+.2f) ankle %3.0f | boots apart %+.3f | R heel %.3f ball %.3f  L heel %.3f ball %.3f" % [f + 1, knee, from_down, toe.x, toe.y, toe.z, ankle, d, R[0].y, R[1].y, L[0].y, L[1].y])
	print("POLISH f%d-f%d least boot gap %+.3f m at f%d (need >= 0.15 between the boots' centre lines minus 10 cm)" % [f0, f1, least, least_at])
	quit()

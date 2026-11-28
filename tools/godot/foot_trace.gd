extends SceneTree
## Per frame: the ball of each foot (model space x, z, height) and how far it
## moved since the last frame (D-149). Usage: -- <clip>
func _initialize() -> void:
	_go()

func _go() -> void:
	var m: Node3D = (load("res://assets/characters/kairo/kairo.glb") as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	ap.play(OS.get_cmdline_user_args()[0]); ap.pause()
	await process_frame
	var prev: Dictionary = {}
	print(" f   left ball x/z/h        moved  | right ball x/z/h       moved")
	for f in int(round(ap.current_animation_length * 60.0)) + 1:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var line: String = "%2d " % (f + 1)
		for side in ["Left", "Right"]:
			var i: int = sk.find_bone(side + "Foot")
			var rest: Transform3D = sk.get_bone_global_rest(i)
			# the point measured: the ball (0.12 m in front of the ankle) or, with FOOT_POINT, another
			# point of the sole (D-153: 0.33 = the boot's toe tip, the contact point on tiptoe)
			var fp: float = float(OS.get_environment("FOOT_POINT")) if OS.get_environment("FOOT_POINT") != "" else 0.12
			var bl: Vector3 = rest.affine_inverse() * Vector3(rest.origin.x, 0.0, rest.origin.z + fp)
			var b: Vector3 = sk.get_bone_global_pose(i) * bl
			var mv: float = Vector2(b.x - prev.get(side, b).x, b.z - prev.get(side, b).z).length() * 100.0
			prev[side] = b
			var ank: Vector3 = sk.get_bone_global_pose(i).origin
			var pitch: float = rad_to_deg(atan2(ank.y - b.y, Vector2(ank.x - b.x, ank.z - b.z).length()))
			line += " %6.2f %6.2f %5.2f %5.1fcm heel %4.0f |" % [b.x, b.z, b.y, mv, pitch]
			# knee line against the foot: the knee's bend direction on the floor vs the foot's forward
			var hp: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "UpperLeg")).origin
			var kn: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "LowerLeg")).origin
			var an: Vector3 = sk.get_bone_global_pose(i).origin
			var mid: Vector3 = hp.lerp(an, (kn - hp).length() / ((kn - hp).length() + (an - kn).length()))
			var kd := Vector2(kn.x - mid.x, kn.z - mid.z)
			var fd := Vector2(b.x - an.x, b.z - an.z)
			if kd.length() > 0.01 and fd.length() > 0.01:
				line += " knee-vs-foot %4.0f |" % rad_to_deg(absf(kd.angle_to(fd)))
		print(line)
	quit()

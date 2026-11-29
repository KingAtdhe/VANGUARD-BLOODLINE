extends SceneTree
## D-160: the move -> idle hand-over as the game plays it (FighterAnimator: player.play(idle,
## BLEND_RECOVER) from the move's last pose). Prints, per bone, the rotation and position gap
## between the move's last frame and the idle's first frame, the feet gap, then steps through
## the last N move frames + the blend + the first idle frames and prints the largest per-frame
## bone rotation and planted-foot movement. Also writes nothing; pair with transition_frames.gd
## for pictures.
##   godot --headless --path . --script res://tools/godot/transition_check.gd -- [move clip] [idle clip] [blend_s] [n]

var sk: Skeleton3D


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_KICK_SPIN_01"
	var idle: String = a[1] if a.size() > 1 else "KAIRO_IDLE_A"
	var blend: float = float(a[2]) if a.size() > 2 else 0.15
	var n_side: int = int(a[3]) if a.size() > 3 else 20
	var def: FighterDefinition = load("res://data/fighters/kairo.tres")
	var model: Node3D = def.model_scene.instantiate()
	root.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	var nb: int = sk.get_bone_count()
	var sample := func(anim: String, t: float) -> Array:
		ap.play(StringName(anim))
		ap.pause()
		ap.seek(t, true)
		sk.force_update_all_bone_transforms()
		var out: Array = []
		for b: int in nb:
			out.append([sk.get_bone_pose_rotation(b), sk.get_bone_pose_position(b)])
		return out
	var len_move: float = ap.get_animation(StringName(clip)).length
	var n_move: int = int(round(len_move * 60.0)) + 1
	# frames as the game shows them: last n_side move frames, then idle from 0 blended from the held last move pose
	var frames: Array = []
	var tags: Array = []
	for i: int in range(maxi(0, n_move - n_side), n_move):
		frames.append(sample.call(clip, i / 60.0))
		tags.append("move f%d" % (i + 1))
	var last: Array = frames[frames.size() - 1]
	var nb_blend: int = int(round(blend * 60.0))
	for i: int in range(1, n_side + 1):
		var idl: Array = sample.call(idle, (i - 1) / 60.0)
		var wgt: float = minf(1.0, float(i) / float(maxi(1, nb_blend)))
		var mix: Array = []
		for b: int in nb:
			mix.append([(last[b][0] as Quaternion).slerp(idl[b][0], wgt), (last[b][1] as Vector3).lerp(idl[b][1], wgt)])
		frames.append(mix)
		tags.append("idle f%d%s" % [i, " (blend %.2f)" % wgt if wgt < 1.0 else ""])
	# the gap at the hand-over itself: move's last frame vs idle's first frame
	var idle0: Array = sample.call(idle, 0.0)
	var worst_rot: float = 0.0
	var worst_rot_bone: String = ""
	for b: int in nb:
		var d: float = rad_to_deg((last[b][0] as Quaternion).angle_to(idle0[b][0]))
		if d > 0.5:
			print("GAP bone %-16s %.1f deg  pos %.1f cm" % [sk.get_bone_name(b), d, ((last[b][1] as Vector3) - (idle0[b][1] as Vector3)).length() * 100.0])
		if d > worst_rot:
			worst_rot = d
			worst_rot_bone = sk.get_bone_name(b)
	var apply := func(fr: Array) -> Dictionary:
		for b: int in nb:
			sk.set_bone_pose_rotation(b, fr[b][0])
			sk.set_bone_pose_position(b, fr[b][1])
		sk.force_update_all_bone_transforms()
		# the ball of each foot (what stays on the floor while a foot pivots), as spin_checks.gd
		var o: Dictionary = {}
		for sd: String in ["Left", "Right"]:
			var fi: int = sk.find_bone(sd + "Foot")
			var rest: Transform3D = sk.get_bone_global_rest(fi)
			# D-161: the real ball (foot_mesh.gd SOLE_OFFSETS); the old (0, -0.11, 0.16) sat beside Kairo's turned-out feet
			var bo_: Vector3 = Vector3(0.1199, -0.109, 0.0487) if sd == "Left" else Vector3(-0.0407, -0.109, 0.1206)
			o[sd] = sk.get_bone_global_pose(fi) * (rest.affine_inverse() * (rest.origin + bo_))
		return o
	ap.stop()
	var f_last: Dictionary = apply.call(last)
	var f_idle: Dictionary = apply.call(idle0)
	for sd: String in ["Left", "Right"]:
		print("GAP %s ball of the foot %.1f cm (last move frame vs first idle frame)" % [sd, (f_last[sd] - f_idle[sd]).length() * 100.0])
	print("GAP largest bone %.1f deg (%s)" % [worst_rot, worst_rot_bone])
	var prev: Array = []
	var prev_feet: Dictionary = {}
	var max_step: float = 0.0
	var max_step_at: String = ""
	var max_foot: float = 0.0
	var max_foot_at: String = ""
	for i: int in frames.size():
		var fr: Array = frames[i]
		var feet: Dictionary = apply.call(fr)
		var step: float = 0.0
		var sb: String = ""
		if prev.size() > 0:
			for b: int in nb:
				var d: float = rad_to_deg((prev[b][0] as Quaternion).angle_to(fr[b][0]))
				if d > step:
					step = d
					sb = sk.get_bone_name(b)
			for sd: String in ["Left", "Right"]:
				var fm: float = Vector2(feet[sd].x - prev_feet[sd].x, feet[sd].z - prev_feet[sd].z).length()
				# a planted foot: its ankle near its floor height
				if feet[sd].y < 0.02 and prev_feet[sd].y < 0.02 and fm > max_foot:
					max_foot = fm
					max_foot_at = "%s %s" % [sd, tags[i]]
			if step > max_step:
				max_step = step
				max_step_at = "%s %s" % [sb, tags[i]]
		print("T %-22s step %5.1f deg (%s)  L %+.3f %+.3f %.3f  R %+.3f %+.3f %.3f  feet apart %.2f" % [tags[i], step, sb, feet["Left"].x, feet["Left"].z, feet["Left"].y, feet["Right"].x, feet["Right"].z, feet["Right"].y, Vector2(feet["Left"].x - feet["Right"].x, feet["Left"].z - feet["Right"].z).length()])
		prev = fr
		prev_feet = feet
	print("TRANSITION largest per-frame bone rotation %.1f deg (%s; need <= 15); largest planted-foot move %.2f cm (%s; need <= 1)" % [max_step, max_step_at, max_foot * 100.0, max_foot_at])
	quit()

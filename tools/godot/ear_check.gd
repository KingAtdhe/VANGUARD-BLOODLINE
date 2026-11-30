extends SceneTree
## D-162: is the head sinking into the shoulders? Per frame of a clip, on the CPU-skinned mesh:
##   neck length (Neck -> Head joints), the right/left ear (the head's side at ear height, turned with
##   the head) to the nearest point of the torso/shoulder armour (vertices >= 0.5 on Chest, Spine or
##   an UpperArm, Head/Neck excluded) and to its shoulder joint; plus the heel height against the
##   TARGET's standing sternum (Chest joint + 10 cm) and shoulder joints, and the kicking knee angle.
##   godot --headless --path . --script res://tools/godot/ear_check.gd -- [clip] [first] [last]

var sk: Skeleton3D
const FACE_REST_YAW: float = 31.5


func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_KICK_SPIN_01"
	var def: FighterDefinition = load("res://data/fighters/kairo.tres")
	var model: Node3D = def.model_scene.instantiate()
	root.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	var mi: MeshInstance3D = null
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if m.skin != null and (mi == null or m.mesh.get_faces().size() > mi.mesh.get_faces().size()):
			mi = m
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var k: int = bo.size() / v.size()
	var binds: Array = []
	for bi: int in mi.skin.get_bind_count():
		var bone: int = mi.skin.get_bind_bone(bi)
		if bone < 0:
			bone = sk.find_bone(mi.skin.get_bind_name(bi))
		binds.append([bone, mi.skin.get_bind_pose(bi)])
	var rest: Array = []
	for b: int in sk.get_bone_count():
		rest.append(sk.get_bone_global_rest(b))
	var skin := func(i: int, pose: Array) -> Vector3:
		var p := Vector3.ZERO
		for j: int in k:
			var wt: float = w[i * k + j]
			if wt > 0.0:
				var bd: Array = binds[bo[i * k + j]]
				p += (pose[bd[0]] * bd[1] * v[i]) * wt
		return p
	var torso_b: Array = [sk.find_bone("Chest"), sk.find_bone("Spine"), sk.find_bone("LeftUpperArm"), sk.find_bone("RightUpperArm")]
	var hb: int = sk.find_bone("Head")
	var ids: Array = []
	var head_r: Vector3 = rest[hb].origin
	for i: int in v.size():
		var tw: float = 0.0
		for j: int in k:
			if torso_b.has(binds[bo[i * k + j]][0]):
				tw += w[i * k + j]
		if tw >= 0.5:
			var p: Vector3 = skin.call(i, rest)
			if (p - head_r).length() < 0.45:
				ids.append(i)
	var yaw: float = deg_to_rad(FACE_REST_YAW)
	var side_axis := Vector3(cos(yaw), 0.0, -sin(yaw))         # the head's left/right at rest (+ = his left)
	var ear_off: Dictionary = {"Left": side_axis * 0.075 + Vector3(0, 0.02, 0), "Right": side_axis * -0.075 + Vector3(0, 0.02, 0)}
	ap.play(StringName(clip))
	ap.pause()
	var n: int = int(round(ap.get_animation(StringName(clip)).length * 60.0)) + 1
	var f0: int = int(a[1]) if a.size() > 1 else 1
	var f1: int = int(a[2]) if a.size() > 2 else n
	# the target's standing sternum and shoulders: this rig's own idle heights
	ap.seek(0.0, true)
	sk.force_update_all_bone_transforms()
	var sternum: float = _o("Chest").y
	var shoulder: float = (_o("LeftUpperArm").y + _o("RightUpperArm").y) * 0.5
	var base: Dictionary = {}
	var worst := {"neck": 9.0, "Left": 9.0, "Right": 9.0}
	for f: int in range(f0 - 1, f1):
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var pose: Array = []
		for b: int in sk.get_bone_count():
			pose.append(sk.get_bone_global_pose(b))
		var neck: float = (_o("Head") - _o("Neck")).length()
		var row: String = "E f%2d neck %.3f" % [f + 1, neck]
		var hd: Transform3D = pose[hb] * rest[hb].affine_inverse()
		for sd: String in ["Right", "Left"]:
			var ear: Vector3 = hd * (rest[hb].origin + ear_off[sd])
			var dm: float = 9.0
			for i: int in ids:
				dm = minf(dm, (skin.call(i, pose) - ear).length())
			var dj: float = (ear - _o(sd + "UpperArm")).length()
			if not base.has(sd):
				base[sd] = [dm, dj]
			worst[sd] = minf(worst[sd], dm)
			row += "  %s ear-armour %.3f (%.2f) ear-shoulder joint %.3f" % [sd[0], dm, dm / base[sd][0], dj]
		if f == f0 - 1:
			base["neck"] = neck
		worst["neck"] = minf(worst["neck"], neck / base["neck"])
		var heel: Vector3 = pose[sk.find_bone("RightFoot")] * rest[sk.find_bone("RightFoot")].affine_inverse() * (rest[sk.find_bone("RightFoot")].origin + Vector3(-0.0049, -0.109, -0.0570))
		var kn: float = rad_to_deg((_o("RightUpperLeg") - _o("RightLowerLeg")).angle_to(_o("RightFoot") - _o("RightLowerLeg")))
		row += "  heel %.3f (target sternum %.3f shoulder %.3f) knee %.0f" % [heel.y, sternum, shoulder, kn]
		print(row)
	print("EAR least: neck %.2f of frame %d, right ear to armour %.3f m (%.2f of frame %d), left %.3f m" % [worst["neck"], f0, worst["Right"], worst["Right"] / base["Right"][0], f0, worst["Left"]])
	quit()

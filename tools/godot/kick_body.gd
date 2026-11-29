extends SceneTree
## D-160: the kicking-leg deformation and chamber numbers the owner asked for (correction pass 4,
## item 6), from the CPU-skinned mesh, every frame:
##   thigh thickness at the hip end and the knee end (mean distance of the thigh's skin from the
##   hip->knee line, as a share of the same in the rest pose; 1.00 = unchanged volume),
##   kneepad shape (the red pad's spread along its two main directions, long/short, against rest),
##   chamber knee height (kicking knee joint minus hip joint, m; >= 0 = at or above the hip),
##   least gap between the legs (thigh/shin centre lines minus their skin radius, m).
##   godot --headless --path . --script res://tools/godot/kick_body.gd -- [clip] [fighter]

var sk: Skeleton3D


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_KICK_SPIN_01"
	var fighter: String = a[1] if a.size() > 1 else "kairo"
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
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
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var k: int = bo.size() / v.size()
	var binds: Array = []
	for bi: int in mi.skin.get_bind_count():
		var bone: int = mi.skin.get_bind_bone(bi)
		if bone < 0:
			bone = sk.find_bone(mi.skin.get_bind_name(bi))
		binds.append([bone, mi.skin.get_bind_pose(bi)])
	var tex: Texture2D = (mi.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture
	var img: Image = tex.get_image() if tex != null else null
	if img != null and img.is_compressed():
		img.decompress()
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
	var bw := func(i: int, bone: int) -> float:
		var t: float = 0.0
		for j: int in k:
			if binds[bo[i * k + j]][0] == bone:
				t += w[i * k + j]
		return t
	var sets: Dictionary = {}
	for sd: String in ["Right", "Left"]:
		var ul: int = sk.find_bone(sd + "UpperLeg")
		var ll: int = sk.find_bone(sd + "LowerLeg")
		var hip: Vector3 = rest[ul].origin
		var knee: Vector3 = rest[ll].origin
		var ax: Vector3 = (knee - hip)
		var hip_ring: PackedInt32Array = []
		var knee_ring: PackedInt32Array = []
		var pad: PackedInt32Array = []
		for i: int in v.size():
			var p: Vector3 = skin.call(i, rest)
			var t: float = (p - hip).dot(ax) / ax.length_squared()
			var radial: float = ((p - hip) - ax * t).length()
			if bw.call(i, ul) + bw.call(i, ll) < 0.5 or radial > 0.16:
				continue
			if t > 0.10 and t < 0.22:
				hip_ring.append(i)
			elif t > 0.72 and t < 0.84:
				knee_ring.append(i)
			# the kneepad: red texels within 11 cm of the knee joint, on the knee's front
			if img != null and (p - knee).length() < 0.11:
				var c: Color = img.get_pixelv(Vector2i(int(fposmod(uv[i].x, 1.0) * (img.get_width() - 1)), int(fposmod(uv[i].y, 1.0) * (img.get_height() - 1))))
				var face: Vector3 = Vector3(sin(deg_to_rad(31.5)), 0.0, cos(deg_to_rad(31.5)))
				if c.r > 0.22 and c.r > 1.6 * c.g and (p - knee).dot(face) > 0.02:
					pad.append(i)
		sets[sd] = {"hip": hip_ring, "knee": knee_ring, "pad": pad, "ul": ul, "ll": ll}
		print("SETS %s hip ring %d, knee ring %d, kneepad %d vertices" % [sd, hip_ring.size(), knee_ring.size(), pad.size()])
	var thick := func(ids: PackedInt32Array, pose: Array, hip: Vector3, knee: Vector3) -> float:
		var ax: Vector3 = (knee - hip).normalized()
		var s: float = 0.0
		for i: int in ids:
			var p: Vector3 = skin.call(i, pose) - hip
			s += (p - ax * p.dot(ax)).length()
		return s / float(maxi(1, ids.size()))
	var pad_shape := func(ids: PackedInt32Array, pose: Array) -> float:
		# long/short spread of the pad (square roots of the covariance's two largest eigenvalues)
		var pts: Array = []
		var c := Vector3.ZERO
		for i: int in ids:
			var p: Vector3 = skin.call(i, pose)
			pts.append(p)
			c += p
		c /= float(maxi(1, pts.size()))
		var cov := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		var m := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
		for p: Vector3 in pts:
			var d: Vector3 = p - c
			for r_: int in 3:
				for q_: int in 3:
					m[r_][q_] += d[r_] * d[q_]
		# power iteration for the two largest eigenvalues
		var e1 := Vector3(1, 0.3, 0.2).normalized()
		for _it: int in 40:
			var n_ := Vector3(m[0][0] * e1.x + m[0][1] * e1.y + m[0][2] * e1.z, m[1][0] * e1.x + m[1][1] * e1.y + m[1][2] * e1.z, m[2][0] * e1.x + m[2][1] * e1.y + m[2][2] * e1.z)
			e1 = n_.normalized()
		var l1: float = Vector3(m[0][0] * e1.x + m[0][1] * e1.y + m[0][2] * e1.z, m[1][0] * e1.x + m[1][1] * e1.y + m[1][2] * e1.z, m[2][0] * e1.x + m[2][1] * e1.y + m[2][2] * e1.z).dot(e1)
		var e2 := Vector3(0.2, 1, 0.3)
		for _it: int in 40:
			e2 = (e2 - e1 * e2.dot(e1)).normalized()
			var n2 := Vector3(m[0][0] * e2.x + m[0][1] * e2.y + m[0][2] * e2.z, m[1][0] * e2.x + m[1][1] * e2.y + m[1][2] * e2.z, m[2][0] * e2.x + m[2][1] * e2.y + m[2][2] * e2.z)
			e2 = (n2 - e1 * n2.dot(e1)).normalized()
		var l2: float = Vector3(m[0][0] * e2.x + m[0][1] * e2.y + m[0][2] * e2.z, m[1][0] * e2.x + m[1][1] * e2.y + m[1][2] * e2.z, m[2][0] * e2.x + m[2][1] * e2.y + m[2][2] * e2.z).dot(e2)
		return sqrt(maxf(l1, 0.0) / maxf(l2, 1e-9))
	var base: Dictionary = {}
	for sd: String in ["Right", "Left"]:
		var st: Dictionary = sets[sd]
		base[sd] = [thick.call(st["hip"], rest, rest[st["ul"]].origin, rest[st["ll"]].origin),
			thick.call(st["knee"], rest, rest[st["ul"]].origin, rest[st["ll"]].origin), pad_shape.call(st["pad"], rest)]
		print("REST %s thigh radius hip %.3f knee %.3f m, kneepad long/short %.2f" % [sd, base[sd][0], base[sd][1], base[sd][2]])
	ap.play(StringName(clip))
	ap.pause()
	var n: int = int(round(ap.get_animation(StringName(clip)).length * 60.0)) + 1
	var worst := {"thigh": 9.0, "thigh_hi": 0.0, "pad": 0.0, "gap": 9.0, "knee_lo": 9.0}
	for f: int in n:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var pose: Array = []
		for b: int in sk.get_bone_count():
			pose.append(sk.get_bone_global_pose(b))
		var row: String = "K f%2d" % (f + 1)
		for sd: String in ["Right", "Left"]:
			var st: Dictionary = sets[sd]
			var hip: Vector3 = pose[st["ul"]].origin
			var knee: Vector3 = pose[st["ll"]].origin
			var th: float = thick.call(st["hip"], pose, hip, knee) / base[sd][0]
			var tk: float = thick.call(st["knee"], pose, hip, knee) / base[sd][1]
			var ps: float = pad_shape.call(st["pad"], pose) / base[sd][2]
			worst["thigh"] = minf(worst["thigh"], minf(th, tk))
			worst["thigh_hi"] = maxf(worst["thigh_hi"], maxf(th, tk))
			worst["pad"] = maxf(worst["pad"], absf(ps - 1.0))
			row += "  %s thigh hip %.2f knee %.2f pad %.2f" % [sd[0], th, tk, ps]
		# kicking (right) knee height against its hip; least gap between the two legs
		var kh: float = pose[sk.find_bone("RightLowerLeg")].origin.y - pose[sk.find_bone("RightUpperLeg")].origin.y
		var segs: Dictionary = {}
		for sd: String in ["Right", "Left"]:
			# the thigh from a third of the way down (at the hips the legs join the pelvis: not a gap)
			var h_: Vector3 = pose[sk.find_bone(sd + "UpperLeg")].origin
			var k_: Vector3 = pose[sk.find_bone(sd + "LowerLeg")].origin
			segs[sd] = [[h_.lerp(k_, 0.35), k_, 0.07],
				[pose[sk.find_bone(sd + "LowerLeg")].origin, pose[sk.find_bone(sd + "Foot")].origin, 0.055]]
		var gap: float = 9.0
		for s1: Array in segs["Right"]:
			for s2: Array in segs["Left"]:
				var pr: PackedVector3Array = Geometry3D.get_closest_points_between_segments(s1[0], s1[1], s2[0], s2[1])
				gap = minf(gap, (pr[0] - pr[1]).length() - s1[2] - s2[2])
		worst["gap"] = minf(worst["gap"], gap)
		row += "  knee-hip %+.2f  legs gap %+.3f" % [kh, gap]
		print(row)
	print("SUMMARY thigh volume %.2f..%.2f of rest (need 0.90..1.10), kneepad shape change %.0f%%, least leg gap %.3f m (need >= 0.10)" % [worst["thigh"], worst["thigh_hi"], worst["pad"] * 100.0, worst["gap"]])
	quit()

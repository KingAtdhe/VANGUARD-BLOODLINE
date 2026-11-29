extends SceneTree
## D-161: the standing foot measured on the SKINNED MESH (not on a bone point), every frame of a clip:
## the heel (back fifth of the sole), the ball (sole 60-80 % of the way to the toe tip) and the toe
## tip, each the lowest vertex of its patch above the floor; plus the pelvis height and the least
## distance between the legs (thigh/shin centre lines minus skin radius, as kick_body.gd), and the
## ankle and knee joint heights. Sole patches are picked in the rest pose: vertices of the boot
## (>= 0.5 Foot weight) within 4 cm of the floor, split along the foot's own heel->toe line.
##   godot --headless --path . --script res://tools/godot/foot_mesh.gd -- [clip] [side] [first] [last]

var sk: Skeleton3D


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_KICK_SPIN_01"
	var sd: String = a[1] if a.size() > 1 else "Left"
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
	var fb: int = sk.find_bone(sd + "Foot")
	var sole: Array = []
	var floor_y: float = 99.0
	var rp: Dictionary = {}
	for i: int in v.size():
		var fw: float = 0.0
		for j: int in k:
			if binds[bo[i * k + j]][0] == fb:
				fw += w[i * k + j]
		if fw < 0.5:
			continue
		var p: Vector3 = skin.call(i, rest)
		rp[i] = p
		floor_y = minf(floor_y, p.y)
	for i: int in rp:
		if rp[i].y < floor_y + 0.04:
			sole.append(i)
	# heel -> toe line: the sole's long axis in the floor plane (PCA), pointing toward the Foot bone's y
	var c := Vector2.ZERO
	for i: int in sole:
		c += Vector2(rp[i].x, rp[i].z)
	c /= float(sole.size())
	var sxx: float = 0.0
	var sxz: float = 0.0
	var szz: float = 0.0
	for i: int in sole:
		var d := Vector2(rp[i].x, rp[i].z) - c
		sxx += d.x * d.x
		sxz += d.x * d.y
		szz += d.y * d.y
	var ang: float = 0.5 * atan2(2.0 * sxz, sxx - szz)
	var ax := Vector2(cos(ang), sin(ang))
	var fy: Vector3 = rest[fb].basis.y
	if ax.dot(Vector2(fy.x, fy.z)) < 0.0:
		ax = -ax
	var lo: float = 99.0
	var hi: float = -99.0
	for i: int in sole:
		var t: float = (Vector2(rp[i].x, rp[i].z) - c).dot(ax)
		lo = minf(lo, t)
		hi = maxf(hi, t)
	var heel: Array = []
	var ball: Array = []
	var tip: Array = []
	for i: int in sole:
		var u: float = ((Vector2(rp[i].x, rp[i].z) - c).dot(ax) - lo) / (hi - lo)
		if u < 0.2:
			heel.append(i)
		elif u > 0.6 and u < 0.8:
			ball.append(i)
		elif u > 0.9:
			tip.append(i)
	var cen := func(ids: Array) -> Vector3:
		var s_ := Vector3.ZERO
		for i: int in ids:
			s_ += rp[i]
		s_ /= float(ids.size())
		s_.y = floor_y
		return s_ - rest[fb].origin
	print("SOLE_OFFSETS %s (from the Foot bone, model axes, at rest): heel %s ball %s tip %s" % [sd, cen.call(heel), cen.call(ball), cen.call(tip)])
	print("SOLE %s: %d sole vertices, heel %d, ball %d, tip %d; sole length %.3f m; rest floor %.4f" % [sd, sole.size(), heel.size(), ball.size(), tip.size(), hi - lo, floor_y])
	ap.play(StringName(clip))
	ap.pause()
	var n: int = int(round(ap.get_animation(StringName(clip)).length * 60.0)) + 1
	var f0: int = int(a[2]) if a.size() > 2 else 1
	var f1: int = int(a[3]) if a.size() > 3 else n

	if OS.get_environment("FM_PIVOT") != "":
		var start: Dictionary = {}
		var mx: Dictionary = {}
		for f: int in range(f0 - 1, f1):
			ap.seek(f / 60.0, true)
			sk.force_update_all_bone_transforms()
			var pose: Array = []
			for b: int in sk.get_bone_count():
				pose.append(sk.get_bone_global_pose(b))
			for i: int in sole:
				var q: Vector3 = skin.call(i, pose)
				if not start.has(i):
					start[i] = q
				mx[i] = maxf(mx.get(i, 0.0), Vector2(q.x - start[i].x, q.z - start[i].z).length())
		var best: int = -1
		for i: int in mx:
			if best < 0 or mx[i] < mx[best]:
				best = i
		var u: float = ((Vector2(rp[best].x, rp[best].z) - c).dot(ax) - lo) / (hi - lo)
		var ftr: Transform3D = rest[fb]
		print("PIVOT stillest sole vertex %d moves %.3f m; along heel->toe %.2f; rest model %s; offset from the foot bone (model axes) %s" % [best, mx[best], u, rp[best], rp[best] - ftr.origin])
		quit()
		return
	var low := func(ids: Array, pose: Array) -> float:
		var m_: float = 99.0
		for i: int in ids:
			m_ = minf(m_, skin.call(i, pose).y)
		return m_ - floor_y
	var worst := {"heel": 0.0, "ball": 0.0, "hips": 0.0, "gap": 9.0, "ball_move": 0.0}
	var hips0: float = 0.0
	var ball0 := Vector2.INF
	for f: int in range(f0 - 1, f1):
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var pose: Array = []
		for b: int in sk.get_bone_count():
			pose.append(sk.get_bone_global_pose(b))
		var hy: float = pose[sk.find_bone("Hips")].origin.y
		if f == f0 - 1:
			hips0 = hy
		var he: float = low.call(heel, pose)
		var ba: float = low.call(ball, pose)
		var ti: float = low.call(tip, pose)
		# ball centre on the floor plane (does the pivot point stay put?)
		var bc := Vector2.ZERO
		for i: int in ball:
			var q: Vector3 = skin.call(i, pose)
			bc += Vector2(q.x, q.z)
		bc /= float(ball.size())
		if ball0 == Vector2.INF:
			ball0 = bc
		var segs: Dictionary = {}
		for s2: String in ["Right", "Left"]:
			var h_: Vector3 = pose[sk.find_bone(s2 + "UpperLeg")].origin
			var k_: Vector3 = pose[sk.find_bone(s2 + "LowerLeg")].origin
			segs[s2] = [[h_.lerp(k_, 0.35), k_, 0.07], [k_, pose[sk.find_bone(s2 + "Foot")].origin, 0.055]]
		var gap: float = 9.0
		for s1: Array in segs["Right"]:
			for s2_: Array in segs["Left"]:
				var pr: PackedVector3Array = Geometry3D.get_closest_points_between_segments(s1[0], s1[1], s2_[0], s2_[1])
				gap = minf(gap, (pr[0] - pr[1]).length() - s1[2] - s2_[2])
		var hip_over: float = Vector2(pose[sk.find_bone("Hips")].origin.x - bc.x, pose[sk.find_bone("Hips")].origin.z - bc.y).length()
		worst["heel"] = maxf(worst["heel"], he)
		worst["ball"] = maxf(worst["ball"], ba)
		worst["hips"] = maxf(worst["hips"], hy - hips0)
		worst["gap"] = minf(worst["gap"], gap)
		worst["ball_move"] = maxf(worst["ball_move"], (bc - ball0).length())
		print("FM f%2d heel %+.3f ball %+.3f tip %+.3f  pelvis %.3f (%+.3f)  pelvis-over-ball %.3f  legs gap %+.3f  ball moved %.3f  ball xz %+.3f %+.3f hips xz %+.3f %+.3f" % [f + 1, he, ba, ti, hy, hy - hips0, hip_over, gap, (bc - ball0).length(), bc.x, bc.y, pose[sk.find_bone("Hips")].origin.x, pose[sk.find_bone("Hips")].origin.z])
	print("FOOTMESH f%d-f%d %s: heel at most %.3f m (need <= 0.03), ball at most %.3f m (need <= 0.005), pelvis rise at most %+.3f m (need <= 0.01), least leg gap %.3f m (need >= 0.10), ball slid %.3f m" % [f0, f1, sd, worst["heel"], worst["ball"], worst["hips"], worst["gap"], worst["ball_move"]])
	quit()

class_name StrikeTrail
extends MeshInstance3D
## A short fading ribbon behind a fast-moving fist or foot (D-141, owner:
## "on fast strikes add 1-2 smear or motion-trail frames on the striking limb
## so it reads on a phone screen").
##
## Presentation only: the simulation never reads it. FighterView feeds it the
## limb's world position every rendered frame while a strike is coming out;
## the ribbon is drawn only between samples that moved fast, so a guard hand
## that drifts leaves nothing. Old samples fade out by age, so a trail also
## dies away during hit-stop. One ImmediateMesh of at most MAX_POINTS * 2
## vertices per limb: cheap enough for mid-range Android.

const MAX_POINTS: int = 8
## Seconds a sample stays visible.
const LIFE: float = 0.12
## Metres per second below which a stretch of the path is not drawn.
const MIN_SPEED: float = 4.0

var width: float = 0.16
var color: Color = Color(1.0, 0.72, 0.38)

var _points: Array[Vector3] = []
var _ages: Array[float] = []
var _speeds: Array[float] = []
var _mesh: ImmediateMesh = ImmediateMesh.new()
var _mat: StandardMaterial3D = StandardMaterial3D.new()
var _fire_mat: ShaderMaterial = null


func _ready() -> void:
	top_level = true                    # world-space points
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX       # additive vanished against the bright arenas
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = false
	material_override = _mat


## D-173f: a burning limb's trail is fire (the flame ribbon shader) instead of the plain smear.
func set_fire(on: bool) -> void:
	if on:
		if _fire_mat == null:
			_fire_mat = ShaderMaterial.new()
			_fire_mat.shader = preload("res://assets/vfx/fire/flame_ribbon.gdshader")
			_fire_mat.set_shader_parameter("noise_tex", FireFX.NOISE)
		material_override = _fire_mat
	else:
		material_override = _mat


## Adds this frame's limb position. [param active] false = only age the trail.
func feed(world_pos: Vector3, delta: float, active: bool) -> void:
	for i: int in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > LIFE:
		_points.pop_front()
		_ages.pop_front()
		_speeds.pop_front()
	if active and delta > 0.0:
		var spd: float = 0.0
		if not _points.is_empty():
			spd = _points.back().distance_to(world_pos) / delta
		if _points.is_empty() or _points.back().distance_squared_to(world_pos) > 1e-6:
			_points.append(world_pos)
			_ages.append(0.0)
			_speeds.append(spd)
	while _points.size() > MAX_POINTS:
		_points.pop_front()
		_ages.pop_front()
		_speeds.pop_front()
	_rebuild()


func clear() -> void:
	_points.clear()
	_ages.clear()
	_speeds.clear()
	_mesh.clear_surfaces()


func _rebuild() -> void:
	_mesh.clear_surfaces()
	if _points.size() < 2:
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var view: Vector3 = Vector3.BACK if cam == null else cam.global_transform.basis.z
	# D-174q (owner, v6: "a ribbon/trail with soft edges that thins out toward the end, not separate jagged
	# cards"): the ribbon is drawn only between fast samples, so it can break into runs. Each run is ONE smooth
	# strip: a Catmull-Rom curve through the samples, every sample shares its two vertices with both neighbouring
	# segments (each segment used to get its own side vector, which left saw-tooth notches where they met), and
	# it fades to nothing and thins to a point at the old end and at any end that stops short of the limb.
	var drawn: bool = false
	var i: int = 1
	while i < _points.size():
		if _speeds[i] < MIN_SPEED:
			i += 1
			continue
		var e: int = i
		while e + 1 < _points.size() and _speeds[e + 1] >= MIN_SPEED:
			e += 1
		if e - (i - 1) < 2:                 # a lone fast segment is a shard, not a trail
			i = e + 1
			continue
		if not drawn:
			_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			drawn = true
		_strip(i - 1, e, view)
		i = e + 1
	if drawn:
		_mesh.surface_end()


const SUBDIV: int = 4


## One run of samples [s, e] as a smooth strip (see _rebuild).
func _strip(s: int, e: int, view: Vector3) -> void:
	var pos: Array[Vector3] = []
	var life: Array[float] = []       # 1 at the newest sample, 0 at the oldest age
	var y: Array[float] = []          # 0 at the old end, 1 at the run's new end
	var limb_end: bool = e == _points.size() - 1
	var segs: int = e - s
	for k: int in range(s, e):
		var p0: Vector3 = _points[maxi(k - 1, s)]
		var p1: Vector3 = _points[k]
		var p2: Vector3 = _points[k + 1]
		var p3: Vector3 = _points[mini(k + 2, e)]
		var la: float = 1.0 - clampf(_ages[k] / LIFE, 0.0, 1.0)
		var lb: float = 1.0 - clampf(_ages[k + 1] / LIFE, 0.0, 1.0)
		for j: int in SUBDIV:
			var t: float = float(j) / float(SUBDIV)
			pos.append(_catmull(p0, p1, p2, p3, t))
			life.append(lerpf(la, lb, t))
			y.append((float(k - s) + t) / float(segs))
	pos.append(_points[e])
	life.append(1.0 - clampf(_ages[e] / LIFE, 0.0, 1.0))
	y.append(1.0)
	var n: int = pos.size()
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	var cols: Array[Color] = []
	var prev_side: Vector3 = Vector3.ZERO
	for k: int in n:
		var along: Vector3 = (pos[mini(k + 1, n - 1)] - pos[maxi(k - 1, 0)])
		var side: Vector3 = along.cross(view)
		side = side.normalized() if side.length_squared() > 1e-10 else (prev_side if prev_side != Vector3.ZERO else Vector3.UP)
		if prev_side != Vector3.ZERO and side.dot(prev_side) < 0.0:
			side = -side                    # never let the ribbon twist over (a bow-tie corner)
		prev_side = side
		# where the path doubles back (a hairpin), the strip would fold into a corner: fade it out there
		var d_in: Vector3 = pos[k] - pos[maxi(k - 1, 0)]
		var d_out: Vector3 = pos[mini(k + 1, n - 1)] - pos[k]
		var bend: float = 1.0
		if d_in.length_squared() > 1e-10 and d_out.length_squared() > 1e-10:
			bend = smoothstep(-0.1, 0.7, d_in.normalized().dot(d_out.normalized()))
		# thin to a point at the old end; also at a new end that is not the limb
		var shape: float = smoothstep(0.0, 0.5, y[k])
		# the new end also fades (short at the limb, which covers it; longer where the run stops short of it),
		# so no end of the ribbon is ever a straight cut
		shape *= smoothstep(0.0, 0.12 if limb_end else 0.25, 1.0 - y[k])
		var w: float = width * 0.5 * life[k] * (0.25 + 0.75 * shape)
		left.append(pos[k] - side * w)
		right.append(pos[k] + side * w)
		cols.append(Color(color.r, color.g, color.b, 0.75 * life[k] * shape * bend))
	for k: int in n - 1:
		var ya: float = y[k]
		var yb: float = y[k + 1]
		for q: Array in [[left[k], cols[k], Vector2(0, ya)], [right[k], cols[k], Vector2(1, ya)],
				[left[k + 1], cols[k + 1], Vector2(0, yb)], [right[k], cols[k], Vector2(1, ya)],
				[right[k + 1], cols[k + 1], Vector2(1, yb)], [left[k + 1], cols[k + 1], Vector2(0, yb)]]:
			_mesh.surface_set_color(q[1])
			_mesh.surface_set_uv(q[2])
			_mesh.surface_add_vertex(q[0])


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)

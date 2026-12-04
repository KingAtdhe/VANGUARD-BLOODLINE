class_name FireFX
extends RefCounted
## Fire effects. Presentation only.
##
## D-173f (owner, after two sprite attempts: "stop using sprite cards for the
## flames - build the fire as a shader"): every flame is drawn by
## assets/vfx/fire/flame_shader.gdshader on a small camera-facing quad. The
## quads hang on bone attachments (fists, forearms, shins, feet; the burning
## opponent's body), so fire exists only where it is attached to a limb. Two
## crossed noise layers make moving tongues with soft edges; colour runs from a
## white-yellow base through orange and deep red to clear tips. The only
## particles left are a few tiny embers rising off a burning limb. A source
## fades in and out (no pop), flares on impact and carries a flickering light.

const SHADER: Shader = preload("res://assets/vfx/fire/flame_shader.gdshader")
const COLUMN_SHADER: Shader = preload("res://assets/vfx/fire/flame_column.gdshader")
const BODY_FIRE_SHADER: Shader = preload("res://assets/vfx/fire/body_fire.gdshader")
const HAZE_SHADER: Shader = preload("res://assets/vfx/fire/heat_haze.gdshader")
const FLIPBOOK_SHADER: Shader = preload("res://assets/vfx/fire/flame_flipbook.gdshader")
## D-174l: 64 frames of a baked fluid-simulated flame (tools/vfx/gen_fire_flipbook.py)
const FIRE_ATLAS: Texture2D = preload("res://assets/vfx/fire/fire_flipbook.png")
const NOISE: Texture2D = preload("res://assets/vfx/fire/noise.png")
## D-174j: seamless, large soft blobs, full contrast (generated; the ring and the body fire)
const FLAME_NOISE: Texture2D = preload("res://assets/vfx/fire/flame_noise.png")
const EMBER: Texture2D = preload("res://assets/vfx/fire/ember.png")

static var _mat: ShaderMaterial = null
static var _ember_mat: StandardMaterial3D = null
static var _seed: float = 0.0
static var _body_card_mat: ShaderMaterial = null
static var _flip_mats: Dictionary = {}


## D-174l: the flipbook flame material, `push` metres behind what it is attached to (shared per push).
static func flipbook_material(push: float) -> ShaderMaterial:
	var key: int = int(round(push * 100.0))
	if not _flip_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FLIPBOOK_SHADER
		m.set_shader_parameter("atlas", FIRE_ATLAS)
		m.set_shader_parameter("depth_push", push)
		_flip_mats[key] = m
	return _flip_mats[key]


## D-174l (owner: "it needs to be a professional animation fire"): a living fire = many flipbook flames, each
## with its own start frame, speed, size, lean, rise and fade. [param size] = flame height (m; width half of
## it); the flames are emitted in world space, so they trail and rise as the source moves. Off (emitting false).
static func fire_emitter(amount: int, lifetime: float, size: float, extents: Vector3, speed: float,
		push: float = 0.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Flames"
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.5, size)
	q.center_offset = Vector3(0.0, size * 0.38, 0.0)       # the flame's base at the emission point
	q.material = flipbook_material(push)
	p.mesh = q
	p.amount = amount
	p.lifetime = lifetime
	p.lifetime_randomness = 0.35
	p.explosiveness = 0.0
	p.randomness = 1.0
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, speed * 0.6, 0.0)               # hot gas accelerates upward
	p.damping_min = 0.2
	p.damping_max = 0.6
	p.angle_min = -40.0
	p.angle_max = 40.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	var sc := Curve.new()                                    # grows as it catches, shrinks as it burns out
	sc.add_point(Vector2(0.0, 0.45))
	sc.add_point(Vector2(0.25, 1.0))
	sc.add_point(Vector2(1.0, 0.55))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, Color(1.0, 0.85, 0.7, 0.0))
	g.add_point(0.12, Color(1.0, 1.0, 1.0, 1.0))
	g.add_point(0.65, Color(1.0, 0.9, 0.85, 0.95))
	g.set_offset(g.get_point_count() - 1, 1.0)
	g.set_color(g.get_point_count() - 1, Color(0.75, 0.3, 0.2, 0.0))
	p.color_ramp = g
	p.anim_speed_min = 0.7                                   # loops of the flipbook over a life
	p.anim_speed_max = 1.1
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0
	return p


## D-174i (research: translucent, not additive - additive washes the reds and oranges out to white): the flame
## cards on a fully engulfed fighter (his body and limb fire through the ultimate) drawn blended in deep
## red-orange, so overlapping cards no longer burn white-hot.
static func body_card_material() -> ShaderMaterial:
	if _body_card_mat == null:
		_body_card_mat = ShaderMaterial.new()
		_body_card_mat.shader = COLUMN_SHADER
		_body_card_mat.set_shader_parameter("noise_tex", NOISE)
		_body_card_mat.set_shader_parameter("depth_push", 0.0)
		_body_card_mat.set_shader_parameter("opacity", 0.8)
		_body_card_mat.set_shader_parameter("speed", 1.6)
	return _body_card_mat


## D-174i: the fire drawn on a fighter's own mesh (an overlay pass; one material per fighter).
static func body_fire_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BODY_FIRE_SHADER
	m.set_shader_parameter("noise_tex", FLAME_NOISE)
	return m


## D-174i: every flame card of a fire source drawn with [param mat] (null = the normal additive flame).
static func set_material(source: Node, mat: Material) -> void:
	if source == null:
		return
	var use: Material = mat if mat != null else flame_material()
	for c: Node in source.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override != use:
			(c as MeshInstance3D).material_override = use


static func flame_material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("noise_tex", NOISE)
	return _mat


static func ember_material() -> StandardMaterial3D:
	if _ember_mat == null:
		_ember_mat = StandardMaterial3D.new()
		_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ember_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_ember_mat.albedo_texture = EMBER
		_ember_mat.vertex_color_use_as_albedo = true
		_ember_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_ember_mat.disable_receive_shadows = true
	return _ember_mat


## One shader flame: [param height] metres tall, its base at the node's origin.
static func flame(height: float, width: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Flame"
	var q := QuadMesh.new()
	q.size = Vector2(width if width > 0.0 else height * 0.75, height)
	q.center_offset = Vector3(0.0, height * 0.42, 0.0)     # the base sits a little below the origin, the body above
	mi.mesh = q
	mi.material_override = flame_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = height
	_seed += 0.618
	mi.set_instance_shader_parameter("seed", fmod(_seed, 7.0))
	mi.set_instance_shader_parameter("strength", 0.0)
	return mi


## D-173h: the power-up aura (owner's picture: he stands inside a tall column of fire): one wall of rising fire
## behind him (D-174j), glowing cracks in the floor, a heat haze, rising embers and a light. Works with
## [method set_burning] / [method flicker] / [method flare] like a fire source. Off.
static func aura() -> Node3D:
	var n := Node3D.new()
	n.name = "Aura"
	# D-174l (owner: "the fire still does not look alive ... it needs to be a professional animation fire"): the
	# column is a bed of big simulated flipbook flames rising behind him (each its own frame, speed, size, lean
	# and fade), replacing D-174j's single shader wall
	var col: CPUParticles3D = fire_emitter(30, 1.0, 1.5, Vector3(0.55, 0.05, 0.25), 1.1, 0.45)
	col.name = "Column"
	col.position = Vector3(0.0, 0.0, 0.3)               # centred on him (the aura node sits 0.3 m behind)
	n.add_child(col)
	var crown: CPUParticles3D = fire_emitter(14, 0.8, 1.1, Vector3(0.4, 0.15, 0.2), 1.4, 0.5)
	crown.name = "Crown"                                # smaller, faster flames licking higher
	crown.position = Vector3(0.0, 0.7, 0.3)
	n.add_child(crown)
	# D-174i: a subtle heat haze behind the column (hot air wobbling the arena behind him)
	var hz := MeshInstance3D.new()
	hz.name = "Haze"
	var hq := QuadMesh.new()
	hq.size = Vector2(2.4, 3.0)
	hq.center_offset = Vector3(0.0, 1.4, 0.0)
	hz.mesh = hq
	var hm := ShaderMaterial.new()
	hm.shader = HAZE_SHADER
	hm.set_shader_parameter("noise_tex", NOISE)
	hz.material_override = hm
	hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hz.extra_cull_margin = 3.0
	hz.set_instance_shader_parameter("strength", 0.0)
	n.add_child(hz)
	var fl := MeshInstance3D.new()
	fl.name = "FloorCracks"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.6, 2.6)
	fl.mesh = pm
	var cm := ShaderMaterial.new()
	cm.shader = preload("res://assets/vfx/fire/floor_cracks.gdshader")
	cm.set_shader_parameter("noise_tex", NOISE)
	fl.material_override = cm
	fl.position = Vector3(0.0, 0.01, 0.0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.set_instance_shader_parameter("strength", 0.0)
	n.add_child(fl)
	var e: CPUParticles3D = embers(40, 1.4, 0.6, 1.4)
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	e.emission_box_extents = Vector3(0.3, 0.9, 0.7)
	e.position = Vector3(0.0, 1.0, 0.0)
	n.add_child(e)
	var l := OmniLight3D.new()
	l.name = "Glow"
	l.light_color = Color(1.0, 0.3, 0.08)
	l.light_energy = 0.0
	l.omni_range = 2.6
	l.shadow_enabled = false
	l.position = Vector3(0.0, 1.1, 0.0)
	l.set_meta("base", 1.0)          # D-174g: was 2.6 - the orange light bleached him and the floor (cracks unseen)
	n.add_child(l)
	n.set_meta("on", false)
	n.set_meta("level", 0.0)
	n.set_meta("flare", 0.0)
	return n


## A few tiny glowing dots rising off a fire (the only fire particles). Off.
static func embers(amount: int, lifetime: float = 0.7, radius: float = 0.05, speed: float = 0.9) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Embers"
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	q.material = ember_material()
	p.mesh = q
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	p.randomness = 1.0
	p.lifetime_randomness = 0.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, 0.6, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	g.set_color(1, Color(0.7, 0.08, 0.0, 0.0))
	p.color_ramp = g
	return p


## A fire on a limb: two crossed shader flames (a tall one and a shorter one
## beside it), a few embers and, with [param glow] > 0, a warm light. Off until
## [method set_burning]; [method flicker] must run every frame (fade, flare,
## light). [param amount] sets the embers.
static func fire_source(size: float, amount: int, radius: float = 0.05, glow: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = "FireSource"
	var a: MeshInstance3D = flame(size)
	n.add_child(a)
	for k: int in 2:
		var b: MeshInstance3D = flame(size * (0.75 - 0.15 * k))
		b.name = "Flame%d" % (k + 2)
		b.position = Vector3(radius * (0.7 if k == 0 else -0.7), -size * 0.06, radius * 0.4 * (1 - 2 * k))
		n.add_child(b)
	n.add_child(embers(clampi(amount / 4, 2, 6), 0.7, radius))
	if glow > 0.0:
		var l := OmniLight3D.new()
		l.name = "Glow"
		l.light_color = Color(1.0, 0.45, 0.15)
		l.light_energy = 0.0
		l.omni_range = 1.1
		l.shadow_enabled = false
		l.set_meta("base", glow)
		n.add_child(l)
	n.set_meta("on", false)
	n.set_meta("level", 0.0)
	n.set_meta("flare", 0.0)
	return n


static func set_burning(source: Node, on: bool) -> void:
	if source == null:
		return
	source.set_meta("on", on)
	for c: Node in source.get_children():
		if c is CPUParticles3D:
			(c as CPUParticles3D).emitting = on
			# D-174l: when a fire goes out its last flames burn out faster (they stayed on the floor behind
			# him for over a second after the power-up)
			(c as CPUParticles3D).speed_scale = 1.0 if on else 2.2


## The flame jumps up on an impact (decays over ~0.25 s).
static func flare(source: Node, amount: float = 1.0) -> void:
	if source != null:
		source.set_meta("flare", maxf(float(source.get_meta("flare", 0.0)), amount))


## Every frame: fades the flames in/out (0.1 s in, 0.3 s out), decays the flare
## and flickers the light. [param dt] 0 = frozen (hit pause): nothing moves.
static func flicker(source: Node, t: float, dt: float = 1.0 / 60.0) -> void:
	if source == null:
		return
	var on: bool = source.get_meta("on", false)
	var level: float = source.get_meta("level", 0.0)
	level = move_toward(level, 1.0 if on else 0.0, dt * (10.0 if on else 3.3))
	var fl: float = maxf(0.0, float(source.get_meta("flare", 0.0)) - dt * 4.0)
	source.set_meta("level", level)
	source.set_meta("flare", fl)
	var st: float = level * (1.0 + 0.6 * fl)
	for c: Node in source.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = st > 0.001
			(c as MeshInstance3D).set_instance_shader_parameter("strength", st)
		elif c is OmniLight3D:
			var l := c as OmniLight3D
			var base: float = l.get_meta("base", 0.9)
			l.visible = st > 0.001
			l.light_energy = base * st * (0.78 + 0.14 * sin(t * 23.0 + base) + 0.08 * sin(t * 41.0))

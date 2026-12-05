class_name FighterView
extends Node3D
## Visual representation of one fighter. Reads FighterState, never writes it.
##
## With a FighterDefinition that has a model_scene (Milestone 7: the
## from-scratch roster models), the model is instanced under ModelRoot and animated by
## FighterAnimator from simulation state. Without one, the M1 placeholder
## capsule is shown (fist extension, lean).
## Both show: block shield, hit flash, hitstop shake, Origin Surge aura.

@export var body_color: Color = Color(0.8, 0.2, 0.2)
@export var label_text: String = "FIGHTER"
## Accent (Origin energy) colour for the model; P2 uses a different hue.
@export var accent_color: Color = Color(1.0, 0.08, 0.06)
## Model yaw toward the camera: 90° = pure profile. Slightly less reads better.
@export_range(60.0, 90.0) var profile_yaw_degrees: float = 78.0

## Hit flash (D-102: was 0.12 s at a fixed 0.65 white, which buried the hit
## effects; now a short flash that fades). D-173b (owner: "the victim turns
## fully white for several frames"): 2 frames, and only a white rim (the
## edges of the body facing away from the camera light up), never a whiteout.
const FLASH_SECONDS: float = 0.034
const RIM_SHADER: String = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform float strength = 1.0;
void fragment() {
	// D-174q: the rim from the surface's real geometry (screen-space derivatives of the view-space position): in
	// the Mobile renderer the overlay's NORMAL on his skinned mesh read ~edge-on everywhere, so the rim was ~1
	// over the whole body - a 2-frame full whiteout instead of a rim (D-173b: never a whiteout)
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float rim = pow(1.0 - clamp(abs(dot(n, normalize(-VERTEX))), 0.0, 1.0), 2.5);
	ALBEDO = vec3(1.0, 0.95, 0.85) * rim * strength;
}
"""
const HITSTOP_SHAKE: float = 0.03

@onready var _body_pivot: Node3D = %BodyPivot
@onready var _body: MeshInstance3D = %Body
@onready var _facing_marker: Node3D = %FacingMarker
@onready var _fist: Node3D = %Fist
@onready var _shield: Node3D = %Shield
@onready var _label: Label3D = %NameLabel
@onready var _model_root: Node3D = %ModelRoot
@onready var _aura: OmniLight3D = %SurgeAura

var animator: FighterAnimator = null
var model: Node3D = null
var skeleton: Skeleton3D = null
var _material: StandardMaterial3D
var _flash_material: ShaderMaterial
var _model_meshes: Array[MeshInstance3D] = []
var _accent_materials: Array[StandardMaterial3D] = []
var _shield_mat: ShaderMaterial = null
var _shield_hit: float = 0.0
var _shield_rest_y: float = 0.0
var _flash_left: float = 0.0
var _fist_rest: Vector3
## Fire (D-101): sources on the hands and feet (moves tagged fire_hands /
## fire_limbs) and on the body while burning (hit by a move tagged ignite).
## Made the first time they are needed.
var _limb_fire: Dictionary = {}       # bone name -> fire source
var _trails: Dictionary = {}          # bone name -> StrikeTrail (D-141)
var _probe: bool = OS.get_environment("FOOT_PROBE") != ""   # tools: print feet/hips heights during attacks
var _foot_lock: FootLockModifier3D = null    # D-145: planted feet stay put in the world
var _hit_react: HitReactModifier3D = null    # D-145: the struck part snaps away on the impact frame
var _burn_fire: Array[Node3D] = []
var _burn_left: float = 0.0
## Knockdown landing watch (D-102): after a knockdown or KO the hips are
## followed until they come down to the floor; that moment is reported once
## (consume_landing) so the scene can slam dust and debris there.
const LAND_HIPS_Y: float = 0.36
var _land_watch: float = 0.0
## Held in a throw: lean toward the thrower (0..1 eased) and its size in degrees.
var _held_lean: float = 0.0
## D-174u (owner, batch 2 v2: the rising kick's victim "head and upper body snap back plus one stagger step"): a hit
## with MoveData.heavy_reaction also tips the whole body back from the feet (RECOIL_DEG, snapping in over the first
## frames and easing out over RECOIL_S) on top of the heavy reaction clip; the bigger pushback makes the feet step.
var _recoil: float = 0.0
var _recoil_combo: int = -1
const RECOIL_DEG: float = 13.0
const RECOIL_S: float = 0.4
const HELD_LEAN_DEG: float = 15.0
var _land_strength: float = 1.0
var _landing: Vector3 = Vector3.INF
const HAND_BONES: Array[String] = ["LeftHand", "RightHand"]
const FOOT_BONES: Array[String] = ["LeftFoot", "RightFoot"]
## Where a burning body catches: bone, flame size (m), flames at once.
const BURN_BONES: Array = [["Hips", 0.36, 12], ["Chest", 0.38, 12], ["LeftUpperLeg", 0.28, 7], ["RightUpperLeg", 0.28, 7],
	["LeftUpperArm", 0.26, 6], ["RightUpperArm", 0.26, 6], ["LeftLowerLeg", 0.24, 5], ["RightLowerLeg", 0.24, 5]]


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = body_color
	_material.roughness = 0.7
	_body.material_override = _material
	_label.text = label_text
	_label.visible = not label_text.is_empty()
	_fist_rest = _fist.position
	_flash_material = ShaderMaterial.new()
	var rim := Shader.new()
	rim.code = RIM_SHADER
	_flash_material.shader = rim
	_aura.visible = false


## Instances the definition's model (if any). Call once after _ready.
## [param recolor_accent]: recolour the model's accent material to this
## view's accent_color (used to tell a mirror match apart); otherwise the
## fighter keeps its own Origin colour.
func setup(def: FighterDefinition, recolor_accent: bool = true) -> void:
	if def == null or def.model_scene == null:
		return
	if not recolor_accent:
		accent_color = def.accent_color
	model = def.model_scene.instantiate() as Node3D
	if def.profile_yaw_degrees > 0.0:
		profile_yaw_degrees = def.profile_yaw_degrees     # D-159: per-fighter turn toward the opponent
	ModelUtil.prepare(model)
	_model_root.add_child(model)
	for n: Node in model.find_children("*", "Skeleton3D", true, false):
		skeleton = n as Skeleton3D
	if skeleton != null and _foot_lock == null and OS.get_environment("NO_FOOT_LOCK") == "":   # the env switch: before/after measurements
		_foot_lock = FootLockModifier3D.new()
		_foot_lock.name = "FootLock"
		_foot_lock.ball_offsets = def.foot_ball_offsets          # D-161: the real ball of each foot
		skeleton.add_child(_foot_lock)
	if skeleton != null and _hit_react == null:
		_hit_react = HitReactModifier3D.new()
		_hit_react.name = "HitReact"
		skeleton.add_child(_hit_react)
		skeleton.move_child(_hit_react, 0)      # before the foot lock: modifiers run in child order
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		animator = FighterAnimator.new(ap, def)
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		_model_meshes.append(mi)
		mi.layers |= FIGHTER_LAYER          # lit by the fighter key/rim lights
		# Per-fighter accent: duplicate the Origin-energy material and recolour.
		for surf: int in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(surf) as StandardMaterial3D
			if mat != null and (mat.resource_name.contains("OriginRed") or mat.resource_name.ends_with("_Accent")):
				var m2 := mat.duplicate() as StandardMaterial3D
				if recolor_accent:
					m2.albedo_color = accent_color.darkened(0.25)
					m2.emission = accent_color
				mi.set_surface_override_material(surf, m2)
				_accent_materials.append(m2)
		# Painted (textured) fighters have no separate accent part: in a mirror
		# match P2 gets a light colour wash over the whole texture instead
		# (an alternate-colour costume). Their own look is otherwise untouched.
		if _accent_materials.is_empty() and recolor_accent:
			for surf: int in mi.mesh.get_surface_count():
				var tm := mi.get_active_material(surf) as StandardMaterial3D
				if tm != null and tm.albedo_texture != null and tm.resource_name.ends_with("_Body"):
					var t2 := tm.duplicate() as StandardMaterial3D
					t2.albedo_color = Color.WHITE.lerp(accent_color, 0.45)
					mi.set_surface_override_material(surf, t2)
					_accent_materials.append(t2)
	_make_energy_shield()
	_shield_rest_y = _shield.position.y
	# The capsule placeholder hides; the shield stays as a block indicator.
	_body.visible = false
	_fist.visible = false
	_aura.light_color = accent_color


## Swaps the placeholder block box for a curved energy shell (an arc of a
## cylinder wrapped in front of the fighter, so it reads from the side-on
## fight camera), tinted with this fighter's accent. Presentation only.
func _make_energy_shield() -> void:
	var mi := _shield as MeshInstance3D
	if mi == null:
		return
	const RADIUS: float = 0.62
	const HEIGHT: float = 1.9
	const SPAN: float = deg_to_rad(150.0)
	const SEG: int = 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in SEG:
		var a0: float = -SPAN * 0.5 + SPAN * k / SEG
		var a1: float = -SPAN * 0.5 + SPAN * (k + 1) / SEG
		var p0 := Vector3(cos(a0) * RADIUS, 0, sin(a0) * RADIUS)
		var p1 := Vector3(cos(a1) * RADIUS, 0, sin(a1) * RADIUS)
		var u0: float = float(k) / SEG
		var u1: float = float(k + 1) / SEG
		var quad: Array = [[p0, u0, 0.0], [p1, u1, 0.0], [p1 + Vector3.UP * HEIGHT, u1, 1.0],
			[p0, u0, 0.0], [p1 + Vector3.UP * HEIGHT, u1, 1.0], [p0 + Vector3.UP * HEIGHT, u0, 1.0]]
		for v: Array in quad:
			var pos: Vector3 = v[0]
			st.set_normal(Vector3(pos.x, 0, pos.z).normalized())
			st.set_uv(Vector2(v[1], 1.0 - v[2]))
			st.add_vertex(pos)
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fx/block_shield.gdshader")
	mat.set_shader_parameter("tint", accent_color)
	mi.material_override = mat
	mi.set_surface_override_material(0, null)
	# centred on the body, feet to head (FacingMarker sits at y 1.5)
	mi.position = Vector3(0.0, -1.5 + 0.05, 0.0)
	_shield_mat = mat


## Render layer that only fighters are on (in addition to layer 1).
const FIGHTER_LAYER: int = 1 << 1
var _key_light: OmniLight3D = null
var _rim_light: OmniLight3D = null
var _edge_lights: Array[OmniLight3D] = []
var _rim_base: float = 0.0


## D-174p (GraphicsQuality): the rim and edge lights a little stronger on Medium/High, so the fighters separate
## from the arena.
func apply_graphics_quality(l: int = GraphicsQuality.level()) -> void:
	if _rim_light != null:
		_rim_light.light_energy = _rim_base * GraphicsQuality.rim_scale(l)
		for e: OmniLight3D in _edge_lights:
			e.light_energy = _rim_base * 1.1 * GraphicsQuality.rim_scale(l)



## Key + rim light that follow this fighter and light only fighters
## (cull mask = FIGHTER_LAYER). Presentation only; values from ArenaConfig.
func set_fighter_lighting(key_color: Color, key_energy: float, rim_color: Color, rim_energy: float) -> void:
	if _key_light == null:
		_key_light = OmniLight3D.new()
		_key_light.name = "FighterKey"
		_key_light.position = Vector3(0.0, 1.7, 2.4)        # camera side, above head height
		_key_light.omni_range = 4.5
		_key_light.omni_attenuation = 0.8
		_key_light.light_specular = 0.35
		_key_light.light_cull_mask = FIGHTER_LAYER
		add_child(_key_light)
		_rim_light = OmniLight3D.new()
		_rim_light.name = "FighterRim"
		_rim_light.position = Vector3(0.0, 2.1, -1.6)       # behind, edges the silhouette
		_rim_light.omni_range = 3.6
		_rim_light.omni_attenuation = 1.2
		_rim_light.light_specular = 0.8
		_rim_light.light_cull_mask = FIGHTER_LAYER
		add_child(_rim_light)
		# D-107 (owner: "he looks far from a real 3D fighter"): two edge lights
		# behind and to each side, so the arms, shoulders and legs get a bright
		# outline and he separates from the arena like a fighting-game hero
		for side: float in [-1.0, 1.0]:
			var e := OmniLight3D.new()
			e.name = "FighterEdge%s" % ("L" if side < 0.0 else "R")
			e.position = Vector3(1.35 * side, 1.9, -0.9)
			e.omni_range = 3.0
			e.omni_attenuation = 1.0
			e.light_specular = 1.0
			e.light_cull_mask = FIGHTER_LAYER
			add_child(e)
			_edge_lights.append(e)
	_key_light.light_color = key_color
	_key_light.light_energy = key_energy
	_rim_light.light_color = rim_color
	_rim_light.light_energy = rim_energy
	_rim_base = rim_energy
	for e: OmniLight3D in _edge_lights:
		e.light_color = rim_color.lerp(Color.WHITE, 0.5)
		e.light_energy = rim_energy * 1.1


func has_model() -> bool:
	return model != null


## D-173: seconds into this fighter's super-freeze clip, or -1 (set by the
## combat scene before [method sync]).
var superfreeze_time: float = -1.0


## Places the view between two tick states. [param alpha] in 0..1.
## [param frozen] is true while global hitstop is running.
func sync(previous: FighterState, current: FighterState, alpha: float,
		frozen: bool, delta: float) -> void:
	if previous == null or current == null:
		return
	var x: float = lerpf(previous.position_x, current.position_x, alpha)
	var victim: bool = current.action == FighterState.Action.HITSTUN \
			or current.action == FighterState.Action.LAUNCHED \
			or current.action == FighterState.Action.BLOCKSTUN
	if frozen and victim:
		x += sin(Time.get_ticks_msec() * 0.09) * HITSTOP_SHAKE
	position.x = x
	# A launched fighter is drawn on its arc (presentation only).
	position.y = lerpf(previous.launch_height() + previous.height, current.launch_height() + current.height, alpha)
	_facing_marker.scale.x = float(current.facing)
	_shield.visible = current.is_blocking()
	# Low block: the shield drops to cover the legs.
	_shield.position.y = lerpf(_shield.position.y, _shield_rest_y - (0.45 if current.block_low else 0.0),
			minf(1.0, delta * 18.0))
	if _shield_mat != null:
		# flash when a blocked hit lands (block stun starts)
		if current.action == FighterState.Action.BLOCKSTUN and previous.action != FighterState.Action.BLOCKSTUN:
			_shield_hit = 1.0
		_shield_hit = maxf(0.0, _shield_hit - delta * 4.0)
		_shield_mat.set_shader_parameter("hit", _shield_hit)
	if model != null:
		# glTF models face +Z; turn to face the opponent (±X), slightly toward camera.
		var yaw_basis := Basis(Vector3.UP, deg_to_rad(profile_yaw_degrees) * float(current.facing))
		# Held in a throw (D-104): the whole body is pulled forward toward the
		# thrower, tipping from the feet, eased in and out.
		_held_lean = move_toward(_held_lean, 1.0 if current.held_by >= 0 else 0.0, delta * 7.0)
		var tip: float = -float(current.facing) * deg_to_rad(HELD_LEAN_DEG) * ease(_held_lean, -1.6)
		if current.action == FighterState.Action.HITSTUN and current.heavy_reaction and current.combo_hits != _recoil_combo:
			_recoil = 1.0
		_recoil_combo = current.combo_hits if current.action == FighterState.Action.HITSTUN else -1
		if not frozen:
			_recoil = maxf(0.0, _recoil - delta / RECOIL_S)
		tip += float(current.facing) * deg_to_rad(RECOIL_DEG) * sin(minf(1.0, (1.0 - _recoil) * 5.0) * PI * 0.5) * _recoil
		var sc: Vector3 = _model_root.scale
		_model_root.basis = (Basis(Vector3.BACK, tip) * yaw_basis).scaled(sc) if not is_zero_approx(tip) else yaw_basis.scaled(sc)
		if animator != null:
			if superfreeze_time >= 0.0 and current.move != null and current.move.superfreeze_animation != &"":
				animator.show_clip(current.move.superfreeze_animation, superfreeze_time)
			else:
				animator.update(current, alpha, frozen, delta)
	else:
		_update_capsule_pose(current)
	_update_surge(current, delta)
	_update_flash(delta)
	_update_fire(current, delta)
	_update_trails(current, delta if not frozen else 0.0, delta)
	_update_foot_lock(current)
	_update_landing(delta)
	if _probe and skeleton != null and current.action == FighterState.Action.ATTACK and current.move != null:
		var lf: int = skeleton.find_bone("LeftFoot")
		var rf: int = skeleton.find_bone("RightFoot")
		var hp: int = skeleton.find_bone("Hips")
		var rh: int = skeleton.find_bone("RightHand")
		var hd: int = skeleton.find_bone("Head")
		print("PROBE hand %.2f,%.2f head %.2f" % [(skeleton.global_transform * skeleton.get_bone_global_pose(rh)).origin.x,
			(skeleton.global_transform * skeleton.get_bone_global_pose(rh)).origin.y, (skeleton.global_transform * skeleton.get_bone_global_pose(hd)).origin.y])
		print("PROBE %s f%d L %.3f R %.3f hips %.3f lock %s root_y %.3f" % [current.move.id, current.move_frame,
			(skeleton.global_transform * skeleton.get_bone_global_pose(lf)).origin.y,
			(skeleton.global_transform * skeleton.get_bone_global_pose(rf)).origin.y,
			(skeleton.global_transform * skeleton.get_bone_global_pose(hp)).origin.y,
			str(_foot_lock.lock_enabled if _foot_lock != null else false), global_position.y])


func flash() -> void:
	_flash_left = FLASH_SECONDS


## D-145: the impact recoil of a landed hit. [param damage] scales it (a jab
## ~0.3, a heavy ~0.6, the ultimate's finisher 1); [param height] is the hit's
## height above this fighter's floor in metres.
func impact(damage: int, height: float, counter: bool = false) -> void:
	if _hit_react == null:
		return
	var strength: float = clampf(0.18 + float(damage) / 160.0, 0.0, 1.0) * (1.35 if counter else 1.0)
	_hit_react.impact(strength, height)


func _update_capsule_pose(s: FighterState) -> void:
	# Fist reach follows the attack phase.
	var reach: float = 0.0
	var height: float = _fist_rest.y
	if s.action == FighterState.Action.ATTACK and s.move != null and not s.move.activates_surge:
		var m: MoveData = s.move
		var target: float = m.hitbox_center.x - 0.05
		if s.move_frame < m.startup_frames:
			reach = target * 0.35 * float(s.move_frame) / m.startup_frames
		elif m.is_active_frame(s.move_frame):
			reach = target
		else:
			var into_recovery: float = float(s.move_frame - (m.startup_frames + m.active_frames - 1))
			reach = target * (1.0 - into_recovery / maxf(1.0, m.recovery_frames))
		height = m.hitbox_center.y - _facing_marker.position.y
	_fist.position = Vector3(_fist_rest.x + reach, height, _fist_rest.z)
	var lean: float = 0.0
	match s.action:
		FighterState.Action.HITSTUN:
			lean = 0.3
		FighterState.Action.BLOCKSTUN:
			lean = 0.12
		FighterState.Action.KO, FighterState.Action.KNOCKDOWN:
			lean = PI * 0.5
		FighterState.Action.WAKEUP:
			lean = PI * 0.25
	_body_pivot.rotation.z = lean * float(s.facing)


func _update_surge(s: FighterState, _delta: float) -> void:
	var on: bool = s.in_surge() or (s.action == FighterState.Action.ATTACK and s.move != null and s.move.activates_surge)
	_aura.visible = on
	if on:
		_aura.light_energy = 1.6 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
	for m: StandardMaterial3D in _accent_materials:
		m.emission_energy_multiplier = 4.0 if on else 1.0


func _update_flash(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	var flashing: bool = _flash_left > 0.0
	_material.albedo_color = body_color.lerp(Color.WHITE, 0.8) if flashing else body_color
	if flashing:
		_flash_material.set_shader_parameter("strength", 0.6 + 0.6 * _flash_left / FLASH_SECONDS)
	# D-174i: between flashes an engulfed fighter wears the body fire as his overlay pass
	var fire_overlay: Material = _body_fire_mat if _engulf > 0.001 else null
	for mi: MeshInstance3D in _model_meshes:
		mi.material_overlay = _flash_material if flashing else fire_overlay


# --- fire (D-101) ---------------------------------------------------------------

## Sets the body burning for [param seconds] (a later, longer ignite extends it).
func ignite(seconds: float, scale: float = 1.0) -> void:
	if skeleton == null:
		return
	if _burn_fire.is_empty():
		for spec: Array in BURN_BONES:
			var src: Node3D = _attach_fire(spec[0], spec[1], spec[2], 0.11, Vector3.ZERO, 0.6 if spec[0] == "Chest" else 0.0)   # D-174g: chest light 1.2 -> 0.6
			if src != null:
				_burn_fire.append(src)
	_burn_left = maxf(_burn_left, seconds)
	for src: Node3D in _burn_fire:
		var k: float = scale
		if scale > 1.0:
			# D-174g (owner: "fire bursting up the arms and legs"; the big hip/chest flames bleached his body):
			# in the power-up the torso burns smaller and the limbs bigger, so he stays readable in the fire
			var bone: String = (src.get_parent() as BoneAttachment3D).bone_name if src.get_parent() is BoneAttachment3D else ""
			k = scale * (0.6 if bone == "Hips" or bone == "Chest" else 1.25)
		src.scale = Vector3.ONE * k              # D-173g: the power-up's whole-body fire burns bigger
		FireFX.set_burning(src, true)


## D-173c: world position of a striking point, "Bone" or "Bone@metres along
## the bone past its joint" (Vector3.INF when the model has no such bone).
func strike_point(spec: String) -> Vector3:
	if skeleton == null:
		return Vector3.INF
	var parts: PackedStringArray = spec.split("@")
	var idx: int = skeleton.find_bone(parts[0])
	if idx < 0:
		return Vector3.INF
	var t: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(idx)
	var off: float = float(parts[1]) if parts.size() > 1 else 0.0
	return t * Vector3(0.0, off, 0.0)


## D-173b: world positions along the arms and legs (shoulder to fist, hip to
## foot), where the ultimate's power-up bursts into flame.
func limb_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if skeleton == null:
		return pts
	# forearms, fists, shins and feet only: nothing near the face (owner, D-173c)
	for bone: String in ["LeftLowerArm", "LeftHand", "RightLowerArm", "RightHand",
			"LeftLowerLeg", "LeftFoot", "RightLowerLeg", "RightFoot"]:
		var idx: int = skeleton.find_bone(bone)
		if idx >= 0:
			pts.append(skeleton.global_transform * skeleton.get_bone_global_pose(idx).origin)
	return pts


func is_burning() -> bool:
	return _burn_left > 0.0


func _near_face(bone: String) -> bool:
	var hi: int = skeleton.find_bone("Head")
	var bi: int = skeleton.find_bone(bone.replace("LowerArm", "Hand"))   # a forearm goes out with its fist
	if hi < 0 or bi < 0:
		return false
	var head: Vector3 = skeleton.get_bone_global_pose(hi).origin
	var b: Vector3 = skeleton.get_bone_global_pose(bi).origin
	b = b + skeleton.get_bone_global_pose(bi).basis.y.normalized() * 0.06
	return b.distance_to(head + Vector3(0.0, 0.05, 0.0)) < 0.38


## D-173h: the power-up aura on or off (it fades in and out).
var _aura_src: Node3D = null
## D-174i: the ultimate's whole-body fire (0..1), burning from the ignite until the ultimate is over.
var _engulf_on: bool = false
## D-174l/n: the ultimate's limb flames - [bone, flames alive at once, flame height m, half the emitting length
## along the bone m]. D-174n (owner, batch 1 v5: "fire must be ON the limbs only: fists, forearms, shins, feet. Max
## flame height ~1/4 of his body height"): fists, forearms, shins and feet only, every flame riding its limb (local
## coordinates: nothing is left burning on the floor), heights 0.26-0.32 m (x up to 1.25 random = <= 0.4 m)
## D-174q (owner, v6: "make the cards smaller and use more of them ... so no single card's shape is
## recognisable"): ~0.75x the height, ~1.6x the count (on screen still well under her 500-particle limit: ~100)
const ENGULF_BONES: Array = [["LeftLowerArm", 14, 0.21, 0.1], ["RightLowerArm", 14, 0.21, 0.1],
	["LeftHand", 18, 0.27, 0.03], ["RightHand", 18, 0.27, 0.03], ["LeftLowerLeg", 11, 0.21, 0.13],
	["RightLowerLeg", 11, 0.21, 0.13], ["LeftFoot", 7, 0.2, 0.04], ["RightFoot", 7, 0.2, 0.04]]
## D-174n: the whole-mesh flame overlay (D-174i) put fire on his torso; off (the warm light still lights him)
const BODY_FIRE_OVERLAY: bool = false
var _engulf_flames: Array[CPUParticles3D] = []
var _engulf_flare: float = 0.0
var _engulf: float = 0.0
var _body_fire_mat: ShaderMaterial = null


## D-174i (owner: "let the fire fully engulf his body and it should only wear out after the ultimate is
## done"): on = fire drawn on his whole mesh (not the face), his body and limb flame cards kept burning in the
## translucent red-orange material; off = it all burns out over ~0.5 s.
func set_engulf(on: bool) -> void:
	if on and BODY_FIRE_OVERLAY and _body_fire_mat == null:
		_body_fire_mat = FireFX.body_fire_material()
	if on and _engulf_flames.is_empty() and skeleton != null:
		for spec: Array in ENGULF_BONES:
			var idx: int = skeleton.find_bone(spec[0])
			if idx < 0:
				continue
			var att := BoneAttachment3D.new()
			att.name = "Engulf_%s" % spec[0]
			att.bone_name = spec[0]
			skeleton.add_child(att)
			var em: CPUParticles3D = FireFX.fire_emitter(spec[1], 0.45, spec[2], Vector3(0.05, spec[3], 0.05), 0.6)
			em.position = Vector3(0.0, spec[3], 0.0)        # along the bone, which points along its +Y
			em.local_coords = true                          # rides the limb (D-174n: no flames left on the floor)
			em.angle_min = -180.0                           # every flame its own turn: no two read as the same card
			em.angle_max = 180.0
			(em.mesh as QuadMesh).size = Vector2(spec[2] * 0.62, spec[2])
			# D-174q (owner, v6: "not separate jagged cards"): the fist/foot trail is the soft flame ribbon
			# (StrikeTrail, set to fire while he burns), no card trail
			att.add_child(em)
			_engulf_flames.append(em)
	_engulf_on = on
	# (D-174j: the body fire is the mesh overlay alone; its strength follows _engulf_on in _update_fire)


func set_aura(on: bool, behind: float = 0.0) -> void:
	if _aura_src == null:
		if not on:
			return
		_aura_src = FireFX.aura()
		add_child(_aura_src)
	if on:
		_aura_src.position = Vector3(behind, 0.0, -0.3)   # the column burns around and behind him
	FireFX.set_burning(_aura_src, on)


## D-173f: the limb fire flares up on an impact (timed with the hit pause).
func flare_fire(amount: float = 1.0) -> void:
	_engulf_flare = maxf(_engulf_flare, minf(1.0, amount))
	for src: Node3D in _limb_fire.values():
		FireFX.flare(src, amount)
	for src: Node3D in _burn_fire:
		FireFX.flare(src, amount)


func _update_fire(s: FighterState, delta: float) -> void:
	if skeleton == null:
		return
	var hands: bool = false
	var feet: bool = false
	if s.action == FighterState.Action.ATTACK and s.move != null:
		feet = s.move.tags.has("fire_limbs")
		hands = feet or s.move.tags.has("fire_hands")
		# D-173d (owner's brief M14): "fire_charge" - the fire gathers in the hands through the wind-up and
		# leaves with the projectile on the release frame (it fades out of the palms)
		if s.move.tags.has("fire_charge"):
			hands = s.move_frame < s.move.startup_frames
	# fists and forearms, shins and feet; the light on the fists and feet
	for bone: String in HAND_BONES + FOOT_BONES + ["LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg"]:
		var arm: bool = bone.ends_with("Hand") or bone.ends_with("LowerArm")
		var want: bool = hands if arm else feet
		if want and not _limb_fire.has(bone):
			var tip: bool = HAND_BONES.has(bone) or FOOT_BONES.has(bone)
			_limb_fire[bone] = _attach_fire(bone, (0.26 if arm else 0.28) if tip else 0.18, 12 if tip else 8, 0.045,
					Vector3(0.0, 0.06 if tip else 0.14, 0.0), 0.5 if tip else 0.0)
		# D-173f (owner: "fire away from the face"): a burning fist or forearm held up at the face (the guard)
		# goes out until it leaves the face again
		if want and arm and _near_face(bone):
			want = false
		if _limb_fire.has(bone):
			FireFX.set_burning(_limb_fire[bone], want)
	var tnow: float = Time.get_ticks_msec() / 1000.0
	# D-174g: while the power-up column burns, the fists, forearms, shins and feet burn bigger (the fire bursts
	# up the arms and legs); back to normal size for every other fire move
	var limb_k: float = 1.6 if _engulf_on or (_aura_src != null and bool(_aura_src.get_meta("on", false))) else 1.0
	_engulf = move_toward(_engulf, 1.0 if _engulf_on else 0.0, delta * (4.0 if _engulf_on else 2.0))
	if _body_fire_mat != null:
		# D-174l: the mesh fire is now the heat glow under the flipbook flames (they carry the flames)
		_body_fire_mat.set_shader_parameter("strength", _engulf * 0.55)
	_engulf_flare = maxf(0.0, _engulf_flare - delta * 3.0)
	if not _engulf_flames.is_empty():
		var face: Vector3 = Vector3.INF
		var hi2: int = skeleton.find_bone("Head")
		if hi2 >= 0:
			face = (skeleton.global_transform * skeleton.get_bone_global_pose(hi2)).origin
		for em: CPUParticles3D in _engulf_flames:
			var on_: bool = _engulf_on
			if on_ and face != Vector3.INF:
				# nothing at the face: a flame (<= 0.4 m tall, rising) that would reach it is hidden - the emitter
				# within 0.22 m sideways of the face and below or beside it. D-174n: the old 0.4 m radius hid the
				# whole punching arm (a punch reaches ~0.5 m out) - the fists never burned on the punches
				# D-174q: 0.28 m - at 0.22 the guard fist's flames still licked his cheek (rec12, side camera)
				var d: Vector3 = em.global_position - face
				if Vector2(d.x, d.z).length() < 0.28 and d.y > -0.5 and d.y < 0.15:
					on_ = false
			# D-174n (owner: "the punching fist must clearly burn"): in the guard the fists sit at the chin, so their
			# flames were switched off there and restarted from nothing on every punch (still tiny at contact).
			# Now every limb keeps burning while engulfed and is only HIDDEN at the face: it shows at full size
			# the moment it leaves. Nothing burns at the face either way.
			var near: bool = _engulf_on and not on_
			if em.emitting != _engulf_on:
				em.emitting = _engulf_on
			em.visible = not near
			# on an impact the limb flames flare up (decays with the hit pause)
			em.scale = Vector3.ONE * (1.0 + 0.5 * _engulf_flare)
		var hi: int = skeleton.find_bone("Head")
		if hi >= 0 and _body_fire_mat != null:
			# the face: a little in front of and above the head joint (which sits at the brow from the front)
			var ht: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(hi)
			_body_fire_mat.set_shader_parameter("head_pos", ht.origin + Vector3(0.0, 0.03, 0.0))
	# D-174j (owner: "the flames look like separate images ... they should not be separate"): while engulfed the
	# separate flame cards on his limbs and body go out - the fire drawn on his own mesh is his body fire, one
	# continuous fire; outside the ultimate the cards work as before
	for src: Node3D in _limb_fire.values():
		src.scale = Vector3.ONE * limb_k
		if _engulf_on:
			FireFX.set_burning(src, false)
		FireFX.flicker(src, tnow, delta)
	if _engulf_on:
		for src: Node3D in _burn_fire:
			FireFX.set_burning(src, false)
	for src: Node3D in _burn_fire:
		FireFX.flicker(src, tnow, delta)
	if _aura_src != null:
		FireFX.flicker(_aura_src, tnow, delta)
	if _burn_left > 0.0:
		_burn_left -= delta
		if _burn_left <= 0.0:
			for src: Node3D in _burn_fire:
				FireFX.set_burning(src, false)      # the flames fade out


func _attach_fire(bone: String, size: float, amount: int, radius: float, offset: Vector3, glow: float = 0.0) -> Node3D:
	var idx: int = skeleton.find_bone(bone)
	if idx < 0:
		return null
	var att := BoneAttachment3D.new()
	att.name = "Fire_%s" % bone
	att.bone_name = bone
	skeleton.add_child(att)
	var src: Node3D = FireFX.fire_source(size, amount, radius, glow)
	src.position = offset
	att.add_child(src)
	return src


# --- planted feet (D-145) -----------------------------------------------------

## Feet lock to the floor only while he stands on it: not in the air, not
## lying down, not while a throw holds him.
func _update_foot_lock(s: FighterState) -> void:
	if _foot_lock == null:
		return
	var grounded: bool = s.height <= 0.001 and s.launch_height() <= 0.001 and s.held_by < 0
	match s.action:
		FighterState.Action.JUMP, FighterState.Action.LAUNCHED, FighterState.Action.KNOCKDOWN, \
				FighterState.Action.KO, FighterState.Action.WAKEUP:
			grounded = false
	if s.action == FighterState.Action.ATTACK and s.move != null and s.move.clip_air_frames.y > 0 \
			and s.move_frame >= s.move.clip_air_frames.x and s.move_frame <= s.move.clip_air_frames.y:
		grounded = false                            # D-174t: the clip's own hop (the uppercut)
	_foot_lock.lock_enabled = grounded
	_foot_lock.floor_y = global_position.y - position.y
	# D-149: on the move (walk, stance) a foot the blend drags fast along the floor is
	# lifted into a step; inside an attack the clip's own fast foot (the sweep) is the strike
	_foot_lock.lift_fast_feet = s.action != FighterState.Action.ATTACK


# --- strike trails (D-141) ----------------------------------------------------

## A fading ribbon behind whichever fist or foot moves fast while a strike
## comes out: from a few frames before the first active frame to just after
## the last. During hit-stop nothing is added (the trail fades by age).
func _update_trails(s: FighterState, step: float, delta: float) -> void:
	if skeleton == null:
		return
	var striking: bool = s.action == FighterState.Action.ATTACK and s.move != null \
			and s.move_frame >= s.move.startup_frames - 4 \
			and s.move_frame <= s.move.startup_frames + s.move.active_frames + 1
	for bone: String in HAND_BONES + FOOT_BONES:
		var trail: StrikeTrail = _trails.get(bone)
		if trail == null:
			if not striking:
				continue
			trail = StrikeTrail.new()
			trail.name = "Trail_%s" % bone
			if FOOT_BONES.has(bone):
				trail.width = 0.22
			add_child(trail)
			_trails[bone] = trail
		var idx: int = skeleton.find_bone(bone)
		if idx < 0:
			continue
		var reach: float = 0.07 if HAND_BONES.has(bone) else 0.12        # the fist / the ball of the foot, past the joint
		trail.set_fire(_engulf_on or (_limb_fire.has(bone) and bool(_limb_fire[bone].get_meta("on", false))))
		var t: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(idx)
		# in hit-stop (step 0) nothing is added and the trail fades by age
		trail.feed(t * Vector3(0.0, reach, 0.0), delta, striking and step > 0.0)


# --- knockdown landing (D-102) ------------------------------------------------

## Watch for the body reaching the floor within [param seconds].
func watch_landing(seconds: float, strength: float) -> void:
	_land_watch = maxf(_land_watch, seconds)
	_land_strength = maxf(_land_strength if _land_watch > 0.0 else 0.0, strength)


## Where the body hit the floor since the last call (x, floor, z), or
## Vector3.INF; and how hard (landing_strength).
func consume_landing() -> Vector3:
	var p: Vector3 = _landing
	_landing = Vector3.INF
	return p


func landing_strength() -> float:
	return _land_strength


func _update_landing(delta: float) -> void:
	if _land_watch <= 0.0 or skeleton == null:
		return
	_land_watch -= delta
	var hips: int = skeleton.find_bone("Hips")
	if hips < 0:
		return
	var p: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(hips)).origin
	if p.y < LAND_HIPS_Y:
		_landing = Vector3(p.x, 0.0, p.z)
		_land_watch = 0.0

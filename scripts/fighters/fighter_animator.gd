class_name FighterAnimator
extends RefCounted
## Chooses and positions the fighter's animation from SIMULATION state.
##
## The simulation is the only combat clock (spec §9.3: "do not use animation
## playback position as the only authoritative combat timer"):
##   - attacks are SEEKED to their move frame (frame N == tick N of the
##     move), so the striking limb is exactly where the hitbox is on its
##     active frames, and hitstop freezes the pose;
##   - reactions (hit, block, knockdown, get-up) play from the moment the
##     state is entered and are frozen during hitstop;
##   - idle/walk loop on render time.
## Short cross-fades smooth state changes; attack poses are fully reached
## before their first active frame (blend < startup).

const BLEND_DEFAULT: float = 0.12
const BLEND_ATTACK: float = 0.04
const BLEND_REACTION: float = 0.03
## Going down into a crouch and standing up again take longer than other
## changes of pose: at the default blend he dropped half a metre in 5 frames.
const BLEND_CROUCH: float = 0.15
## A move ending into the stance (D-157, owner: "blend from move to idle must
## be at least 8 frames"): 0.15 s = 9 frames at 60 fps. The default 0.12 s was
## 7.2 frames and read as a small snap after the big kicks.
const BLEND_RECOVER: float = 0.15
## After the crouch input lets go the crouch stays on screen this long before
## he stands (the simulation is not affected). An input that flickers between
## down and neutral, or down and walking, would otherwise blend him up and
## down every few frames, which looks like shaking (D-094).
const CROUCH_LINGER: float = 0.1
## Initial hitstun at or above this uses the heavy hit reaction.
const HEAVY_HITSTUN: int = 20
## Frame of the knockdown clip on which the back reaches the floor (D-135/136).
const KNOCKDOWN_LAND_FRAME: float = 25.0
## The jump clip is authored on these tick counts (take-off, air, landing);
## a fighter whose jump is timed differently has each part stretched to fit.
const JUMP_CLIP_PREJUMP: int = 4
const JUMP_CLIP_AIR: int = 38
const JUMP_CLIP_LANDING: int = 4

var player: AnimationPlayer
var def: FighterDefinition
var current: StringName = &""
var _time: float = 0.0
var _last_action: int = -1
var _last_attack_key: String = ""
var _heavy_hit: bool = false
var _last_combo: int = 0
var _override: StringName = &""
var _zone_anim: StringName = &""
var _crouch_linger: float = 0.0
var _wakeups: int = 0


func _init(anim_player: AnimationPlayer, definition: FighterDefinition) -> void:
	player = anim_player
	def = definition
	for a: StringName in [def.anim_idle, def.anim_walk_forward, def.anim_walk_backward, def.anim_crouch]:
		var anim_name: StringName = def.resolve_anim(a)
		if player.has_animation(anim_name):
			player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR


## Match-end pose (victory/defeat) overrides state-driven choice; &"" clears.
func set_override(anim_name: StringName) -> void:
	_override = anim_name


## D-173: shows [param anim_name] at [param t] seconds (the ultimate's power-up
## during the super freeze), whatever the fighter's state.
func show_clip(anim_name: StringName, t: float) -> void:
	_show(anim_name, BLEND_ATTACK, t, false)


## Called once per render frame. [param alpha] = tick interpolation.
func update(s: FighterState, alpha: float, frozen: bool, delta: float) -> void:
	var dt: float = 0.0 if frozen else delta
	if _override != &"":
		_show(_override, BLEND_DEFAULT, _advance_if_same(_override, dt), false)
		return
	match s.action:
		FighterState.Action.ATTACK:
			if s.move == null:
				return
			var key: String = "%s:%d" % [s.move.id, s.chain.size()]
			var t: float = (s.move_frame - 1 + (0.0 if frozen else alpha)) / CombatConstants.TICK_RATE
			_show(s.move.animation, BLEND_ATTACK if key != _last_attack_key else 0.0, t, false)
			_last_attack_key = key
		FighterState.Action.HITSTUN:
			# Each new hit of a combo restarts the reaction.
			var new_hit: bool = _last_action != s.action or s.combo_hits != _last_combo
			if new_hit:
				_heavy_hit = s.stun_remaining >= HEAVY_HITSTUN or s.heavy_reaction
			var anim: StringName = def.anim_hit_heavy if _heavy_hit else def.anim_hit_light
			# Body and leg hits have their own reaction where the model has one.
			if new_hit:
				_zone_anim = &""
				if s.heavy_reaction:
					pass                                    # D-174t: the heavy reaction wins (snap back, stagger step)
				elif s.hit_zone == FighterState.HitZone.BODY and _has(def.anim_hit_body):
					_zone_anim = def.anim_hit_body
				elif s.hit_zone == FighterState.HitZone.LEGS and _has(def.anim_hit_low):
					_zone_anim = def.anim_hit_low
			if _zone_anim != &"":
				anim = _zone_anim
			_show(anim, BLEND_REACTION, 0.0 if new_hit else _entered_time(s, anim, dt), false)
		FighterState.Action.BLOCK, FighterState.Action.BLOCKSTUN:
			var block_anim: StringName = def.anim_block_low \
					if (s.block_low and def.anim_block_low != &"") else def.anim_block
			_show(block_anim, BLEND_REACTION, _entered_time(s, block_anim, dt), false)
		FighterState.Action.LAUNCHED:
			# Reeling in the air; each new hit restarts the reaction.
			var air_hit: bool = _last_action != s.action or s.combo_hits != _last_combo
			# D-141: the fighter's own launch reaction (thrown back, legs up) when it has one
			var air_anim: StringName = def.anim_launched if _has(def.anim_launched) else def.anim_hit_heavy
			_show(air_anim, BLEND_REACTION, 0.0 if air_hit else _entered_time(s, air_anim, dt), false)
		FighterState.Action.KNOCKDOWN, FighterState.Action.KO:
			# D-141: coming down from a launch he is already falling: the knockdown
			# clip is entered at its touch-down frame instead of replaying the stagger
			# and the fall from standing (a pop from the air back to the guard)
			var kd_t: float = _entered_time(s, def.anim_knockdown, dt)
			if _last_action == FighterState.Action.LAUNCHED and kd_t == 0.0 and _has(def.anim_launched):
				kd_t = KNOCKDOWN_LAND_FRAME / CombatConstants.TICK_RATE
			var kd_anim: StringName = def.anim_knockdown
			if s.crumple and _last_action != FighterState.Action.LAUNCHED and _has(def.anim_crumple):
				kd_anim = def.anim_crumple          # D-173b: driven down, not thrown back
				kd_t = _entered_time(s, kd_anim, dt)
			_show(kd_anim, BLEND_ATTACK if _last_action == FighterState.Action.LAUNCHED else BLEND_REACTION, kd_t, false)
		FighterState.Action.WAKEUP:
			# D-141: every other wake-up is the kip-up when the fighter has one
			# (presentation only; the wake-up timing is the simulation's)
			if _last_action != s.action:
				_wakeups += 1
			var up_anim: StringName = def.anim_getup_alt if (_wakeups % 2 == 0 and _has(def.anim_getup_alt)) else def.anim_getup
			_show(up_anim, BLEND_DEFAULT, _entered_time(s, up_anim, dt), false)
		FighterState.Action.DASH:
			# Seeked from the simulation like an attack: frame N of the dash = tick N.
			var dash_anim: StringName = def.anim_dash_forward if s.dash_forward else def.anim_dash_back
			if _has(dash_anim):
				var dash_t: float = (s.dash_frame - 1 + (0.0 if frozen else alpha)) / CombatConstants.TICK_RATE
				_show(dash_anim, BLEND_ATTACK, dash_t, false)
			else:
				var fallback: StringName = def.anim_walk_forward if s.dash_forward else def.anim_walk_backward
				_show(fallback, BLEND_DEFAULT, _advance_if_same(fallback, dt * 2.0), true)
		FighterState.Action.JUMP:
			# Seeked from the simulation: the clip's take-off, air and landing
			# parts are mapped onto this fighter's own jump timing.
			if _has(def.anim_jump):
				_show(def.anim_jump, BLEND_ATTACK, _jump_clip_time(s, 0.0 if frozen else alpha), false)
			else:
				_show(def.anim_idle, BLEND_DEFAULT, _advance_if_same(def.anim_idle, dt), true)
		FighterState.Action.CROUCH:
			_crouch_linger = CROUCH_LINGER
			if _has(def.anim_crouch):
				_show_crouch(dt)
			else:
				_show(def.anim_idle, BLEND_DEFAULT, _advance_if_same(def.anim_idle, dt), true)
		FighterState.Action.WALK, FighterState.Action.IDLE when _crouch_linger > 0.0 and _has(def.anim_crouch):
			# just left the crouch: hold it a moment in case the input comes back
			_crouch_linger -= delta
			_show_crouch(dt)
			_last_action = FighterState.Action.CROUCH
			_last_combo = s.combo_hits
			return
		FighterState.Action.WALK:
			var walk: StringName = def.anim_walk_forward if s.is_moving_forward() else def.anim_walk_backward
			_show(walk, BLEND_DEFAULT, _advance_if_same(walk, dt), true)
		_:
			var rise: bool = _last_action == FighterState.Action.CROUCH
			var rising: bool = false
			if _has(def.anim_crouch_up) and (current == def.anim_crouch_up \
					or (rise and (current == def.anim_crouch or current == def.anim_crouch_down))):
				# standing up is keyed too: a push, an overshoot, a settle
				var up_len: float = player.get_animation(def.resolve_anim(def.anim_crouch_up)).length
				var up_t: float = _advance_if_same(def.anim_crouch_up, dt)
				if current == def.anim_crouch_down and _has(def.anim_crouch_down):
					var down_len: float = player.get_animation(def.resolve_anim(def.anim_crouch_down)).length
					up_t = up_len * (1.0 - clampf(_time / maxf(down_len, 0.001), 0.0, 1.0))
				if up_t < up_len:
					_show(def.anim_crouch_up, BLEND_ATTACK, up_t, false)
					rising = true
			if not rising:
				var from_up: bool = current == def.anim_crouch_up
				# D-167: a landing (the jump ends in its squat) settles into the stance over the move blend too
				var from_move: bool = _last_action == FighterState.Action.ATTACK or _last_action == FighterState.Action.JUMP
				_show(def.anim_idle, BLEND_ATTACK if from_up else (BLEND_CROUCH if rise else (BLEND_RECOVER if from_move else BLEND_DEFAULT)),
						_advance_if_same(def.anim_idle, dt), true)
	if s.action != FighterState.Action.ATTACK:
		_last_attack_key = ""
	_last_action = s.action
	_last_combo = s.combo_hits


## The crouch: going down is its own keyed clip when the fighter has one
## (anticipation, drop, settle; D-131), then the loop. Without it, the loop
## is cross-faded in.
func _show_crouch(dt: float) -> void:
	if not _has(def.anim_crouch_down) or current == def.anim_crouch:
		_show(def.anim_crouch, BLEND_CROUCH, _advance_if_same(def.anim_crouch, dt), true)
		return
	var down_len: float = player.get_animation(def.resolve_anim(def.anim_crouch_down)).length
	var down_t: float = _advance_if_same(def.anim_crouch_down, dt)
	if current == def.anim_crouch_up and _has(def.anim_crouch_up):
		# pressed down again half way up: go back down from the matching height
		var up_len: float = player.get_animation(def.resolve_anim(def.anim_crouch_up)).length
		down_t = down_len * (1.0 - clampf(_time / maxf(up_len, 0.001), 0.0, 1.0))
	if down_t < down_len:
		_show(def.anim_crouch_down, BLEND_ATTACK, down_t, false)
	else:
		_show(def.anim_crouch, BLEND_ATTACK, 0.0, true)


## True while a crouch pose is on screen (the loop or the way down).
func is_showing_crouch() -> bool:
	return current != &"" and (current == def.anim_crouch or current == def.anim_crouch_down)


## Time in the jump clip for the fighter's current jump tick.
func _jump_clip_time(s: FighterState, alpha: float) -> float:
	var m: FighterMovementProfile = def.movement
	var tick_pos: float = s.jump_frame - 1 + alpha
	var pre: float = m.jump_prejump_ticks
	var air: float = m.jump_air_ticks
	var clip: float
	if tick_pos < pre:
		clip = tick_pos / pre * JUMP_CLIP_PREJUMP
	elif tick_pos < pre + air:
		clip = JUMP_CLIP_PREJUMP + (tick_pos - pre) / air * JUMP_CLIP_AIR
	else:
		clip = JUMP_CLIP_PREJUMP + JUMP_CLIP_AIR \
				+ (tick_pos - pre - air) / float(m.jump_landing_ticks) * JUMP_CLIP_LANDING
	return clip / CombatConstants.TICK_RATE


func _has(logical: StringName) -> bool:
	return logical != &"" and player.has_animation(def.resolve_anim(logical))


func _entered_time(s: FighterState, anim: StringName, dt: float) -> float:
	if _last_action != s.action or current != anim:
		return 0.0
	return _time + dt


func _advance_if_same(anim: StringName, dt: float) -> float:
	return _time + dt if current == anim else 0.0


func _show(logical: StringName, blend: float, t: float, loop: bool) -> void:
	# Definitions and moves name clips logically; the model may use its own
	# fighter token (see FighterDefinition.anim_prefix).
	var anim: StringName = def.resolve_anim(logical)
	if anim == &"" or not player.has_animation(anim):
		return
	var length: float = player.get_animation(anim).length
	_time = fposmod(t, length) if loop and length > 0.0 else clampf(t, 0.0, length)
	if logical != current:
		player.play(anim, blend)
		current = logical
	player.seek(_time, true)

class_name CombatAudio
extends Node
## Combat sound (presentation only), D-174: Kairo sound pack v7 (audio/kairo_v7).
##
## Buses (default_bus_layout.tres): Master (limiter, -1 dB ceiling) -> Music (-14 dB, ducked by a compressor
## side-chained to SFX), SFX (0 dB), Voice (-4 dB), Crowd (-12 dB). No distortion, crush or reverb is added: the
## files are already mixed.
##
## Sync rules (owner):
## - Hit sounds start on the contact tick (the HIT event, the tick the hit flash and hit pause start), with
##   zero offset (every hit file peaks in its first 35 ms).
## - Whooshes and attack shouts are scheduled from the move's frame data and each file's measured peak
##   (audio/kairo_v7/peaks.json): a whoosh peaks ~5 ms before contact (punch ~0.09 s, kick ~0.13 s, heavy
##   ~0.20 s, fire ~0.12 s of lead), a shout ~30 ms before. Nothing plays before the move's frame 2: when the
##   lead is longer than that, the file starts part-way in, so its peak still lands on time.
## - Hurt voices 20-40 ms after contact, on the defender. Hit pause never delays or stops a sound (players run
##   on their own, timers on real time).
## Variations (_1/_2/_3) are picked at random with a small random pitch.

const DIR: String = "res://audio/kairo_v7"
## Battle theme: "A" or "B" (owner's choice).
const THEME: String = "A"
const POOL: int = 24

## Seconds into ultimate_powerup where its boom is.
const POWERUP_BOOM: float = 1.1
## Ticks after the super freeze starts when his fists ignite (CombatScene._powerup_bursts).
const IGNITE_TICK: int = 10
const WHOOSH_DB: float = -10.0
## D-174o (owner, batch 1 v5 sound mix: "hits are buried, only ~5 dB louder than the fire/power-up/music bed;
## target 12-15 dB above everything else"): the bed is pulled down, the hits, voices and whooshes stay.
const FIRE_LOOP_DB: float = -16.0        # was -6: a background layer, not a main sound
const POWERUP_DB: float = -6.0           # was 0; and it fades out when the combo starts (the freeze ends)
const ULT_MUSIC_DUCK_DB: float = -8.0
## D-174o: AUDIO_LOG=1 prints every sound started, with the render frame (to check sync against the contact frame)
var _log: bool = OS.get_environment("AUDIO_LOG") != ""
## D-174o: AUDIO_BED_ONLY=1 (measurement only) plays just the bed - music, crowd, fire loops, the power-up - to
## measure the hits against it (tools/audio/mix_check.py)
var _bed_only: bool = OS.get_environment("AUDIO_BED_ONLY") != ""
var _powerup_player: AudioStreamPlayer = null
## D-174t: a strike's whoosh and shout start only this long before their peak
const PREROLL_S: float = 0.0             # D-174u: none - each starts at its peak, on the contact tick
## D-174r: the power-up sound fades out over this many seconds, starting this many ticks before the freeze ends
const POWERUP_FADE_S: float = 0.15
const POWERUP_FADE_LEAD: int = 2
const HEAVY_MOVES: Array[StringName] = [&"kairo_rift_break", &"kairo_rising_uppercut", &"kairo_heavy_punch",
	&"kairo_origin_palm"]
const KICK_MOVES: Array[StringName] = [&"kairo_kick", &"kairo_low_kick", &"kairo_leg_sweep", &"kairo_body_hook",
	&"kairo_spin_kick", &"kairo_jump_attack", &"kairo_knee_throw"]

@export_range(0.0, 1.0) var volume: float = 0.8

## Headless runs (tests/CI) have no audio output and fast-forward time, so
## sounds are only recorded in [member played], never started.
var _silent: bool = DisplayServer.get_name() == "headless"
## Sound names (file stems without the variation) played so far (tests/debug).
var played: Array[StringName] = []

var _pool: Array[AudioStreamPlayer] = []
var _files: Dictionary = {}          # stem -> Array[AudioStream] (variations)
var _rng := RandomNumberGenerator.new()
var _music: AudioStreamPlayer
var _crowd: AudioStreamPlayer
var _fire_loops: Array[AudioStreamPlayer] = []     # per fighter: his burning limbs / his burning body
var _shot_loop: AudioStreamPlayer                  # the fireball in flight
var _last_shout: float = -10.0
var _last_hurt: float = -10.0
var _last_crowd: float = -10.0
var _strikes: Array[Dictionary] = [{}, {}]         # per fighter: the move being tracked and the windows done
var _music_duck: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_index_files()
	for i: int in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = _loop_player(&"Music")
	_crowd = _loop_player(&"Crowd")
	for i: int in 2:
		_fire_loops.append(_loop_player(&"SFX"))
	_shot_loop = _loop_player(&"SFX")


func _exit_tree() -> void:
	# Stop and release playbacks so nothing outlives the scene.
	for p: Node in get_children():
		if p is AudioStreamPlayer:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null


func _loop_player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -80.0
	add_child(p)
	return p


## Finds every sound in the pack: "name_1.wav" ... -> stem "name" with its variations.
var _peaks: Dictionary = {}


func _index_files() -> void:
	var pf := FileAccess.open(DIR + "/peaks.json", FileAccess.READ)    # seconds into each file of its loudest point
	if pf != null:
		var j: Variant = JSON.parse_string(pf.get_as_text())
		if j is Dictionary:
			_peaks = j
	for sub: String in ["sfx", "music"]:
		var d := DirAccess.open("%s/%s" % [DIR, sub])
		if d == null:
			continue
		var seen: Dictionary = {}
		for f: String in d.get_files():
			var file: String = f.trim_suffix(".import").trim_suffix(".remap")
			if not (file.ends_with(".wav") or file.ends_with(".ogg")) or seen.has(file):
				continue
			seen[file] = true
			var path: String = "%s/%s/%s" % [DIR, sub, file]
			if not ResourceLoader.exists(path):
				continue
			var base: String = file.get_basename()
			var stem: String = base
			var tail: String = base.get_slice("_", base.get_slice_count("_") - 1)
			if tail.is_valid_int() and not base.begins_with("battle_theme") and not base.begins_with("kairo_yell"):
				stem = base.trim_suffix("_" + tail)
			if not _files.has(stem):
				_files[stem] = []
			var st: AudioStream = load(path)
			st.set_meta("peak", float(_peaks.get(file, 0.03)))
			(_files[stem] as Array).append(st)


## A random variation of [param stem] (null when the pack has none).
func pick(stem: StringName) -> AudioStream:
	if not _files.has(String(stem)):
		return null
	var vars: Array = _files[String(stem)]
	return vars[_rng.randi_range(0, vars.size() - 1)]


func has_sound(stem: String) -> bool:
	return _files.has(stem)


## Plays a random variation of [param stem] on [param bus], [param from] seconds into it.
func play(stem: StringName, bus: StringName = &"SFX", db: float = 0.0, from: float = 0.0, stream: AudioStream = null) -> void:
	played.append(stem)
	if _bed_only and stem != &"ultimate_powerup":
		return
	if _silent or (stream == null and not _files.has(String(stem))):
		return
	var p: AudioStreamPlayer = _free_player()
	p.stream = stream if stream != null else pick(stem)
	p.bus = bus
	p.pitch_scale = _rng.randf_range(0.98, 1.02) if bus == &"Voice" else _rng.randf_range(0.97, 1.03)
	p.volume_db = db + (linear_to_db(maxf(0.001, volume)) if bus != &"Music" else 0.0)
	p.play(maxf(0.0, from))
	if _log:
		print("AUDIO frame %d %s from %.3f peak %.3f db %.1f" % [Engine.get_frames_drawn(), String(stem), from,
				float(p.stream.get_meta("peak", -1.0)), p.volume_db])
	if stem == &"ultimate_powerup":
		_powerup_player = p


func _free_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _pool:
		if not p.playing:
			return p
	# all busy: take the one furthest through its sound (sounds never cut each other off while a player is free)
	var best: AudioStreamPlayer = _pool[0]
	for p: AudioStreamPlayer in _pool:
		if p.get_playback_position() > best.get_playback_position():
			best = p
	return best


func _later(seconds: float, f: Callable) -> void:
	if _silent or not is_inside_tree():
		f.call()
		return
	get_tree().create_timer(seconds, true, false, true).timeout.connect(f)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- fight start / end -------------------------------------------------------------

## Music and crowd only (the round call-outs stay silent, owner).
func start_fight() -> void:
	played.append(&"crowd_ambience_loop")
	if _silent:
		return
	var theme: String = "battle_theme_" + THEME
	if _files.has(theme) and not _music.playing:
		_music.stream = _files[theme][0]
		_music.volume_db = 0.0
		_music.play()
	if _files.has("crowd_ambience_loop") and not _crowd.playing:
		_crowd.stream = _files["crowd_ambience_loop"][0]
		_crowd.volume_db = linear_to_db(maxf(0.001, volume))
		_crowd.play()


func round_won() -> void:
	_crowd_react(&"crowd_cheer_big", true)


func _crowd_react(stem: StringName, force: bool = false) -> void:
	if not force and _now() - _last_crowd < 3.0:
		return
	_last_crowd = _now()
	play(stem, &"Crowd")


# --- events ------------------------------------------------------------------------

func on_event(ev: CombatEvent, sim: CombatSimulation) -> void:
	var move: MoveData = null
	if ev.actor >= 0 and ev.actor <= 1 and ev.move_id != &"":
		move = sim.definitions[ev.actor].move_for_id(ev.move_id)
	match ev.type:
		CombatEvent.Type.HIT:
			_on_hit(ev, move, sim)
		CombatEvent.Type.BLOCK:
			play(&"block")
		CombatEvent.Type.COUNTER, CombatEvent.Type.THROW_BREAK:
			play(&"block")
		CombatEvent.Type.KNOCKDOWN:
			_crowd_react(&"crowd_cheer_short")
		CombatEvent.Type.KO:
			_crowd_react(&"crowd_cheer_big", true)


func _strength(ev: CombatEvent, move: MoveData) -> String:
	if ev.hitstop >= 13 or (move != null and move.knockdown and ev.hitstop >= move.hitstop_frames):
		return "heavy"
	if ev.hitstop >= 10:
		return "medium"
	return "light"


func _on_hit(ev: CombatEvent, move: MoveData, sim: CombatSimulation) -> void:
	var strength: String = _strength(ev, move)
	var fire: bool = move != null and (move.tags.has("fire") or move.tags.has("fire_limbs") or move.tags.has("ignite"))
	var finisher: bool = move != null and move.tags.has("ultimate") and ev.hitstop >= move.hitstop_frames
	if finisher and _files.has("ultimate_finisher"):
		play(&"ultimate_finisher")
	elif fire:
		play(&"hit_fire")
	else:
		var head: bool = ev.target >= 0 and sim.fighters[ev.target].hit_zone == FighterState.HitZone.HEAD
		play(StringName("hit_%s_%s" % [strength, "head" if head else "body"]))
	if finisher:
		strength = "heavy"
	if move != null and (move.tags.has("ultimate") or move.tags.has("special")) and ev.hitstop >= move.hitstop_frames:
		_crowd_react(&"crowd_react")
	# the hurt voice, on the defender (Kairo has a voice)
	if ev.target < 0 or ev.target > 1 or sim.definitions[ev.target].fighter_id != &"kairo":
		return
	var heavy: bool = strength == "heavy"
	var chance: float = 1.0 if heavy else (0.65 if strength == "medium" else 0.4)
	if _rng.randf() > chance or _now() - _last_hurt < 0.3:
		return
	_last_hurt = _now()
	var stem := StringName("kairo_hurt_heavy" if heavy else "kairo_hurt_light")
	_later(_rng.randf_range(0.02, 0.04), func() -> void: play(stem, &"Voice"))


## The floor touch of a knocked-down body (FighterView landing).
func body_fall() -> void:
	play(&"body_fall")


# --- per tick: whooshes, shouts, the ultimate ----------------------------------------

## Call after every simulation tick (with the frozen state during hit pause too).
func on_tick(sim: CombatSimulation) -> void:
	for i: int in 2:
		_track_strikes(i, sim)
	_ultimate(sim)


func _class_of(m: MoveData) -> StringName:
	if m.tags.has("ultimate") or m.tags.has("fire") or m.is_projectile():
		return &"fire"
	if HEAVY_MOVES.has(m.id):
		return &"heavy"
	if KICK_MOVES.has(m.id):
		return &"kick"
	return &"punch"


func _track_strikes(i: int, sim: CombatSimulation) -> void:
	var f: FighterState = sim.fighters[i]
	if f.action != FighterState.Action.ATTACK or f.move == null:
		_strikes[i] = {}
		return
	var m: MoveData = f.move
	# D-174o: one strike = one move instance. The key used to include (tick - move_frame), which changes on every
	# tick of a hit pause (the tick runs on, the move frame is frozen): each paused tick looked like a new strike
	# and re-fired its whoosh and shout - 3-4 extra sounds per frame through every hit pause of the ultimate.
	# Now a new strike starts only when the move or its chain changes, or its frame counter goes back.
	var key: String = "%s:%d" % [m.id, f.chain.size()]
	var st: Dictionary = _strikes[i]
	if st.get("key", "") != key or f.move_frame < int(st.get("frame", 0)):
		st = {"key": key, "whoosh": {}, "shout": {}}
		_strikes[i] = st
	st["frame"] = f.move_frame
	if sim.superfreeze_actor == i:
		return
	# D-174o: nothing is scheduled in a hit pause. Lead times are counted in move frames, which a pause does not
	# advance: on every contact the NEXT blow's whoosh found itself "close enough" and started at once - a full
	# whoosh on top of each hit of the ultimate, ~0.25 s early. After the pause the count is exact again.
	var paused: bool = sim.hitstop_remaining > 0
	var cls: StringName = _class_of(m)
	var wstem: StringName = &"fire_whoosh" if cls == &"fire" else StringName("whoosh_" + String(cls))
	for k: int in m.hit_count():
		var contact: int = m.startup_frames + k * maxi(1, m.rehit_interval)
		if paused and contact != f.move_frame:
			continue                                        # D-174u: in a pause only the blow landing now may start
		# D-174t (owner, batch 2: "something loud plays ~0.1 s before contact ... the hit must be the first loud
		# sound; whoosh/voice must peak at contact, not before"): the whoosh peaks ON the contact and the shout
		# 20 ms after it, and each file is started only PREROLL_S before its peak (the rise of a whoosh is
		# ~60-100 ms of rising air that read as an early sound). Measured before: -14..-10 dB from 0.1 s ahead
		# D-174u (owner, batch 2 v2: on the rising kick "something starts ~50 ms before contact - make the hit the first
		# audible sound"): with a 30 ms pre-roll and the 16.7 ms tick the whoosh still began up to ~50 ms early. Now the
		# whoosh and the shout both start on the contact tick from their peak: nothing is heard before the hit
		_schedule(st["whoosh"], k, wstem, &"SFX", WHOOSH_DB, contact, f.move_frame, 0.0, PREROLL_S)
		var shout: StringName = _shout_stem(i, m, k, sim)
		if shout != &"":
			_schedule(st["shout"], k, shout, &"Voice", 0.0, contact, f.move_frame, 0.0, PREROLL_S)


## Picks the variation once (on the move's frame 2 at the latest), then starts it on the tick that puts its peak
## [param before] seconds ahead of the contact frame; if that tick is already past (a short wind-up), it starts
## now, part-way into the file, so the peak still lands on time. Never before the move's frame 2.
func _schedule(slot: Dictionary, k: int, stem: StringName, bus: StringName, db: float, contact: int, frame: int,
		before: float, preroll: float = -1.0) -> void:
	if frame < 2:
		return
	var e: Dictionary = slot.get(k, {})
	if e.get("done", false):
		return
	if not e.has("stream"):
		e["stream"] = pick(stem)
		slot[k] = e
	var stream: AudioStream = e["stream"]
	var peak: float = float(stream.get_meta("peak", 0.05)) if stream != null else 0.05
	var to_contact: float = float(contact - frame) / CombatConstants.TICK_RATE
	var lead: float = peak if preroll < 0.0 else minf(peak, preroll)   # D-174t: how much of the file plays before its peak
	var start_at: float = lead + before                     # seconds before contact the file must start
	if to_contact < 0.0:
		e["done"] = true
		return
	if to_contact - 1.0 / CombatConstants.TICK_RATE >= start_at:
		return                                              # next tick is still early enough
	e["done"] = true
	if bus == &"Voice":
		if _now() - _last_shout < 0.25 and stem != &"kairo_yell_2":
			return
		_last_shout = _now()
	play(stem, bus, db, (peak - lead) + maxf(0.0, start_at - to_contact), stream)


## The shout for this blow, or &"" (Kairo only; 60 % of normals, always heavy moves, specials and the
## ultimate's first blow; kairo_yell_2 on its finisher).
func _shout_stem(i: int, m: MoveData, k: int, sim: CombatSimulation) -> StringName:
	if sim.definitions[i].fighter_id != &"kairo":
		return &""
	var st: Dictionary = _strikes[i]
	var decided: Dictionary = st.get("decided", {})
	st["decided"] = decided
	if decided.has(k):
		return decided[k]
	var stem: StringName = &"kairo_attack"
	if m.tags.has("ultimate"):
		stem = &"kairo_yell_2" if k == m.hit_count() - 1 else (&"kairo_attack" if k == 0 else &"")
	elif not (m.tags.has("special") or HEAVY_MOVES.has(m.id) or m.tags.has("heavy")) and _rng.randf() > 0.6:
		stem = &""
	decided[k] = stem
	return stem


var _freeze_seen: int = -1


func _ultimate(sim: CombatSimulation) -> void:
	var a: int = sim.superfreeze_actor
	if a >= 0:
		var el: int = sim.superfreeze_total - sim.superfreeze_left
		var start: int = sim.tick - el
		if _freeze_seen != start:
			_freeze_seen = start
			# boom ~1.1 s into the file lands on the fists igniting
			play(&"ultimate_powerup", &"SFX", POWERUP_DB, POWERUP_BOOM - float(IGNITE_TICK) / CombatConstants.TICK_RATE + float(el) / CombatConstants.TICK_RATE)
		if el == IGNITE_TICK and sim.definitions[a].fighter_id == &"kairo":
			play(&"kairo_yell_1", &"Voice")


## Every render frame: the fire loops, the music duck. [param views] the two FighterViews.
func update_frame(sim: CombatSimulation, views: Array, delta: float) -> void:
	if _silent:
		return
	var ult: bool = sim.superfreeze_actor >= 0
	for i: int in 2:
		var f: FighterState = sim.fighters[i]
		if f.action == FighterState.Action.ATTACK and f.move != null and f.move.tags.has("ultimate"):
			ult = true
		var limbs: bool = (f.action == FighterState.Action.ATTACK and f.move != null
				and (f.move.tags.has("fire_limbs") or f.move.tags.has("fire_hands"))) or sim.superfreeze_actor == i
		var burning: bool = limbs or ((views[i] as FighterView).is_burning() if i < views.size() else false)
		_fade_loop(_fire_loops[i], "fire_loop", burning, FIRE_LOOP_DB, delta)
	_fade_loop(_shot_loop, "fire_loop", not sim.projectiles.is_empty(), -14.0, delta)
	# the whole ultimate: music down 8 dB
	var duck_before: float = _music_duck
	_music_duck = move_toward(_music_duck, ULT_MUSIC_DUCK_DB if ult else 0.0, delta * 40.0)
	_music.volume_db = _music_duck
	if _log and absf(duck_before - _music_duck) > 0.001 and (is_equal_approx(_music_duck, ULT_MUSIC_DUCK_DB) or is_zero_approx(_music_duck)):
		print("AUDIO frame %d music %.1f dB (playing %s, player %.1f dB)" % [Engine.get_frames_drawn(), _music_duck,
				str(_music.playing), _music.volume_db])
	# D-174o: the power-up sound ends when the combo starts (it ran on under the blows): a fast fade once the
	# super freeze is over
	# D-174r (owner, v7: "just before the first ultimate punch the power-up/fire sound is still loud, the first
	# hit only stands ~6 dB above it"): the fade starts POWERUP_FADE_LEAD ticks before the freeze ends and takes
	# POWERUP_FADE_S, so the power-up is gone by the first blow's contact (7 ticks after the freeze); it used to
	# start at the freeze's end and take ~0.37 s
	if _powerup_player != null and (sim.superfreeze_actor < 0 or sim.superfreeze_left <= POWERUP_FADE_LEAD):
		if _powerup_player.playing and _powerup_player.stream != null and _powerup_player.stream.resource_path.contains("powerup"):
			_powerup_player.volume_db -= delta * (50.0 + POWERUP_DB) / POWERUP_FADE_S
			if _powerup_player.volume_db < -50.0:
				_powerup_player.stop()
				_powerup_player = null
		else:
			_powerup_player = null


func _fade_loop(p: AudioStreamPlayer, stem: String, on: bool, db: float, delta: float) -> void:
	if not _files.has(stem):
		return
	if on and not p.playing:
		p.stream = _files[stem][0]
		p.volume_db = -40.0
		p.play(_rng.randf_range(0.0, 1.0))
	var target: float = db + linear_to_db(maxf(0.001, volume)) if on else -60.0
	p.volume_db = move_toward(p.volume_db, target, delta * (120.0 if on else 30.0))
	if not on and p.playing and p.volume_db <= -59.0:
		p.stop()

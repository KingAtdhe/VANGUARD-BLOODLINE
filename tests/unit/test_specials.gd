extends RefCounted
## Milestone 6: specials, Origin meter, Origin Surge, ultimate, knockdown.

const L: int = FighterInputFrame.BUTTON_LIGHT
const H: int = FighterInputFrame.BUTTON_HEAVY
const K: int = FighterInputFrame.BUTTON_KICK
const B: int = FighterInputFrame.BUTTON_BLOCK
const S: int = FighterInputFrame.BUTTON_SPECIAL
const U: int = FighterInputFrame.BUTTON_ULTIMATE


func _sim(sep: float = 0.9, meter: int = 0) -> CombatSimulation:
	var sim := CombatSimulation.new()
	sim.setup(load("res://data/arenas/greybox_arena.tres"), load("res://data/fighters/kairo.tres"),
		load("res://data/fighters/training_dummy.tres"), load("res://data/rules/combat_tuning.tres"))
	sim.fighters[0].position_x = -sep * 0.5
	sim.fighters[1].position_x = sep * 0.5
	sim.fighters[0].meter = meter
	return sim


func _step(sim: CombatSimulation, p1: int, p2: int = 0, times: int = 1, dir: int = 0) -> void:
	for _i: int in times:
		sim.step([FighterInputFrame.with_buttons(p1, dir), FighterInputFrame.with_buttons(p2)])


func _events(sim: CombatSimulation, type: CombatEvent.Type, actor: int = -2) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for e: CombatEvent in sim.combat_log.all_events():
		if e.type == type and (actor == -2 or e.actor == actor):
			out.append(e)
	return out


func _started(sim: CombatSimulation, id: StringName) -> int:
	var n: int = 0
	for e: CombatEvent in _events(sim, CombatEvent.Type.ATTACK_START, 0):
		if e.move_id == id:
			n += 1
	return n


func _def() -> FighterDefinition:
	return load("res://data/fighters/kairo.tres")


func test_definitions_and_spec_values() -> Array[String]:
	var f: Array[String] = []
	f.append_array(_def().validate())
	f.append_array((load("res://data/fighters/training_dummy.tres") as FighterDefinition).validate())
	f.append_array((load("res://data/rules/combat_tuning.tres") as CombatTuning).validate())
	var palm: MoveData = _def().move_for_id(&"kairo_origin_palm")
	if [palm.startup_frames, palm.active_frames, palm.recovery_frames, palm.damage] != [14, 5, 24, 105] or palm.meter_cost <= 0:
		f.append("Origin Palm must match spec §4.4 (14/5/24, 105, meter cost)")
	return f


func test_special_needs_meter_and_spends_it() -> Array[String]:
	var f: Array[String] = []
	var sim := _sim(4.0, 0)
	_step(sim, S)
	_step(sim, 0, 0, 10)
	if _started(sim, &"kairo_origin_palm") != 0:
		f.append("Origin Palm started without meter")
	var sim2 := _sim(4.0, 60)
	_step(sim2, S)
	if _started(sim2, &"kairo_origin_palm") != 1 or sim2.fighters[0].meter != 35:
		f.append("Origin Palm with 60 meter: started %d, meter %d (expected 1, 35)" % [
			_started(sim2, &"kairo_origin_palm"), sim2.fighters[0].meter])
	return f


func test_forward_special_is_rift_break_and_moves() -> Array[String]:
	var f: Array[String] = []
	var rift: MoveData = _def().move_for_id(&"kairo_rift_break")
	var sim := _sim(5.0)
	var x0: float = sim.fighters[0].position_x
	_step(sim, S, 0, 1, 1)  # toward P2 (P1 faces right)
	_step(sim, 0, 0, rift.total_frames() + 2)
	if _started(sim, &"kairo_rift_break") != 1:
		return ["forward+special did not start Rift Break"]
	if absf(sim.fighters[0].position_x - x0 - rift.move_distance) > 1e-4:
		f.append("Rift Break travelled %.4f m, expected %.4f" % [sim.fighters[0].position_x - x0, rift.move_distance])
	var sim2 := _sim(5.0, 60)
	_step(sim2, S, 0, 1, -1)  # back+special = Slip Counter (D-062)
	if _started(sim2, &"kairo_slip_counter") != 1:
		f.append("back+special should be Slip Counter")
	var sim3 := _sim(5.0, 60)
	_step(sim3, S, 0, 1, 0)   # neutral special = Origin Palm
	if _started(sim3, &"kairo_origin_palm") != 1:
		f.append("neutral special should be Origin Palm")
	return f


func test_knockdown_wakeup_and_invulnerability() -> Array[String]:
	var f: Array[String] = []
	var tuning: CombatTuning = load("res://data/rules/combat_tuning.tres")
	var sim := _sim(1.6)
	_step(sim, S, 0, 1, 1)
	for _t: int in 40:
		_step(sim, 0)
		if sim.fighters[1].action == FighterState.Action.KNOCKDOWN:
			break
	if sim.fighters[1].action != FighterState.Action.KNOCKDOWN or _events(sim, CombatEvent.Type.KNOCKDOWN).size() != 1:
		return ["Rift Break hit did not knock down. log:\n%s" % sim.combat_log.to_text()]
	if HitboxSystem.hurtbox(sim.definitions[1], sim.fighters[1]).has_area():
		f.append("knocked-down fighter has a hurtbox")
	# Mash attacks on the downed opponent: nothing may connect.
	var hits_before: int = _events(sim, CombatEvent.Type.HIT).size()
	sim.fighters[0].position_x = sim.fighters[1].position_x - 0.8
	var saw_wakeup: bool = false
	var down_ticks: int = 0
	for t: int in 200:
		_step(sim, L if t % 2 == 0 else 0)
		var a: FighterState.Action = sim.fighters[1].action
		if a == FighterState.Action.KNOCKDOWN or a == FighterState.Action.WAKEUP:
			down_ticks += 1
		saw_wakeup = saw_wakeup or a == FighterState.Action.WAKEUP
		if sim.fighters[1].is_neutral() or a == FighterState.Action.HITSTUN:
			break
	if _events(sim, CombatEvent.Type.HIT).size() > hits_before and down_ticks < tuning.knockdown_ticks + tuning.wakeup_ticks:
		f.append("hit landed on a downed opponent")
	if not saw_wakeup:
		f.append("no WAKEUP phase")
	if sim.fighters[1].combo_hits > 1:
		f.append("combo continued through a knockdown")
	return f


func test_meter_gains() -> Array[String]:
	var f: Array[String] = []
	var light: MoveData = _def().move_for(&"LIGHT")
	var sim := _sim(0.9)
	_step(sim, L, 0, light.startup_frames)
	var tuning: CombatTuning = load("res://data/rules/combat_tuning.tres")
	var expected_def: int = light.damage * tuning.meter_on_damage_taken_percent / 100
	if sim.fighters[0].meter != light.meter_gain_on_hit or sim.fighters[1].meter != expected_def:
		f.append("hit: attacker %d (exp %d), defender %d (exp %d)" % [
			sim.fighters[0].meter, light.meter_gain_on_hit, sim.fighters[1].meter, expected_def])
	var sim2 := _sim(0.9)
	_step(sim2, L, B, light.startup_frames)
	if sim2.fighters[0].meter != light.meter_gain_on_block or sim2.fighters[1].meter != tuning.meter_on_block_taken:
		f.append("block: attacker %d, defender %d" % [sim2.fighters[0].meter, sim2.fighters[1].meter])
	var sim3 := _sim(0.9, 99)
	_step(sim3, L, 0, light.startup_frames)
	if sim3.fighters[0].meter != 100:
		f.append("meter not capped at 100 (%d)" % sim3.fighters[0].meter)
	return f


## D-174b (owner: "remove the old part at the start of the ultimate"): Kairo has no Origin Surge activation
## any more - one press of Ultimate with a full meter starts Origin Break, which spends the whole meter.
func test_ultimate_needs_a_full_meter_and_no_surge() -> Array[String]:
	var f: Array[String] = []
	var def: FighterDefinition = _def()
	if def.move_for_id(&"kairo_origin_surge") != null:
		f.append("Kairo still has the Surge activation")
	var sim := _sim(1.0, 99)
	_step(sim, U)
	_step(sim, 0, 0, 10)
	if _started(sim, &"kairo_origin_break") != 0:
		f.append("Ultimate started at 99 meter")
	return f


func test_ultimate_rules() -> Array[String]:
	var f: Array[String] = []
	var def: FighterDefinition = _def()
	# A full meter, Ultimate in range -> Origin Break at once, spends all meter.
	var sim := _sim(1.0, 100)
	_step(sim, U)
	if _started(sim, &"kairo_origin_break") != 1:
		return ["Ultimate did not start with a full meter. log:\n%s" % sim.combat_log.to_text()]
	if sim.fighters[0].meter != 0 or sim.fighters[0].in_surge():
		f.append("Ultimate did not consume the meter")
	# Five hits (D-173: punch, punch, knee, kick, finisher): four short freezes,
	# then the long one; only the last hit knocks down.
	_step(sim, 0, 0, 180)
	var ult_hits: Array[CombatEvent] = []
	for e: CombatEvent in _events(sim, CombatEvent.Type.HIT, 0):
		if e.move_id == &"kairo_origin_break":
			ult_hits.append(e)
	var ult: MoveData = def.move_for_id(&"kairo_origin_break")
	if ult_hits.size() != 5 or _events(sim, CombatEvent.Type.KNOCKDOWN, 0).size() != 1:
		f.append("Origin Break should hit five times and knock down once (%d hits)\n%s" % [
			ult_hits.size(), sim.combat_log.to_text()])
	else:
		if ult_hits[4].combo_hits != 5:
			f.append("the five hits are not one combo")
		if ult_hits[0].hitstop != ult.rehit_hitstop_frames or ult_hits[4].hitstop != ult.hitstop_frames:
			f.append("hitstop per hit wrong: %d .. %d" % [ult_hits[0].hitstop, ult_hits[4].hitstop])
	return f


## D-174j (owner: "make the last punch of the ultimate knock the opponent far away"): the finisher throws the
## defender several metres back through the air (not hittable in the flight), and he lands knocked down.
func test_ultimate_finisher_throws_far() -> Array[String]:
	var f: Array[String] = []
	var sim := _sim(1.0, 100)
	_step(sim, U)
	var gap_at_finisher: float = -1.0
	var flew: bool = false
	var unhittable: bool = true
	for k: int in 260:
		var hits_before: int = _events(sim, CombatEvent.Type.HIT, 0).size()
		_step(sim, 0, 0, 1)
		if gap_at_finisher < 0.0 and _events(sim, CombatEvent.Type.HIT, 0).size() == 5 and hits_before == 4:
			gap_at_finisher = absf(sim.fighters[1].position_x - sim.fighters[0].position_x)
		if gap_at_finisher >= 0.0 and sim.fighters[1].action == FighterState.Action.LAUNCHED:
			flew = true
			if HitboxSystem.hurtbox(sim.definitions[1], sim.fighters[1]).has_area():
				unhittable = false
	if gap_at_finisher < 0.0:
		return ["the finisher never landed\n%s" % sim.combat_log.to_text()]
	var gap_end: float = absf(sim.fighters[1].position_x - sim.fighters[0].position_x)
	if not flew:
		f.append("the finisher did not launch the defender")
	if gap_end - gap_at_finisher < 2.5:
		f.append("thrown only %.2f m (gap %.2f -> %.2f)" % [gap_end - gap_at_finisher, gap_at_finisher, gap_end])
	if not (sim.fighters[1].action in [FighterState.Action.KNOCKDOWN, FighterState.Action.WAKEUP, FighterState.Action.IDLE]):
		f.append("the defender did not land knocked down (action %d)" % sim.fighters[1].action)
	if not unhittable:
		f.append("the thrown defender can be hit in the flight")
	return f


func test_spec_route_light_light_kick_palm() -> Array[String]:
	var f: Array[String] = []
	var sim := _sim(0.8, 50)
	var route: Array[int] = [L, L, K, S]
	var k: int = 0
	var seen: int = 0
	for t: int in 300:
		_step(sim, route[k] if k < route.size() and t % 2 == 0 else 0)
		var starts: int = _events(sim, CombatEvent.Type.ATTACK_START, 0).size()
		if starts > seen:
			seen = starts
			k += 1
	var max_combo: int = 0
	for e: CombatEvent in _events(sim, CombatEvent.Type.HIT, 0):
		max_combo = maxi(max_combo, e.combo_hits)
	if max_combo != 4:
		f.append("spec route L, L, K, Origin Palm should be a 4-hit combo, got %d. log:\n%s" % [max_combo, sim.combat_log.to_text()])
	return f


func test_no_infinite_combo_with_specials_and_free_surge() -> Array[String]:
	# Every route of 1..4 commands from {L, K, H, S, back+S, fwd+S}, mashed,
	# mid-screen and cornered, with a full meter AND with Surge active
	# (specials free). D-122: neutral S (Origin Palm) added; the 4-hit route
	# used to come through Rift Break, which no longer links at 22 frames.
	var f: Array[String] = []
	var cmds: Array = [[L, 0], [K, 0], [H, 0], [S, 0], [S, -1], [S, 1]]
	var routes: Array = [[]]
	var all: Array = []
	for _len: int in 4:
		var next: Array = []
		for r: Array in routes:
			for c: Array in cmds:
				var nr: Array = r.duplicate()
				nr.append(c)
				next.append(nr)
				all.append(nr)
		routes = next
	var worst: int = 0
	var worst_desc: String = ""
	for r: Array in all:
		for cornered: bool in [false, true]:
			for surge: bool in [false, true]:
				var sim := _sim(0.75, 100)
				if cornered:
					var wall: float = sim.arena.right_bound - sim.profile(1).pushbox_half_width
					sim.fighters[1].position_x = wall
					sim.fighters[0].position_x = wall - 0.75
				if surge:
					OriginMeter.start_surge(sim.fighters[0], sim.definitions[0], sim.tuning)
				var k: int = 0
				var seen: int = 0
				var after: int = 0
				for t: int in 700:
					var cmd: Array = r[k] if k < r.size() else [0, 0]
					var dir: int = cmd[1] if k < r.size() else 0
					_step(sim, cmd[0] if t % 2 == 0 else 0, 0, 1, dir)
					var starts: int = _events(sim, CombatEvent.Type.ATTACK_START, 0).size()
					if starts > seen:
						seen = starts
						k += 1
					if k >= r.size():
						after += 1
						if after > 150 and sim.fighters[1].is_neutral():
							break
				var mc: int = 0
				for e: CombatEvent in _events(sim, CombatEvent.Type.HIT, 0):
					mc = maxi(mc, e.combo_hits)
				if mc > worst:
					worst = mc
					worst_desc = "%s corner=%s surge=%s" % [r, cornered, surge]
				if not sim.fighters[1].is_neutral():
					f.append("defender never recovered: %s corner=%s surge=%s" % [r, cornered, surge])
	if worst > 5:
		f.append("combo of %d hits (%s) exceeds the designed bound of 5" % [worst, worst_desc])
	if worst < 4:
		f.append("expected the 4-hit route to be found (max %d)" % worst)
	return f


## D-174o (owner: "hits are buried"; found in the audio log): through the ultimate's hit pauses the whoosh and
## the attack shout were re-triggered on every paused tick. One whoosh per blow, at most one shout per blow.
func test_ultimate_sounds_fire_once_per_blow() -> Array[String]:
	var f: Array[String] = []
	var sim := _sim(1.0, 100)
	var audio := CombatAudio.new()
	audio._index_files()          # the real files and their measured peaks (the lead times depend on them)
	_step(sim, U)
	audio.on_tick(sim)
	var on_contact: int = 0
	for _k: int in 260:
		var hits_before: int = _events(sim, CombatEvent.Type.HIT, 0).size()
		var played_before: int = audio.played.size()
		_step(sim, 0, 0, 1)
		audio.on_tick(sim)
		# D-174u (owner: "whoosh/voice must peak at contact, not before"): a blow's whoosh now starts ON its contact
		# tick; what must never happen is a whoosh started later inside the pause (the D-174o re-trigger bug)
		var contact_tick: bool = _events(sim, CombatEvent.Type.HIT, 0).size() > hits_before
		if sim.hitstop_remaining > 0 and not contact_tick:
			for n: StringName in audio.played.slice(played_before):
				if n == &"fire_whoosh":
					on_contact += 1
	if on_contact > 0:
		f.append("%d whooshes started inside a hit pause after its contact tick" % on_contact)
	var whooshes: int = audio.played.filter(func(n: StringName) -> bool: return n == &"fire_whoosh").size()
	var shouts: int = audio.played.filter(func(n: StringName) -> bool: return String(n).begins_with("kairo_attack") or n == &"kairo_yell_2").size()
	var ult: MoveData = _def().move_for_id(&"kairo_origin_break")
	if whooshes != ult.hit_count():
		f.append("fire_whoosh played %d times for %d blows" % [whooshes, ult.hit_count()])
	if shouts > ult.hit_count():
		f.append("%d shouts for %d blows" % [shouts, ult.hit_count()])
	audio.free()
	return f

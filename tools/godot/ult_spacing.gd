extends SceneTree
## D-173c: on each of the ultimate's hit ticks, the gap between the striking point and the victim's body
## (top view along the fight line): the strike point's distance in front of the attacker (measured on the
## clip) minus the victim's centre distance, plus the body's half depth. ~0 = touching; < 0 = short;
## > 0.06 = buried.
##   godot --headless --path . --script res://tools/godot/ult_spacing.gd
const REACH := [0.931, 0.758, 0.468, 0.943, 0.899]   # strike_reach.gd on the second frame of each hit
const YAW := 0.978                                     # model forward onto the fight line (profile yaw 78)
const HALF := 0.13                                     # the victim's body half depth at the struck height

func _initialize() -> void:
	var def: FighterDefinition = load("res://data/fighters/kairo.tres")
	var sim := CombatSimulation.new()
	sim.setup(load("res://data/arenas/ascendant_arena.tres"), def, def, load("res://data/rules/combat_tuning.tres"))
	var ult: MoveData = def.move_for_id(&"kairo_origin_break")
	sim.fighters[0].position_x = 0.0
	sim.fighters[1].position_x = 1.6
	sim.fighters[0].meter = 100
	sim.call("_start_attack", 0, ult, false)
	var hits: int = 0
	for _t: int in 260:
		var n := FighterInputFrame.neutral()
		var before: int = sim.combat_log.total_count()
		sim.step([n, FighterInputFrame.neutral()])
		for ev: CombatEvent in sim.combat_log.events_since(before):
			if ev.type == CombatEvent.Type.HIT and ev.move_id == ult.id:
				var dist: float = absf(sim.fighters[1].position_x - sim.fighters[0].position_x)
				var gap: float = REACH[hits] * YAW - (dist - HALF)
				print("hit %d frame %d  distance %.3f  overlap %+.3f m" % [hits + 1, sim.fighters[0].move_frame, dist, gap])
				hits += 1
	quit(0)

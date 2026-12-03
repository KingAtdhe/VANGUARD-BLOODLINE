extends SceneTree
## D-173: a real in-game preview of moves landing on an opponent (camera, HUD,
## hit pause, reactions, fire, the ultimate's shots), driven by scripted presses.
## Record it with Godot's movie maker at a fixed 60 fps, e.g.
##   xvfb-run -a godot --path . --rendering-method mobile --fixed-fps 60 \
##       --write-movie /tmp/clip/f.png --script res://tools/godot/fight_clip.gd -- [p2] [arena] [plan]
## plan: comma list of steps, each one of
##   wait:N          N frames of nothing
##   near:D          walk forward until the fighters are D metres apart (centres)
##   press:A+B:N     hold the named actions for N frames (actions: left right up down
##                   light heavy kick special ultimate; "fwd" = toward the opponent)
##   meter           fill P1's Origin meter
## Default plan: leg kick, axe kick, ultimate.

const NAMES := {"left": &"move_left", "right": &"move_right", "up": &"move_up", "down": &"move_down",
	"light": &"attack_light", "heavy": &"attack_heavy", "kick": &"attack_kick", "special": &"special",
	"ultimate": &"ultimate"}
const DEFAULT_PLAN := "wait:200,near:1.05,press:down+kick:3,wait:150,near:1.45,press:fwd+special:3,wait:150,near:1.0,meter,press:ultimate:3,wait:33,press:ultimate:3,wait:260"

var scene: Node


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	root.size = Vector2i(1920, 1080)
	SaveManager.ensure_loaded()
	var s := MatchSetup.new()
	s.p1_id = &"kairo"
	s.p2_id = StringName(a[0]) if a.size() > 0 else &"kairo"
	s.arena_id = StringName(a[1]) if a.size() > 1 else &"ascendant"
	ModeFlow.setup = s
	scene = (load(ScenePaths.COMBAT_GREYBOX) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	# P2 stands still (training dummy), whatever the match rules
	scene.set("p2_mode", 3)
	scene.call("_apply_p2_mode")
	var plan: String = a[2] if a.size() > 2 else DEFAULT_PLAN
	for step: String in plan.split(","):
		var p: PackedStringArray = step.split(":")
		match p[0]:
			"wait":
				for _i: int in int(p[1]):
					await process_frame
			"near":
				var guard: int = 0
				while _sep() > float(p[1]) and guard < 600:
					_hold(["fwd"], true)
					await process_frame
					guard += 1
				_hold(["fwd"], false)
				for _i: int in 8:
					await process_frame
			"press":
				var acts: PackedStringArray = p[1].split("+")
				_hold(acts, true)
				for _i: int in int(p[2]):
					await process_frame
				_hold(acts, false)
			"meter":
				var sim: CombatSimulation = scene.get("simulation")
				sim.fighters[0].meter = sim.tuning.meter_max
	quit()


func _sep() -> float:
	var sim: CombatSimulation = scene.get("simulation")
	return absf(sim.fighters[1].position_x - sim.fighters[0].position_x)


func _hold(acts: PackedStringArray, on: bool) -> void:
	var sim: CombatSimulation = scene.get("simulation")
	for n: String in acts:
		var act: StringName
		if n == "fwd":
			act = &"move_right" if sim.fighters[0].facing > 0 else &"move_left"
		else:
			act = NAMES.get(n, &"")
		if act == &"":
			continue
		if on:
			Input.action_press(act)
		else:
			Input.action_release(act)

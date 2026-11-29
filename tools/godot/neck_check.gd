extends SceneTree
## D-160 item 3: is the head sinking into the shoulders? Per frame: the neck bone length (Neck ->
## Head joints), the head's height above the shoulder line (Head joint to the midpoint of the two
## shoulder joints, along the chest's up), and the jaw's distance from each shoulder joint, as
## shares of the first frame (1.00 = the idle's neck).
##   godot --headless --path . --script res://tools/godot/neck_check.gd -- [clip]

var sk: Skeleton3D


func _o(n: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(n)).origin


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var clip: String = a[0] if a.size() > 0 else "KAIRO_KICK_SPIN_01"
	var def: FighterDefinition = load("res://data/fighters/kairo.tres")
	var m: Node3D = def.model_scene.instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	await process_frame
	ap.play(StringName(clip))
	ap.pause()
	var n: int = int(round(ap.current_animation_length * 60.0)) + 1
	var base: Array = []
	var lo: Array = [9.0, 9.0, 9.0, 9.0]
	for f: int in n:
		ap.seek(f / 60.0, true)
		sk.force_update_all_bone_transforms()
		var neck: float = (_o("Head") - _o("Neck")).length()
		var sh_mid: Vector3 = (_o("LeftUpperArm") + _o("RightUpperArm")) * 0.5
		var cu: Vector3 = (sh_mid - _o("Hips")).normalized()
		var above: float = (_o("Head") - sh_mid).dot(cu)
		var jaw: Vector3 = _o("Head") + Vector3(0, -0.04, 0)
		var dl: float = (jaw - _o("LeftUpperArm")).length()
		var dr: float = (jaw - _o("RightUpperArm")).length()
		var v: Array = [neck, above, dl, dr]
		if f == 0:
			base = v
		var r: Array = []
		for i: int in 4:
			r.append(v[i] / base[i])
			lo[i] = minf(lo[i], r[i])
		print("N f%2d neck %.3f m (%.2f)  head above shoulders %.3f m (%.2f)  jaw-L shoulder %.2f  jaw-R shoulder %.2f" % [f + 1, neck, r[0], above, r[1], r[2], r[3]])
	print("NECK least: neck length %.2f, head above shoulders %.2f, jaw to left shoulder %.2f, to right %.2f of the idle (need >= 0.90)" % lo)
	quit()

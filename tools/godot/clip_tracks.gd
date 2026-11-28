extends SceneTree
## Lists a clip's tracks (type, bone, key count) and how far the Root bone and
## the Hips rotate/move over the clip (D-151 diagnosis). Usage: -- <clip>
func _initialize() -> void:
	_go()

func _go() -> void:
	var m: Node3D = (load("res://assets/characters/kairo/kairo.glb") as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var clip: String = OS.get_cmdline_user_args()[0]
	var a: Animation = ap.get_animation(clip)
	print("clip %s length %.3f s, %d tracks, loop %d" % [clip, a.length, a.get_track_count(), a.loop_mode])
	var kinds := {Animation.TYPE_POSITION_3D: "pos", Animation.TYPE_ROTATION_3D: "rot", Animation.TYPE_SCALE_3D: "scale"}
	var by_bone: Dictionary = {}
	for t in a.get_track_count():
		var bone: String = String(a.track_get_path(t)).get_slice(":", 1)
		by_bone[bone] = by_bone.get(bone, "") + "%s(%d) " % [kinds.get(a.track_get_type(t), str(a.track_get_type(t))), a.track_get_key_count(t)]
	for b in by_bone:
		print("  %-16s %s" % [b, by_bone[b]])
	for b in ["Root", "Hips"]:
		for t in a.get_track_count():
			if String(a.track_get_path(t)).ends_with(":" + b) and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				var q0: Quaternion = a.track_get_key_value(t, 0)
				var mx: float = 0.0
				for k in a.track_get_key_count(t):
					mx = maxf(mx, rad_to_deg(q0.angle_to(a.track_get_key_value(t, k))))
				print("  %s rotates up to %.1f deg from its first key" % [b, mx])
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	print("skeleton children (modifiers etc.):", sk.get_children().map(func(c): return c.get_class()))
	quit()

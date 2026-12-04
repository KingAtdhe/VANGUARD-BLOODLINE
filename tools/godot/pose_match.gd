extends SceneTree
## D-174c: one frame of a clip, seen from the front three-quarter the owner's reference pictures use, plus
## the main joint positions printed in his own frame (fwd = toward the opponent, side = + his left, up), to
## compare a keyed pose against a reference picture.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/pose_match.gd \
##         -- <fighter_id> <SUFFIX> <frame> <out.png> [yaw_deg]
## yaw_deg turns the camera round him from straight in front (0) toward his lead side (+).
## D-174e: optional environment - PM_CAMH camera height (1.6), PM_LOOKH look-at height (0.8), PM_FOV (32),
## PM_W / PM_H image size (700 x 1000), PM_BG "r,g,b" background (a flat key colour for overlays). Each joint
## is also printed with its pixel position in the image ("px x y"), for comparing with a picture's joints.

const BONES: Array[String] = ["Head", "Neck", "Chest", "Hips", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"LeftHandMiddle2", "RightUpperArm", "RightLowerArm", "RightHand", "RightHandMiddle2", "LeftUpperLeg",
	"LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]


func envf(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % a[0])
	var frame: int = int(a[2])
	var yaw: float = float(a[4]) if a.size() > 4 else 20.0
	# D-174e: a SubViewport of the asked size (the window's own size is not settable under xvfb: renders came
	# out 1200 x 540 whatever root.size said)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(envf("PM_W", 700)), int(envf("PM_H", 1000)))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.1, 0.1)
	if OS.get_environment("PM_BG") != "":
		var c: PackedStringArray = OS.get_environment("PM_BG").split(",")
		env.environment.background_color = Color(float(c[0]), float(c[1]), float(c[2]))
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 60, 0)
	vp.add_child(sun)
	var model: Node3D = def.model_scene.instantiate()
	ModelUtil.prepare(model)
	model.rotation.y = deg_to_rad(90.0)          # faces +X
	vp.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var anim := StringName("%s_%s" % [a[0].to_upper(), a[1]])
	ap.play(anim)
	ap.pause()
	ap.seek(float(frame - 1) / 60.0, true)
	var cam := Camera3D.new()
	cam.fov = envf("PM_FOV", 32.0)
	vp.add_child(cam)
	cam.make_current()
	var r: float = float(OS.get_environment("PM_DIST")) if OS.get_environment("PM_DIST") != "" else 3.0
	await process_frame
	# +X = in front; -Z = his lead (left) side
	cam.look_at_from_position(Vector3(r * cos(deg_to_rad(yaw)), envf("PM_CAMH", 1.6), -r * sin(deg_to_rad(yaw))),
		Vector3(0, envf("PM_LOOKH", 0.8), 0), Vector3.UP)
	await process_frame
	await process_frame
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var line := ""
	for b: String in BONES:
		var i: int = sk.find_bone(b)
		if i < 0:
			continue
		var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
		var px: Vector2 = cam.unproject_position(p)
		line += "%s fwd %.2f side %.2f up %.2f px %.1f %.1f\n" % [b, p.x, -p.z, p.y, px.x, px.y]
	print(line)
	await RenderingServer.frame_post_draw
	var err: int = vp.get_texture().get_image().save_png(a[3])
	if err != OK:
		push_error("could not save %s (%d)" % [a[3], err])
	quit(0)

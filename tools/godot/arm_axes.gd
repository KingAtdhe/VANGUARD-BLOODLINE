extends SceneTree
## D-174e: the arm half of the rig inspection (rig_inspect.gd does the spine and legs). Owner, 4 Dec: "print
## every arm bone's local axes (upper arm, forearm, twist, hand) and test each one alone (rotate 30 deg per axis
## and render) so you know which axis bends, which twists and which swings".
##
##   godot --headless --path . --script res://tools/godot/arm_axes.gd -- <fighter> [<SUFFIX> <frame>]
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/arm_axes.gd -- \
##         <fighter> - 0 <out_dir>                 (also renders each 30-degree test to <out_dir>/<bone>_<axis>.png)
##
## Prints (model space: forward +Z, his left +X, up +Y):
##   1. the arm bones (and whether the rig has twist or clavicle bones) with each bone's three local axes;
##   2. each bone turned 30 degrees about each of its local axes on its own: how the bone's own direction
##      changed (0 = a pure roll / twist) and where the tip of the limb below went (bend / swing);
##   3. with a clip and a frame: for each arm the elbow's inside angle, the wrist bend (forearm vs hand), the
##      roll of the forearm and of the hand against their rest (what the skin was bound in: a roll here twists
##      the skin), the upper arm's angle out from the trunk, and where the fist sits against the hips.
const ARM: Array[String] = ["UpperArm", "LowerArm", "Hand"]
const AXES: Dictionary = {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}
var sk: Skeleton3D


func gpos(b: String) -> Vector3:
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin


func gbasis(b: String) -> Basis:
	return (sk.global_transform.basis * sk.get_bone_global_pose(sk.find_bone(b)).basis).orthonormalized()


func name_dir(v: Vector3) -> String:
	var parts: Array[String] = []
	if absf(v.z) > 0.01:
		parts.append("%s %.2f" % ["forward" if v.z > 0 else "back", absf(v.z)])
	if absf(v.y) > 0.01:
		parts.append("%s %.2f" % ["up" if v.y > 0 else "down", absf(v.y)])
	if absf(v.x) > 0.01:
		parts.append("%s %.2f" % ["to his left" if v.x > 0 else "to his right", absf(v.x)])
	return ", ".join(parts) if parts.size() > 0 else "no movement"


func tip_of(sd: String, b: String) -> String:
	## the joint at the end of bone b (for the hand: the middle finger's second joint, the front of the fist)
	match b:
		"UpperArm":
			return sd + "LowerArm"
		"LowerArm":
			return sd + "Hand"
	return sd + "HandMiddle2"


func twist_swing(d: Quaternion) -> Vector2:
	## a local rotation split into its roll about the bone's own axis (+Y) and the swing of that axis, degrees
	var tw: float = 2.0 * atan2(d.y, d.w)
	tw = wrapf(tw, -PI, PI)
	var q_tw := Quaternion(Vector3.UP, tw)
	var sw: Quaternion = d * q_tw.inverse()
	return Vector2(rad_to_deg(tw), rad_to_deg(sw.get_angle()))


func local_delta(b: String) -> Quaternion:
	var i: int = sk.find_bone(b)
	return sk.get_bone_rest(i).basis.get_rotation_quaternion().inverse() * sk.get_bone_pose_rotation(i)


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fighter: String = a[0] if a.size() > 0 else "kairo"
	var clip: String = a[1] if a.size() > 1 else "-"
	var frame: int = int(a[2]) if a.size() > 2 else 0
	var out_dir: String = a[3] if a.size() > 3 else ""
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % fighter)
	var model: Node3D = def.model_scene.instantiate()
	ModelUtil.prepare(model)
	root.add_child(model)
	for n: Node in model.find_children("*", "Skeleton3D", true, false):
		sk = n as Skeleton3D
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if ap:
		ap.stop()
	var cam: Camera3D = null
	if out_dir != "":
		root.size = Vector2i(420, 420)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.14, 0.13, 0.13)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(1, 1, 1)
		env.environment.ambient_light_energy = 0.8
		root.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, 20, 0)
		root.add_child(sun)
		cam = Camera3D.new()
		cam.fov = 40.0
		root.add_child(cam)
		cam.make_current()
	await process_frame
	sk.reset_bone_poses()
	sk.force_update_all_bone_transforms()

	print("ARM RIG %s" % fighter)
	var extra: Array[String] = []
	for i: int in sk.get_bone_count():
		var n: String = sk.get_bone_name(i)
		if n.contains("Twist") or n.contains("Shoulder") or n.contains("Clavicle") or n.contains("Roll"):
			extra.append(n)
	print("  twist / clavicle / roll bones: %s" % (", ".join(extra) if extra.size() > 0 else "NONE (the forearm's roll is carried by LowerArm and Hand alone; the shoulder by UpperArm alone)"))
	print("\n1. Rest axes (model space: forward +Z, his left +X, up +Y)")
	for sd: String in ["Left", "Right"]:
		for b: String in ARM:
			var bn: String = sd + b
			var i: int = sk.find_bone(bn)
			var bs: Basis = gbasis(bn)
			print("  %-14s parent %-12s len %.3f  X(%s)  Y(%s) = along the bone  Z(%s)" % [bn, sk.get_bone_name(sk.get_bone_parent(i)),
				gpos(bn).distance_to(gpos(tip_of(sd, b))), name_dir(bs.x), name_dir(bs.y), name_dir(bs.z)])

	print("\n2. Each bone turned 30 degrees about its own axes, from rest, alone")
	for sd: String in ["Left", "Right"]:
		for b: String in ARM:
			var bn: String = sd + b
			var i: int = sk.find_bone(bn)
			var tip: String = tip_of(sd, b)
			sk.reset_bone_poses()
			sk.force_update_all_bone_transforms()
			var y0: Vector3 = gbasis(bn).y
			var t0: Vector3 = gpos(tip)
			var hand0: Vector3 = gpos(sd + "HandMiddle2")
			for ax: String in ["x", "y", "z"]:
				sk.reset_bone_poses()
				sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(AXES[ax], deg_to_rad(30.0)))
				sk.force_update_all_bone_transforms()
				var turn: float = rad_to_deg(y0.angle_to(gbasis(bn).y))
				var kind: String = "TWIST (roll about the bone)" if turn < 3.0 else "bend/swing"
				print("  %-14s +30 about local %s: bone axis moved %4.1f deg -> %-27s tip %s; fist %s" % [bn, ax, turn, kind,
					name_dir(gpos(tip) - t0), name_dir(gpos(sd + "HandMiddle2") - hand0)])
				if cam:
					var c: Vector3 = gpos(sd + "LowerArm")
					cam.look_at_from_position(c + Vector3(0.0, 0.15, 1.3), c, Vector3.UP)
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, bn, ax])
	sk.reset_bone_poses()
	sk.force_update_all_bone_transforms()

	if clip == "-" or ap == null:
		quit(0)
		return
	var anim := StringName("%s_%s" % [fighter.to_upper(), clip])
	ap.play(anim)
	ap.pause()
	ap.seek(float(frame - 1) / 60.0, true)
	await process_frame
	sk.force_update_all_bone_transforms()
	print("\n3. %s frame %d" % [anim, frame])
	var hips: Vector3 = gpos("Hips")
	var chest: Vector3 = gpos("Chest")
	var up_trunk: Vector3 = (gpos("Neck") - hips).normalized()
	for sd: String in ["Left", "Right"]:
		var s: Vector3 = gpos(sd + "UpperArm")
		var e: Vector3 = gpos(sd + "LowerArm")
		var w: Vector3 = gpos(sd + "Hand")
		var k: Vector3 = gpos(sd + "HandMiddle2")
		var elbow_in: float = 180.0 - rad_to_deg((e - s).angle_to(w - e))
		var wrist_bend: float = rad_to_deg((w - e).angle_to(k - w))
		var fore: Vector2 = twist_swing(local_delta(sd + "LowerArm"))
		var hand: Vector2 = twist_swing(local_delta(sd + "Hand"))
		var upper: Vector2 = twist_swing(local_delta(sd + "UpperArm"))
		var out_from_trunk: float = rad_to_deg((e - s).angle_to(-up_trunk))
		var thigh: Vector3 = gpos(sd + "UpperLeg")
		print("  %s arm: elbow inside angle %.0f deg; wrist bend %.0f deg; forearm roll vs rest %.0f deg (swing %.0f);" % [sd, elbow_in, wrist_bend, fore.x, fore.y])
		print("      hand roll vs forearm %.0f deg (bend %.0f); upper arm roll vs rest %.0f deg; upper arm %.0f deg out from the trunk line" % [hand.x, hand.y, upper.x, out_from_trunk])
		print("      elbow  side %+.2f fwd %+.2f up %.2f | wrist side %+.2f fwd %+.2f up %.2f | hip joint side %+.2f up %.2f" % [e.x, e.z, e.y, w.x, w.z, w.y, thigh.x, thigh.y])
		var fist_dir: Vector3 = (k - w).normalized()
		print("      hand points %s" % name_dir(fist_dir))
	print("  hips up %.2f, chest up %.2f" % [hips.y, chest.y])
	# the feet: how far each toe line is turned out from the pelvis' facing (flat on the floor), and the ankles
	var hl: Vector3 = gpos("LeftUpperLeg") - gpos("RightUpperLeg")
	var face := Vector3(-hl.z, 0.0, hl.x).normalized()        # perpendicular to the hip line, toward the front
	if face.z < 0.0:
		face = -face
	print("  pelvis faces %.0f deg from straight ahead (+ toward his left)" % rad_to_deg(atan2(face.x, face.z)))
	for sd: String in ["Left", "Right"]:
		var fb: Basis = gbasis(sd + "Foot")
		var toe: Vector3 = fb.y
		toe.y = 0.0
		toe = toe.normalized()
		var out_deg: float = rad_to_deg(face.signed_angle_to(toe, Vector3.UP))
		var ank: Vector3 = gpos(sd + "Foot")
		# + = toes turned out to that foot's own side
		print("  %s foot: toes turned out %.0f deg from the pelvis' facing; ankle side %+.2f fwd %+.2f up %.2f" % [sd,
			out_deg if sd == "Left" else -out_deg, ank.x, ank.z, ank.y])
	print("  stance width (ankle to ankle) %.2f m; shoulder joints %.2f m apart" % [gpos("LeftFoot").distance_to(gpos("RightFoot")),
		gpos("LeftUpperArm").distance_to(gpos("RightUpperArm"))])
	quit(0)

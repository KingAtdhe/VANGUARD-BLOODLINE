extends SceneTree
## D-174e: the owner's checklist for the power-up stance, measured on the game model as Godot plays it.
##   godot --headless --path . --script res://tools/godot/powerup_check.gd -- <fighter> <CLIP_SUFFIX> <frame> [frame...]
## Per frame (1-based, like pose_match.gd):
##   knee        interior angle at each knee (180 = straight; her target 100-110)
##   knee_out    how far each knee sits outside its foot's line (m, + = out over/past the toes: never caving in)
##   toe_out     each foot's turn-out from the pelvis' forward direction (deg; her target right ~40, left ~25)
##   foot_pitch  each foot's tilt against its rest pose (deg, 0 = flat as in rest) and the ankle height change (m)
##   stance      ankle-to-ankle span / shoulder-joint span; the pelvis' forward tilt
##   lean        trunk (hips -> neck) forward of vertical (deg; target 10-15 plus the rounded back)
##   elbow       interior angle (target ~90)
##   arm_out     upper arm away from the trunk's down line (deg; target ~40), and its side/back components
##   forearm_tw  forearm twist against the upper arm about the forearm's length (deg; keep under ~60)
##   wrist       hand against forearm: bend (swing, deg; target ~0 = straight wrist) and twist (deg; target ~0)
##   fist        fist centre height over the floor and its side offset outside the hip joint (m)
##   clear       smallest gap fist-to-thigh and elbow-to-trunk surface (m, < 0 = clipping), rough capsule radii
##   head        face direction below horizontal (deg, + = looking down; target ~0..10: chin down, eyes forward)

const FIST: float = 0.05     # wrist -> fist centre along the hand
const R_THIGH: float = 0.085
const R_FIST: float = 0.045
const R_TRUNK: float = 0.15
const R_ARM: float = 0.05
var sk: Skeleton3D


func gb(b: String) -> Transform3D:
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))


func gr(b: String) -> Transform3D:
	return sk.global_transform * sk.get_bone_global_rest(sk.find_bone(b))


func p(b: String) -> Vector3:
	return gb(b).origin


func ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.normalized().angle_to(b.normalized()))


func seg_dist(x: Vector3, a: Vector3, b: Vector3) -> float:
	var ab: Vector3 = b - a
	var t: float = clampf((x - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return (a + ab * t).distance_to(x)


func swing_twist(child: String, parent: String) -> Vector2:
	# rotation of child relative to parent, against the same relation at rest; returns (swing, twist) degrees,
	# the twist about the child's own length (+Y)
	var rel_now: Basis = gb(parent).basis.orthonormalized().inverse() * gb(child).basis.orthonormalized()
	var rel_rest: Basis = gr(parent).basis.orthonormalized().inverse() * gr(child).basis.orthonormalized()
	var q: Quaternion = (rel_rest.inverse() * rel_now).get_rotation_quaternion()
	var tw: float = rad_to_deg(2.0 * atan2(q.y, q.w))
	tw = wrapf(tw, -180.0, 180.0)
	var tq := Quaternion(Vector3.UP, deg_to_rad(tw))
	var sw: Quaternion = q * tq.inverse()
	return Vector2(rad_to_deg(sw.get_angle()), tw)


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var def: FighterDefinition = load("res://data/fighters/%s.tres" % a[0])
	var model: Node3D = def.model_scene.instantiate()
	ModelUtil.prepare(model)
	root.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	sk = model.find_child("Skeleton3D", true, false) as Skeleton3D
	ap.play(StringName("%s_%s" % [a[0].to_upper(), a[1]]))
	ap.pause()
	for i: int in range(2, a.size()):
		var fr: int = int(a[i])
		ap.seek(float(fr - 1) / 60.0, true)
		await process_frame
		var up := Vector3.UP
		var lat: Vector3 = (p("LeftUpperLeg") - p("RightUpperLeg"))
		var pfwd: Vector3 = lat.cross(up).normalized()          # pelvis forward (+Z at rest)
		var trunk: Vector3 = p("Neck") - p("Hips")
		var out: String = "== frame %d\n" % fr
		# legs
		var kn: Array[String] = []
		var to: Array[String] = []
		var fp: Array[String] = []
		for s: String in ["Left", "Right"]:
			var hip: Vector3 = p(s + "UpperLeg")
			var knee: Vector3 = p(s + "LowerLeg")
			var ank: Vector3 = p(s + "Foot")
			var fdir: Vector3 = gb(s + "Foot").basis.y.normalized()
			var fflat := Vector3(fdir.x, 0, fdir.z).normalized()
			var side_sign: float = 1.0 if s == "Left" else -1.0
			# knee outside the hip->toe line: signed sideways distance of the knee from the plane through hip and
			# ankle that contains the foot's direction (+ = toward his own side)
			var toe_pt: Vector3 = ank + fflat * 0.15
			var n: Vector3 = (toe_pt - hip).cross(ank - hip).normalized()
			var off: float = (knee - hip).dot(n)
			if n.x * side_sign < 0.0:
				off = -off
			kn.append("%s %.0f (out %+.3f)" % [s, ang(hip - knee, ank - knee), off])
			var tout: float = rad_to_deg(atan2(fflat.cross(pfwd).y, fflat.dot(pfwd)))
			to.append("%s %.0f" % [s, tout * (-side_sign)])
			var rdir: Vector3 = gr(s + "Foot").basis.y.normalized()
			var pitch_now: float = rad_to_deg(asin(clampf(fdir.y, -1, 1)))
			var pitch_rest: float = rad_to_deg(asin(clampf(rdir.y, -1, 1)))
			fp.append("%s %+.1f deg, ankle %+.3f m" % [s, pitch_now - pitch_rest, ank.y - gr(s + "Foot").origin.y])
		out += "  knee       %s\n  toe_out    %s (+ = out)\n  foot_pitch %s\n" % [", ".join(kn), ", ".join(to), ", ".join(fp)]
		var span: float = Vector2(p("LeftFoot").x - p("RightFoot").x, p("LeftFoot").z - p("RightFoot").z).length()
		var sspan: float = p("LeftUpperArm").distance_to(p("RightUpperArm"))
		var ptilt: float = ang(p("Spine") - p("Hips"), up)
		out += "  stance     ankles %.2f m = %.2f x shoulder joints (%.2f); hips %.2f m high; pelvis->spine %.0f deg off vertical\n" % [
			span, span / sspan, sspan, p("Hips").y, ptilt]
		var tf: float = rad_to_deg(atan2(trunk.dot(pfwd), trunk.y))
		out += "  lean       hips->neck %.0f deg forward; chest->neck %.0f deg forward\n" % [tf,
			rad_to_deg(atan2((p("Neck") - p("Chest")).dot(pfwd), (p("Neck") - p("Chest")).y))]
		for s: String in ["Left", "Right"]:
			var sh: Vector3 = p(s + "UpperArm")
			var el: Vector3 = p(s + "LowerArm")
			var wr: Vector3 = p(s + "Hand")
			var ua: Vector3 = el - sh
			var side_sign: float = 1.0 if s == "Left" else -1.0
			var fa: Vector3 = wr - el
			var fw: Vector2 = swing_twist(s + "LowerArm", s + "UpperArm")
			var wt: Vector2 = swing_twist(s + "Hand", s + "LowerArm")
			var hand_y: Vector3 = gb(s + "Hand").basis.y.normalized()
			var fist: Vector3 = wr + hand_y * FIST
			var lat_n: Vector3 = lat.normalized()
			out += "  %s arm  elbow %.0f; arm_out %.0f (side %+.2f, back %+.2f, down %.2f); forearm dir side %+.2f fwd %+.2f down %+.2f\n" % [
				s, ang(sh - el, wr - el), ang(ua, -trunk), ua.dot(lat_n) * side_sign, -ua.dot(pfwd), -ua.y,
				fa.normalized().dot(lat_n) * side_sign, fa.normalized().dot(pfwd), -fa.normalized().y]
			out += "            forearm_tw %+.0f (elbow swing %.0f); wrist bend %.0f twist %+.0f; fist %.2f m high, %+.2f outside the hip joint, %+.2f in front of the hips\n" % [
				fw.y, fw.x, wt.x, wt.y, fist.y, (fist - p(s + "UpperLeg")).dot(lat_n) * side_sign, (fist - p("Hips")).dot(pfwd)]
			var thigh_gap: float = minf(seg_dist(fist, p("LeftUpperLeg"), p("LeftLowerLeg")), seg_dist(fist, p("RightUpperLeg"), p("RightLowerLeg"))) - R_THIGH - R_FIST
			var trunk_gap: float = seg_dist(el, p("Hips"), p("Neck")) - R_TRUNK - R_ARM
			out += "            clear fist-thigh %+.3f, elbow-trunk %+.3f\n" % [thigh_gap, trunk_gap]
		var hb: Basis = gb("Head").basis.orthonormalized()
		var face: Vector3 = hb.z.normalized()
		out += "  head       face %.0f deg below horizontal; head %.2f m high, %.2f in front of the hips; neck->head %.0f deg forward\n" % [
			rad_to_deg(asin(clampf(-face.y, -1, 1))), p("Head").y, (p("Head") - p("Hips")).dot(pfwd),
			rad_to_deg(atan2((p("Head") - p("Neck")).dot(pfwd), (p("Head") - p("Neck")).y))]
		print(out)
	quit(0)

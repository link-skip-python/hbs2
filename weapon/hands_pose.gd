class_name HandsPose
extends SkeletonModifier3D

const SIDES := ["L", "R"]

var hands: Hands
var _rest := {}
var last := {}

func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or hands == null:
		return
	if _rest.is_empty():
		for side: String in SIDES:
			_rest[side] = _measure(skel, side)
	var to_skel := skel.global_transform.affine_inverse()
	_solve(skel, "L", to_skel * hands.target_l.global_transform, hands.curl_l, hands.reach_l, hands.shoulder_l)
	_solve(skel, "R", to_skel * hands.target_r.global_transform, hands.curl_r, hands.reach_r, hands.shoulder_r)

static func _frame(along: Vector3, side: Vector3) -> Basis:
	var x := along.normalized()
	var z := x.cross(side).normalized()
	return Basis(x, z.cross(x), z)

func _measure(skel: Skeleton3D, side: String) -> Dictionary:
	var b := func(part: String) -> int: return skel.find_bone("Bip01 %s %s" % [side, part])
	var at := func(part: String) -> Vector3: return skel.get_bone_global_rest(b.call(part)).origin
	var s: Vector3 = at.call("UpperArm")
	var e: Vector3 = at.call("Forearm")
	var w: Vector3 = at.call("Hand")
	var roots: Vector3 = (at.call("Finger1") + at.call("Finger2") + at.call("Finger3") + at.call("Finger4")) / 4.0
	var fingers: Vector3 = (at.call("Finger2") - w).normalized()
	var across: Vector3 = at.call("Finger1") - at.call("Finger4")
	var palm := across.cross(fingers).normalized()
	if (palm.x > 0.0) == (side == "L"):
		palm = -palm
	var chains := []
	for f in 5:
		chains.append([b.call("Finger%d" % f), b.call("Finger%d1" % f), b.call("Finger%d2" % f)])
	return {"upper": b.call("UpperArm"), "fore": b.call("Forearm"), "hand": b.call("Hand"),
		"s": s, "e": e, "w": w, "l1": s.distance_to(e), "l2": e.distance_to(w),
		"bend": (e - s).cross(w - e).normalized(),
		"hand_frame": _frame(fingers, palm), "palm": w.lerp(roots, 0.55) + palm * 0.018 - w,
		"thumb": (at.call("Finger02") - at.call("Finger0")).normalized(), "chains": chains}

func _solve(skel: Skeleton3D, side: String, target: Transform3D, curl: PackedFloat32Array, reach: float, shift: Vector3) -> void:
	var r: Dictionary = _rest[side]
	var out := 1.0 if side == "L" else -1.0

	var turn: Basis = _frame(target.basis.x, target.basis.y) * (r.hand_frame as Basis).inverse()
	var wrist: Vector3 = target.origin - turn * (r.palm as Vector3)
	var s: Vector3 = r.s + shift
	if reach < 1.0:
		wrist = wrist.lerp(s + Vector3(out * 0.12, -0.55, -0.05), 1.0 - reach)
	var l1: float = r.l1
	var l2: float = r.l2
	var to := wrist - s
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := to.normalized()
	var pole := Vector3(out * 0.55, -1.0, -0.35)
	var bend := (pole - dir * dir.dot(pole)).normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var e := s + dir * a + bend * sqrt(maxf(l1 * l1 - a * a, 0.0))
	var w := s + dir * d
	last[side] = [wrist, w, s.distance_to(wrist), l1 + l2]
	var hinge := (e - s).cross(w - e)
	hinge = hinge.normalized() if hinge.length() > 1e-5 else bend.cross(dir).normalized()
	var rest_bend: Vector3 = r.bend
	var up_turn := _frame(e - s, hinge) * _frame(r.e - r.s, rest_bend).inverse()
	var fore_turn := _frame(w - e, hinge) * _frame(r.w - r.e, rest_bend).inverse()

	var axis := (w - e).normalized()
	var hand_side: Vector3 = turn * (r.hand_frame as Basis).y
	var fore_side: Vector3 = fore_turn * (r.hand_frame as Basis).y
	var roll := (fore_side - axis * axis.dot(fore_side)).signed_angle_to(hand_side - axis * axis.dot(hand_side), axis)
	fore_turn = Basis(axis, roll * 0.5) * fore_turn
	skel.set_bone_global_pose(r.upper, Transform3D(up_turn * skel.get_bone_global_rest(r.upper).basis, s))
	skel.set_bone_global_pose(r.fore, Transform3D(fore_turn * skel.get_bone_global_rest(r.fore).basis, e))
	skel.set_bone_global_pose(r.hand, Transform3D(turn * skel.get_bone_global_rest(r.hand).basis, w))

	var hand_frame: Basis = turn * (r.hand_frame as Basis)
	var palm := hand_frame.y
	for f in 5:
		var chain: Array = r.chains[f]
		var amount := curl[f]
		var shares := [0.35, 0.55, 0.5] if f == 0 else [0.9, 1.1, 0.75]
		for j in 3:
			var g := skel.get_bone_global_pose(chain[j])
			var along := (skel.get_bone_global_pose(chain[j + 1]).origin - g.origin) if j < 2 else g.origin - skel.get_bone_global_pose(chain[j - 1]).origin
			var bend_axis := along.cross(palm).normalized() if f > 0 else (turn * (r.thumb as Vector3)).cross(palm).normalized()
			if bend_axis.length() < 0.5:
				continue
			skel.set_bone_global_pose(chain[j], Transform3D(Basis(bend_axis, amount * shares[j]) * g.basis, g.origin))

class_name Grips

const AK_HIP := Vector3(0.10, -0.21, -0.24)
const AK_GRIP := Vector3(-0.276, -0.026, 0)

const AK_RIGHT := [Vector3(-0.298, -0.028, 0.022), Vector3(1.0, -0.35, 0.0), Vector3(0, 0, -1)]
const AK_LEFT := [Vector3(0.030, 0.004, -0.030), Vector3(0.45, -0.30, 0.85), Vector3(0, 0.75, 0.65)]

static func frame(at: Array) -> Transform3D:
	return Transform3D(HandsPose._frame(at[1], at[2]), at[0])

static func hold_ak(hands: Hands, gun: Node3D, grip_at: Vector3) -> void:
	var turn := Basis(Vector3.FORWARD, Vector3.UP, Vector3.FORWARD.cross(Vector3.UP))
	gun.transform = Transform3D(turn, hands.transform * grip_at - turn * AK_GRIP)
	put_on(hands, gun)

static func put_on(hands: Hands, gun: Node3D) -> void:
	for pair: Array in [[hands.target_r, AK_RIGHT], [hands.target_l, AK_LEFT]]:
		var target: Node3D = pair[0]
		if target.get_parent() != gun:
			if target.get_parent():
				target.get_parent().remove_child(target)
			gun.add_child(target)
		target.transform = frame(pair[1])

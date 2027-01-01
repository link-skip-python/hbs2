class_name Drive
extends Node3D

const TOP := 27.0
const BACK := 7.0
const WHEELBASE := 2.8

var game: Node
var car: Car
var speed := 0.0
var _cam := Camera3D.new()
var _look := 0.0
var _look_up := 0.25
var _cam_at := Vector3.ZERO
var _steer := 0.0
var _hit_wait := 0.0

static func near_car(player: Node3D) -> Car:
	var best: Car = null
	var least := 3.4
	for c: Car in Car.all:
		if not is_instance_valid(c) or c.wreck or absf(c.speed) > 2.5 or c.kind in ["cop", "ambulance"]:
			continue
		var d := c.global_position.distance_to(player.global_position)
		if d < least:
			least = d
			best = c
	return best

func get_in(p_game: Node, p_car: Car) -> void:
	game = p_game
	car = p_car
	name = "Drive"
	if game.get("traffic"):
		game.traffic.take(car)
	car.open("DoorFL", true)
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(car):
			car.open("DoorFL", false))
	car._play("car_door", -4.0)
	car.drive(true, false)
	var player: Player = game.player
	player.visible = false
	if game.get("me"):
		game.me.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.set_meta("layer", player.collision_layer)
	player.collision_layer = 0
	add_child(_cam)
	_cam.fov = 70.0
	_cam.far = 2000.0
	_cam_at = car.global_position - (-car.global_basis.z) * 7.5 + Vector3(0, 2.8, 0)
	_cam.global_position = _cam_at
	_cam.make_current()
	speed = 0.0

func get_out() -> void:
	var player: Player = game.player
	var side := car.global_transform * Vector3(-1.9, 0.0, -0.4)
	player.global_position = Vector3(side.x, Town.height_at(side) + 0.05, side.z)
	player.velocity = Vector3.ZERO
	player.collision_layer = player.get_meta("layer", 4)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.visible = true
	if game.get("me"):
		game.me.visible = true
	player.camera.make_current()
	car.open("DoorFL", true)
	var left := car
	get_tree().create_timer(0.8).timeout.connect(func() -> void:
		if is_instance_valid(left):
			left.open("DoorFL", false))
	car._play("car_door", -4.0)
	car.speed = 0.0
	car.drive(false)
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		game.pause()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		game.toggle_slow()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and absf(speed) < 4.0:
		get_viewport().set_input_as_handled()
		get_out()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look -= event.relative.x * 0.004
		_look_up = clampf(_look_up + event.relative.y * 0.003, -0.1, 0.9)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(car):
		if is_instance_valid(game) and game.player:
			game.player.process_mode = Node.PROCESS_MODE_INHERIT
			game.player.visible = true
			game.player.collision_layer = game.player.get_meta("layer", 4)
			game.player.camera.make_current()
		queue_free()
		return
	var gas := Input.is_physical_key_pressed(KEY_W)
	var brake := Input.is_physical_key_pressed(KEY_S)
	var hand := Input.is_physical_key_pressed(KEY_SPACE)
	var turn := float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D))
	if car.wreck:
		gas = false
		brake = true

	if gas and speed >= -0.5:
		speed += delta * lerpf(5.5, 1.6, speed / TOP)
	elif brake and speed > 0.5:
		speed -= delta * 13.0
	elif brake:
		speed = maxf(speed - delta * 4.0, -BACK)
	elif gas:
		speed += delta * 13.0
	else:
		speed = move_toward(speed, 0.0, delta * 2.2)
	if hand:
		speed = move_toward(speed, 0.0, delta * 9.0)
	speed = clampf(speed, -BACK, TOP)

	var aim := turn * lerpf(0.45, 0.07, clampf(absf(speed) / TOP, 0.0, 1.0))
	_steer = move_toward(_steer, aim, delta * (1.1 if absf(aim) > absf(_steer) else 1.8))
	var yaw := speed * tan(_steer) / WHEELBASE * (1.6 if hand and absf(speed) > 6.0 else 1.0)
	var basis := Basis(Vector3.UP, yaw * delta) * car.global_basis.orthonormalized()
	var fwd := -basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var next := car.global_position + fwd * speed * delta
	next.y = Town.height_at(next)
	if _blocked(next, basis):
		if absf(speed) > 6.0:
			car._play("metal_%d" % (randi() % 3), clampf(absf(speed) - 18.0, -12.0, 4.0))
			if absf(speed) > 16.0:
				car.health -= absf(speed)
		speed = -speed * 0.25
	else:
		car.global_position = next
	car.global_basis = Basis.looking_at(fwd, Vector3.UP)
	car.speed = speed
	_people(fwd, delta)
	game.player.global_position = car.global_position + Vector3(0, 0.1, 0)

	if not Input.get_last_mouse_velocity().length() > 1.0:
		_look = lerpf(_look, 0.0, 1.0 - exp(-1.2 * delta))
	var back := Basis(Vector3.UP, _look) * (-fwd)
	var goal := car.global_position + back * (7.0 + absf(speed) * 0.08) + Vector3(0, 1.6 + _look_up * 3.0, 0)
	_cam_at = _cam_at.lerp(goal, 1.0 - exp(-3.5 * delta))
	_cam.global_position = _cam_at
	_cam.look_at(car.global_position + Vector3(0, 1.3, 0), Vector3.UP)
	_cam.fov = lerpf(_cam.fov, 70.0 + absf(speed) * 0.45, 1.0 - exp(-3.0 * delta))

func _blocked(at: Vector3, basis: Basis) -> bool:
	var size: Array = Car.about().cars[car.kind].size
	var box := BoxShape3D.new()
	box.size = Vector3(float(size[0]) - 0.2, 0.7, float(size[2]) - 0.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(basis, at + Vector3(0, 0.75, 0))
	q.collision_mask = 1
	q.exclude = [car._body.get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 4):
		var other: Object = hit.collider
		if other is StaticBody3D and _is_ground(other as StaticBody3D, at):
			continue
		return true
	return false

func _is_ground(body: StaticBody3D, at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at + Vector3(0, -0.4, 0), 1)
	ray.exclude = [car._body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider != body:
		return false
	return (hit.position as Vector3).y < at.y + 0.35

func _people(fwd: Vector3, delta: float) -> void:
	_hit_wait -= delta
	if not game.get("people") or absf(speed) < 1.0:
		return
	var back := car.global_transform.affine_inverse()
	var half := car.long_() / 2.0
	for p: Npc in game.people:
		if not p.visible or p.riding or p.state == Npc.State.DEAD or p.global_position.distance_squared_to(car.global_position) > 50.0:
			continue
		var l := back * p.global_position
		var front := l.z < -half + 1.2 and l.z > -half - 0.6 if speed > 0.0 else l.z > half - 1.2 and l.z < half + 0.6
		if absf(l.x) > 1.25 or not front:
			continue
		if absf(speed) > 6.0:
			p.die(p.middle_of(), fwd * signf(speed) * absf(speed) * 1.4 + Vector3(0, absf(speed) * 0.35, 0))
			car._play("kick", 0.0, 0.8)
			speed *= 0.82
		else:
			p.global_position += car.global_basis.x * (1.0 if l.x >= 0.0 else -1.0) * delta * 4.0
			if p.state < Npc.State.FLEE and _hit_wait <= 0.0:
				_hit_wait = 1.0
				p.panic()

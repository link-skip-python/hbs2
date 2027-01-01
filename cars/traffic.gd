class_name Traffic
extends Node3D

const MOVING := 22
const PARKED := 26
const NEAR := 210.0
const PLACE := Vector2(70.0, 170.0)
const KINDS := ["sedan", "sedan", "taxi", "pickup", "van", "wagon", "wagon"]
const CYCLE := 30.0
const SAFE := 9.0
const SEATED := 75.0

var game: Node
var plan: CityPlan
var cars: Array[Dictionary] = []
var parked: Array[Car] = []
var _lamps: MultiMesh
var _heads: Array[Array] = []
var _clock := 0.0
var _check := 0.0

func setup(p_game: Node, p_plan: CityPlan) -> void:
	game = p_game
	plan = p_plan
	name = "Traffic"
	_lights()
	for k in MOVING:
		var c := _spawn_moving()
		if c.is_empty():
			break
	for k in PARKED:
		_park(Car.make(KINDS.pick_random(), randi() % Car.COLOURS.size()), true)

const DIRS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]

func _junction(i: int, j: int) -> Vector3:
	return Vector3(plan.xs[i], 0, plan.zs[j])

func _valid(i: int, j: int) -> bool:
	return i >= 0 and j >= 0 and i <= CityPlan.N and j <= CityPlan.N

func _lane(i: int, j: int, dir: int) -> Vector3:
	var d := DIRS[dir]
	var heading := Vector3(d.x, 0, d.y)
	var right := heading.cross(Vector3.UP)
	var width: float = plan.wx[i] if d.x == 0 else plan.wz[j]
	return right * (width * 0.2 if width >= CityPlan.AVENUE - 0.1 else 2.6)

func _half(i: int, j: int, dir: int) -> float:
	var d := DIRS[dir]
	return (plan.wz[j] if d.x == 0 else plan.wx[i]) / 2.0

func _straight(i: int, j: int, dir: int) -> Array:
	var d := DIRS[dir]
	var heading := Vector3(d.x, 0, d.y)
	var lane := _lane(i, j, dir)
	var a := _junction(i, j) + lane + heading * (_half(i, j, dir) + 0.5)
	var b := _junction(i + d.x, j + d.y) + lane - heading * (_half(i + d.x, j + d.y, dir) + 0.5)
	return [a, (a + b) / 2.0, b, a.distance_to(b)]

func _turn(i: int, j: int, from: int, to: int) -> Array:
	var din := DIRS[from]
	var dout := DIRS[to]
	var hin := Vector3(din.x, 0, din.y)
	var hout := Vector3(dout.x, 0, dout.y)
	var mid := _junction(i, j)
	var a := mid + _lane(i, j, from) - hin * (_half(i, j, from) + 0.5)
	var b := mid + _lane(i, j, to) + hout * (_half(i, j, to) + 0.5)
	var corner := (a + b) / 2.0
	if from != to:
		var la := _lane(i, j, from)
		var lb := _lane(i, j, to)
		corner = mid + Vector3(la.x + lb.x, 0, la.z + lb.z)
	var length := a.distance_to(corner) + corner.distance_to(b)
	return [a, corner, b, length * 0.92]

static func _bezier(leg: Array, t: float) -> Vector3:
	var u := 1.0 - t
	return (leg[0] as Vector3) * u * u + (leg[1] as Vector3) * 2.0 * u * t + (leg[2] as Vector3) * t * t

func _next_dir(i: int, j: int, dir: int) -> int:
	var options := []
	for k: int in [dir, dir, dir, (dir + 1) % 4, (dir + 3) % 4]:
		var d := DIRS[k]
		if _valid(i + d.x, j + d.y):
			options.append(k)
	return options.pick_random() if options.size() else (dir + 2) % 4

func light(i: int, j: int, axis: int) -> int:
	var t := fmod(_clock + (i + j) * 4.0, CYCLE)
	if axis == 1:
		t = fmod(t + CYCLE / 2.0, CYCLE)
	return 0 if t < 12.0 else 1 if t < 14.0 else 2

func _lights() -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.09
	pole.height = 3.4
	pole.radial_segments = 8
	var head := BoxMesh.new()
	head.size = Vector3(0.36, 0.95, 0.3)
	var lamp := SphereMesh.new()
	lamp.radius = 0.11
	lamp.height = 0.22
	lamp.radial_segments = 10
	lamp.rings = 5
	var places: Array[Transform3D] = []
	for i in CityPlan.N + 1:
		for j in CityPlan.N + 1:
			for dir in 4:
				var d := DIRS[dir]
				if not _valid(i - d.x, j - d.y):
					continue
				var heading := Vector3(d.x, 0, d.y)
				var right := heading.cross(Vector3.UP)
				var at := _junction(i, j) - heading * (_half(i, j, dir) + 1.0) + right * (_width_across(i, j, dir) / 2.0 + 0.8)
				at.y = Town.CURB
				places.append(Transform3D(Basis.looking_at(-heading), at))
				_heads.append([i, j, 0 if d.x == 0 else 1])
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.16, 0.17, 0.16)
	grey.roughness = 0.6
	grey.metallic = 0.5
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	poles.mesh = pole
	poles.instance_count = places.size()
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.mesh = head
	heads.instance_count = places.size()
	_lamps = MultiMesh.new()
	_lamps.transform_format = MultiMesh.TRANSFORM_3D
	_lamps.use_colors = true
	_lamps.mesh = lamp
	_lamps.instance_count = places.size() * 3
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	for k in places.size():
		var t := places[k]
		poles.set_instance_transform(k, Transform3D(Basis(), t.origin + Vector3(0, 1.7, 0)))
		heads.set_instance_transform(k, Transform3D(t.basis, t.origin + Vector3(0, 3.3, 0)))
		for l in 3:
			_lamps.set_instance_transform(k * 3 + l, Transform3D(t.basis, t.origin + Vector3(0, 3.6 - l * 0.3, 0) + t.basis * Vector3(0, 0, -0.16)))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.2, 3.4, 0.2)
		shape.shape = box
		shape.position = t.origin + Vector3(0, 1.7, 0)
		body.add_child(shape)
	for mm: MultiMesh in [poles, heads]:
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = grey
		add_child(inst)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = _lamps
	inst.material_override = glow
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_show_lights()

func _width_across(i: int, j: int, dir: int) -> float:
	var d := DIRS[dir]
	return plan.wx[i] if d.x == 0 else plan.wz[j]

func _show_lights() -> void:
	const ON := [Color(1.0, 0.12, 0.08), Color(1.0, 0.62, 0.05), Color(0.2, 1.0, 0.45)]
	for k in _heads.size():
		var h: Array = _heads[k]
		var state := light(h[0], h[1], h[2])
		for l in 3:
			var lit := (l == 0 and state == 2) or (l == 1 and state == 1) or (l == 2 and state == 0)
			_lamps.set_instance_color(k * 3 + l, ON[l] * (2.2 if lit else 0.08))

func take(car: Car) -> void:
	for c in cars.duplicate():
		if c.car == car:
			var driver: Npc = c.get("driver")
			if driver and is_instance_valid(driver) and driver.riding == car:
				driver.leave_car()
				driver._heard = game.player.global_position
				driver.panic()
			cars.erase(c)
	parked.erase(car)

static func _seat_of(car: Car) -> Vector3:
	var a: Dictionary = Car.about().cars.get(car.kind, Car.about().cars.sedan)
	return Vector3(-a.size[0] * 0.2, maxf(float(a.waist) - 0.47, 0.42), float(a.cabin[0]) + 0.95)

func _seat_drivers(me: Vector3) -> void:
	if not game.get("people"):
		return
	var camera := get_viewport().get_camera_3d()
	var busy := 0
	for c in cars:
		var driver: Npc = c.get("driver")
		if driver == null:
			continue
		if is_instance_valid(driver) and driver.riding == c.car and c.car.global_position.distance_to(me) > SEATED + 25.0 \
				and not (camera and camera.is_position_in_frustum(c.car.global_position)):
			driver.leave_car()
			c.driver = null
		else:
			busy += 1
	var most := clampi(game.people.size() / 3, 1, 8)
	if busy >= most:
		return
	var free: Array = game.people.filter(func(p: Npc) -> bool:
		return p.visible and not p.pooled and p.riding == null and not p is Officer and not p.cleaner \
			and p.state in [Npc.State.WALK, Npc.State.IDLE] and p.health >= 100 and not p.wounded and p.body.doll == null \
			and p.global_position.distance_to(me) > 30.0 and not (camera and camera.is_position_in_frustum(p.global_position + Vector3.UP)))
	var want: Array = cars.filter(func(c: Dictionary) -> bool:
		return c.get("driver") == null and not c.get("empty", false) and is_instance_valid(c.car) and not c.car.wreck \
			and c.car.health >= 100.0 and c.car.global_position.distance_to(me) < SEATED)
	want.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.car.global_position.distance_squared_to(me) < b.car.global_position.distance_squared_to(me))
	for c in want:
		if busy >= most or free.is_empty():
			break
		var driver: Npc = free.pop_back()
		driver.ride(c.car, _seat_of(c.car))
		c.driver = driver
		busy += 1

func _still_driven(c: Dictionary) -> bool:
	var driver: Npc = c.get("driver")
	if driver == null:
		return not c.get("empty", false)
	if not is_instance_valid(driver) or driver.riding != c.car or driver.state != Npc.State.HOME:
		if is_instance_valid(driver) and driver.riding == c.car:
			driver.leave_car()
		c.driver = null
		c.empty = true
		return false
	if c.car.health < 100.0 or c.car.wreck:
		driver.leave_car()
		driver._heard = game.player.global_position
		driver.panic()
		c.driver = null
		c.empty = true
		return false
	return true

func _around() -> Vector3:
	return game.player.global_position if game.get("player") else plan.center()

func _pick_road() -> Array:
	var me := _around()
	for tries in 60:
		var i := randi() % (CityPlan.N + 1)
		var j := randi() % (CityPlan.N + 1)
		var dir := randi() % 4
		var d := DIRS[dir]
		if not _valid(i + d.x, j + d.y):
			continue
		var mid := (_junction(i, j) + _junction(i + d.x, j + d.y)) / 2.0
		var far := Vector2(mid.x - me.x, mid.z - me.z).length()
		if far > PLACE.x and far < PLACE.y + 60.0:
			return [i, j, dir]
	return []

func _spawn_moving(c: Dictionary = {}) -> Dictionary:
	var road := _pick_road()
	if road.is_empty():
		return {}
	var fresh := c.is_empty()
	var car: Car = Car.make(KINDS.pick_random(), randi() % Car.COLOURS.size()) if fresh else c.car
	if fresh:
		add_child(car)
		car.drive(true, false)
	var leg := _straight(road[0], road[1], road[2])
	c.merge({"car": car, "legs": [leg], "leg": 0, "at": randf() * float(leg[3]) * 0.6, "speed": 8.0,
		"i": road[0] + DIRS[road[2]].x, "j": road[1] + DIRS[road[2]].y, "dir": road[2], "turning": false}, true)
	if fresh:
		cars.append(c)
	_place(c)
	return c

func _park(car: Car, first := false) -> void:
	var road := _pick_road()
	if road.is_empty():
		road = [3, 3, 0]
	var leg := _straight(road[0], road[1], road[2])
	var d := DIRS[road[2]]
	var heading := Vector3(d.x, 0, d.y)
	var right := heading.cross(Vector3.UP)
	var width := _width_across(road[0], road[1], road[2])
	var along := randf_range(10.0, maxf(11.0, float(leg[3]) - 10.0))
	var at := (leg[0] as Vector3) + heading * along
	at += right * (width / 2.0 - 1.25 - _lane(road[0], road[1], road[2]).length())
	if not car.is_inside_tree():
		add_child(car)
		parked.append(car)
	car.global_position = Vector3(at.x, 0.0, at.z)
	car.look_at(car.global_position + heading, Vector3.UP)
	car.speed = 0.0

func _place(c: Dictionary) -> void:
	var leg: Array = c.legs[c.leg]
	var t := clampf(float(c.at) / maxf(float(leg[3]), 0.01), 0.0, 1.0)
	var p := _bezier(leg, t)
	var ahead := _bezier(leg, minf(t + 0.02, 1.0)) - _bezier(leg, maxf(t - 0.02, 0.0))
	var car: Car = c.car
	car.global_position = p
	if ahead.length() > 0.01:
		car.look_at(p + ahead, Vector3.UP)

func _process(delta: float) -> void:
	_clock += delta
	if Engine.get_process_frames() % 10 == 0:
		_show_lights()
	var me := _around()
	for c in cars:
		_drive(c, delta, me)
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		_recycle(me)
		_seat_drivers(me)
		if "--traffic" in OS.get_cmdline_user_args():
			var moving := cars.filter(func(c: Dictionary) -> bool: return float(c.speed) > 0.5).size()
			var mean := 0.0
			for c in cars:
				mean += float(c.speed) / maxf(cars.size(), 1)
			var seated: Array = cars.filter(func(c: Dictionary) -> bool: return c.get("driver") != null)
			var gap := -1.0
			if seated:
				var d: Npc = seated[0].driver
				gap = d.global_position.distance_to(seated[0].car.global_transform * d._ride_seat)
			print("TRAFFIC cars %d moving %d mean %.1f m/s parked %d drivers %d (seat gap %.2f)" % [cars.size(), moving, mean, parked.size(), seated.size(), gap])

func _drive(c: Dictionary, delta: float, me: Vector3) -> void:
	var car: Car = c.car
	if not is_instance_valid(car):
		return
	if not _still_driven(c) or car.wreck or car.health < 100.0:
		c.speed = move_toward(c.speed, 0.0, delta * 9.0)
		car.speed = c.speed
		if c.speed > 0.0:
			_move(c, delta)
		elif car.driving:
			car.drive(false)
		return
	var leg: Array = c.legs[c.leg]
	var top := 13.0 if _width_across(c.i, c.j, c.dir) >= CityPlan.AVENUE - 0.1 else 10.0
	if c.turning:
		top = 6.0
	else:

		var left: float = float(leg[3]) - float(c.at)
		var state := light(c.i, c.j, 0 if DIRS[c.dir].x == 0 else 1)
		if state == 2 or (state == 1 and left > 10.0):
			top = minf(top, sqrt(2.0 * 6.0 * maxf(left - 1.0, 0.0)))

	var fwd := -car.global_basis.z
	var nose := car.global_position + fwd * (car.long_() / 2.0)
	for other in cars:
		if other == c or not is_instance_valid(other.car):
			continue
		top = minf(top, _gap_speed(nose, fwd, (other.car as Car).global_position, SAFE, 1.4))
	for p: Car in parked:
		top = minf(top, _gap_speed(nose, fwd, p.global_position, 4.0, 1.0))
	if game.get("people"):
		for p: Npc in game.people:
			if p.visible and not p.riding and p.global_position.distance_squared_to(nose) < 400.0:
				top = minf(top, _gap_speed(nose, fwd, p.global_position, 3.5, 1.5))
	if game.get("player"):
		top = minf(top, _gap_speed(nose, fwd, me, 4.0, 1.6))
	c.speed = move_toward(c.speed, top, delta * (8.0 if top < c.speed else 3.0))
	car.speed = c.speed
	_move(c, delta)

func _gap_speed(nose: Vector3, fwd: Vector3, what: Vector3, keep: float, wide: float) -> float:
	var to := what - nose
	to.y = 0.0
	var ahead := to.dot(fwd)
	if ahead < -1.0 or ahead > 30.0:
		return INF
	var side := (to - fwd * ahead).length()
	if side > wide:
		return INF
	return sqrt(2.0 * 7.0 * maxf(ahead - keep, 0.0))

func _move(c: Dictionary, delta: float) -> void:
	c.at = float(c.at) + float(c.speed) * delta
	var leg: Array = c.legs[c.leg]
	while float(c.at) >= float(leg[3]):
		c.at = float(c.at) - float(leg[3])
		if c.turning:
			c.turning = false
			var d := DIRS[c.dir]
			var from_i: int = c.i
			var from_j: int = c.j
			c.legs = [_straight(from_i, from_j, c.dir)]
			c.i = from_i + d.x
			c.j = from_j + d.y
		else:
			var to := _next_dir(c.i, c.j, c.dir)
			c.legs = [_turn(c.i, c.j, c.dir, to)]
			c.dir = to
			c.turning = true
		c.leg = 0
		leg = c.legs[0]
	_place(c)
	if c.speed > 1.0:
		_out_of_the_way(c.car, c.speed)

func _out_of_the_way(car: Car, speed: float) -> void:
	var back := car.global_transform.affine_inverse()
	var half := car.long_() / 2.0
	if game.get("people"):
		for p: Npc in game.people:
			if not p.visible or p.riding or p.body.doll or p.global_position.distance_squared_to(car.global_position) > 60.0:
				continue
			var l := back * p.global_position
			if absf(l.x) < 1.4 and l.z < half and l.z > -half - 1.5:
				p.global_position += car.global_basis.x * (1.0 if l.x >= 0.0 else -1.0) * get_process_delta_time() * 4.0
	var mine: Player = game.player
	if mine and not mine.is_down() and speed > 3.0:
		var l := back * mine.global_position
		if absf(l.x) < 1.2 and absf(l.y) < 0.8 and l.z < half and l.z > -half - 0.3:
			mine.knock(car.global_basis.x * (1.0 if l.x >= 0.0 else -1.0))

func _recycle(me: Vector3) -> void:
	for c in cars:
		var car: Car = c.car
		if not is_instance_valid(car) or car.wreck or car.health < 100.0:
			continue
		if Vector2(car.global_position.x - me.x, car.global_position.z - me.z).length() > NEAR:
			var driver: Npc = c.get("driver")
			if driver and is_instance_valid(driver) and driver.riding == car:
				driver.leave_car()
			c.driver = null
			c.empty = false
			_spawn_moving(c)
	for car in parked:
		if is_instance_valid(car) and not car.wreck and car.health >= 100.0 \
				and Vector2(car.global_position.x - me.x, car.global_position.z - me.z).length() > NEAR:
			_park(car)

	for c in cars.duplicate():
		var car: Car = c.car
		if not is_instance_valid(car) or ((car.wreck or car.health < 100.0) and car.global_position.distance_to(me) > NEAR * 1.5):
			if is_instance_valid(car):
				car.queue_free()
			cars.erase(c)
	while cars.size() < MOVING:
		if _spawn_moving().is_empty():
			break

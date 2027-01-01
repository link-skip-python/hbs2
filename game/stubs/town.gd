class_name Town
extends Node3D

const PLAZA := 18.0
const ROAD := 25.0
static var WALL := 33.0
const CURB := 0.12
const STOREY := 3.2
const ROWS := []

static var place: Town
static var kind := "town"
static var lawns: Array[Rect2] = []
static var roads: Array[Rect2] = []
static var wet: Array[ShaderMaterial] = []
static var plan: CityPlan

var inside := false
var crowd := 24
var flats: Array[Flat] = []
var weak: Array[Dictionary] = []
var spots: Array[Dictionary] = []
var progress := 0.0
var _region: NavigationRegion3D
var _places: Array[Vector3] = []
var city: City

static func make(_which: String) -> Town:
	kind = "town"
	place = Town.new()
	return place

static func storey(y: float) -> int:
	return 0 if y < 2.0 else clampi(floori((y + 0.2) / STOREY), 0, Blood.STOREYS - 1)

static func height_at(p: Vector3) -> float:
	if Insides.here:
		var f := Insides.here.floor_at(p)
		if not is_nan(f):
			return f
	if plan:
		return plan.height_at(p)
	var r := maxf(absf(p.x), absf(p.z))
	return 0.0 if r > PLAZA and r < ROAD else CURB

static func ground_at(p: Vector3) -> String:
	if plan and not plan.on_road(p) and (p.x < plan.west or p.x > plan.quay or p.z < plan.north or p.z > plan.south + CityPlan.PROMENADE):
		return "grass"
	if height_at(p) == 0.0:
		return "road"
	for area: Rect2 in lawns:
		if area.has_point(Vector2(p.x, p.z)):
			return "grass"
	return "stone"

static func worn(_m: StandardMaterial3D) -> void:
	pass

static func _surface(name: String, metres: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/ph/%s_diff.jpg" % name)
	m.normal_enabled = true
	m.normal_texture = load("res://textures/ph/%s_nor_gl.jpg" % name)
	var arm: Texture2D = load("res://textures/ph/%s_arm.jpg" % name)
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = arm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / metres
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func start(seat: int) -> Vector3:
	if plan:
		return plan.center() + Vector3(seat * 1.6 - 2.4, 0.02, 13.0)
	return Vector3(seat * 1.6 - 2.4, CURB, 12)

func stains() -> void:
	pass

func build() -> void:
	place = self
	plan = null
	WALL = 33.0
	lawns.clear()
	if not Engine.has_meta("lab"):
		city = City.new()
		add_child(city)
		plan = city.plan
		WALL = maxf(maxf(-plan.west, plan.east), maxf(-plan.north, plan.south))
		crowd = 3 if "--city" in OS.get_cmdline_user_args() else 30
		await city.build(func(f: float) -> void: progress = f * 0.5)
		_region = city.walk_region
		progress = 0.5
		return
	var road := _surface("asphalt_02", 4.0)
	var walk := _surface("concrete_pavement", 2.2)
	var plaza := _surface("large_grey_tiles", 3.2)
	var wall_looks := [_surface("brick_wall_001", 2.2), _surface("painted_plaster_wall", 2.5), _surface("concrete", 3.0)]
	_slab(Vector3(0, -0.5, 0), Vector3(220, 1, 220), road)
	_slab(Vector3(0, CURB / 2, 0), Vector3(PLAZA * 2, CURB, PLAZA * 2), plaza)
	if Engine.has_meta("lab"):
		crowd = 3
		_slab(Vector3(0, CURB + 2.0, 3.5), Vector3(10, 4, 0.4), wall_looks[0])
		_bake_navigation()
		progress = 0.5
		return
	const OUT := 60.0
	for s in [-1.0, 1.0]:
		_slab(Vector3(s * (ROAD + OUT) / 2, CURB / 2, 0), Vector3(OUT - ROAD, CURB, OUT * 2), walk)
		_slab(Vector3(0, CURB / 2, s * (ROAD + OUT) / 2), Vector3(ROAD * 2, CURB, OUT - ROAD), walk)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for side in 4:
		var x := -WALL - 2.0
		while x < WALL + 2.0:
			var w := rng.randf_range(7.0, 13.0)
			var h := STOREY * rng.randi_range(2, 7)
			var mid := Vector3(x + w / 2, CURB + h / 2, WALL + 6)
			var t := Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO)
			_slab(t * mid, Vector3(w, h, 12) if side % 2 == 0 else Vector3(12, h, w), wall_looks[rng.randi() % 3])
			x += w
	_bake_navigation()
	progress = 0.5

func _slab(at: Vector3, size: Vector3, look: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = look
	body.add_child(mesh)
	add_child(body)

func _bake_navigation() -> void:
	var nav := NavigationMesh.new()
	nav.agent_radius = 0.35
	nav.agent_height = 1.8
	nav.agent_max_climb = 0.3
	nav.cell_size = 0.25
	nav.cell_height = 0.1
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.filter_baking_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 30, 120))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nav, src)
	_region = NavigationRegion3D.new()
	_region.navigation_mesh = nav
	add_child(_region)

func ready_to_walk() -> bool:
	var corner := start(0) if plan else Vector3(PLAZA + 3, 0, 0)
	return NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, corner).distance_to(corner) < 2.0

func random_place() -> Vector3:
	if city:
		var around := start(0)
		var game := get_tree().get_first_node_in_group("game")
		if game and game.get("player"):
			around = game.player.global_position
		var near := city.spots.filter(func(s: Vector3) -> bool: return Vector2(s.x - around.x, s.z - around.z).length() < 70.0)
		var s: Vector3 = (near if near.size() > 4 else city.spots).pick_random()
		s += Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0))
		var on := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, s)
		return Vector3(on.x, height_at(on), on.z)
	if _places.is_empty():
		for i in 1200:
			var p := NavigationServer3D.region_get_random_point(_region.get_rid(), 1, true)
			if p.y < 1.0 and maxf(absf(p.x), absf(p.z)) < WALL - 0.5:
				_places.append(p)
			if _places.size() >= 400:
				break
	return _places.pick_random() if _places.size() else Vector3(0, CURB, 0)

func free_spot(_who: Npc, _last: Dictionary) -> Dictionary:
	return {}

func free_near(at: Vector3) -> Vector3:
	var found := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, at)
	return Vector3(found.x, at.y, found.z) if Vector2(found.x - at.x, found.z - at.z).length() < 1.5 else at

func shot_along(_from: Vector3, _to: Vector3) -> void:
	pass

func blast(_at: Vector3) -> void:
	pass

func floor_at(_p: Vector3) -> float:
	return 0.0

func _block(_center: Vector3, _size: Vector2, _yaw := 0.0) -> void:
	pass

func _prop(file: String, at: Vector3, yaw := 0.0, size := 1.0, _keep := Callable()) -> Node3D:
	var p: Node3D = load(file).instantiate()
	p.position = at
	p.rotation.y = yaw
	p.scale = Vector3.ONE * size
	add_child(p)
	return p

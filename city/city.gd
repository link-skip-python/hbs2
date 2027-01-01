class_name City
extends Node3D

const STOREY := 3.2
const BRANDS := ["Kessler's", "NOVA PHARMACY", "Bao House", "Copper Kettle", "MART 24", "Lucky Laundry", "Vinyl Vault",
	"Grind Coffee", "Okafor Barbers", "Fresh Fields", "Pawn & Gold", "Neon Noodle", "Marlow Books", "QuickFix Phones",
	"Rosa's Pizza", "Hart Hardware", "Bluefin Fish Bar", "Sunny Deli", "Iron & Ink Tattoo", "Cash Exchange",
	"Little Saigon", "Dockside Diner", "Velvet Nails", "Bright Optics", "Corner Shop", "Halden Bakery"]
const PROPS := "res://city/props/%s.glb"
const TERRAIN := 1100.0

var plan := CityPlan.new()
var kit := CityKit.new()
var mats := {}
var lots: Array[Rect2] = []
var walk_region: NavigationRegion3D
var road_region: NavigationRegion3D
var spots: Array[Vector3] = []
var _props := {}
var _prop_solid: Array[Array] = []
var _rng := RandomNumberGenerator.new()

var buildings: Array[Dictionary] = []
var _pending: Array[Dictionary] = []

func build(told: Callable) -> void:
	_rng.seed = 2026
	name = "City"
	_materials()
	_ground()
	await get_tree().process_frame
	var done := 0
	for b: Dictionary in plan.blocks:
		_block(b)
		done += 1
		if done % 4 == 0:
			told.call(0.1 + 0.6 * float(done) / plan.blocks.size())
			await get_tree().process_frame
	_markings()
	told.call(0.75)
	await get_tree().process_frame
	_terrain()
	told.call(0.85)
	await get_tree().process_frame
	_sea()
	_hill_trees()
	_commit_props()
	_navigation()
	_occlusion()
	told.call(1.0)

func _texture(file: String, metres: float, folder := "city") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/%s/%s_diff.jpg" % [folder, file])
	m.normal_enabled = true
	m.normal_texture = load("res://textures/%s/%s_nor_gl.jpg" % [folder, file])
	var arm: Texture2D = load("res://textures/%s/%s_arm.jpg" % [folder, file])
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = arm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_scale = Vector3(1.0 / metres, 1.0 / metres, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _materials() -> void:
	var facade := ShaderMaterial.new()
	facade.shader = load("res://city/facade.gdshader")
	facade.set_shader_parameter("walls_albedo", load("res://city/arrays/walls_albedo.jpg"))
	facade.set_shader_parameter("walls_normal", load("res://city/arrays/walls_normal.jpg"))
	facade.set_shader_parameter("walls_arm", load("res://city/arrays/walls_arm.jpg"))
	facade.set_shader_parameter("wall_metres", PackedFloat32Array(CityKit.WALL_METRES))
	mats.facade = facade
	mats.road = _texture("asphalt_02", 5.0, "ph")
	mats.walk = _texture("concrete_pavement", 2.2, "ph")
	mats.plaza = _texture("herringbone_concrete_tile", 2.5)
	mats.quay = _texture("concrete_wall_008", 4.0)
	mats.grass = _texture("leafy_grass", 3.0)
	mats.grass.albedo_color = Color(0.55, 0.82, 0.42)
	mats.clay = _texture("clay_roof_tiles_02", 3.0)
	mats.slate = _texture("grey_roof_tiles", 3.0)
	mats.iron = _texture("corrugated_iron", 2.5)
	mats.hedge = _texture("forest_ground_04", 2.0)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.86, 0.86, 0.82)
	paint.roughness = 0.75
	mats.paint = paint
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.85, 0.66, 0.12)
	yellow.roughness = 0.75
	mats.yellow = yellow
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.12, 0.12, 0.13)
	trim.roughness = 0.45
	trim.metallic = 0.4
	mats.trim = trim

func _ground() -> void:
	var holder := Node3D.new()
	holder.name = "Ground"
	add_child(holder)

	var r := Rect2(plan.west, plan.north, plan.east - plan.west, plan.south - plan.north)
	_flat("road", r, 0.0)
	kit.solid_box(Vector3(r.position.x, -1.0, r.position.y), Vector3(r.end.x, 0.0, r.end.y))

	var prom := Rect2(plan.west, plan.south, plan.quay - plan.west, CityPlan.PROMENADE)
	kit.box("plaza", Vector3(prom.position.x, -0.3, prom.position.y), Vector3(prom.end.x, Town.CURB, prom.end.y), Color.WHITE, true)
	var quay := Rect2(plan.east, plan.north - 40.0, CityPlan.QUAY, plan.south - plan.north + 40.0)
	kit.box("quay", Vector3(quay.position.x, CityPlan.SEA - 6.5, quay.position.y), Vector3(quay.end.x, Town.CURB, quay.end.y), Color.WHITE, true)
	kit.commit(holder, mats)

	var x := plan.west + 10.0
	while x < plan.east - 5.0:
		_add_prop("street_lamp_02", Vector3(x, Town.CURB, plan.south + CityPlan.PROMENADE - 0.8), PI, true)
		if _rng.randf() < 0.5:
			_add_prop("modular_street_seating", Vector3(x + 6.0, Town.CURB, plan.south + CityPlan.PROMENADE - 1.5), 0.0)
		x += 24.0
	var z := plan.north
	while z < plan.south:
		if _rng.randf() < 0.4:
			_add_prop("Barrel_01", Vector3(plan.east + _rng.randf_range(3.0, 8.0), Town.CURB, z), _rng.randf() * TAU, true)
		z += 9.0
	for k in 3:
		_add_prop("overhead_crane", Vector3(plan.quay - 4.0, Town.CURB, lerpf(plan.north + 60.0, plan.south - 60.0, k / 2.0)), PI / 2, false, 1.0)

func _flat(key: String, r: Rect2, y: float) -> void:
	var p: Array[Vector3] = [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
	var uv: Array[Vector2] = [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y),
		Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
	kit.quad(key, p, Vector3.UP, Vector3.RIGHT, uv)

func _block(b: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Block%d_%d" % [b.i, b.j]
	add_child(holder)
	var rect: Rect2 = b.rect

	kit.box("walk", Vector3(rect.position.x, -0.3, rect.position.y), Vector3(rect.end.x, Town.CURB, rect.end.y), Color.WHITE, true)
	var lot := rect.grow(-CityPlan.WALK)
	match b.kind:
		CityPlan.Kind.PARK:
			_park(lot)
		CityPlan.Kind.DOWNTOWN:
			lots.append(lot)
			for p in _split(lot, 22.0, 34.0, 2):
				_tower(p, lot)
		CityPlan.Kind.MIDTOWN:
			lots.append(lot)
			for p in _split(lot, 12.0, 22.0, 2):
				_midrise(p, lot, _rng.randi_range(4, 10), [CityKit.Wall.RED_BRICK, CityKit.Wall.BRICK, CityKit.Wall.OLD_BRICK,
					CityKit.Wall.BEIGE, CityKit.Wall.PAINTED, CityKit.Wall.WHITE_PLASTER, CityKit.Wall.FACADE_TILES])
		CityPlan.Kind.WATERFRONT:
			lots.append(lot)
			for p in _split(lot, 9.0, 15.0, 2):
				_midrise(p, lot, _rng.randi_range(3, 6), [CityKit.Wall.STUCCO, CityKit.Wall.YELLOW, CityKit.Wall.WHITE_PLASTER,
					CityKit.Wall.PAINTED, CityKit.Wall.BEIGE], true)
		CityPlan.Kind.SUBURB:
			lots.append(lot)
			for p in _split(lot, 13.0, 17.0, 2):
				_house(p, lot)
		CityPlan.Kind.DOCKS:
			lots.append(lot)
			for p in _split(lot, 24.0, 36.0, 2):
				_shed(p)
		CityPlan.Kind.HOSPITAL:
			lots.append(lot)
			_landmark(lot, 7, CityKit.Wall.WHITE_PLASTER, CityKit.Windows.RIBBON, "CITY HOSPITAL", Color(0.85, 0.1, 0.1))
		CityPlan.Kind.POLICE:
			lots.append(lot)
			_landmark(lot, 4, CityKit.Wall.CONCRETE, CityKit.Windows.PUNCHED, "POLICE", Color(0.15, 0.35, 0.95))
		CityPlan.Kind.MALL:
			lots.append(lot)
			_landmark(lot, 3, CityKit.Wall.CONCRETE_PANELS, CityKit.Windows.GLASS, "HARBOUR POINT", Color(0.95, 0.75, 0.2), 5.2)
	_street_things(rect, b.kind)
	var made := kit.commit(holder, mats)
	for rec in _pending:
		var mine: Array[CollisionShape3D] = []
		for i: int in rec.shape_ids:
			mine.append(made[i])
		rec.shapes = mine
		rec.erase("shape_ids")
		rec.holder = holder
		buildings.append(rec)
	_pending.clear()

func _split(lot: Rect2, narrow: float, wide: float, rows: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var along_x := lot.size.x >= lot.size.y
	var length := lot.size.x if along_x else lot.size.y
	var depth := (lot.size.y if along_x else lot.size.x) / rows
	for row in rows:
		var at := 0.0
		while at < length - 0.1:
			var w := _rng.randf_range(narrow, wide)
			if length - at - w < narrow:
				w = length - at
			if along_x:
				out.append(Rect2(lot.position.x + at, lot.position.y + row * depth, w, depth))
			else:
				out.append(Rect2(lot.position.x + row * depth, lot.position.y + at, depth, w))
			at += w
	return out

func _fronts(p: Rect2, lot: Rect2) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if is_equal_approx(p.position.y, lot.position.y):
		out.append(Vector3.FORWARD)
	if is_equal_approx(p.end.y, lot.end.y):
		out.append(Vector3.BACK)
	if is_equal_approx(p.position.x, lot.position.x):
		out.append(Vector3.LEFT)
	if is_equal_approx(p.end.x, lot.end.x):
		out.append(Vector3.RIGHT)
	return out

func _side_mid(r: Rect2, n: Vector3) -> Vector3:
	var c := r.get_center()
	return Vector3(c.x + n.x * r.size.x / 2.0, 0.0, c.y + n.z * r.size.y / 2.0)

var _block_occluders := {}

func _occlusion() -> void:
	if "--nooccl" in OS.get_cmdline_user_args():
		return
	var holders := {}
	for i in buildings.size():
		var h: Node3D = buildings[i].holder
		if not holders.has(h):
			holders[h] = []
		holders[h].append(i)
	for h: Node3D in holders:
		var o := OccluderInstance3D.new()
		o.occluder = ArrayOccluder3D.new()
		h.add_child(o)
		_block_occluders[h] = o
		o.set_meta("buildings", holders[h])
		_fill_occluder(o)

func _fill_occluder(o: OccluderInstance3D) -> void:
	var verts := PackedVector3Array()
	var tris := PackedInt32Array()
	for i: int in o.get_meta("buildings"):
		if buildings[i].get("open", false):
			continue
		for v: Dictionary in buildings[i].volumes:
			var r: Rect2 = (v.rect as Rect2).grow(-0.3)
			var h: float = v.height - 0.3
			if r.size.x < 1.0 or r.size.y < 1.0 or h < 1.5:
				continue
			var y0: float = float(v.y0) + 0.15
			var base := verts.size()
			for y in [y0, y0 + h]:
				verts.append(Vector3(r.position.x, y, r.position.y))
				verts.append(Vector3(r.end.x, y, r.position.y))
				verts.append(Vector3(r.end.x, y, r.end.y))
				verts.append(Vector3(r.position.x, y, r.end.y))
			for k in 4:
				var n := (k + 1) % 4
				tris.append_array([base + k, base + n, base + 4 + n, base + k, base + 4 + n, base + 4 + k])
			tris.append_array([base + 4, base + 5, base + 6, base + 4, base + 6, base + 7])
	(o.occluder as ArrayOccluder3D).set_arrays(verts, tris)

func set_open(i: int, open: bool) -> void:
	buildings[i].open = open
	var o: OccluderInstance3D = _block_occluders.get(buildings[i].holder)
	if o:
		_fill_occluder(o)

func _volume(rect: Rect2, y0: float, height: float, floor_h: float, shop: float, windows: int) -> Dictionary:
	return {"rect": rect, "y0": y0, "height": height, "floor_h": floor_h, "shop": shop, "windows": windows}

func _record(kind: String, front: Vector3, door: Vector3, size: Vector2, volumes: Array, ids: Array) -> void:
	_pending.append({"kind": kind, "front": front, "door": door, "door_size": size, "volumes": volumes, "shape_ids": ids})

func _tint(warm := false) -> Color:
	if warm:
		return [Color(1.0, 0.92, 0.85), Color(0.95, 1.0, 0.95), Color(1.0, 0.85, 0.8), Color(0.88, 0.93, 1.0), Color(1.0, 1.0, 0.9)].pick_random()
	return Color.WHITE.lerp(Color(0.9, 0.88, 0.85), _rng.randf())

func _tower(p: Rect2, lot: Rect2) -> void:
	var style: int = [CityKit.Wall.CONCRETE_PANELS, CityKit.Wall.FACADE_TILES, CityKit.Wall.CONCRETE, CityKit.Wall.PLAIN_CONCRETE].pick_random()
	var podium := _rng.randi_range(2, 4)
	var shop := 4.6
	var podium_h := shop + (podium - 1) * 3.6
	var floors := _rng.randi_range(6, 26)
	var top := p.grow(-_rng.randf_range(2.0, 4.0))
	var fronts := _fronts(p, lot)
	var n: Vector3 = fronts[0] if fronts else Vector3.FORWARD
	var door := _side_mid(p, n)
	if absf(n.z) > 0.5:
		door.x = top.get_center().x
	else:
		door.z = top.get_center().y
	var a := kit.building(p, Town.CURB, podium_h, style, CityKit.Windows.RIBBON, 3.6, shop, _rng.randf() * 100.0, _tint(), true,
		[n, door, 2.0, 2.7])
	var b := kit.building(top, Town.CURB + podium_h, floors * 3.5, [CityKit.Wall.CONCRETE_PANELS, CityKit.Wall.FACADE_TILES].pick_random(),
		CityKit.Windows.GLASS, 3.5, 0.0, _rng.randf() * 100.0, _tint())
	_record("flats", n, door, Vector2(2.0, 2.7), [_volume(p, Town.CURB, podium_h, 3.6, shop, CityKit.Windows.RIBBON),
		_volume(top, Town.CURB + podium_h, floors * 3.5, 3.5, 0.0, CityKit.Windows.GLASS)], [a, b])
	_sign(p, lot, shop)

func _midrise(p: Rect2, lot: Rect2, floors: int, styles: Array, warm := false) -> void:
	var shop := 4.2 if _rng.randf() < 0.75 else 0.0
	var height := (shop + (floors - 1) * STOREY) if shop > 0.0 else floors * STOREY
	var windows: int = CityKit.Windows.PUNCHED if _rng.randf() < 0.8 else CityKit.Windows.RIBBON
	var fronts := _fronts(p, lot)
	var n: Vector3 = fronts[0] if fronts else Vector3.FORWARD
	var door := _side_mid(p, n)
	var size := Vector2(1.8, 2.6) if shop > 0.0 else Vector2(1.6, 2.4)
	var id := kit.building(p, Town.CURB, height, styles.pick_random(), windows, STOREY, shop, _rng.randf() * 100.0, _tint(warm), true,
		[n, door, size.x, size.y])
	_record("flats", n, door, size, [_volume(p, Town.CURB, height, STOREY, shop, windows)], [id])
	if shop > 0.0:
		_sign(p, lot, shop)

func _house(p: Rect2, lot: Rect2) -> void:
	var fronts := _fronts(p, lot)
	var yard := p
	var body := p.grow(-1.2)
	for n in fronts:
		match n:
			Vector3.FORWARD: body = body.grow_individual(0, -4.0, 0, 0)
			Vector3.BACK: body = body.grow_individual(0, 0, 0, -4.0)
			Vector3.LEFT: body = body.grow_individual(-4.0, 0, 0, 0)
			Vector3.RIGHT: body = body.grow_individual(0, 0, -4.0, 0)
	kit.box("grass", Vector3(yard.position.x, Town.CURB, yard.position.y), Vector3(yard.end.x, Town.CURB + 0.04, yard.end.y))
	Town.lawns.append(yard)
	var floors := _rng.randi_range(1, 2)
	var h := floors * 2.9 + 0.4
	var style: int = [CityKit.Wall.STUCCO, CityKit.Wall.WHITE_PLASTER, CityKit.Wall.BRICK, CityKit.Wall.YELLOW, CityKit.Wall.BEIGE,
		CityKit.Wall.RED_BRICK].pick_random()
	var seed_ := _rng.randf() * 100.0
	var tint := _tint(true)
	var n: Vector3 = fronts[0] if fronts else Vector3.FORWARD
	var door := _side_mid(body, n)
	var id := kit.building(body, Town.CURB, h, style, CityKit.Windows.HOUSE, 2.9, 0.0, seed_, tint, false, [n, door, 1.1, 2.2])
	_record("house", n, door, Vector2(1.1, 2.2), [_volume(body, Town.CURB, h, 2.9, 0.0, CityKit.Windows.HOUSE)], [id])
	var roof: String = ["clay", "slate"].pick_random()
	kit.gable(roof, body, Town.CURB + h, minf(body.size.x, body.size.y) * 0.32, 0.4, Color.WHITE, "facade",
		Color(seed_, float(style), 2.9, 0.0), Color(tint.r, tint.g, tint.b, float(CityKit.Windows.NONE)))

	for f in fronts:
		var e := _edge(yard, f, 0.35)
		var parts: Array[Rect2] = [e]
		if f == n:
			if absf(f.z) > 0.5:
				parts = [Rect2(e.position.x, e.position.y, door.x - 0.8 - e.position.x, e.size.y), Rect2(door.x + 0.8, e.position.y, e.end.x - door.x - 0.8, e.size.y)]
			else:
				parts = [Rect2(e.position.x, e.position.y, e.size.x, door.z - 0.8 - e.position.y), Rect2(e.position.x, door.z + 0.8, e.size.x, e.end.y - door.z - 0.8)]
		for r in parts:
			if r.size.x > 0.05 and r.size.y > 0.05:
				kit.box("hedge", Vector3(r.position.x, Town.CURB, r.position.y), Vector3(r.end.x, Town.CURB + 0.9, r.end.y), Color(0.5, 0.75, 0.4), true)

func _edge(r: Rect2, n: Vector3, thick: float) -> Rect2:
	match n:
		Vector3.FORWARD: return Rect2(r.position.x, r.position.y, r.size.x, thick)
		Vector3.BACK: return Rect2(r.position.x, r.end.y - thick, r.size.x, thick)
		Vector3.LEFT: return Rect2(r.position.x, r.position.y, thick, r.size.y)
	return Rect2(r.end.x - thick, r.position.y, thick, r.size.y)

func _shed(p: Rect2) -> void:
	if _rng.randf() < 0.35:
		var x := p.position.x + 1.0
		while x + 2.5 < p.end.x:
			var z := p.position.y + 1.0
			while z + 6.1 < p.end.y:
				var stack := _rng.randi_range(1, 3)
				var colour: Color = [Color(0.7, 0.2, 0.15), Color(0.15, 0.35, 0.6), Color(0.2, 0.5, 0.3), Color(0.8, 0.55, 0.15), Color(0.6, 0.6, 0.6)].pick_random()
				kit.building(Rect2(x, z, 2.44, 6.06), Town.CURB, stack * 2.6, CityKit.Wall.CONTAINER, CityKit.Windows.NONE, 2.6, 0.0,
					_rng.randf() * 100.0, colour)
				z += 6.6
			x += 3.0
		return
	var inner := p.grow(-1.0)
	var h := _rng.randf_range(8.0, 12.0)
	var style: int = [CityKit.Wall.IRON, CityKit.Wall.RUSTY_IRON, CityKit.Wall.CONCRETE].pick_random()
	var seed_ := _rng.randf() * 100.0
	var n := Vector3.FORWARD
	for f: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var mid := _side_mid(inner, f)
		if plan.on_road(mid + f * 6.0):
			n = f
			break
	var door := _side_mid(inner, n)
	var id := kit.building(inner, Town.CURB, h, style, CityKit.Windows.NONE, 4.0, 0.0, seed_, _tint(), false, [n, door, 3.2, 3.6])
	_record("shed", n, door, Vector2(3.2, 3.6), [_volume(inner, Town.CURB, h, h, 0.0, CityKit.Windows.NONE)], [id])
	kit.gable("iron", inner, Town.CURB + h, 2.2, 0.3, Color.WHITE, "facade", Color(seed_, float(style), 4.0, 0.0), Color(1, 1, 1, 0))

func _landmark(lot: Rect2, floors: int, style: int, windows: int, title: String, colour: Color, floor_h := 3.6) -> void:
	var body := lot.grow(-6.0)
	kit.box("plaza", Vector3(lot.position.x, Town.CURB, lot.position.y), Vector3(lot.end.x, Town.CURB + 0.02, lot.end.y))
	var door := _side_mid(body, Vector3.FORWARD)
	var id := kit.building(body, Town.CURB, floors * floor_h, style, windows, floor_h, 0.0, _rng.randf() * 100.0, Color.WHITE, true,
		[Vector3.FORWARD, door, 2.4, 2.8])
	var kind := "hospital" if title.contains("HOSPITAL") else "police" if title == "POLICE" else "mall"
	_record(kind, Vector3.FORWARD, door, Vector2(2.4, 2.8), [_volume(body, Town.CURB, floors * floor_h, floor_h, 0.0, windows)], [id])
	for n: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var label := Label3D.new()
		label.text = title
		label.font_size = 160
		label.pixel_size = 0.012
		label.outline_size = 0
		label.modulate = colour
		label.double_sided = false
		var mid := body.get_center()
		var half := body.size / 2.0
		label.position = Vector3(mid.x + n.x * (half.x + 0.06), Town.CURB + floors * floor_h - 1.6, mid.y + n.z * (half.y + 0.06))
		label.rotation.y = atan2(n.x, n.z)
		add_child(label)
	for k in 6:
		_add_prop("planter_box_01", Vector3(lerpf(lot.position.x + 4.0, lot.end.x - 4.0, k / 5.0), Town.CURB, lot.position.y + 3.0), 0.0, true)

func _sign(p: Rect2, lot: Rect2, shop: float) -> void:
	var fronts := _fronts(p, lot)
	if fronts.is_empty() or _rng.randf() < 0.2:
		return
	var n: Vector3 = fronts[0]
	var label := Label3D.new()
	label.text = BRANDS[_rng.randi() % BRANDS.size()]
	label.font_size = 64
	label.pixel_size = 0.009
	label.outline_size = 6
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.modulate = [Color(1.0, 0.95, 0.85), Color(1.0, 0.85, 0.3), Color(0.6, 0.9, 1.0), Color(1.0, 0.45, 0.4)].pick_random()
	label.double_sided = false
	label.visibility_range_end = 110.0
	var mid := p.get_center()
	var half := p.size / 2.0
	label.position = Vector3(mid.x + n.x * (half.x + 0.04), Town.CURB + shop - 0.55, mid.y + n.z * (half.y + 0.04))
	label.rotation.y = atan2(n.x, n.z)
	add_child(label)

func _park(lot: Rect2) -> void:
	var c := lot.get_center()
	var path := 3.0
	var quarters := [Rect2(lot.position, Vector2(c.x - path - lot.position.x, c.y - path - lot.position.y)),
		Rect2(Vector2(c.x + path, lot.position.y), Vector2(lot.end.x - c.x - path, c.y - path - lot.position.y)),
		Rect2(Vector2(lot.position.x, c.y + path), Vector2(c.x - path - lot.position.x, lot.end.y - c.y - path)),
		Rect2(Vector2(c.x + path, c.y + path), Vector2(lot.end.x - c.x - path, lot.end.y - c.y - path))]
	kit.box("plaza", Vector3(lot.position.x, Town.CURB, lot.position.y), Vector3(lot.end.x, Town.CURB + 0.02, lot.end.y))
	for q: Rect2 in quarters:
		kit.box("grass", Vector3(q.position.x, Town.CURB, q.position.y), Vector3(q.end.x, Town.CURB + 0.06, q.end.y))
		Town.lawns.append(q)
		for k in 7:
			var at := Vector3(_rng.randf_range(q.position.x + 3.0, q.end.x - 3.0), Town.CURB + 0.06, _rng.randf_range(q.position.y + 3.0, q.end.y - 3.0))
			_add_prop("tree_small_02" if _rng.randf() < 0.7 else "island_tree_01", at, _rng.randf() * TAU, true, _rng.randf_range(0.8, 1.3))

	var f := Rect2(c - Vector2(4, 4), Vector2(8, 8))
	for n: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var e := _edge(f, n, 0.5)
		kit.box("quay", Vector3(e.position.x, Town.CURB, e.position.y), Vector3(e.end.x, Town.CURB + 0.6, e.end.y), Color.WHITE, true)
	var basin := f.grow(-0.5)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = basin.size
	water.mesh = plane
	water.material_override = _water_material(0.6)
	water.position = Vector3(c.x, Town.CURB + 0.4, c.y)
	add_child(water)
	for k in 8:
		var a := k * TAU / 8.0
		_add_prop("modular_street_seating", Vector3(c.x + cos(a) * 9.0, Town.CURB, c.y + sin(a) * 9.0), -a + PI / 2)

func _street_things(rect: Rect2, kind: int) -> void:
	for n: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var along := Vector3(-n.z, 0, n.x)
		var length := rect.size.x if absf(n.z) > 0.5 else rect.size.y
		var mid := Vector3(rect.get_center().x, Town.CURB, rect.get_center().y)
		var edge := mid + n * ((rect.size.y if absf(n.z) > 0.5 else rect.size.x) / 2.0 - 0.7)
		var at := -length / 2.0 + 5.0
		var k := 0
		while at < length / 2.0 - 5.0:
			var p := edge + along * at
			var yaw := atan2(n.x, n.z)
			if k % 2 == 0:
				_add_prop("street_lamp_01", p, yaw, true)
			elif kind != CityPlan.Kind.DOCKS:
				_add_prop("tree_small_02", p - n * 0.3, _rng.randf() * TAU, true, _rng.randf_range(0.7, 1.0))
			if _rng.randf() < 0.18:
				_add_prop("metal_trash_can", p + along * 2.0 - n * 0.2, _rng.randf() * TAU, true)
			if _rng.randf() < 0.1:
				_add_prop("fire_hydrant", p + along * 4.0, yaw, true)
			if kind in [CityPlan.Kind.DOWNTOWN, CityPlan.Kind.WATERFRONT] and _rng.randf() < 0.12:
				_add_prop("outdoor_table_chair_set_01", p - n * 2.6 + along * 6.0, _rng.randf() * TAU)
			if _rng.randf() < 0.06:
				_add_prop("utility_box_01", p - n * 3.2 + along * 3.0, yaw + PI)
			at += 12.0
			k += 1

func _markings() -> void:
	var holder := Node3D.new()
	holder.name = "Markings"
	add_child(holder)
	const Y := 0.006
	for axis in 2:
		var lines := plan.xs if axis == 0 else plan.zs
		var widths := plan.wx if axis == 0 else plan.wz
		var cross := plan.zs if axis == 0 else plan.xs
		var cross_w := plan.wz if axis == 0 else plan.wx
		for k in lines.size():
			var w: float = widths[k]
			for s in cross.size() - 1:
				var a: float = cross[s] + cross_w[s] / 2.0
				var b: float = cross[s + 1] - cross_w[s + 1] / 2.0
				if w >= CityPlan.AVENUE - 0.1:
					_line("yellow", axis, lines[k] - 0.18, a + 4.0, b - 4.0, 0.12, Y)
					_line("yellow", axis, lines[k] + 0.18, a + 4.0, b - 4.0, 0.12, Y)
					for side: float in [-1.0, 1.0]:
						_dashes(axis, lines[k] + side * w / 4.0, a + 4.0, b - 4.0, Y)
				else:
					_dashes(axis, lines[k], a + 4.0, b - 4.0, Y)

				for end: Array in [[a, 1.0], [b, -1.0]]:
					var at: float = end[0]
					var dir: float = end[1]
					var stripe := -w / 2.0 + 0.6
					while stripe < w / 2.0 - 0.6:
						_line("paint", axis, lines[k] + stripe + 0.25, at + dir * 0.6, at + dir * 3.6, 0.5, Y)
						stripe += 1.0
					_line("paint", axis, lines[k] + dir * w / 4.0, at + dir * 4.0, at + dir * 4.4, w / 2.0 - 0.3, Y)
	kit.commit(holder, mats, false)

func _line(key: String, axis: int, x: float, a: float, b: float, wide: float, y: float) -> void:
	var lo := minf(a, b)
	var hi := maxf(a, b)
	var r := Rect2(x - wide / 2.0, lo, wide, hi - lo) if axis == 0 else Rect2(lo, x - wide / 2.0, hi - lo, wide)
	_flat(key, r, y)

func _dashes(axis: int, x: float, a: float, b: float, y: float) -> void:
	var at := a
	while at + 3.0 < b:
		_line("paint", axis, x, at, at + 3.0, 0.13, y)
		at += 7.5

func _terrain() -> void:
	var paved := Rect2(plan.west, plan.north, plan.quay - plan.west, plan.south + CityPlan.PROMENADE - plan.north)
	var gx := _grid_lines(-TERRAIN, TERRAIN, [paved.position.x, paved.end.x])
	var gz := _grid_lines(-TERRAIN, TERRAIN, [paved.position.y, paved.end.y])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for j in gz.size() - 1:
		for i in gx.size() - 1:
			var mid := Vector2((gx[i] + gx[i + 1]) / 2.0, (gz[j] + gz[j + 1]) / 2.0)
			if paved.has_point(mid):
				continue
			var c := [Vector3(gx[i], 0, gz[j]), Vector3(gx[i + 1], 0, gz[j]), Vector3(gx[i + 1], 0, gz[j + 1]), Vector3(gx[i], 0, gz[j + 1])]
			for v in 4:
				c[v].y = _land(c[v])
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				for v: int in [t[0], t[2], t[1]]:
					var p: Vector3 = c[v]
					var sand := 1.0 - smoothstep(1.5, 5.0, p.y) if p.z > plan.south or p.x > plan.east else 0.0
					var woods := smoothstep(2.0, 10.0, p.y)
					st.set_color(Color(sand, woods, 0.0))
					st.set_uv(Vector2(p.x, p.z))
					st.add_vertex(p)
					faces.append(p)
	st.generate_normals()
	st.generate_tangents()
	var land := MeshInstance3D.new()
	land.name = "Land"
	land.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://city/ground.gdshader")
	for k: Array in [["grass", "leafy_grass"], ["sand", "coast_sand_01"], ["woods", "forest_ground_04"]]:
		m.set_shader_parameter(k[0] + "_albedo", load("res://textures/city/%s_diff.jpg" % k[1]))
		m.set_shader_parameter(k[0] + "_normal", load("res://textures/city/%s_nor_gl.jpg" % k[1]))
	land.material_override = m
	add_child(land)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	add_child(body)

func _land(p: Vector3) -> float:
	return plan.height_at(p)

func _grid_lines(a: float, b: float, keep: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var at := a
	while at <= b:
		out.append(at)
		at += 12.0 if absf(at) < 520.0 else 30.0
	for k: float in keep:
		out.append(k)
	out.sort()
	var clean := PackedFloat32Array()
	for v in out:
		if clean.is_empty() or v - clean[-1] > 0.5:
			clean.append(v)
		elif v in keep:
			clean[-1] = v
	return clean

func _water_material(strength := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://city/water.gdshader")
	m.set_shader_parameter("waves", strength)
	return m

func _sea() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var plane := PlaneMesh.new()
	plane.size = Vector2(TERRAIN * 4.0, TERRAIN * 4.0)
	plane.subdivide_width = 0
	sea.mesh = plane
	sea.material_override = _water_material()
	sea.position = Vector3(0, CityPlan.SEA, 0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func _hill_trees() -> void:
	var placed := 0
	var tries := 0
	while placed < 2500 and tries < 12000:
		tries += 1
		var p := Vector3(_rng.randf_range(-TERRAIN * 0.7, plan.east), 0, _rng.randf_range(-TERRAIN * 0.7, plan.south))
		if p.x > plan.west - 6.0 and p.z > plan.north - 6.0:
			continue
		p.y = plan.height_at(p)
		if p.y < 0.5:
			continue
		var near := p.x > plan.west - 60.0 or p.z > plan.north - 60.0
		if near and _rng.randf() < 0.25:
			_add_prop("tree_small_02", p, _rng.randf() * TAU, true, _rng.randf_range(0.9, 1.4))
		else:
			_add_prop("hill_tree", p, _rng.randf() * TAU, false, _rng.randf_range(0.7, 1.5))
		placed += 1

const SOLID := {"street_lamp_01": Vector3(0.3, 4.0, 0.3), "street_lamp_02": Vector3(0.3, 4.0, 0.3), "tree_small_02": Vector3(0.35, 3.0, 0.35),
	"island_tree_01": Vector3(0.5, 3.0, 0.5), "metal_trash_can": Vector3(0.6, 1.0, 0.6), "fire_hydrant": Vector3(0.35, 0.8, 0.35),
	"Barrel_01": Vector3(0.6, 0.9, 0.6), "planter_box_01": Vector3(1.0, 0.6, 1.0)}

func _add_prop(file: String, at: Vector3, yaw: float, solid := false, size := 1.0) -> void:
	if not _props.has(file):
		_props[file] = []
	(_props[file] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at))
	if solid and SOLID.has(file):
		var s: Vector3 = SOLID[file] * Vector3(size, size, size)
		_prop_solid.append([at + Vector3(0, s.y / 2.0, 0), s])

const SKIP := {"modular_street_seating": ["suspended_support_01", "suspended_support_02", "connector_60", "connector_45",
	"connector_90", "connector_30", "seat_bench"]}

const CHUNK := 100.0
const SEEN := {"street_lamp_01": 140.0, "street_lamp_02": 140.0, "tree_small_02": 180.0, "island_tree_01": 200.0,
	"overhead_crane": 600.0, "hill_tree": 0.0}
const SHADOWS := ["street_lamp_01", "street_lamp_02", "tree_small_02", "island_tree_01", "overhead_crane"]

func _commit_props() -> void:
	var holder := Node3D.new()
	holder.name = "Props"
	add_child(holder)
	for file: String in _props:
		var places: Array = _props[file]
		var chunks := {}
		for t: Transform3D in places:
			var key := Vector2i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK))
			if not chunks.has(key):
				chunks[key] = []
			(chunks[key] as Array).append(t)
		var parts := _hill_tree_parts() if file == "hill_tree" else _parts_of(file)
		for part: Array in parts:
			var mesh: Mesh = part[0]
			var local: Transform3D = part[1]
			var mat: Material = part[2]
			for key: Vector2i in chunks:
				var here: Array = chunks[key]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = here.size()
				for k in here.size():
					mm.set_instance_transform(k, (here[k] as Transform3D) * local)
				var inst := MultiMeshInstance3D.new()
				inst.multimesh = mm
				if mat:
					inst.material_override = mat
				var far: float = SEEN.get(file, 50.0)
				if far > 0.0:
					inst.visibility_range_end = far
					inst.visibility_range_end_margin = 15.0
					inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if file in SHADOWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(inst)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for s: Array in _prop_solid:
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = s[1]
		shape.shape = b
		shape.position = s[0]
		body.add_child(shape)
	holder.add_child(body)

func _parts_of(file: String) -> Array:
	var out := []
	var scene: Node3D = load(PROPS % file).instantiate()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if SKIP.get(file, []).any(func(part: String) -> bool: return mi.name == part or String(mi.get_parent().name) == part):
			continue
		var mat: Material = null
		for k in mi.mesh.get_surface_count():
			if mi.get_surface_override_material(k):
				mat = mi.get_surface_override_material(k)
		out.append([mi.mesh, _relative(mi, scene), mat])
	scene.free()
	return out

func _hill_tree_parts() -> Array:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 3.0
	trunk.radial_segments = 5
	trunk.rings = 0
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.22, 0.16, 0.11)
	bark.roughness = 1.0
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 2.6
	crown.height = 8.0
	crown.radial_segments = 7
	crown.rings = 0
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color(0.13, 0.22, 0.1)
	leaves.roughness = 0.95
	return [[trunk, Transform3D(Basis(), Vector3(0, 1.5, 0)), bark], [crown, Transform3D(Basis(), Vector3(0, 6.5, 0)), leaves]]

func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func _navigation() -> void:
	const AWAY := 0.4
	var xs := [plan.west, plan.quay]
	var zs := [plan.north, plan.south + CityPlan.PROMENADE]
	for b: Dictionary in plan.blocks:
		var r: Rect2 = b.rect
		xs.append_array([r.position.x, r.end.x])
		zs.append_array([r.position.y, r.end.y])
	for lot: Rect2 in lots:
		var g := lot.grow(AWAY)
		xs.append_array([g.position.x, g.end.x])
		zs.append_array([g.position.y, g.end.y])
	xs.append(plan.east)
	zs.append(plan.south)
	xs = _unique(xs)
	zs = _unique(zs)
	var walk := NavigationMesh.new()
	var road := NavigationMesh.new()
	var wv := PackedVector3Array()
	var rv := PackedVector3Array()
	var wi := {}
	var ri := {}
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var mid := Vector3((xs[i] + xs[i + 1]) / 2.0, 0, (zs[j] + zs[j + 1]) / 2.0)
			var blocked := false
			for lot: Rect2 in lots:
				if lot.grow(AWAY).has_point(Vector2(mid.x, mid.z)):
					blocked = true
					break
			if blocked:
				continue
			var on_road := plan.on_road(mid)
			var y := 0.0 if on_road else Town.CURB
			var corners := [Vector3(xs[i], y, zs[j]), Vector3(xs[i + 1], y, zs[j]), Vector3(xs[i + 1], y, zs[j + 1]), Vector3(xs[i], y, zs[j + 1])]
			var poly := PackedInt32Array()
			for c: Vector3 in corners:
				poly.append(_vertex(rv if on_road else wv, ri if on_road else wi, c))
			if on_road:
				road.add_polygon(poly)
			else:
				walk.add_polygon(poly)
				if (mid.x - xs[i]) * (mid.z - zs[j]) > 4.0:
					spots.append(mid)
	walk.vertices = wv
	road.vertices = rv
	for m: NavigationMesh in [walk, road]:
		m.cell_size = 0.25
		m.cell_height = 0.1
		m.agent_radius = 0.35
		m.agent_height = 1.8
		m.agent_max_climb = 0.3
	walk_region = NavigationRegion3D.new()
	walk_region.navigation_mesh = walk
	walk_region.name = "Pavements"
	add_child(walk_region)
	road_region = NavigationRegion3D.new()
	road_region.navigation_mesh = road
	road_region.travel_cost = 4.0
	road_region.name = "Roads"
	add_child(road_region)
	NavigationServer3D.map_set_edge_connection_margin(get_world_3d().navigation_map, 0.5)

func _unique(values: Array) -> Array:
	values.sort()
	var out := []
	for v: float in values:
		if out.is_empty() or v - out[-1] > 0.05:
			out.append(v)
	return out

func _vertex(verts: PackedVector3Array, index: Dictionary, p: Vector3) -> int:
	var key := Vector3i(roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0))
	if not index.has(key):
		index[key] = verts.size()
		verts.append(p)
	return index[key]

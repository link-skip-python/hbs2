class_name Inside
extends Node3D

const LINE := 0.15
const GAP := 0.03
const SLAB := 0.3
const WALL := 0.12
const CORE_W := 2.2
const CORE_L := 6.0
const LANDING := 1.2
const DOOR := Vector2(1.0, 2.1)

const FURNITURE := {
	"sofa": ["sofa_02", Vector3.ONE, 0.0], "armchair": ["ArmChair_01", Vector3.ONE, 0.0],
	"coffee_table": ["modern_coffee_table_01", Vector3.ONE, PI / 2.0], "tv": ["Television_01", Vector3.ONE, 0.0],
	"console": ["ClassicConsole_01", Vector3(0.8, 0.62, 0.8), 0.0], "shelves": ["painted_wooden_shelves", Vector3.ONE, 0.0],
	"side_table": ["side_table_01", Vector3.ONE, 0.0], "nightstand": ["painted_wooden_nightstand", Vector3.ONE, 0.0],
	"drawer": ["vintage_wooden_drawer_01", Vector3(0.8, 0.85, 0.55), 0.0], "microwave": ["vintage_microwave", Vector3.ONE * 0.45, 0.0],
	"dining_table": ["dining_table", Vector3(0.62, 1.0, 0.65), 0.0], "chair": ["painted_wooden_chair_02", Vector3.ONE * 0.85, 0.0],
	"desk": ["metal_office_desk", Vector3(0.7, 1.0, 0.75), 0.0], "office_chair": ["modern_arm_chair_01", Vector3.ONE * 0.85, 0.0],
	"rack": ["steel_frame_shelves_01", Vector3.ONE * 0.1, 0.0], "display": ["wooden_display_shelves_01", Vector3.ONE, -PI / 2.0],
	"register": ["CashRegister_01", Vector3.ONE * 0.7, 0.0], "picture": ["hanging_picture_frame_01", Vector3.ONE, 0.0],
	"clock": ["wall_clock", Vector3.ONE, 0.0], "plant": ["potted_plant_02", Vector3.ONE, 0.0],
	"box": ["res://city/props/cardboard_box_01.glb", Vector3.ONE, 0.0], "crate": ["res://city/props/plastic_crate_01.glb", Vector3.ONE, 0.0],
}

const SURFACES := {
	"plaster": ["PaintedPlaster012", 2.5, true], "wallpaper": ["Wallpaper001C", 1.2, true],
	"wood": ["WoodFloor051", 2.0, false], "wood2": ["WoodFloor027", 2.0, false], "wood3": ["WoodFloor027", 1.4, false],
	"carpet": ["Carpet012", 2.0, true], "terrazzo": ["Terrazzo006", 2.5, false], "tiles": ["Tiles009", 1.5, false],
	"tiles2": ["Marble005", 1.6, false], "tiles3": ["Tiles009", 1.0, false], "ceiling": ["OfficeCeiling006", 1.2, false],
	"marble": ["Marble017", 2.0, false],
}
const SIT := 0.42
const ARMCHAIR_SIT := 0.44
const CHAIR_SIT := 0.46
const BED_SIT := 0.55

static var _mats := {}
static var _parts := {}

var rec: Dictionary
var storeys: Array[Dictionary] = []
var flats: Array[Flat] = []
var ready_to_enter := false
var focus_storey := -1
var _across := 0
var _front_at := 0.0
var _dsign := 1.0
var _core := {}
var _rng := RandomNumberGenerator.new()
var _kit := CityKit.new()
var _furn := {}
var _lights: Array[Array] = []
var _tint := Color.WHITE
var _floor_key := "wood"

static func files() -> Array[String]:
	var out: Array[String] = []
	for name: String in FURNITURE:
		out.append(_file_of(name))
	for key: String in SURFACES:
		out.append("res://textures/%s.glb" % SURFACES[key][0])
	return out

static func _file_of(name: String) -> String:
	var f: String = FURNITURE[name][0]
	return f if f.begins_with("res://") else "res://city/furniture/%s/%s_1k.gltf" % [f, f]

static func materials() -> Dictionary:
	if not _mats.is_empty():
		return _mats
	for key: String in SURFACES:
		var info: Array = SURFACES[key]
		var m: StandardMaterial3D = null
		var scene: PackedScene = load("res://textures/%s.glb" % info[0])
		if scene:
			var root := scene.instantiate()
			for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				var got := mi.get_active_material(0)
				if got is StandardMaterial3D:
					m = (got as StandardMaterial3D).duplicate()
					break
			root.free()
		if m == null:
			m = StandardMaterial3D.new()
		if key in ["plaster", "wallpaper"] and key == "plaster":
			m.albedo_texture = null
			m.albedo_color = Color(0.8, 0.79, 0.76)
			m.normal_scale = 0.35
			m.roughness = 0.85
			m.roughness_texture = null
			m.ao_enabled = false
		m.uv1_scale = Vector3(1.0 / float(info[1]), 1.0 / float(info[1]), 1.0)
		m.uv1_offset = Vector3.ZERO
		m.uv1_triplanar = false
		m.vertex_color_use_as_albedo = info[2]
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_mats[key] = m
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.7
	_mats.paint = paint
	var gloss := StandardMaterial3D.new()
	gloss.vertex_color_use_as_albedo = true
	gloss.roughness = 0.22
	_mats.gloss = gloss
	var trim := StandardMaterial3D.new()
	trim.vertex_color_use_as_albedo = true
	trim.roughness = 0.5
	_mats.trim = trim
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.95
	_mats.cloth = cloth
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.97, 0.9)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.93, 0.8)
	lamp.emission_energy_multiplier = 2.0
	_mats.lamp = lamp
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.62, 0.72, 0.78, 0.13)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic = 0.2
	_mats.glass = glass
	return _mats

static var _clear_fog: FogMaterial

static func _no_fog() -> FogMaterial:
	if not _clear_fog:
		_clear_fog = FogMaterial.new()
		_clear_fog.density = -0.05
		_clear_fog.edge_fade = 0.05
	return _clear_fog

static func _parts_of(name: String) -> Array:
	if _parts.has(name):
		return _parts[name]
	var out := []
	var scene: PackedScene = load(_file_of(name))
	if scene:
		var root := scene.instantiate()
		var info: Array = FURNITURE[name]
		var fix := Transform3D(Basis(Vector3.UP, float(info[2])).scaled(info[1]), Vector3.ZERO)
		_walk(root, Transform3D(), fix, out)
		root.free()
	_parts[name] = out
	return out

static func _walk(n: Node, t: Transform3D, fix: Transform3D, out: Array) -> void:
	var here := t * ((n as Node3D).transform if n is Node3D else Transform3D())
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append([(n as MeshInstance3D).mesh, fix * here])
	for c in n.get_children():
		_walk(c, here, fix, out)

func _w(u: float, v: float, y: float) -> Vector3:
	var d := _front_at + _dsign * v
	return Vector3(u, y, d) if _across == 0 else Vector3(d, y, u)

func _wd(du: float, dv: float) -> Vector3:
	return (Vector3(du, 0, dv * _dsign) if _across == 0 else Vector3(dv * _dsign, 0, du)).normalized()

func _v_of(world: Vector3) -> float:
	return ((world.z if _across == 0 else world.x) - _front_at) * _dsign

func _u_of(world: Vector3) -> float:
	return world.x if _across == 0 else world.z

func _range(r: Rect2) -> Array[float]:
	var u0 := r.position.x if _across == 0 else r.position.y
	var u1 := r.end.x if _across == 0 else r.end.y
	var d0 := r.position.y if _across == 0 else r.position.x
	var d1 := r.end.y if _across == 0 else r.end.x
	var va := (d0 - _front_at) * _dsign
	var vb := (d1 - _front_at) * _dsign
	return [u0, u1, minf(va, vb), maxf(va, vb)]

func _box(key: String, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, color := Color.WHITE,
		solid := true, bottom := false) -> void:
	if absf(u1 - u0) < 0.01 or absf(v1 - v0) < 0.01 or y1 - y0 < 0.005:
		return
	var a := _w(u0, v0, y0)
	var b := _w(u1, v1, y1)
	_kit.box(key, Vector3(minf(a.x, b.x), y0, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), y1, maxf(a.z, b.z)), color, solid, not bottom)

func _solid(u0: float, u1: float, v0: float, v1: float, y0: float, y1: float) -> void:
	var a := _w(u0, v0, y0)
	var b := _w(u1, v1, y1)
	_kit.solid_box(Vector3(minf(a.x, b.x), y0, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), y1, maxf(a.z, b.z)))

func _flat_face(key: String, u0: float, u1: float, v0: float, v1: float, y: float, up: bool, color := Color.WHITE) -> void:
	if absf(u1 - u0) < 0.01 or absf(v1 - v0) < 0.01:
		return
	var c: Array[Vector3] = [_w(u0, v0, y), _w(u1, v0, y), _w(u1, v1, y), _w(u0, v1, y)]
	var uvs: Array[Vector2] = []
	for p in c:
		uvs.append(Vector2(p.x, p.z))
	_kit.quad(key, c, Vector3.UP if up else Vector3.DOWN, Vector3.RIGHT, uvs, color)

func _put(name: String, u: float, v: float, y: float, du: float, dv: float, solid := Vector3.ZERO, lift := 0.0) -> void:
	var f := _wd(du, dv)
	var yaw := atan2(f.x, f.z)
	var at := _w(u, v, y + lift)
	if not _furn.has(name):
		_furn[name] = []
	(_furn[name] as Array).append(Transform3D(Basis(Vector3.UP, yaw), at))
	if solid != Vector3.ZERO:
		_kit.shapes.append([Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * solid.y / 2.0), solid])

func _spot(flat: Flat, u: float, v: float, y: float, du: float, dv: float, move: String, seat := 0.0, long := false,
		su := INF, sv := INF) -> void:
	var f := _wd(du, dv)
	var stand := _w(u + du * 0.75 if su == INF else su, v + dv * 0.75 if sv == INF else sv, y)
	flat.spots.append({"at": _w(u, v, y), "yaw": atan2(-f.x, -f.z), "seat": seat, "move": "moves/" + move, "long": long,
		"stand": stand, "who": null})

func _light(u: float, v: float, y: float, reach: float, colour: Color) -> void:
	_lights.append([_w(u, v, y), reach, colour])
	var a := _w(u - 0.3, v - 0.3, y)
	var b := _w(u + 0.3, v + 0.3, y)
	_kit.box("lamp", Vector3(minf(a.x, b.x), y - 0.04, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), y, maxf(a.z, b.z)), Color.WHITE, false, false)

func build(record: Dictionary, done_ground: Callable) -> void:
	rec = record
	name = "Inside"
	materials()
	_rng.seed = hash(rec.door)
	_tint = [Color(1, 1, 1), Color(1.0, 0.95, 0.88), Color(0.92, 0.95, 1.0), Color(0.95, 1.0, 0.93), Color(1.0, 0.92, 0.9)][_rng.randi() % 5]
	_frame()
	_storeys()
	_find_core()
	for k in storeys.size():
		if not is_inside_tree():
			return
		_build_storey(k)
		if k == 0:
			ready_to_enter = true
			done_ground.call()
		await get_tree().process_frame
	_door_link()

func _frame() -> void:
	var base: Rect2 = rec.volumes[0].rect
	var n: Vector3 = rec.front
	if absf(n.z) > 0.5:
		_across = 0
		_dsign = -signf(n.z)
		_front_at = base.position.y if n.z < 0.0 else base.end.y
	else:
		_across = 2
		_dsign = -signf(n.x)
		_front_at = base.position.x if n.x < 0.0 else base.end.x

func _storeys() -> void:
	for vi in (rec.volumes as Array).size():
		var vol: Dictionary = rec.volumes[vi]
		var y: float = vol.y0
		var height: float = vol.height
		var floor_h: float = vol.floor_h
		var shop: float = vol.shop
		var hs: Array[float] = []
		if shop > 0.0:
			hs.append(shop)
		var n := maxi(0, floori((height - shop + 0.05) / floor_h))
		for i in n:
			hs.append(floor_h)
		if hs.is_empty():
			hs.append(height)
		var total := 0.0
		for h in hs:
			total += h
		hs[-1] += height - total
		for i in hs.size():
			storeys.append({"y": y, "floor": y + 0.02, "h": hs[i], "vol": vi, "shop": i == 0 and shop > 0.0,
				"first": i == 0, "top": i == hs.size() - 1, "flats": [], "built": false, "baked": false})
			y += hs[i]

func _find_core() -> void:
	if storeys.size() < 2:
		return
	var vols: Array = rec.volumes
	var small: Dictionary = vols[-1]
	var r := _range(small.rect)
	var uc := (r[0] + r[1]) / 2.0
	var v1 := r[3] - LINE - GAP - 0.05
	var v0 := v1 - CORE_L
	if v0 < r[2] + 2.5:
		return
	_core = {"u0": uc - CORE_W / 2.0, "u1": uc + CORE_W / 2.0, "uc": uc, "v0": v0, "v1": v1}

func _top_of(k: int) -> float:
	return float(storeys[k].y) + float(storeys[k].h)

func _ceiling_of(k: int) -> float:
	return _top_of(k) - SLAB

func _flights(k: int) -> bool:
	return not _core.is_empty() and k < storeys.size() - 1

func _build_storey(k: int) -> void:
	var s: Dictionary = storeys[k]
	var vol: Dictionary = rec.volumes[s.vol]
	var r := _range(vol.rect)
	var u0: float = r[0] + GAP + LINE
	var u1: float = r[1] - GAP - LINE
	var va: float = r[2] + GAP + LINE
	var vb: float = r[3] - GAP - LINE
	var fl: float = s.floor
	var ceil_y := _ceiling_of(k)
	_furn = {}
	_lights = []
	_floor_key = ["wood", "wood2", "wood3"][_rng.randi() % 3]
	var node := Node3D.new()
	node.name = "Storey%d" % k
	node.visible = false
	add_child(node)
	s.node = node

	_slab(r, fl, k > 0)
	if s.top:
		_solid(r[0], r[1], r[2], r[3], ceil_y, _top_of(k) + 0.02)
	_lining(k, r)
	var kind: String = rec.kind
	if kind == "shed":
		_hall(k, u0, u1, va, vb, "store")
	elif s.shop:
		_hall(k, u0, u1, va, vb, "shop")
	else:
		_rooms(k, u0, u1, va, vb)
	if not _core.is_empty():
		_stairs(k)

	var src := NavigationMeshSourceGeometryData3D.new()
	for shape: Array in _kit.shapes:
		src.add_faces(_box_faces(shape[1]), shape[0])
	s.src = src
	_kit.commit(node, _mats, false)
	for name: String in _furn:
		for part: Array in _parts_of(name):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			var list: Array = _furn[name]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, (list[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mmi)

	var probe := ReflectionProbe.new()
	var rect: Rect2 = vol.rect
	var h: float = s.h
	probe.position = Vector3(rect.get_center().x, fl + h / 2.0 - 0.1, rect.get_center().y)
	probe.size = Vector3(rect.size.x + 0.2, h + 0.1, rect.size.y + 0.2)
	probe.interior = true
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.62, 0.56, 0.5)
	probe.ambient_color_energy = 0.32
	probe.intensity = 0.55
	probe.max_distance = 30.0
	node.add_child(probe)
	var clear := FogVolume.new()
	clear.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	clear.size = probe.size
	clear.position = probe.position
	clear.material = _no_fog()
	node.add_child(clear)
	var lit := Node3D.new()
	lit.name = "Lights"
	node.add_child(lit)
	for l: Array in _lights:
		var o := OmniLight3D.new()
		o.position = (l[0] as Vector3) + Vector3.DOWN * 0.15
		o.omni_range = l[1]
		o.light_color = l[2]
		o.light_energy = 0.85
		o.light_specular = 0.25
		o.shadow_enabled = false
		o.light_volumetric_fog_energy = 0.0
		o.omni_attenuation = 1.3
		lit.add_child(o)
	s.built = true

func _slab(r: Array[float], fl: float, hole: bool) -> void:
	var y0 := fl - SLAB
	if not hole or _core.is_empty():
		_solid(r[0], r[1], r[2], r[3], y0, fl)
		return
	var c := _core
	_solid(r[0], r[1], r[2], c.v0, y0, fl)
	_solid(r[0], r[1], c.v1, r[3], y0, fl)
	_solid(r[0], c.u0, c.v0, c.v1, y0, fl)
	_solid(c.u1, r[1], c.v0, c.v1, y0, fl)

func _lining(k: int, r: Array[float]) -> void:
	var s: Dictionary = storeys[k]
	var vol: Dictionary = rec.volumes[s.vol]
	var rect: Rect2 = vol.rect
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	var walls := [[Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3.BACK], [Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3.RIGHT],
		[Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3.FORWARD], [Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3.LEFT]]
	var fl: float = s.floor
	var top := _ceiling_of(k)
	var base: float = float(s.y) - float(vol.y0)
	for w: Array in walls:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		var n: Vector3 = w[2]
		var width := a.distance_to(b)
		var t := (b - a) / width
		var holes := _windows(vol, width, base, float(s.h), s.shop)
		if k == 0 and n.is_equal_approx(rec.front):
			var at: Vector3 = rec.door
			var mid := (Vector3(at.x, 0, at.z) - a).dot(t)
			var half: float = rec.door_size.x / 2.0
			holes = holes.filter(func(h: Array) -> bool: return h[1] < mid - half - 0.15 or h[0] > mid + half + 0.15)
			holes.append([mid - half, mid + half, 0.0, rec.door_size.y - 0.02])
			holes.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var from := 0.0
		for h: Array in holes:
			var hx0: float = h[0]
			var hx1: float = h[1]
			var hy0: float = fl + float(h[2])
			var hy1: float = minf(fl + float(h[3]), top)
			_line_piece(a, t, n, from, hx0, fl, top)
			_line_piece(a, t, n, hx0, hx1, fl, hy0)
			_line_piece(a, t, n, hx0, hx1, hy1, top)
			if h[2] > 0.01:
				_glass(a, t, n, hx0, hx1, hy0, hy1)
			from = hx1
		_line_piece(a, t, n, from, width, fl, top)

func _line_piece(a: Vector3, t: Vector3, n: Vector3, s0: float, s1: float, y0: float, y1: float) -> void:
	if s1 - s0 < 0.01 or y1 - y0 < 0.01:
		return
	var p0 := a + t * s0 - n * GAP
	var p1 := a + t * s1 - n * (GAP + LINE)
	_kit.box("plaster", Vector3(minf(p0.x, p1.x), y0, minf(p0.z, p1.z)), Vector3(maxf(p0.x, p1.x), y1, maxf(p0.z, p1.z)), _tint, true, false)

func _glass(a: Vector3, t: Vector3, n: Vector3, s0: float, s1: float, y0: float, y1: float) -> void:
	var p0 := a + t * s0 - n * (GAP + LINE * 0.5)
	var p1 := a + t * s1 - n * (GAP + LINE * 0.5)
	var c: Array[Vector3] = [Vector3(p0.x, y0, p0.z), Vector3(p1.x, y0, p1.z), Vector3(p1.x, y1, p1.z), Vector3(p0.x, y1, p0.z)]
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	_kit.quad("glass", c, -n, t, uvs)

func _windows(vol: Dictionary, width: float, base: float, h: float, shop: bool) -> Array:
	var out := []
	var kind: int = vol.windows
	var shop_h: float = vol.shop
	var storey := maxf(float(vol.floor_h), 2.5)
	var height: float = vol.height
	if shop:
		var n := maxf(1.0, floorf(width / 4.6 + 0.5))
		var cw := width / n
		for i in int(n):
			out.append([i * cw + 0.3, i * cw + cw - 0.3, 0.35, shop_h - 0.95])
		return out
	if kind == 0:
		return out
	var fi := floorf((base - shop_h) / storey + 0.01)
	if shop_h + (fi + 1.0) * storey > height - 0.6 + 0.01:
		return out
	var want := 1.6 if kind == 3 else (4.2 if kind == 4 else (3.3 if kind == 2 else 3.0))
	var n := maxf(1.0, floorf(width / want + 0.5))
	var cw := width / n
	var lo := Vector2.ZERO
	var hi := Vector2.ZERO
	match kind:
		1:
			var ww := minf(1.35, cw - 0.8)
			lo = Vector2((cw - ww) * 0.5, 0.9)
			hi = Vector2((cw + ww) * 0.5, minf(2.7, storey - 0.35))
		2:
			lo = Vector2(0.1, 0.95)
			hi = Vector2(cw - 0.1, storey - 0.3)
		3:
			lo = Vector2(0.03, 0.1)
			hi = Vector2(cw - 0.03, storey - 0.1)
		_:
			var ww := minf(1.3, cw - 1.2)
			lo = Vector2((cw - ww) * 0.5, 0.95)
			hi = Vector2((cw + ww) * 0.5, 2.25)
	if hi.x - lo.x < 0.2:
		return out
	var off := shop_h + fi * storey - base
	for i in int(n):
		out.append([i * cw + lo.x, i * cw + hi.x, lo.y + off + 0.02, minf(hi.y + off, h - SLAB) - 0.0])
	return out

func _rooms(k: int, u0: float, u1: float, va: float, vb: float) -> void:
	var s: Dictionary = storeys[k]
	var kind: String = rec.kind
	var fl: float = s.floor
	var top := _ceiling_of(k)
	var full: float = float(storeys[k + 1].floor) if _flights(k) else top
	var cw := 4.0 if kind == "mall" else CORE_W
	var uc: float = _core.uc if not _core.is_empty() else (u0 + u1) / 2.0

	var bands: Array[float] = [uc]
	var step := 24.0
	var m := 1
	while uc - m * step > u0 + 9.0 or uc + m * step < u1 - 9.0:
		if uc - m * step > u0 + 9.0:
			bands.append(uc - m * step)
		if uc + m * step < u1 - 9.0:
			bands.append(uc + m * step)
		m += 1
	bands.sort()
	var lobby := bands.size() > 1
	var rv0 := va + (2.6 if lobby else 0.0)
	var corr_key := "terrazzo" if kind in ["flats", "hospital", "mall", "police"] else _floor_key
	var cool := kind in ["hospital", "police", "mall"]
	var light_col := Color(0.95, 0.97, 1.0) if cool else Color(1.0, 0.88, 0.72)
	for b in bands:
		var c0 := b - cw / 2.0
		var c1 := b + cw / 2.0
		var main := is_equal_approx(b, uc)
		var end: float = _core.v0 if main and not _core.is_empty() else vb
		_flat_face(corr_key, c0, c1, rv0, end, fl, true)
		_flat_face("ceiling", c0, c1, rv0, end, top, false)
		var lv := rv0 + 2.5
		while lv < end - 1.0:
			_light(b, lv, top, 6.5, light_col)
			lv += 7.5
		if main and not _core.is_empty():
			if absf(cw - CORE_W) > 0.01:
				_box("plaster", c0, _core.u0, _core.v0, vb, fl, full, _tint)
				_box("plaster", _core.u1, c1, _core.v0, vb, fl, full, _tint)
			if vb > _core.v1 + 0.3:
				_box("plaster", _core.u0, _core.u1, _core.v1, _core.v1 + 0.05, fl, full, _tint, true, true)
	if lobby:
		_flat_face(corr_key, u0, u1, va, rv0, fl, true)
		_flat_face("ceiling", u0, u1, va, rv0, top, false)
		var lu := u0 + 3.0
		while lu < u1 - 2.0:
			_light(lu, va + 1.3, top, 6.0, light_col)
			lu += 8.0

	var bays: Array = []
	var last := u0
	var below := false
	for b in bands:
		bays.append([last, b - cw / 2.0, below, true])
		last = b + cw / 2.0
		below = true
	bays.append([last, u1, below, false])
	var rooms: Array[Dictionary] = []
	for e: Array in bays:
		var a: float = e[0]
		var z: float = e[1]
		var lo_corr: bool = e[2]
		var hi_corr: bool = e[3]
		if z - a < 2.6:
			if z - a > 0.05:
				_box("plaster", a, z, rv0, vb, fl, top, _tint)
			continue

		var halves: Array = []
		if lo_corr and hi_corr and z - a > 12.0:
			var mid := (a + z) / 2.0
			_box("plaster", mid - WALL / 2.0, mid + WALL / 2.0, rv0, vb, fl, top, _tint)
			halves = [[a, mid - WALL / 2.0, -1, false], [mid + WALL / 2.0, z, 1, false]]
		elif lo_corr and hi_corr:
			_box("plaster", a, a + WALL, rv0, vb, fl, full, _tint)
			halves = [[a + WALL, z, 1, false]]
		elif hi_corr:
			halves = [[a, z, 1, true]]
		else:
			halves = [[a, z, -1, true]]
		for hb: Array in halves:
			var ha: float = hb[0]
			var hz: float = hb[1]
			var side: int = hb[2]
			var outer: bool = hb[3]

			var wu0 := hz - WALL if side > 0 else ha
			var wu1 := hz if side > 0 else ha + WALL
			var ru0 := ha if side > 0 else ha + WALL
			var ru1 := hz - WALL if side > 0 else hz
			var lengths := _cut(vb - rv0, kind)
			var mine: Array[Dictionary] = []
			var v := rv0
			for i in lengths.size():
				var lv1 := v + lengths[i]
				var room := {"u0": ru0, "u1": ru1, "v0": v + (WALL / 2.0 if i > 0 else 0.0),
					"v1": lv1 - (WALL / 2.0 if i < lengths.size() - 1 else 0.0), "outer": outer}
				room.cu = ru1 if side > 0 else ru0
				room.ou = ru0 if side > 0 else ru1
				room.door_v = float(room.v0) + 1.3
				mine.append(room)
				if i < lengths.size() - 1:
					_box("plaster", ru0, ru1, lv1 - WALL / 2.0, lv1 + WALL / 2.0, fl, top, _tint)
				v = lv1

			var from := rv0
			for room in mine:
				var d0: float = float(room.door_v) - DOOR.x / 2.0
				var d1: float = float(room.door_v) + DOOR.x / 2.0
				if d1 > float(room.v1) - 0.1:
					continue
				_corridor_wall(wu0, wu1, from, d0, fl, top, full)
				_box("plaster", wu0, wu1, d0, d1, fl + DOOR.y, top, _tint)
				_box("trim", wu0 - 0.02, wu1 + 0.02, d0 - 0.06, d0, fl, fl + DOOR.y + 0.06, Color(0.3, 0.25, 0.2), false)
				_box("trim", wu0 - 0.02, wu1 + 0.02, d1, d1 + 0.06, fl, fl + DOOR.y + 0.06, Color(0.3, 0.25, 0.2), false)
				from = d1
			_corridor_wall(wu0, wu1, from, vb, fl, top, full)
			rooms.append_array(mine)
	for room in rooms:
		_furnish(k, room, light_col)

func _corridor_wall(wu0: float, wu1: float, v0: float, v1: float, fl: float, top: float, full: float) -> void:
	if _core.is_empty() or v1 <= _core.v0 or v0 >= _core.v1:
		_box("plaster", wu0, wu1, v0, v1, fl, top, _tint)
		return
	var c0 := maxf(v0, float(_core.v0))
	var c1 := minf(v1, float(_core.v1))
	_box("plaster", wu0, wu1, v0, c0, fl, top, _tint)
	_box("plaster", wu0, wu1, c0, c1, fl, full, _tint, true, true)
	_box("plaster", wu0, wu1, c1, v1, fl, top, _tint)

func _cut(length: float, kind: String) -> Array[float]:
	var lo := 6.0
	var hi := 9.0
	match kind:
		"house":
			lo = 5.0
			hi = 12.0
		"mall":
			lo = 7.0
			hi = 11.0
		"police":
			lo = 6.0
			hi = 10.0
	var out: Array[float] = []
	var left := length
	while left > hi:
		var l := _rng.randf_range(lo, hi)
		if left - l < lo:
			break
		out.append(l)
		left -= l
	out.append(left)
	return out

func _new_flat(k: int, room: Dictionary, what: String) -> Flat:
	var f := Flat.new()
	var a := _w(room.u0, room.v0, 0)
	var b := _w(room.u1, room.v1, 0)
	f.area = Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(b.x - a.x), absf(b.z - a.z))
	f.y = storeys[k].floor
	f.high = float(storeys[k].h)
	f.open = true
	f.what = what
	var fl: float = storeys[k].floor
	for cu: float in [room.u0 + 0.5, room.u1 - 0.5]:
		for cv: float in [room.v0 + 0.5, room.v1 - 0.5]:
			f.hides.append(_w(cu, cv, fl))
	(storeys[k].flats as Array).append(f)
	flats.append(f)
	return f

func _furnish(k: int, room: Dictionary, light_col: Color) -> void:
	var kind: String = rec.kind
	var fl: float = storeys[k].floor
	var top := _ceiling_of(k)
	var u0: float = room.u0
	var u1: float = room.u1
	var v0: float = room.v0
	var v1: float = room.v1
	var floor_key := _floor_key
	var what := "home"
	match kind:
		"hospital":
			floor_key = "tiles3"
			what = "ward"
		"police":
			floor_key = "carpet"
			what = "office"
		"mall":
			floor_key = "tiles2"
			what = "shop"
	_flat_face(floor_key, u0, u1, v0, v1, fl, true, Color(0.8, 0.8, 0.82) if floor_key == "carpet" else Color.WHITE)
	_flat_face("ceiling" if what != "home" else "plaster", u0, u1, v0, v1, top, false, Color(0.95, 0.95, 0.93))
	var reach := maxf(4.5, Vector2(u1 - u0, v1 - v0).length() * 0.7)
	_light((u0 + u1) / 2.0, (v0 + v1) / 2.0, top, reach, light_col)
	var f: Flat
	if kind == "house" and not flats.is_empty() and flats[0].what == "home":
		f = flats[0]
		var a := _w(u0, v0, 0)
		var b := _w(u1, v1, 0)
		f.area = f.area.merge(Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(b.x - a.x), absf(b.z - a.z)))
		f.high = _top_of(storeys.size() - 1) - f.y
		if not (storeys[k].flats as Array).has(f):
			(storeys[k].flats as Array).append(f)
	else:
		f = _new_flat(k, room, what)
	match what:
		"ward":
			_ward(f, room, fl)
		"office":
			_office(f, room, fl)
		"shop":
			_shop(f, room, fl)
		_:
			_home(f, room, fl, top)

func _home(f: Flat, room: Dictionary, fl: float, top: float) -> void:
	var cu: float = room.cu
	var ou: float = room.ou
	var s := signf(ou - cu)
	var a := absf(ou - cu)
	var v0: float = room.v0
	var v1: float = room.v1
	var b := v1 - v0
	var split := b >= 6.4 and a >= 3.2
	var vm := v1 - b * 0.42 if split else v1
	var tint := Color.WHITE.lerp(Color(_rng.randf(), _rng.randf(), _rng.randf()), 0.18)
	if split:
		var d0 := cu + s * 0.5
		var d1 := cu + s * 1.4
		_box("plaster", minf(cu, d0), maxf(cu, d0), vm - WALL / 2.0, vm + WALL / 2.0, fl, top, tint)
		_box("plaster", minf(d0, d1), maxf(d0, d1), vm - WALL / 2.0, vm + WALL / 2.0, fl + DOOR.y, top, tint)
		_box("plaster", minf(d1, ou), maxf(d1, ou), vm - WALL / 2.0, vm + WALL / 2.0, fl, top, tint)
		_light((cu + ou) / 2.0, (vm + v1) / 2.0, top, maxf(3.5, Vector2(a, v1 - vm).length() * 0.7), Color(1.0, 0.85, 0.7))
	var lv1 := vm - (WALL / 2.0 if split else 0.0)
	var depth := lv1 - v0

	var kitchen := minf(2.8, a * 0.5)
	if a >= 2.6 and depth >= 2.4:
		var k0 := cu + s * 0.05
		_box("gloss", minf(k0, k0 + s * 0.7), maxf(k0, k0 + s * 0.7), v0 + 0.02, v0 + 0.7, fl, fl + 1.85, Color(0.92, 0.92, 0.9))
		var c0 := k0 + s * 0.72
		var c1 := cu + s * kitchen
		var wood := Color(0.55, 0.42, 0.3) if _rng.randf() < 0.5 else Color(0.85, 0.85, 0.83)
		_box("paint", minf(c0, c1), maxf(c0, c1), v0 + 0.02, v0 + 0.62, fl, fl + 0.88, wood)
		_box("gloss", minf(c0, c1), maxf(c0, c1), v0 + 0.02, v0 + 0.65, fl + 0.88, fl + 0.92, Color(0.2, 0.2, 0.22))
		_box("paint", minf(c0, c1), maxf(c0, c1), v0 + 0.02, v0 + 0.36, fl + 1.5, fl + 2.15, wood)
		_put("microwave", (c0 + c1) / 2.0 + s * 0.3, v0 + 0.3, fl + 0.92, 0, 1)
		_spot(f, (c0 + c1) / 2.0, v0 + 0.95, fl, 0, -1, ["coffee", "bread", "soup", "drink", "eat"][_rng.randi() % 5], 0.0, false)
		_put("clock", (c0 + c1) / 2.0, v0 + 0.02, fl + 2.35, 0, 1)

	var half := a * 0.5
	var ue := cu + s * (half + a * 0.25) if a >= 4.4 else cu + s * a * 0.55
	if a >= 3.0 and depth >= 3.4:
		_put("console", ue, v0 + 0.27, fl, 0, 1, Vector3(1.23, 0.6, 0.47))
		_put("tv", ue, v0 + 0.25, fl + 0.6, 0, 1)
		var sv := lv1 - 0.45
		_put("sofa", ue, sv, fl, 0, -1, Vector3(1.8, 0.7, 0.8))
		_put("coffee_table", ue, (v0 + 0.55 + sv - 0.4) / 2.0, fl, 0, 1, Vector3(1.2, 0.4, 0.6))
		_put("picture", ue, lv1 - 0.01, fl + 1.55, 0, -1)
		for side: float in [-0.45, 0.45]:
			_spot(f, ue + side, sv - 0.05, fl, 0, -1, "sit" if side < 0.0 else "sit_b", SIT, true, ue + side, sv - 0.9)
		if a >= 6.0 and room.outer:
			var au := ou - s * 0.6
			var av := (v0 + lv1) / 2.0
			_put("armchair", au, av, fl, -s, 0, Vector3(0.8, 1.0, 0.75))
			_spot(f, au - s * 0.05, av, fl, -s, 0, "sit_b", ARMCHAIR_SIT, true, au - s * 0.9, av)
		_put("plant", ou - s * 0.45, lv1 - 0.45, fl, -s, -1)

	if a >= 5.0 and depth >= 4.4:
		var tu := cu + s * minf(a * 0.25, 1.5)
		var tv := (v0 + lv1) / 2.0 + 0.35
		_put("dining_table", tu, tv, fl, 1, 0, Vector3(0.9, 0.85, 1.4))
		for side: float in [-1.0, 1.0]:
			var chv := tv + side * 0.4
			_put("chair", tu + s * 0.75, chv, fl, -s, 0, Vector3(0.5, 0.9, 0.5))
			_spot(f, tu + s * 0.7, chv, fl, -s, 0, "sit", CHAIR_SIT, true, tu + s * 1.4, chv)
	if room.outer and depth >= 2.0:
		_spot(f, ou - s * 0.7, (v0 + lv1) / 2.0 - 0.6, fl, s, 0, ["phone", "scroll", "phone_b", "headphones"][_rng.randi() % 4])

	if split and v1 - vm >= 2.6:
		var bu := cu + s * maxf(a * 0.62, 1.9)
		_bed(f, bu, v1, fl, -1.0, s)
		_put("nightstand", bu + s * 1.12, v1 - 0.3, fl, 0, -1, Vector3(0.5, 0.6, 0.5))
		if a >= 5.0:
			_put("drawer", cu + s * 1.0, v1 - 0.3, fl, 0, -1, Vector3(1.35, 0.9, 0.55))
			_spot(f, cu + s * 1.0, v1 - 1.1, fl, 0, 1, ["comb", "teeth", "deodorant", "shave"][_rng.randi() % 4])
	f.what = "home"

func _bed(f: Flat, u: float, head_v: float, fl: float, dir: float, s: float, wide := 1.5, sheet := Color()) -> void:
	var foot := head_v + dir * 2.05
	var v_lo := minf(head_v, foot)
	var v_hi := maxf(head_v, foot)
	var blanket: Color = sheet if sheet != Color() else [Color(0.25, 0.32, 0.55), Color(0.55, 0.2, 0.2), Color(0.3, 0.45, 0.35), Color(0.75, 0.7, 0.6), Color(0.35, 0.3, 0.4)][_rng.randi() % 5]
	_box("paint", u - wide / 2.0, u + wide / 2.0, v_lo, v_hi, fl, fl + 0.3, Color(0.4, 0.3, 0.22))
	_box("cloth", u - wide / 2.0 + 0.04, u + wide / 2.0 - 0.04, v_lo + 0.03, v_hi - 0.03, fl + 0.3, fl + 0.52, Color(0.93, 0.93, 0.9), false)
	var b0 := head_v + dir * 0.75
	_box("cloth", u - wide / 2.0 + 0.02, u + wide / 2.0 - 0.02, minf(b0, foot - dir * 0.02), maxf(b0, foot - dir * 0.02), fl + 0.52, fl + 0.58, blanket, false)
	for side: float in ([-0.35, 0.35] if wide > 1.1 else [0.0]):
		var p0 := head_v + dir * 0.12
		var p1 := head_v + dir * 0.5
		_box("cloth", u + side - 0.28, u + side + 0.28, minf(p0, p1), maxf(p0, p1), fl + 0.52, fl + 0.64, Color(0.97, 0.97, 0.95), false)
	_box("paint", u - wide / 2.0, u + wide / 2.0, minf(head_v, head_v + dir * 0.06), maxf(head_v, head_v + dir * 0.06), fl, fl + 1.05, Color(0.35, 0.26, 0.2))
	_spot(f, u - s * (wide / 2.0 - 0.05), head_v + dir * 1.25, fl, -s, 0, "sit", BED_SIT, true, u - s * (wide / 2.0 + 0.7), head_v + dir * 1.25)

func _ward(f: Flat, room: Dictionary, fl: float) -> void:
	var cu: float = room.cu
	var ou: float = room.ou
	var s := signf(ou - cu)
	if absf(ou - cu) < 2.8:
		return
	var v: float = room.v0 + 1.0
	while v < room.v1 - 0.9:
		var bu := ou - s * 1.1

		_box("gloss", minf(bu - s * 1.0, bu + s * 1.0), maxf(bu - s * 1.0, bu + s * 1.0), v - 0.47, v + 0.47, fl, fl + 0.55, Color(0.75, 0.77, 0.8))
		_box("cloth", minf(bu - s * 0.98, bu + s * 0.98), maxf(bu - s * 0.98, bu + s * 0.98), v - 0.45, v + 0.45, fl + 0.55, fl + 0.7, Color(0.95, 0.96, 0.97), false)
		_box("cloth", minf(ou - s * 0.15, ou - s * 0.55), maxf(ou - s * 0.15, ou - s * 0.55), v - 0.3, v + 0.3, fl + 0.7, fl + 0.8, Color.WHITE, false)
		_put("side_table", ou - s * 0.35, v + 0.75, fl, -s, 0)
		_spot(f, bu, v - 0.45, fl, 0, -1, "sit", 0.68, true, bu, v - 1.1)
		if v + 2.4 < room.v1:
			_put("chair", bu - s * 1.3, v + 1.1, fl, 0, -1, Vector3(0.5, 0.9, 0.5))
		v += 2.4
	_spot(f, cu + s * 1.0, (room.v0 + room.v1) / 2.0, fl, s, 0, ["inspect", "explain", "look"][_rng.randi() % 3])

func _office(f: Flat, room: Dictionary, fl: float) -> void:
	var cu: float = room.cu
	var ou: float = room.ou
	var s := signf(ou - cu)
	var u := cu + s * 1.8
	while absf(ou - u) > 1.0:
		var v: float = room.v0 + 0.9
		while v < room.v1 - 1.4:
			_put("desk", u, v, fl, 0, 1, Vector3(1.4, 0.8, 0.7))
			_put("office_chair", u, v + 0.85, fl, 0, -1)
			_spot(f, u, v + 0.8, fl, 0, -1, "sit", CHAIR_SIT + 0.02, true, u, v + 1.5)
			v += 2.3
		u += s * 2.0
	_put("rack", ou - s * 0.3, room.v1 - 0.6, fl, -s, 0, Vector3(1.1, 2.1, 0.5))
	_put("plant", cu + s * 0.5, room.v1 - 0.4, fl, 0, -1)
	_spot(f, cu + s * 0.9, room.v1 - 1.0, fl, 0, 1, ["phone", "dial", "coffee", "explain"][_rng.randi() % 4])

func _shop(f: Flat, room: Dictionary, fl: float) -> void:
	var cu: float = room.cu
	var ou: float = room.ou
	var s := signf(ou - cu)
	var v0: float = room.v0
	var v1: float = room.v1

	var u := cu + s * 2.2
	while absf(ou - u) > 0.7:
		_put("display", u, v0 + 0.22, fl, 0, 1, Vector3(1.05, 1.55, 0.37))
		_put("display", u, v1 - 0.22, fl, 0, -1, Vector3(1.05, 1.55, 0.37))
		u += s * 1.15
	_spot(f, cu + s * 2.8, v0 + 1.0, fl, 0, -1, ["inspect", "look", "buy", "search"][_rng.randi() % 4])

	var cv := (v0 + v1) / 2.0 + 0.8
	_box("paint", minf(cu + s * 1.1, cu + s * 1.7), maxf(cu + s * 1.1, cu + s * 1.7), cv - 0.8, cv + 0.8, fl, fl + 1.0, Color(0.35, 0.28, 0.22))
	_put("register", cu + s * 1.4, cv, fl + 1.0, -s, 0)
	_spot(f, cu + s * 2.15, cv, fl, -s, 0, ["type", "wait", "phone", "scroll"][_rng.randi() % 4], 0.0, true, cu + s * 2.4, cv)
	if absf(ou - cu) > 5.0:
		var mu := (cu + ou) / 2.0 + s * 0.8
		var mv := v0 + 1.5
		while mv < v1 - 1.5:
			_put("display", mu - 0.2, mv, fl, -s, 0, Vector3(1.05, 1.55, 0.37))
			_put("display", mu + 0.2, mv, fl, s, 0, Vector3(1.05, 1.55, 0.37))
			mv += 1.15

func _hall(k: int, u0: float, u1: float, va: float, vb: float, what: String) -> void:
	var fl: float = storeys[k].floor
	var top := _ceiling_of(k)
	var room := {"u0": u0, "u1": u1, "v0": va, "v1": vb, "cu": u0, "ou": u1, "outer": true}
	var f := _new_flat(k, room, what)
	var key := "tiles" if what == "shop" else "terrazzo"
	var end: float = vb if _core.is_empty() else _core.v0
	_flat_face(key, u0, u1, va, vb, fl, true)
	_flat_face("ceiling" if what == "shop" else "plaster", u0, u1, va, vb, top, false, Color(0.75, 0.75, 0.75) if what == "store" else Color.WHITE)
	var col := Color(1.0, 0.95, 0.85) if what == "shop" else Color(0.95, 0.97, 1.0)
	var lu := u0 + 3.0
	while lu < u1 - 1.0:
		var lv := va + 3.0
		while lv < vb - 1.0:
			_light(lu, lv, top, 9.0 if what == "store" else 7.0, col)
			lv += 7.0
		lu += 7.0
	var door_u := _u_of(rec.door)
	if what == "store":
		var u := u0 + 2.0
		while u < u1 - 1.5:
			if absf(u - door_u) > 2.2:
				var v := va + 3.5
				while v < vb - 1.2:
					_put("rack", u, v, fl, 1, 0, Vector3(1.1, 2.1, 0.5))
					if _rng.randf() < 0.5:
						_put("box", u + 0.8, v, fl, 0, 1)
					v += 1.15
				_spot(f, u + 1.0, va + 4.5 + _rng.randf() * maxf(vb - va - 7.0, 0.5), fl, -1, 0, ["inspect", "search", "wait"][_rng.randi() % 3])
			u += 3.2
		for i in 6:
			_put("crate", u0 + 0.5 + _rng.randf() * 1.0, va + 2.0 + _rng.randf() * maxf(vb - va - 4.0, 1.0), fl, 0, 1)
		_spot(f, door_u + 2.0, va + 2.0, fl, 0, 1, ["phone", "smoke", "wait"][_rng.randi() % 3])
		return

	var u := u0 + 1.8
	while u < u1 - 1.0:
		if absf(u - door_u) > 1.8 and (_core.is_empty() or u < _core.u0 - 1.0 or u > _core.u1 + 1.0):
			var v := va + 2.5
			while v < end - 1.5:
				_put("display", u - 0.2, v, fl, -1, 0, Vector3(1.05, 1.55, 0.37))
				_put("display", u + 0.2, v, fl, 1, 0, Vector3(1.05, 1.55, 0.37))
				v += 1.15
		u += 2.6
	var cu := door_u + 2.2
	if cu + 1.0 < u1:
		_box("paint", cu - 0.3, cu + 0.3, va + 1.0, va + 2.6, fl, fl + 1.0, Color(0.3, 0.3, 0.33))
		_put("register", cu, va + 1.8, fl + 1.0, -1, 0)
		_spot(f, cu + 0.65, va + 1.8, fl, -1, 0, ["type", "wait", "scroll"][_rng.randi() % 3], 0.0, true, cu + 1.0, va + 1.8)
	for i in 2:
		_spot(f, u0 + 2.6 + _rng.randf() * maxf(u1 - u0 - 5.0, 0.5), va + 3.2, fl, 0, 1, ["inspect", "look", "buy"][_rng.randi() % 3])

func _stairs(k: int) -> void:
	var c := _core
	var fl: float = storeys[k].floor
	var top := _ceiling_of(k)
	var flight := float(c.v1) - LANDING - float(c.v0)
	if _flights(k):
		var h := float(storeys[k + 1].floor) - fl
		var mid := fl + h / 2.0

		_box("plaster", c.uc - WALL / 2.0, c.uc + WALL / 2.0, c.v0 + 0.3, c.v1 - LANDING, fl, fl + h, _tint, true, true)

		_flight(c.u0, c.uc - WALL / 2.0, c.v0, c.v0 + flight, fl, mid)
		_flight(c.uc + WALL / 2.0, c.u1, c.v0 + flight, c.v0, mid, fl + h)
		_box("terrazzo", c.u0, c.u1, c.v1 - LANDING, c.v1, mid - 0.25, mid, Color.WHITE, true, true)
		_box("plaster", c.u0, c.u1, c.v1, c.v1 + 0.05, fl, fl + h, _tint, true, true)
		if storeys[k].shop:
			_box("plaster", c.u0 - WALL, c.u0, c.v0, c.v1, fl, fl + h, _tint, true, true)
			_box("plaster", c.u1, c.u1 + WALL, c.v0, c.v1, fl, fl + h, _tint, true, true)
		_light(c.uc, c.v1 - LANDING / 2.0, mid + h / 2.0 - SLAB - 0.05, 5.0, Color(0.95, 0.97, 1.0))
	if k == storeys.size() - 1 and k > 0:
		_box("trim", c.u0, c.uc, c.v0 - 0.05, c.v0, fl, fl + 1.0, Color(0.2, 0.2, 0.22))
		_box("plaster", c.uc - WALL / 2.0, c.uc + WALL / 2.0, c.v0 + 0.3, c.v1, fl, top, _tint)

	if k == 0:
		_flat_face("terrazzo", c.u0, c.u1, c.v0, c.v1, fl, true)
	if k == storeys.size() - 1:
		_flat_face("ceiling", c.u0, c.u1, c.v0, c.v1, top, false)

func _flight(u0: float, u1: float, v_from: float, v_to: float, y_from: float, y_to: float) -> void:
	var n := maxi(3, ceili((y_to - y_from) / 0.18))
	var rise := (y_to - y_from) / n
	var run := (v_to - v_from) / n
	for i in n:
		var a := v_from + run * i
		var b := v_from + run * (i + 1)
		var y := y_from + rise * (i + 1)
		_box("terrazzo", u0, u1, minf(a, b), maxf(a, b), y - 0.32, y, Color.WHITE, false, true)

	var p0 := _w((u0 + u1) / 2.0, v_from, y_from)
	var p1 := _w((u0 + u1) / 2.0, v_to, y_to)
	var along := (p1 - p0).normalized()
	var across := _wd(1, 0)
	var up := along.cross(across)
	if up.y < 0.0:
		across = -across
		up = along.cross(across)
	var basis := Basis(across, up, along)
	var centre := (p0 + p1) / 2.0 - up * 0.1
	_kit.shapes.append([Transform3D(basis, centre), Vector3(absf(u1 - u0), 0.2, p0.distance_to(p1) + 0.1)])

func _door_link() -> void:
	if not is_inside_tree():
		return
	var fl: float = storeys[0].floor
	var du := _u_of(rec.door)
	var map := get_world_3d().navigation_map
	var outside := NavigationServer3D.map_get_closest_point(map, _w(du, -1.5, Town.CURB))
	var link := NavigationLink3D.new()
	link.name = "Door"
	link.bidirectional = true
	link.start_position = _w(du, LINE + GAP + 1.2, fl)
	link.end_position = outside if outside.distance_to(_w(du, -1.5, Town.CURB)) < 8.0 else _w(du, -1.5, Town.CURB)
	add_child(link)

func bake(k: int) -> void:
	var s: Dictionary = storeys[k]
	if s.baked or not s.built:
		return
	s.baked = true
	var vol: Dictionary = rec.volumes[s.vol]
	var rect: Rect2 = vol.rect
	var nav := NavigationMesh.new()
	nav.cell_size = 0.25
	nav.cell_height = 0.1
	nav.agent_radius = 0.35
	nav.agent_height = 1.75
	nav.agent_max_climb = 0.3
	nav.agent_max_slope = 40.0
	nav.region_min_size = 1.0
	var fl: float = s.floor
	var up: float = (storeys[k + 1].floor + 0.3) if k + 1 < storeys.size() else fl + 1.0
	nav.filter_baking_aabb = AABB(Vector3(rect.position.x - 0.5, fl - 0.6, rect.position.y - 0.5), Vector3(rect.size.x + 1.0, up - fl + 0.6, rect.size.y + 1.0))
	var region := NavigationRegion3D.new()
	region.name = "Walk%d" % k
	(s.node as Node3D).add_child(region)
	s.region = region
	NavigationServer3D.bake_from_source_geometry_data_async(nav, s.src, func() -> void:
		if is_instance_valid(region):
			region.navigation_mesh = nav)
	if _flights(k):
		var c := _core
		var nh := float(storeys[k + 1].floor) - fl
		var link := NavigationLink3D.new()
		link.bidirectional = true
		var lu: float = (float(c.uc) + float(c.u1)) / 2.0
		link.start_position = _w(lu, c.v0 + 0.8, fl + nh * (1.0 - 0.8 / (float(c.v1) - LANDING - float(c.v0)) / 2.0))
		link.end_position = _w(lu, c.v0 - 0.9, fl + nh)
		(s.node as Node3D).add_child(link)

static func _box_faces(size: Vector3) -> PackedVector3Array:
	var h := size / 2.0
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var quads := [[4, 5, 6, 7], [3, 2, 1, 0], [0, 1, 5, 4], [2, 3, 7, 6], [3, 0, 4, 7], [1, 2, 6, 5]]
	var out := PackedVector3Array()
	for q: Array in quads:
		out.append_array([c[q[0]], c[q[1]], c[q[2]], c[q[0]], c[q[2]], c[q[3]]])
	return out

func footprint() -> Rect2:
	return rec.volumes[0].rect

func has_inside(p: Vector3) -> bool:
	for vol: Dictionary in rec.volumes:
		var r: Rect2 = vol.rect
		if r.has_point(Vector2(p.x, p.z)) and p.y > float(vol.y0) - 0.5 and p.y < float(vol.y0) + float(vol.height):
			return true
	return false

func storey_at(p: Vector3) -> int:
	var best := -1
	for k in storeys.size():
		var s: Dictionary = storeys[k]
		var r: Rect2 = rec.volumes[s.vol].rect
		if r.has_point(Vector2(p.x, p.z)) and float(s.floor) <= p.y + 0.9:
			best = k
	return best

func floor_at(p: Vector3) -> float:
	if not ready_to_enter:
		return NAN
	var k := storey_at(p)
	if k < 0:
		return NAN
	var y: float = storeys[k].floor
	if _core.is_empty():
		return y
	var u := _u_of(p)
	var v := _v_of(p)
	var c := _core
	if u < c.u0 or u > c.u1 or v < c.v0 or v > c.v1:
		return y

	var best := -INF
	var reach := p.y + 0.6
	if float(storeys[0].floor) <= reach:
		best = storeys[0].floor
	var flight := float(c.v1) - LANDING - float(c.v0)
	var t := clampf((v - float(c.v0)) / flight, 0.0, 1.0)
	for i in storeys.size() - 1:
		var f0: float = storeys[i].floor
		var h := float(storeys[i + 1].floor) - f0
		var cand: float
		if v >= float(c.v1) - LANDING:
			cand = f0 + h / 2.0
		elif u < float(c.uc):
			cand = f0 + t * h / 2.0
		else:
			cand = f0 + h * (1.0 - t / 2.0)
		if cand <= reach and cand > best:
			best = cand
	return best if best > -INF else y

func focus(p: Vector3, near: bool) -> void:
	var k := storey_at(p) if has_inside(p) else -1
	focus_storey = k
	for i in storeys.size():
		var s: Dictionary = storeys[i]
		if not s.built:
			continue
		var show := (k >= 0 and absi(i - k) <= 1) or (k < 0 and i == 0 and near)
		(s.node as Node3D).visible = show
		if show:
			bake(i)

func active_flats() -> Array[Flat]:
	var out: Array[Flat] = []
	for s: Dictionary in storeys:
		if s.built and s.baked and (s.node as Node3D).visible:
			for f: Flat in s.flats:
				if not out.has(f):
					out.append(f)
	return out

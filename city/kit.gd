class_name CityKit
extends RefCounted

enum Wall { RED_BRICK, BRICK, OLD_BRICK, WHITE_PLASTER, BEIGE, PAINTED, CONCRETE, PLAIN_CONCRETE,
	FACADE_TILES, CONCRETE_PANELS, STUCCO, YELLOW, IRON, RUSTY_IRON, GRAVEL_ROOF, CONTAINER }
const WALL_METRES := [3.0, 2.6, 2.2, 3.0, 3.0, 2.5, 3.5, 3.0, 3.0, 4.0, 3.0, 3.0, 2.5, 2.5, 5.0, 3.0]

enum Windows { NONE, PUNCHED, RIBBON, GLASS, HOUSE }

var _tools := {}
var shapes: Array[Array] = []

func _tool(key: String) -> SurfaceTool:
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if key == "facade":
			st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
			st.set_custom_format(1, SurfaceTool.CUSTOM_RGBA_FLOAT)
		_tools[key] = st
	return _tools[key]

func has(key: String) -> bool:
	return _tools.has(key)

func quad(key: String, p: Array[Vector3], n: Vector3, tangent: Vector3, uvs: Array[Vector2], color := Color.WHITE,
		uv2 := Vector2.ZERO, c0 := Color(), c1 := Color()) -> void:
	var st := _tool(key)
	var order := [0, 1, 2, 0, 2, 3]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	var w := 1.0 if n.cross(tangent).dot(Vector3.UP if absf(n.y) < 0.9 else Vector3.BACK) >= 0.0 else -1.0
	for k: int in order:
		st.set_normal(n)
		st.set_tangent(Plane(tangent, w))
		st.set_uv(uvs[k])
		st.set_color(color)
		if key == "facade":
			st.set_uv2(uv2)
			st.set_custom(0, c0)
			st.set_custom(1, c1)
		st.add_vertex(p[k])

func tri(key: String, p: Array[Vector3], n: Vector3, tangent: Vector3, uvs: Array[Vector2], color := Color.WHITE,
		uv2 := Vector2.ZERO, c0 := Color(), c1 := Color()) -> void:
	var st := _tool(key)
	var order := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	var w := 1.0 if n.cross(tangent).dot(Vector3.UP if absf(n.y) < 0.9 else Vector3.BACK) >= 0.0 else -1.0
	for k: int in order:
		st.set_normal(n)
		st.set_tangent(Plane(tangent, w))
		st.set_uv(uvs[k])
		st.set_color(color)
		if key == "facade":
			st.set_uv2(uv2)
			st.set_custom(0, c0)
			st.set_custom(1, c1)
		st.add_vertex(p[k])

func box(key: String, lo: Vector3, hi: Vector3, color := Color.WHITE, solid := false, skip_bottom := true) -> void:
	var c := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
	_face(key, [c[4], c[5], c[6], c[7]], Vector3.UP, color)
	if not skip_bottom:
		_face(key, [c[0], c[1], c[2], c[3]], Vector3.DOWN, color)
	_face(key, [c[0], c[1], c[5], c[4]], Vector3.FORWARD, color)
	_face(key, [c[3], c[2], c[6], c[7]], Vector3.BACK, color)
	_face(key, [c[0], c[3], c[7], c[4]], Vector3.LEFT, color)
	_face(key, [c[1], c[2], c[6], c[5]], Vector3.RIGHT, color)
	if solid:
		solid_box(lo, hi)

func solid_box(lo: Vector3, hi: Vector3) -> void:
	shapes.append([Transform3D(Basis(), (lo + hi) / 2.0), (hi - lo).abs()])

func _face(key: String, p: Array, n: Vector3, color: Color) -> void:
	var t := Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP.cross(n)
	var b := Vector3.BACK if absf(n.y) > 0.9 else Vector3.UP
	var uvs: Array[Vector2] = []
	var corners: Array[Vector3] = []
	for v: Vector3 in p:
		corners.append(v)
		uvs.append(Vector2(v.dot(t), -v.dot(b)))
	quad(key, corners, n, t, uvs, color)

func building(rect: Rect2, y0: float, height: float, style: int, windows: int, floor_h: float, shop: float,
		seed_: float, tint := Color.WHITE, roof := true, door := []) -> int:
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	var y1 := y0 + height
	var c0 := Color(seed_, float(style), floor_h, shop)
	var c1 := Color(tint.r, tint.g, tint.b, float(windows))

	var walls := [[Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3.BACK], [Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3.RIGHT],
		[Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3.FORWARD], [Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3.LEFT]]
	for w: Array in walls:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		var n: Vector3 = w[2]
		var width := a.distance_to(b)
		var t := (b - a) / width
		var pieces := [[0.0, width, 0.0, height]]
		if door and (door[0] as Vector3).is_equal_approx(n):
			var at: Vector3 = door[1]
			var mid := (Vector3(at.x, 0.0, at.z) - Vector3(a.x, 0.0, a.z)).dot(t)
			var half: float = door[2] / 2.0
			pieces = [[0.0, mid - half, 0.0, height], [mid + half, width, 0.0, height], [mid - half, mid + half, door[3], height]]
		for piece: Array in pieces:
			var s0: float = piece[0]
			var s1: float = piece[1]
			var h0: float = piece[2]
			var h1: float = piece[3]
			var pa := a + t * s0
			var pb := a + t * s1
			var p: Array[Vector3] = [Vector3(pa.x, y0 + h0, pa.z), Vector3(pb.x, y0 + h0, pb.z), Vector3(pb.x, y0 + h1, pb.z), Vector3(pa.x, y0 + h1, pa.z)]
			var uvs: Array[Vector2] = [Vector2(s0, h0), Vector2(s1, h0), Vector2(s1, h1), Vector2(s0, h1)]
			quad("facade", p, n, t, uvs, Color.WHITE, Vector2(width, height), c0, c1)
		if door and (door[0] as Vector3).is_equal_approx(n):
			var at: Vector3 = door[1]
			var mid := (Vector3(at.x, 0.0, at.z) - Vector3(a.x, 0.0, a.z)).dot(t)
			var half: float = door[2] / 2.0
			var out := n * 0.07
			for side: float in [-1.0, 1.0]:
				var c := a + t * (mid + side * (half + 0.07))
				var lo := Vector3(c.x, y0, c.z) - t.abs() * 0.07
				var hi := Vector3(c.x, y0 + door[3] + 0.14, c.z) + t.abs() * 0.07
				box("trim", Vector3(minf(lo.x, lo.x + out.x), lo.y, minf(lo.z, lo.z + out.z)), Vector3(maxf(hi.x, hi.x + out.x), hi.y, maxf(hi.z, hi.z + out.z)))
			var l0 := a + t * (mid - half - 0.07)
			var l1 := a + t * (mid + half + 0.07)
			var lo2 := Vector3(minf(l0.x, l1.x), y0 + door[3], minf(l0.z, l1.z))
			var hi2 := Vector3(maxf(l0.x, l1.x), y0 + door[3] + 0.14, maxf(l0.z, l1.z))
			box("trim", Vector3(minf(lo2.x, lo2.x + out.x), lo2.y, minf(lo2.z, lo2.z + out.z)), Vector3(maxf(hi2.x, hi2.x + out.x), hi2.y, maxf(hi2.z, hi2.z + out.z)))
	if roof:
		var top: Array[Vector3] = [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]
		var ruv: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
		quad("facade", top, Vector3.UP, Vector3.RIGHT, ruv, Color.WHITE, Vector2(rect.size.x, rect.size.y),
			Color(seed_, float(Wall.GRAVEL_ROOF), floor_h, 0.0), Color(1, 1, 1, 0))
	solid_box(Vector3(x0, y0, z0), Vector3(x1, y1, z1))
	return shapes.size() - 1

func gable(key: String, rect: Rect2, y: float, rise: float, overhang: float, color: Color, wall_key: String,
		wall_c0: Color, wall_c1: Color) -> void:
	var r := rect.grow(overhang)
	var along_x := rect.size.x >= rect.size.y
	var y_top := y + rise
	if along_x:
		var zm := r.get_center().y
		var p1: Array[Vector3] = [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y_top, zm), Vector3(r.position.x, y_top, zm)]
		var p2: Array[Vector3] = [Vector3(r.position.x, y, r.end.y), Vector3(r.end.x, y, r.end.y), Vector3(r.end.x, y_top, zm), Vector3(r.position.x, y_top, zm)]
		_slope(key, p1, color)
		_slope(key, p2, color)
		for x: float in [rect.position.x, rect.end.x]:
			var n := Vector3.LEFT if x == rect.position.x else Vector3.RIGHT
			var t := Vector3.UP.cross(n)
			var tp: Array[Vector3] = [Vector3(x, y, rect.position.y), Vector3(x, y, rect.end.y), Vector3(x, y_top, zm)]
			var tuv: Array[Vector2] = [Vector2(tp[0].dot(t), 0), Vector2(tp[1].dot(t), 0), Vector2(tp[2].dot(t), rise)]
			tri(wall_key, tp, n, t, tuv, Color.WHITE, Vector2(rect.size.y, rise), wall_c0, wall_c1)
	else:
		var xm := r.get_center().x
		var p1: Array[Vector3] = [Vector3(r.position.x, y, r.position.y), Vector3(r.position.x, y, r.end.y), Vector3(xm, y_top, r.end.y), Vector3(xm, y_top, r.position.y)]
		var p2: Array[Vector3] = [Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(xm, y_top, r.end.y), Vector3(xm, y_top, r.position.y)]
		_slope(key, p1, color)
		_slope(key, p2, color)
		for z: float in [rect.position.y, rect.end.y]:
			var n := Vector3.FORWARD if z == rect.position.y else Vector3.BACK
			var t := Vector3.UP.cross(n)
			var tp: Array[Vector3] = [Vector3(rect.position.x, y, z), Vector3(rect.end.x, y, z), Vector3(xm, y_top, z)]
			var tuv: Array[Vector2] = [Vector2(tp[0].dot(t), 0), Vector2(tp[1].dot(t), 0), Vector2(tp[2].dot(t), rise)]
			tri(wall_key, tp, n, t, tuv, Color.WHITE, Vector2(rect.size.x, rise), wall_c0, wall_c1)

func _slope(key: String, p: Array[Vector3], color: Color) -> void:
	var n := (p[1] - p[0]).cross(p[3] - p[0]).normalized()
	if n.y < 0.0:
		n = -n
	var t := (p[1] - p[0]).normalized()
	var down := (p[0] - p[3]).normalized()
	var uvs: Array[Vector2] = []
	for v in p:
		uvs.append(Vector2(v.dot(t), (v - p[3]).dot(down)))
	quad(key, p, n, t, uvs, color)

func commit(parent: Node3D, materials: Dictionary, shadows := true, visible_to := 0.0) -> Array[CollisionShape3D]:
	var made: Array[CollisionShape3D] = []
	var mesh := ArrayMesh.new()
	for key: String in _tools:
		var st: SurfaceTool = _tools[key]
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials[key])
	if mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if visible_to > 0.0:
			mi.visibility_range_end = visible_to
			mi.visibility_range_end_margin = 10.0
		parent.add_child(mi)
	if not shapes.is_empty():
		var body := StaticBody3D.new()
		body.collision_layer = 1
		for s: Array in shapes:
			var shape := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = s[1]
			shape.shape = b
			shape.transform = s[0]
			body.add_child(shape)
			made.append(shape)
		parent.add_child(body)
	_tools.clear()
	shapes.clear()
	return made

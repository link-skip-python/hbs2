class_name CityPlan
extends RefCounted

enum Kind { PARK, DOWNTOWN, MIDTOWN, WATERFRONT, SUBURB, DOCKS, HOSPITAL, POLICE, MALL }

const N := 5
const C := N / 2
const WALK := 4.5
const AVENUE := 20.0
const STREET := 13.0
const PROMENADE := 8.0
const BEACH := 44.0
const QUAY := 10.0
const SEA := -0.6
const HILL_RISE := 38.0

var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var wx := PackedFloat32Array()
var wz := PackedFloat32Array()
var blocks: Array[Dictionary] = []
var west: float
var east: float
var north: float
var south: float
var shore: float
var quay: float

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var avenues := [0, C, C + 1, N]
	for axis in 2:
		var widths := PackedFloat32Array()
		var sizes := PackedFloat32Array()
		for k in N + 1:
			widths.append(AVENUE if k in avenues else STREET)
		for k in N:
			sizes.append(rng.randf_range(62.0, 84.0) if k != C else 90.0)
		var total := 0.0
		for w in widths:
			total += w
		for s in sizes:
			total += s
		var lines := PackedFloat32Array()
		var at := -total / 2.0
		for k in N + 1:
			lines.append(at + widths[k] / 2.0)
			at += widths[k] + (sizes[k] if k < N else 0.0)
		if axis == 0:
			xs = lines
			wx = widths
		else:
			zs = lines
			wz = widths
	west = xs[0] - wx[0] / 2.0
	east = xs[N] + wx[N] / 2.0
	north = zs[0] - wz[0] / 2.0
	south = zs[N] + wz[N] / 2.0
	shore = south + PROMENADE + BEACH
	quay = east + QUAY
	for j in N:
		for i in N:
			var x0 := xs[i] + wx[i] / 2.0
			var z0 := zs[j] + wz[j] / 2.0
			var rect := Rect2(x0, z0, xs[i + 1] - wx[i + 1] / 2.0 - x0, zs[j + 1] - wz[j + 1] / 2.0 - z0)
			blocks.append({"i": i, "j": j, "rect": rect, "kind": _kind(i, j)})

func _kind(i: int, j: int) -> Kind:
	if i == C and j == C:
		return Kind.PARK
	if Vector2i(i, j) == Vector2i(0, 1):
		return Kind.HOSPITAL
	if Vector2i(i, j) == Vector2i(C + 1, N - 1):
		return Kind.POLICE
	if Vector2i(i, j) == Vector2i(C + 1, C - 1):
		return Kind.MALL
	if maxi(absi(i - C), absi(j - C)) <= 1:
		return Kind.DOWNTOWN
	if i == N - 1:
		return Kind.DOCKS
	if j == N - 1:
		return Kind.WATERFRONT
	return Kind.MIDTOWN if (i + j) % 2 == 1 else Kind.SUBURB

func block_at(i: int, j: int) -> Dictionary:
	return blocks[j * N + i]

func on_road(p: Vector3) -> bool:
	if p.x < west or p.x > east or p.z < north or p.z > south:
		return false
	for k in N + 1:
		if absf(p.x - xs[k]) < wx[k] / 2.0 or absf(p.z - zs[k]) < wz[k] / 2.0:
			return true
	return false

func height_at(p: Vector3) -> float:
	if p.z > south + PROMENADE:
		var down := (p.z - south - PROMENADE) / BEACH
		return lerpf(Town.CURB, SEA - 0.5, down) if down < 1.0 else SEA - 0.5 - (down - 1.0) * 6.0
	if p.x > east + QUAY:
		return SEA - 6.0
	if p.x < west - 3.0 or p.z < north - 3.0:
		return hill(p)
	return 0.0 if on_road(p) else Town.CURB

func hill(p: Vector3) -> float:
	var out := maxf(west - 3.0 - p.x, north - 3.0 - p.z)
	if out <= 0.0:
		return Town.CURB
	var rise := smoothstep(0.0, 150.0, out) * HILL_RISE
	var lumps := sin(p.x * 0.021 + 1.3) * sin(p.z * 0.017 + 0.4) * 6.0 + sin(p.x * 0.051 - p.z * 0.043) * 2.5
	return Town.CURB + rise + lumps * smoothstep(0.0, 40.0, out)

func is_water(p: Vector3) -> bool:
	return p.z > shore or p.x > quay

func crossings() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in N + 1:
		for j in N + 1:
			all.append({"at": Vector3(xs[i], 0, zs[j]), "wx": wx[i], "wz": wz[j], "i": i, "j": j})
	return all

func center() -> Vector3:
	var park := block_at(3, 3).rect as Rect2
	return Vector3(park.get_center().x, Town.CURB, park.get_center().y)

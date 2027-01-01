class_name Room
extends Node3D

const HIGH := 3.05
const WALL := 0.14
static var all: Array[Room] = []
static var game: Node3D
static var _looks := {}
var panes: Array[Pane] = []
var loose: Array[RigidBody3D] = []

static func shot_along(_from: Vector3, _to: Vector3) -> void:
	pass

static func blast_all(_at: Vector3) -> void:
	pass

static func _near(p: Vector3, from: Vector3, to: Vector3) -> float:
	var d := to - from
	var t := clampf((p - from).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(from + d * t)

static func plain(color: Color, rough := 0.6, metal := 0.0, _carried := false) -> StandardMaterial3D:
	var key := [color, rough, metal]
	if not _looks.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		_looks[key] = m
	return _looks[key]

static func glow(color: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	return m

func has(_p: Vector3) -> bool:
	return false

extends Node

var me := 1
var online: bool:
	get: return false
var hosting: bool:
	get: return false
var joined: bool:
	get: return false
var rules := {"map": "town", "people": 25, "weapons": range(16).map(func(_i: int) -> bool: return true), "friendly_fire": true, "police": true, "death": "respawn"}
var last_piece := 0
var players := {}
var cast := []

func score(_by: int, _what: String, _count := 1) -> void:
	pass

func show_everybody(_npc: Npc, _what: StringName, _args: Array) -> void:
	pass

func tell_shot(_npc: Npc, _hit: Dictionary, _dir: Vector3) -> void:
	pass

func drag(_npc: Npc, _bone: String, _to: Vector3) -> void:
	pass

func tell_weather(_rain: bool) -> void:
	pass

func ask_tase(_npc: Npc, _at: Vector3, _dir: Vector3) -> void:
	pass

func ask_ignite(_npc: Npc) -> void:
	pass

func tell_fired(_shot: Dictionary) -> void:
	pass

func tell_police(_what: StringName, _args: Array) -> void:
	pass

func bump(_npc: Npc) -> void:
	pass

func now() -> float:
	return Time.get_ticks_msec() / 1000.0

func know_half(_number: int, _half: Half) -> void:
	pass

func know_piece(_number: int, _piece: RigidBody3D) -> void:
	pass

static func put_place(b: StreamPeerBuffer, at: Vector3) -> void:
	b.put_float(at.x); b.put_float(at.y); b.put_float(at.z)

static func get_place(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())

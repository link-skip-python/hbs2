class_name Flat
extends RefCounted

var room: Room
var area: Rect2
var y := 0.0
var high := 3.0
var open := false
var stay := true
var people: Array = []
var spots: Array[Dictionary] = []
var hides: Array[Vector3] = []
var what := "home"

func has(p: Vector3) -> bool:
	return area.has_point(Vector2(p.x, p.z)) and p.y > y - 0.6 and p.y < y + high - 0.2

func free_spot(who: Npc, last: Dictionary) -> Dictionary:
	var free := spots.filter(func(s: Dictionary) -> bool:
		var by: Object = s.get("who")
		return not is_same(s, last) and (by == null or by == who or not is_instance_valid(by) or (by as Npc).home != self))
	if free.is_empty():
		return last
	if last.has("who") and last.who == who:
		last.who = null
	var s: Dictionary = free.pick_random()
	s.who = who
	return s

func farthest(from: Vector3) -> Vector3:
	var best := hides[0] if hides else Vector3(area.get_center().x, y, area.get_center().y)
	for h in hides:
		if h.distance_to(from) > best.distance_to(from):
			best = h
	return best

func empty() -> void:
	people.clear()
	for s in spots:
		s.who = null

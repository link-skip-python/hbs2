class_name Stash

static var all: Array[Stash] = []

var at := Vector3.ZERO
var says := "bin"
var full := false

static func put(place: Vector3, what: String) -> void:
	var one := Stash.new()
	one.at = place
	one.says = what
	all.append(one)

static func near(place: Vector3) -> Stash:
	var best: Stash = null
	var least := 1.9
	for one in all:
		var far := one.at.distance_to(place)
		if not one.full and far < least:
			least = far
			best = one
	return best

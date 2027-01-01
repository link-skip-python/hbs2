class_name Insides
extends Node3D

const NEAR := 24.0
const FAR := 60.0
const MOST := 4

static var here: Insides

var game: Node
var city: City
var loaded := {}
var _building := false
var _check := 0.0
var _people_check := 0.0
var _residents: Array[Npc] = []
var _waiting: Array[String] = []
var _dev_enter := ""
var _dev_step := 0
var _dev_at := Vector3.ZERO

func setup(p_game: Node, p_city: City) -> void:
	game = p_game
	city = p_city
	name = "Insides"
	here = self
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--enter="):
			_dev_enter = a.substr(8)
	for f in Inside.files():
		if ResourceLoader.load_threaded_request(f) == OK:
			_waiting.append(f)

func _exit_tree() -> void:
	if here == self:
		here = null

func _loaded_files() -> bool:
	for f in _waiting.duplicate():
		var st := ResourceLoader.load_threaded_get_status(f)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				ResourceLoader.load_threaded_get(f)
			_waiting.erase(f)
	return _waiting.is_empty()

static func _away(r: Rect2, p: Vector3) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz := maxf(maxf(r.position.y - p.z, 0.0), p.z - r.end.y)
	return Vector2(dx, dz).length()

func _me() -> Vector3:
	return game.player.global_position if game and game.get("player") else Vector3.ZERO

var _indoors := 0.0

func _process(delta: float) -> void:
	if not game or not game.get("ready_to_play"):
		return
	var inside_now := false
	var me0 := _me()
	for i: int in loaded:
		if (loaded[i] as Inside).has_inside(me0):
			inside_now = true
	_indoors = move_toward(_indoors, 1.0 if inside_now else 0.0, delta * 1.5)
	var look: Node = game.get("look")
	if look and look.get("env"):
		(look.env as Environment).ambient_light_sky_contribution = lerpf(1.0, 0.18, _indoors)
	_check -= delta
	_people_check -= delta
	if _check > 0.0:
		return
	_check = 0.3
	if _dev_enter != "":
		_dev()
	var me := _me()
	for i: int in loaded:
		var inside: Inside = loaded[i]
		inside.focus(me, _away(inside.footprint(), me) < 30.0)

	for i: int in loaded.keys():
		var inside: Inside = loaded[i]
		if _away(inside.footprint(), me) > FAR and not inside.has_inside(me) and not _someone_lies_in(inside):
			_unload(i)

	if not _building and _loaded_files():
		var best := -1
		var least := NEAR
		for i in city.buildings.size():
			if loaded.has(i):
				continue
			var d := _away(city.buildings[i].volumes[0].rect, me)
			if d < least:
				least = d
				best = i
		if best >= 0:
			if loaded.size() >= MOST:
				var far_i := -1
				var far_d := 0.0
				for i: int in loaded:
					var d := _away((loaded[i] as Inside).footprint(), me)
					if d > far_d and not (loaded[i] as Inside).has_inside(me) and not _someone_lies_in(loaded[i]):
						far_d = d
						far_i = i
				if far_i >= 0 and far_d > least + 10.0:
					_unload(far_i)
			if loaded.size() < MOST:
				_load(best)
	if _people_check <= 0.0:
		_people_check = 1.0
		_people(me)

func _load(i: int) -> void:
	var rec: Dictionary = city.buildings[i]
	var inside := Inside.new()
	add_child(inside)
	loaded[i] = inside
	city.set_open(i, true)
	_building = true
	var began := Time.get_ticks_msec()
	await inside.build(rec, func() -> void:
		for shape: CollisionShape3D in rec.shapes:
			if is_instance_valid(shape):
				shape.set_deferred("disabled", true))
	_building = false
	if "--insides" in OS.get_cmdline_user_args():
		var count := 0
		for s: Dictionary in inside.storeys:
			count += (s.flats as Array).size()
		print("INSIDE %s %d storeys %d flats at %s in %d ms (%d frames)" % [rec.kind, inside.storeys.size(), count, str(rec.door), Time.get_ticks_msec() - began, inside.storeys.size()])

func _unload(i: int) -> void:
	var inside: Inside = loaded[i]
	loaded.erase(i)
	for f: Flat in inside.flats:
		for who: Npc in f.people.duplicate():
			who.move_out(_street_spot())
			_residents.erase(who)
		f.empty()
	for shape: CollisionShape3D in city.buildings[i].shapes:
		if is_instance_valid(shape):
			shape.set_deferred("disabled", false)
	city.set_open(i, false)
	inside.queue_free()

func _someone_lies_in(inside: Inside) -> bool:
	for p: Npc in game.people:
		if p.visible and (p.state >= Npc.State.STUNNED or p.body.doll) and inside.has_inside(p.global_position):
			return true
	return false

func _street_spot() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var best: Vector3 = game.random_place()
	for i in 8:
		var p: Vector3 = game.random_place()
		if not (camera and camera.is_position_in_frustum(p + Vector3.UP)):
			return p
		best = p
	return best

func _people(me: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var wanted: Array[Flat] = []
	for i: int in loaded:
		var inside: Inside = loaded[i]
		var flats := inside.active_flats()
		flats.sort_custom(func(a: Flat, b: Flat) -> bool:
			return Vector2(a.area.get_center().x - me.x, a.area.get_center().y - me.z).length() < Vector2(b.area.get_center().x - me.x, b.area.get_center().y - me.z).length())
		wanted.append_array(flats)

	for who in _residents.duplicate():
		if not is_instance_valid(who):
			_residents.erase(who)
			continue
		if who.home == null or not wanted.has(who.home):
			if who.home and camera and camera.is_position_in_frustum(who.global_position + Vector3.UP) and who.global_position.distance_to(me) < 40.0:
				continue
			if who.state < Npc.State.FLEE:
				who.move_out(_street_spot())
			elif who.home:
				who.home.people.erase(who)
				who.home = null
			_residents.erase(who)
	var most := clampi(game.people.size() / 2, 3, 16)
	if _residents.size() >= most:
		return
	var free: Array = game.people.filter(func(p: Npc) -> bool:
		return p.visible and not p.pooled and p.home == null and p.riding == null and not p is Officer and not p.cleaner \
			and p.state in [Npc.State.WALK, Npc.State.IDLE] and p.health >= 100 and not p.wounded and p.body.doll == null \
			and p.global_position.distance_to(me) > 25.0 and not (camera and camera.is_position_in_frustum(p.global_position + Vector3.UP)))
	for f in wanted:
		if _residents.size() >= most or free.is_empty():
			break
		if not f.people.is_empty() or f.spots.is_empty():
			continue
		if camera and camera.is_position_in_frustum(Vector3(f.area.get_center().x, f.y + 1.0, f.area.get_center().y)) \
				and Vector2(f.area.get_center().x - me.x, f.area.get_center().y - me.z).length() < 12.0 and not f.has(me):
			continue
		var many := 1 if f.what in ["home", "office"] and randf() < 0.6 else 2
		if f.what == "store" or f.what == "shop":
			many = mini(2, f.spots.size())
		for n in mini(many, f.spots.size()):
			if free.is_empty():
				break
			var who: Npc = free.pop_back()
			who.move_in(f)
			_residents.append(who)

func _dev() -> void:
	var player: Node3D = game.player
	match _dev_step:
		0:
			var best := -1
			var least := INF
			for i in city.buildings.size():
				var rec: Dictionary = city.buildings[i]
				if rec.kind != _dev_enter or (rec.kind == "flats" and (rec.volumes as Array).size() > 1) != ("tower" in OS.get_cmdline_user_args()):
					continue
				var d := (rec.door as Vector3).distance_to(player.global_position)
				if d < least:
					least = d
					best = i
			if best < 0:
				_dev_enter = ""
				return
			var rec: Dictionary = city.buildings[best]
			var n: Vector3 = rec.front
			_dev_at = rec.door
			var out: Vector3 = rec.door + n * 4.0
			player.global_position = Vector3(out.x, Town.height_at(out), out.z)
			player.set("_yaw", atan2(n.x, n.z))
			print("DEV at the door of a %s (%d of %d buildings)" % [rec.kind, best, city.buildings.size()])
			_dev_step = 1
		_:
			var inside: Inside = null
			for i: int in loaded:
				if (loaded[i] as Inside).rec.door == _dev_at:
					inside = loaded[i]
			if inside == null or not inside.ready_to_enter:
				return
			_dev_step += 1
			if _dev_step == 4:
				var n: Vector3 = inside.rec.front
				var p: Vector3 = _dev_at - n * 2.5
				player.global_position = Vector3(p.x, Town.height_at(p), p.z)
				print("DEV inside, floor %.2f, storey %d of %d, %d flats" % [Town.height_at(p), inside.storey_at(player.global_position), inside.storeys.size(), inside.flats.size()])
			if _dev_step == 12:
				var res := 0
				for f in inside.flats:
					res += f.people.size()
				print("DEV residents in this building %d, walls box off: %s" % [res, str(inside.rec.shapes.map(func(s: CollisionShape3D) -> bool: return s.disabled))])

				if not inside._core.is_empty():
					var c: Dictionary = inside._core
					var line := "DEV stairs:"
					for t in [0.0, 0.25, 0.5, 0.75, 1.0]:
						var v: float = lerpf(c.v0, c.v1 - Inside.LANDING, t)
						var w := inside._w((c.u0 + c.uc) / 2.0, v, 0.0)
						w.y = inside.storeys[0].floor + 2.0 * t
						line += " %.2f" % inside.floor_at(w)
					print(line)
			var shot := ""
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--shot="):
					shot = a.substr(7).trim_suffix(".png")
			var n: Vector3 = inside.rec.front
			if _dev_step == 13 and shot != "":
				get_viewport().get_texture().get_image().save_png(shot + "_lobby.png")
				var f: Flat = null
				for k in inside.storeys.size():
					for g: Flat in inside.storeys[k].flats:
						if f == null and g.what == "home" and g.y < 1.0:
							f = g
				if f == null and not inside.flats.is_empty():
					f = inside.flats[0]
				if f:
					var c := Vector3(f.area.get_center().x, f.y, f.area.get_center().y)
					var corner: Vector3 = f.hides[0] if f.hides else c
					var d := (c - corner).normalized()
					player.global_position = corner
					player.set("_yaw", atan2(-d.x, -d.z))
					print("DEV in a %s, %d spots, %d people" % [f.what, f.spots.size(), f.people.size()])
			if _dev_step == 17 and shot != "":
				get_viewport().get_texture().get_image().save_png(shot + "_flat.png")
				if inside.storeys.size() > 1:
					var p: Vector3 = _dev_at - n * 3.0
					p.y = inside.storeys[1].floor
					player.global_position = p
					player.set("_yaw", atan2(n.x, n.z))
					print("DEV upstairs, floor %.2f (storey 1 at %.2f)" % [Town.height_at(p + Vector3.UP * 0.1), inside.storeys[1].floor])
			if _dev_step == 21 and shot != "":
				get_viewport().get_texture().get_image().save_png(shot + "_up.png")
				get_tree().quit()
			if _dev_step > 21 or (_dev_step > 12 and shot == ""):
				_dev_enter = ""

func floor_at(p: Vector3) -> float:
	for i: int in loaded:
		var inside: Inside = loaded[i]
		var r := inside.footprint()
		if p.x >= r.position.x - 0.05 and p.x <= r.end.x + 0.05 and p.z >= r.position.y - 0.05 and p.z <= r.end.y + 0.05:
			var f := inside.floor_at(p)
			if not is_nan(f):
				return f
	return NAN

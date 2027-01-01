extends Node3D

signal paused
signal died

var town: Town
var player: Player
var look: Look
var _crowd_at := -10000
var birds: Birds
var people: Array[Npc] = []
var traffic: Traffic
var _car_near: Car
var friends := {}
var wheel: Wheel
var me: Friend
var chat: Chat
var weather: Weather
var police: Police
var ready_to_play := false
var capture_mouse := true

var hud := CanvasLayer.new()

var _counter: Label
var _hint: Label
var _ammo: Label
var _fps: Label
var _dot: ColorRect
var _red := ShaderMaterial.new()
var _hurt: ColorRect
var _hit := 0.0
var daze := 0.0
var cam: BodyCam
var _weak := 0.0
var _heart: AudioStreamPlayer
var _beat := 0.0
var _help: Label
var _help_for := 0.0
var _news := ""
var _news_for := 0.0
var _state: Label
var _helping := 0.0
var _corpse := false
const RESIDENTS := 11
const BODIES := 10

var _tick := 2.0
var _loud_at := -1000.0
var _slow_until := 0
var slow_held := false
var _slow_again := 0
var _looked: Thing

func _ready() -> void:
	add_to_group("game")
	_dev_shot()
	town = Town.make(Net.rules.get("map", "town") if Net.online else Settings.map)
	look = Look.new()
	add_child(look)
	add_child(town)
	Room.game = null
	set_process(false)
	await town.build()
	add_child(Gore.new())
	add_child(Casings.new())
	var acoustics := Acoustics.new()
	add_child(acoustics)
	await acoustics.setup(self)
	Room.game = self
	_hud()

	var infos := Person.infos()
	player = Player.new()
	player.position = start_place(Net.players[Net.me].seat) if Net.online else town.start(0) + Vector3(2.4 if not town.inside else 0.0, 0, 0)
	add_child(player)
	player.setup(self, Person.info_of(Net.players[Net.me].head if Net.online else Settings.head))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--at="):
			var v := arg.substr(5).split_floats(",")
			player.global_position = Vector3(v[0], Town.height_at(Vector3(v[0], 0, v[1])) + 0.05, v[1])
			if v.size() > 2:
				player._yaw = deg_to_rad(v[2])
	acoustics.hear_with(player.camera)
	if Net.online:
		_bring_friends()
	else:
		me = Friend.new()
		me.position = player.position
		add_child(me)
		me.join_in(self, Net.me, {"seat": 0, "name": "You", "head": Settings.head, "clothes": Settings.clothes})
		player.friend = me

	player.weapon.fired.connect(_on_shot)
	wheel = Wheel.new()
	hud.add_child(wheel)
	wheel.setup(player.weapon)

	var map := get_world_3d().navigation_map
	while NavigationServer3D.map_get_iteration_id(map) == 0 or not town.ready_to_walk():
		await get_tree().physics_frame
	town.progress = 0.6
	var cast := Net.cast
	if not Net.online:
		var names := {"female": Npc.NAMES.female.duplicate(), "male": Npc.NAMES.male.duplicate()}
		cast = []
		infos.shuffle()

		var pools := {"female": [], "male": []}
		for info: Dictionary in infos:
			if info.name != Settings.head and not info.name in Npc.CLEANERS + Police.COPS + Police.MEDICS:
				pools[info.sex].append(info)
		var turn := "male" if randf() < 0.5 else "female"
		while cast.size() < town.crowd and (pools.female.size() + pools.male.size()) > 0:
			if pools[turn].is_empty():
				turn = "male" if turn == "female" else "female"
			var info: Dictionary = pools[turn].pop_back()
			cast.append([info.name, names[info.sex].pop_back()])
			turn = "male" if turn == "female" else "female"
		cast.append_array(Npc.on_call(names))
	police = Police.new()
	police.game = self
	add_child(police)
	for who: Array in cast:
		var special: int = who[2] if who.size() > 2 else 0
		var npc: Npc = Officer.new() if special <= -3 else Npc.new()
		if npc is Officer:
			(npc as Officer).medic = special == -4
		npc.net_id = people.size()
		npc.position = town.random_place()
		npc.rotation.y = randf() * TAU
		add_child(npc)
		var info := Person.info_of(who[0])
		if who.size() > 2:
			info.clothes = who[3]
		npc.setup(self, info, who[1])
		if npc is Officer:
			police.take(npc)
		elif special == -2:
			npc.cleaner = true
			npc.rest()
		elif who.size() > 2 and not town.inside:
			if int(who[2]) < 0:
				npc.rest()
			else:
				var ground := town.flats.filter(func(f: Flat) -> bool: return (f.room as Apartments).storey == 0)
				npc.move_in(ground[int(who[2]) % ground.size()])
		people.append(npc)
		if people.size() % 3 == 0:
			town.progress = lerpf(0.6, 0.95, float(people.size()) / cast.size())
			await get_tree().process_frame
	await Gore.here.warm_up(player.camera, people[0])
	town.stains()
	_make_friends()
	if Town.plan and not Net.online:
		traffic = Traffic.new()
		add_child(traffic)
		traffic.setup(self, Town.plan)
	if Town.plan and town.city and not Net.online:
		var insides := Insides.new()
		add_child(insides)
		insides.setup(self, town.city)
	if Town.kind == "town":
		weather = Weather.new()
		weather.look = look
		add_child(weather)
		birds = Birds.new()
		birds.game = self
		add_child(birds)
		var around := Ambience.new()
		around.game = self
		add_child(around)
	if not OS.get_cmdline_user_args():
		player.weapon.away = true
		player.weapon._gone = 1.0
		_as_last_time()
	for p in people:
		p.body.get_ready()
	await Gore.here.drain(func(left: float) -> void: town.progress = lerpf(0.95, 1.0, 1.0 - left))
	ready_to_play = true
	town.progress = 1.0
	_log_upscaling.call_deferred()
	set_process(true)
	if capture_mouse and not Engine.has_meta("dev"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _make_friends() -> void:
	var left := people.filter(func(p: Npc) -> bool: return not p.cleaner and not p.officer)
	while left.size() > 1:
		var one: Npc = left.pop_back()
		var same := left.filter(func(p: Npc) -> bool: return p.home == one.home and p.pooled == one.pooled)
		if same.is_empty():
			same = left.filter(func(p: Npc) -> bool: return not p.pooled)
		if same.is_empty():
			continue
		var other: Npc = same.pick_random()
		left.erase(other)
		one.mate = other
		other.mate = one

func armed() -> Array:
	if friends.is_empty():
		var gun := player.weapon
		if me.down():
			return []
		return [{"at": player.global_position, "dir": -player.camera.global_basis.z, "gun": not gun.away and not player.dragging, "aiming": player.aiming, "weapon": gun.current}]
	return friends.values().filter(func(f: Friend) -> bool: return not f.down()).map(func(f: Friend) -> Dictionary:
		return {"at": f.global_position, "dir": Vector3(-sin(f.yaw) * cos(f.pitch), sin(f.pitch), -cos(f.yaw) * cos(f.pitch)), "gun": not f.away and f.gesture == Friend.NOTHING, "aiming": f.aiming, "weapon": f.weapon})

func shoved(at: Vector3, dir: Vector3) -> void:
	if player.global_position.distance_to(at) < 0.6:
		player.knock(dir)

func punched(from: Vector3, power: int) -> void:
	if me == null or me.down():
		return
	var dir := player.global_position - from
	dir.y = 0.0
	if dir.length() > 0.01:
		player.knock(dir)
	player.flinch(1.5)
	daze = minf(1.0, daze + power / 14.0)
	me.health = maxi(me.health - power, 10)
	me._hurt_at = Time.get_ticks_msec() / 1000.0
	ouch()
	Gore.here.sound("sounds/kick.wav", player.global_position + Vector3(0, 1.4, 0), -4.0, randf_range(1.2, 1.5))

func phoned(who: Npc) -> void:
	if Zombies.on and not Net.online:
		return
	police.phoned(who)

func bitten(from: Vector3, power: int) -> void:
	if me == null or me.down():
		return
	var dir := player.global_position - from
	dir.y = 0.0
	if dir.length() > 0.01:
		player.knock(dir * 0.5)
	player.flinch(1.2)
	daze = minf(1.0, daze + power / 30.0)
	me.health -= power
	me._hurt_at = Time.get_ticks_msec() / 1000.0
	ouch()
	Gore.here.sound("sounds/kick.wav", player.global_position + Vector3(0, 1.4, 0), -6.0, randf_range(0.8, 1.0))
	if me.health <= 0:
		me.health = 0
		me.die(me.middle_of(), dir.normalized() * 20.0 + Vector3(0, 3, 0))

func remembers(at: Vector3) -> bool:
	return not town.inside and Memorial.all.size() < 6 and Town.height_at(at) == Town.CURB and maxf(absf(at.x), absf(at.z)) < Town.WALL - 0.5 \
		and not Memorial.all.any(func(m: Memorial) -> bool: return m.global_position.distance_to(at) < 4.0)

func quiet_for() -> float:
	return Time.get_ticks_msec() / 1000.0 - _loud_at

func _call_cleaners() -> void:
	if quiet_for() < 40.0 or Gore.here == null:
		return
	for p in people:
		if not p.cleaner or p.visible and p.state != Npc.State.DEAD:
			continue
		if p.stashed or p.state == Npc.State.DEAD:
			continue
		for i in 12:
			var place := random_place()
			if seen(place) or Blood.here.dirtiest(place, place.y, 60.0) == Vector3.INF:
				continue
			p.process_mode = Node.PROCESS_MODE_INHERIT
			p.pooled = false
			p._show("_anew", [place])
			p._show("_take_mop", [true])
			p._stroll()
			return

func special() -> void:
	var now := Time.get_ticks_msec()
	if not Settings.slow_motion or Net.online or not ready_to_play or now < _slow_again:
		return
	_slow_until = now + 950
	_slow_again = now + 3500

func _keep_time() -> void:
	if BulletCam.running:
		return
	var goal := 0.1 if slow_held else 0.2 if Time.get_ticks_msec() < _slow_until else 1.0
	if Engine.time_scale == goal:
		return
	var step := get_process_delta_time() / maxf(Engine.time_scale, 0.05)
	Engine.time_scale = move_toward(Engine.time_scale, goal, step * (9.0 if goal < 1.0 else 1.7))
	AudioServer.playback_speed_scale = lerpf(0.45, 1.0, clampf(inverse_lerp(0.1, 1.0, Engine.time_scale), 0.0, 1.0))

func toggle_slow() -> void:
	if Net.online:
		return
	slow_held = not slow_held
	tell("Slow motion" if slow_held else "Normal speed", 1.5)

func _as_last_time() -> void:
	if Settings.weapon in range(Weapon.COUNT) and player.weapon.allowed(Settings.weapon):
		player.weapon._rigs[player.weapon.current].visible = false
		player.weapon.current = Settings.weapon
		player.weapon._next = Settings.weapon
	if Settings.hints:
		_help_for = 0.0
	var hints := Hints.new()
	hints.game = self
	hud.add_child(hints)

func _exit_tree() -> void:
	if ready_to_play and not OS.get_cmdline_user_args():
		Settings.weapon = player.weapon.current
		Settings.save()
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0

func wash(at: Vector3, water: StandardMaterial3D) -> void:
	if player == null or player.global_position.distance_to(at) > 2.6 or player.weapon.blood < 0.02:
		return
	var red := minf(player.weapon.blood * 1.6, 1.0)
	var clear := water.albedo_color
	water.albedo_color = clear.lerp(Color(0.45, 0.02, 0.02, 0.85), red)
	var flow := create_tween()
	flow.tween_property(water, "albedo_color", clear, 4.5)
	var gun := player.weapon
	flow.parallel().tween_method(func(left: float) -> void: gun.bloody(left - gun.blood), gun.blood, 0.0, 3.6)

func _bring_friends() -> void:
	for id: int in Net.players:
		var friend := Friend.new()
		friend.position = start_place(Net.players[id].seat)
		add_child(friend)
		friend.join_in(self, id, Net.players[id])
		friends[id] = friend
	me = friends[Net.me]
	player.friend = me
	for which in Weapon.COUNT:
		if not player.weapon.allowed(player.weapon.current):
			player.weapon.select(which)
	chat = Chat.new()
	chat.player = player
	hud.add_child(chat)

func start_place(seat: int) -> Vector3:
	return town.start(seat)

func far_place() -> Vector3:
	var best := Vector3.ZERO
	var best_distance := -1.0
	for i in 8:
		var place := random_place()
		var distance := INF
		for friend: Friend in friends.values():
			distance = minf(distance, friend.middle_of().distance_to(place))
		if distance > best_distance:
			best = place
			best_distance = distance
	return best

func by_id(id: int) -> Npc:
	if id >= 0 and id < people.size():
		return people[id]
	for friend: Friend in friends.values():
		if friend.net_id == id:
			return friend
	return null

func everyone() -> Array[Npc]:
	var out := people.duplicate()
	if friends.is_empty():
		out.append(me)
	for friend: Friend in friends.values():
		out.append(friend)
	return out

func targets() -> Array[Npc]:
	if friends.is_empty() or not Net.rules.friendly_fire:
		return people
	return everyone().filter(func(p: Npc) -> bool: return not p is Friend or not (p as Friend).mine)

func nearest_player(to: Vector3) -> Vector3:
	var best := player.global_position
	for friend: Friend in friends.values():
		if friend.global_position.distance_to(to) < best.distance_to(to):
			best = friend.global_position
	return best

func seen(at: Vector3) -> bool:
	if friends.is_empty():
		var camera := get_viewport().get_camera_3d()
		return at.distance_to(camera.global_position) < 14.0 or camera.is_position_in_frustum(at)
	return friends.values().any(func(f: Friend) -> bool:
		var to := at - f.global_position
		return to.length() < 14.0 or to.normalized().dot(Vector3(-sin(f.yaw), 0, -cos(f.yaw))) > 0.4)

func ouch() -> void:
	_hit = minf(_hit + 0.5, 0.9)
	cam.glitch()
	player.flinch()

func _feel(delta: float) -> void:
	_hit = move_toward(_hit, 0.0, delta * 1.1)
	daze = move_toward(daze, 0.0, delta * 0.12)
	var goal := 1.0 if me.state == Npc.State.DEAD else clampf(1.0 - me.health / 100.0, 0.0, 1.0)
	_weak = lerpf(_weak, goal, 1.0 - exp(-3.0 * delta))
	_beat += delta * (1.1 + 0.9 * _weak)
	var lub := fmod(_beat, 1.0)
	_hurt.visible = _hit > 0.01 or _weak > 0.02
	if _hurt.visible:
		_red.set_shader_parameter("hit", _hit)
		_red.set_shader_parameter("weak", _weak)
		_red.set_shader_parameter("beat", exp(-lub * 7.0) + 0.6 * exp(-absf(lub - 0.28) * 14.0))
	if _weak > 0.35 and me.state != Npc.State.DEAD and lub < delta * 2.2 and not _heart.playing:
		_heart.volume_db = lerpf(-16.0, 2.0, clampf((_weak - 0.35) / 0.5, 0.0, 1.0))
		_heart.play()

func lost() -> void:
	player.weapon.trigger = false
	await get_tree().create_timer(3.4, true, false, true).timeout
	died.emit()

func tell(text: String, time := 5.0) -> void:
	_news = text
	_news_for = time

func show_help() -> void:
	_help_for = 1.0 if _help_for > 1.0 else 45.0

func _fallen() -> Friend:
	if not Net.online or Net.rules.death != "revive" or player.is_down():
		return null
	for friend: Friend in friends.values():
		if not friend.mine and friend.state == Npc.State.DEAD and friend.middle_of().distance_to(player.global_position) < 2.2:
			return friend
	return null

func _hud_together(delta: float) -> void:
	if me.state == Npc.State.DEAD:
		_state.text = {"respawn": "You died. You come back in a moment.", "revive": "You are down. A friend can help you up.\nClick to watch the others",
			"watch": "You died.\nClick to watch the others"}[Net.rules.death]
	elif me.health < 100:
		_hint.text = _hint.text if _hint.text else "Health %d" % me.health
	var fallen := _fallen()
	if fallen:
		var holding := Input.is_physical_key_pressed(KEY_E) and not player.busy
		_helping = _helping + delta if holding else 0.0
		_hint.text = "Hold E   Help %s up" % fallen.person_name + ("   %d%%" % int(_helping / 3.0 * 100.0) if holding else "")
		if _helping > 3.0:
			_helping = 0.0
			Net.revive(fallen)
	else:
		_helping = 0.0

func _process(delta: float) -> void:
	_keep_time()
	_feel(delta)
	_help_for = maxf(0.0, _help_for - delta)
	_help.modulate.a = 0.75 * minf(_help_for, 1.0)
	_news_for -= delta
	_state.text = _news if _news_for > 0.0 else ""
	if Blood.here.raining > 0.2 and player.weapon.blood > 0.0 and Engine.get_process_frames() % 30 == 0 and not town.inside and Town.height_at(player.global_position) < 0.2 and maxf(absf(player.global_position.x), absf(player.global_position.z)) < Town.WALL:
		player.weapon.bloody(-0.012)
	var near := _nearest()
	var thing := _thing()
	_hint.text = "E   " + thing.text() if thing else "E   Say hi to %s" % (near.person_name if near.met else "this person") if near else ""
	if not thing and not Net.online and Engine.get_process_frames() % 6 == 0:
		_car_near = Drive.near_car(player) if player.process_mode != Node.PROCESS_MODE_DISABLED else null
	if is_instance_valid(_car_near) and not thing and player.process_mode != Node.PROCESS_MODE_DISABLED:
		_hint.text = "E   Get in the car"
	elif player.process_mode == Node.PROCESS_MODE_DISABLED:
		_hint.text = "E   Get out     Space   Handbrake" if Engine.get_process_frames() % 600 < 200 else ""
	if player.dragging:
		var place := Stash.near(player.dragging.middle_of()) if is_instance_valid(player.dragging) and player.dragging.body.doll else null
		_hint.text = ("E   Hide the body in the %s     " % place.says if place else "") + "F   Let go"
	elif not thing and not near and Engine.get_process_frames() % 3 == 0:
		_corpse = not player.corpse().is_empty()
	if _corpse and not player.dragging and not thing and not near:
		_hint.text = "F   Drag the body"
	if Stream.viewers > 0:
		_hint.text = _hint.text.replace("Hold E", "Hold USE").replace("E   ", "USE   ").replace("F   ", "DRAG   ")
	_counter.text = "People met: %d / %d" % [people.filter(func(p: Npc) -> bool: return p.met).size(), people.filter(func(p: Npc) -> bool: return not p.officer).size()]
	var gun := player.weapon
	_ammo.visible = not gun.away
	if gun.current == Weapon.RIFLE:
		_ammo.text = ""
		_ammo.visible = false
	_ammo.text = Weapon.NAMES[gun.current] if gun.current in Weapon.BLADES or gun.current == Weapon.GRENADE else Weapon.NAMES[gun.current] + (" (silenced)" if gun.silenced else "") + "   " + ("Reloading" if gun.reloading > 0 and gun.current != Weapon.SHOTGUN
		else "Fuel %d%%" % gun.ammo[gun.current] if gun.current == Weapon.FLAMER else "%d / %s" % [gun.ammo[gun.current], str(gun.magazine(gun.current)) if Settings.endless else str(gun.spare[gun.current])])
	_fps.visible = Settings.show_fps
	if _fps.visible:
		_fps.text = "%d fps" % Engine.get_frames_per_second()
	_dot.visible = Settings.dot and (Settings.crosshair or gun.away or player.weapon.aim_amount() < 0.5 or player.weapon.current in [Weapon.RPG, Weapon.FLAMER, Weapon.GRENADE] or player.weapon.current in Weapon.BLADES)
	if not Net.online and me.state == Npc.State.DEAD:
		_state.text = "You died"
	if friends.has(Net.me) and Net.online:
		_hud_together(delta)
	if not Net.joined and ready_to_play and Engine.get_process_frames() % 12 == 0:
		_fill_houses()
	_tick -= delta
	if _tick < 0 and not Net.joined:
		_tick = 1.5
		_start_a_chat()
		_call_cleaners()
		for p in people:
			if p.home and p.home.open and raiding(p.home):
				p.raided()
			elif p.global_position.distance_to(nearest_player(p.global_position)) < 4.0 and not p.home:
				p.player_near()

func raided(flat: Flat) -> void:
	if Net.joined:
		return
	for who in flat.people:
		who.raided()

func _fill_houses() -> void:
	var players_: Array = friends.values() if friends else [player]
	for house in Apartments.houses:
		if house.upstairs.is_empty() or not players_.any(func(q: Node3D) -> bool: return house.has_inside(q.global_position)):
			continue
		if house.lived_in:
			continue
		house.lived_in = true
		var idle := people.filter(func(q: Npc) -> bool:
			return q.pooled and not q.cleaner and not q.officer and (q.home == null or not players_.any(func(r: Node3D) -> bool: return ((q.home.room as Apartments).house_of()).has_inside(r.global_position))))
		var places := []
		for up in house.upstairs:
			places.append_array(up.flats)
		places.shuffle()
		for i in mini(idle.size(), places.size()):
			if idle[i].home:
				(idle[i].home.room as Apartments).house_of().lived_in = false
			idle[i].wake(places[i])

func raiding(flat: Flat) -> bool:
	if friends.is_empty():
		return flat.has(player.global_position)
	return friends.values().any(func(f: Friend) -> bool: return not f.down() and flat.has(f.global_position))

func ground_height(p: Vector3) -> float:
	return Town.height_at(p)

func random_place() -> Vector3:
	return town.random_place()

func use() -> void:
	if player.dragging:
		var who := player.dragging
		if is_instance_valid(who) and who.body.doll and Stash.near(who.middle_of()):
			player.dragging = null
			Net.stash(who)
		return
	var thing := _thing()
	var ride := Drive.near_car(player) if not Net.online and not player.is_down() else null
	if ride and not thing:
		var drive := Drive.new()
		add_child(drive)
		drive.get_in(self, ride)
		return
	if thing:
		Net.use_thing(thing.number)
	else:
		greet_nearest()

func _thing() -> Thing:
	if player.is_down() or _fallen():
		return null
	if Engine.get_process_frames() % 4 == 0:
		_looked = Thing.looked_at(player.camera.global_position, -player.camera.global_basis.z)
	return _looked if is_instance_valid(_looked) else null

func greet_nearest() -> void:
	var near := _nearest()
	if near and not _fallen() and not player.is_down():
		Net.greet(near)

func _on_shot(from: Vector3, loudness: float) -> void:
	if birds:
		birds.scare(from, loudness)
	_loud_at = Time.get_ticks_msec() / 1000.0
	shot_heard(from, loudness)

func noticed(at: Vector3, reach: float, scary: float, by: Node = null) -> void:
	if Net.joined:
		return
	for p: Npc in people:
		if p != by and p.global_position.distance_to(at) < reach:
			p.noticed(at, scary)

func shot_heard(from: Vector3, loudness: float) -> void:
	SoundArrows.heard(from, Color(1.0, 0.25, 0.2))
	if Net.joined:
		return
	var near := people.filter(func(p: Npc) -> bool: return p.global_position.distance_to(from) < loudness)
	near.sort_custom(func(a: Npc, b: Npc) -> bool: return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	for i in near.size():
		(near[i] as Npc).hear(from, i * 0.012)
		if loudness <= 30.0 and i < 3 and randf() < 0.5:
			(near[i] as Npc)._react(0.8, (near[i] as Npc).speak.bind("silent_gun", 1.0))

func pause() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	paused.emit()

func explode(at: Vector3, normal: Vector3, by := 1) -> void:
	if Net.hosting:
		Net.tell_boom(at, normal)
	boom(at, normal)
	_on_shot(at, 80.0)
	var near := everyone()
	near.sort_custom(func(a: Npc, b: Npc) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for p: Npc in near:
		if not is_instance_valid(p) or p is Friend and Net.online and not Net.rules.friendly_fire:
			continue
		var close := p.global_position.distance_to(at) < 6.0
		p.blast(at, by)
		if close:
			await get_tree().process_frame

func run_over(push := Vector3(0, 60, 0)) -> void:
	player.shake(0.12)
	if not Net.joined:
		if not me.down():
			me.health = 0
			me.die(me.middle_of(), push)
		return
	Gore.here.splashed.emit(4)
	player.global_position = town.free_near(town.start(0)) * Vector3(1, 0, 1) + Vector3(0, Town.CURB, 0)

func boom(at: Vector3, normal: Vector3) -> void:
	Gore.here.explosion(at, normal)
	Room.blast_all(at)
	Car.blast_all(at)
	town.blast(at)
	if birds:
		birds.blast(at)
	for piece: Node in Gore.here.get_children():
		if piece is RigidBody3D and piece.global_position.distance_to(at) < 6.0:
			piece.apply_central_impulse(((piece.global_position - at).normalized() + Vector3.UP * 0.6) * piece.mass * 7.0)
	if player.global_position.distance_to(at) < 5.0:
		Gore.here.splashed.emit(5)
	player.shake(0.09 / (1.0 + player.global_position.distance_to(at) * 0.12))
	player.weapon._ears.blast(player.global_position.distance_to(at))
	SoundArrows.heard(at, Color(1.0, 0.6, 0.15))
	daze = maxf(daze, clampf(1.2 - player.global_position.distance_to(at) / 14.0, 0.0, 1.0))
	await get_tree().create_timer(Npc.SEES, false, true).timeout
	var now := Time.get_ticks_msec()
	if now - _crowd_at > 6000:
		_crowd_at = now
		Gore.here.sound("sounds/crowd.mp3", at, -4.0, 1.0, &"Screams")

func _nearest() -> Npc:
	var best: Npc = null
	var best_distance := 3.2
	for p in people:
		var to := p.global_position + Vector3(0, 1.4, 0) - player.camera.global_position
		var ahead := to.normalized().dot(-player.camera.global_basis.z)
		var d := to.length() + (1.0 - ahead) * 4.0
		if ahead > 0.7 and d < best_distance and p.state < Npc.State.GREET and (not p.home or p.home.open):
			best = p
			best_distance = d
	return best

func _start_a_chat() -> void:
	if people.filter(func(p: Npc) -> bool: return p.partner != null).size() > people.size() / 3:
		return
	var map := get_world_3d().navigation_map
	var free := people.filter(func(p: Npc) -> bool: return p.can_chat())
	for i in free.size():
		var a: Npc = free[i]
		for j in range(i + 1, free.size()):
			var b: Npc = free[j]
			if a.home != b.home:
				continue
			var gap := b.global_position - a.global_position
			gap.y = 0
			if gap.length_squared() > 36.0:
				continue
			var mid := (a.global_position + b.global_position) / 2
			if gap.length() > 6.0 or gap.length() < 0.5 or Town.height_at(mid) == 0.0:
				continue
			var side := gap.normalized() * 0.6
			var pa := NavigationServer3D.map_get_closest_point(map, mid - side)
			var pb := NavigationServer3D.map_get_closest_point(map, mid + side)
			var crowded := people.any(func(p: Npc) -> bool:
				return p != a and p != b and p.global_position.distance_to(mid) < 2.0)
			if crowded or pa.distance_to(pb) < 1.0 or pa.distance_to(pb) > 1.6:
				continue
			a.meet(b, pa)
			b.meet(a, pb)
			return

func _hud() -> void:
	var layer := hud
	add_child(layer)
	add_child(Song.new())
	cam = BodyCam.new()
	cam.game = self
	add_child(cam)
	_counter = _text(layer, Control.PRESET_TOP_LEFT, 26)
	_counter.visible = false
	_fps = _text(layer, Control.PRESET_TOP_RIGHT, 24)
	_hint = _text(layer, Control.PRESET_CENTER_BOTTOM, 28)
	_hint.position.y -= 60
	var help := _text(layer, Control.PRESET_BOTTOM_LEFT, 18)
	_help = help
	var together := "T chat   H hands up   G dance   " if Net.online else ""
	help.text = "WASD walk   Shift run   C crouch   Space jump or climb over   E use   F drag a body   L torch   " + together + "Esc menu   F1 this help\n1 AK   2 pistol   3 RPG   4 handgun   5 shotgun   6 minigun   7 fists   8 sniper   M slow motion   Q empty hands   R reload   N fire selector   Y check magazine   U check chamber   Right mouse aim"
	help.modulate.a = 0.75
	_ammo = _text(layer, Control.PRESET_BOTTOM_RIGHT, 34)
	_ammo.position.y -= 34
	_red.shader = preload("res://look/hurt.gdshader")
	_hurt = ColorRect.new()
	_hurt.material = _red
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt.visible = false
	layer.add_child(_hurt)
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heart = AudioStreamPlayer.new()
	_heart.stream = load("res://sounds/heart.wav")
	add_child(_heart)
	var drops := ScreenBlood.new()
	layer.add_child(drops)
	layer.add_child(SoundArrows.new())
	var screen := ScreenLook.new()
	screen.game = self
	add_child(screen)
	var hair := HairLook.new()
	hair.game = self
	add_child(hair)
	Gore.here.splashed.connect(drops.splash)
	_state = _text(layer, Control.PRESET_CENTER_BOTTOM, 30)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.position.y -= 110
	_dot = ColorRect.new()
	_dot.color = Color(1, 1, 1, 0.85)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.custom_minimum_size = Vector2(5, 5)
	layer.add_child(_dot)
	_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

func _text(layer: CanvasLayer, preset: Control.LayoutPreset, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 24)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_BOTTOM_RIGHT, Control.PRESET_TOP_RIGHT] else Control.GROW_DIRECTION_END
	label.grow_vertical = Control.GROW_DIRECTION_END if preset in [Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT] else Control.GROW_DIRECTION_BEGIN
	return label

func _dev_shot() -> void:
	var path := ""
	var wait := 12.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
		elif a.begins_with("--wait="):
			wait = a.substr(7).to_float()
	if "--lab" in OS.get_cmdline_user_args():
		Engine.set_meta("lab", true)
	if "--noinner" in OS.get_cmdline_user_args():
		Settings.real_insides = false
	if path == "":
		return
	Engine.set_meta("dev", true)
	if "--gore" in OS.get_cmdline_user_args():
		_dev_gore.call_deferred()
	if "--bleed" in OS.get_cmdline_user_args():
		_dev_bleed.call_deferred(path.trim_suffix(".png"))
	if "--xray" in OS.get_cmdline_user_args():
		_dev_xray.call_deferred(path.trim_suffix(".png"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gun="):
			_dev_gun.call_deferred(a.substr(6).to_int(), "--aim" in OS.get_cmdline_user_args())
	for i in int(wait):
		await get_tree().create_timer(1.0).timeout
		print("t=", i + 1, "s fps ", Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path, "  fps ", Engine.get_frames_per_second())
	if "--cull" in OS.get_cmdline_user_args():
		var stats := func(tag: String) -> void:
			print("CULL %s objects %d draws %d fps %d" % [tag, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Engine.get_frames_per_second()])
		stats.call("on")
		var all := get_tree().root.find_children("*", "OccluderInstance3D", true, false)
		print("CULL occluders ", all.size())
		for o: OccluderInstance3D in all:
			o.visible = false
		await get_tree().create_timer(2.0).timeout
		stats.call("off")
	get_tree().quit()

func _dev_gore() -> void:
	await get_tree().create_timer(5.0).timeout
	var cam := player.camera
	var ahead := -cam.global_basis.z
	ahead.y = 0
	ahead = ahead.normalized()
	var who: Npc = people[0]
	for p: Npc in people:
		if Inner.has_volume(p.body.avatar):
			who = p
			break
	print("GORE TEST on ", who.body.avatar, " volume: ", Inner.has_volume(who.body.avatar))
	who.global_position = player.global_position + ahead * 2.6
	who.force_update_transform()
	who.die(who.global_position + Vector3.UP, ahead * 2.0)
	await get_tree().create_timer(2.5).timeout
	var limbs := []
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var which: Array = [only] if only else ["neck", ["upper_arm_L", "forearm_L"].pick_random(), ["upper_arm_R", "forearm_R"].pick_random(), ["thigh_L", "shin_L"].pick_random(), ["thigh_R", "shin_R"].pick_random()]
	for bone: String in which:
		var l := who._plan_limb(bone, who.middle_of() + Vector3.UP)
		l[1] *= 0.15
		limbs.append(l)
	who._torn({"center": who.middle_of() + Vector3.UP, "middle": who.middle_of(), "distance": 3.0, "limbs": limbs, "broken": [], "shot": true})
	var eye := Camera3D.new()
	add_child(eye)
	var mid := who.middle_of()
	eye.global_position = mid + Vector3(0.55, 0.75, 0.55)
	eye.look_at(mid + Vector3(0, -0.2, 0))
	eye.fov = 55
	eye.make_current()
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7).trim_suffix(".png")
	await get_tree().create_timer(3.0).timeout
	var sk := who.body.skeleton
	if "--bare" in OS.get_cmdline_user_args():
		who.body.mesh.visible = false
		for piece in get_tree().root.find_children("*", "RigidBody3D", true, false):
			for v in piece.get_children():
				if v is MeshInstance3D and not v is Inner:
					v.visible = false
	var i := 0
	for bone: String in ["neck", "upper_arm_L", "forearm_L", "thigh_L", "shin_L", "upper_arm_R", "thigh_R"]:
		if not who.body.cut.values().has(bone):
			continue
		var bi := sk.find_bone(bone)
		var place := sk.global_transform * sk.get_bone_global_pose(bi) * sk.get_bone_global_rest(bi).affine_inverse()
		var plane_i := who.body.inner.plane_bones.find(bi) if who.body.inner else -1
		if plane_i >= 0:
			place = who.body.inner.plane_to_world(plane_i)
		else:
			for att in sk.get_children():
				if att is BoneAttachment3D and (att as BoneAttachment3D).bone_name == bone:
					place = (att as Node3D).global_transform * sk.get_bone_global_rest(bi).affine_inverse()
		var plane: Array = who.body.cut_plane(bone)
		var end: Vector3 = place * (plane[0] as Vector3)
		var away: Vector3 = (place.basis * (plane[1] as Vector3)).normalized()
		away = Vector3(away.x, maxf(away.y, 0.0), away.z).normalized().lerp(Vector3.UP, 0.35).normalized()
		for side in 2:
			var aside := away.cross(Vector3.UP).normalized() * (0.06 if side == 0 else -0.06)
			eye.global_position = end + away * 0.3 + aside
			eye.look_at(end, Vector3.UP if absf(away.y) < 0.95 else Vector3.FORWARD)
			eye.fov = 40
			await get_tree().create_timer(1.2).timeout
			get_viewport().get_texture().get_image().save_png("%s_c%d.png" % [path, i])
			i += 1
	for piece in get_tree().root.find_children("*", "RigidBody3D", true, false):
		if not piece.has_meta("cut_end") or i > 9:
			continue
		var c: Vector3 = (piece as Node3D).global_position
		var out := Vector3.UP
		var inn := piece.find_children("*", "Inner", true, false)
		if not inn:
			var end: Array = piece.get_meta("cut_end")
			var holder: Node3D = end[0]
			c = holder.global_transform * (end[1] as Vector3)
			out = (holder.global_basis * (end[2] as Vector3)).normalized()
		if true:
			if inn:
				var inner: Inner = inn[0]
				var b := inner.plane_bones[6]
				var place := inner.global_transform * inner.frozen[b]
				var keep: Vector4 = (inner.material_override as ShaderMaterial).get_shader_parameter("keep")
				var middle := inner._centers[6]
				c = place * Vector3(middle.x, middle.y, middle.z)
				out = -(place.basis * Vector3(keep.x, keep.y, keep.z)).normalized()

			var body3d := piece as RigidBody3D
			body3d.freeze = true
			var want := Vector3(out.x, 0.0, out.z).normalized().lerp(Vector3.UP, 0.45).normalized()
			if out.cross(want).length() > 1e-4:
				var turn := Basis(out.cross(want).normalized(), out.signed_angle_to(want, out.cross(want).normalized()))
				var t := body3d.global_transform
				body3d.global_transform = Transform3D(turn * t.basis, c + turn * (t.origin - c) + Vector3.UP * 0.4)
			c += Vector3.UP * 0.4
			out = want
		for side in 2:
			var aside := out.cross(Vector3.UP).normalized() * (0.08 if side == 0 else -0.08)
			eye.global_position = c + out * 0.28 + aside + Vector3.UP * 0.05
			eye.look_at(c, Vector3.UP if absf(out.y) < 0.95 else Vector3.FORWARD)
			eye.fov = 45
			await get_tree().create_timer(1.2).timeout
			get_viewport().get_texture().get_image().save_png("%s_c%d.png" % [path, i])
			i += 1

func _dev_xray(path: String) -> void:
	await get_tree().create_timer(4.0).timeout
	var cam := player.camera
	var ahead := -cam.global_basis.z
	ahead.y = 0
	ahead = ahead.normalized()
	var who: Npc = people[0]
	who.global_position = player.global_position + ahead * 2.0
	who.look_at(player.global_position, Vector3.UP, true)
	who.force_update_transform()
	if "--dead" in OS.get_cmdline_user_args():
		who.die(who.global_position + Vector3.UP, ahead * 1.0)
		await get_tree().create_timer(2.5).timeout
	who.body.open_up()
	await get_tree().create_timer(1.5).timeout
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 40
	eye.make_current()
	var mid := who.body.skeleton.global_transform * who.body.skeleton.get_bone_global_pose(who.body.skeleton.find_bone("chest")).origin
	for i in 4:
		var hidden := i % 2 == 1
		who.body.mesh.visible = not hidden
		var turn := ahead.rotated(Vector3.UP, [0.0, 0.0, PI / 2, PI / 2][i])
		eye.global_position = mid - turn * 2.4 + Vector3.UP * 0.1
		eye.look_at(mid - Vector3.UP * 0.25)
		await get_tree().create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png("%s_x%d.png" % [path, i])

func _dev_bleed(path: String) -> void:
	await get_tree().create_timer(4.0).timeout
	var cam := player.camera
	var ahead := -cam.global_basis.z
	ahead.y = 0
	ahead = ahead.normalized()
	var who: Npc = people[0]
	who.global_position = player.global_position + ahead * 1.6
	who.look_at(player.global_position, Vector3.UP, true)
	who.force_update_transform()
	await get_tree().create_timer(0.3).timeout
	var gun := player.weapon
	var sk := who.body.skeleton
	var eye := Camera3D.new()
	add_child(eye)
	var neck := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("neck")).origin
	var side := ahead.cross(Vector3.UP)
	eye.global_position = neck - ahead * 1.1 + side * 0.55 - Vector3.UP * 0.25
	eye.look_at(neck - Vector3.UP * 0.35)
	eye.fov = 50
	eye.make_current()
	var walls := []
	var targets: Array = ["neck", "chest", "thigh_L"]
	if "--many" in OS.get_cmdline_user_args():
		targets = []
		for k in 70:
			targets.append(["chest", "spine", "neck", "upper_arm_L", "chest"].pick_random())
	for bone: String in targets:
		var at := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone))
		var to := at.origin + at.basis.y * (0.04 if bone == "neck" else 0.12)
		if targets.size() > 3:
			to += Vector3(randfn(0, 0.05), randfn(0, 0.05), randfn(0, 0.05))
		var from := cam.global_position
		var dir := (to - from).normalized()
		gun._meets(gun._people_along(from, dir, 10.0), dir, Weapon.BULLET[Weapon.RIFLE], 0.0)
		var wall: Dictionary = gun._wall(from, dir, 60.0)
		if wall:
			walls.append(wall)
			pass
			gun._impact(wall.position, wall.normal, true, wall.collider)
			Blood.here.mist(wall.position, wall.normal, dir, randf_range(0.3, 0.6) * 0.5, 0.6)
		await get_tree().create_timer(0.12 if targets.size() <= 3 else 0.03).timeout
	print("BLEED who at ", who.global_position, " neck ", neck, " eye ", eye.global_position)
	for i in 8:
		await get_tree().create_timer(0.35).timeout
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path, i])
	if walls:
		eye.global_position = walls[0].position + walls[0].normal * 1.3 + Vector3.UP * 0.2
		eye.look_at(walls[0].position)
		await get_tree().create_timer(0.3).timeout
		get_viewport().get_texture().get_image().save_png("%s_wall.png" % path)

	var k := 0
	for bone: String in ["neck", "chest"]:
		var c: Vector3 = who.body.doll.get_node(bone).global_position if who.body.doll and who.body.doll.has_node(bone) else who.middle_of()
		for off: Vector3 in [Vector3(0.0, 0.5, 0.05), Vector3(0.32, 0.3, 0.1), Vector3(-0.32, 0.3, -0.1)]:
			eye.global_position = c + off
			eye.look_at(c, Vector3.FORWARD if off.x == 0.0 else Vector3.UP)
			eye.fov = 45
			await get_tree().create_timer(0.3).timeout
			get_viewport().get_texture().get_image().save_png("%s_close%d.png" % [path, k])
			k += 1
	get_tree().quit()

const CUTS_NEXT := {"neck": "head", "upper_arm_L": "forearm_L", "forearm_L": "hand_L", "thigh_L": "shin_L", "shin_L": "foot_L", "upper_arm_R": "forearm_R", "thigh_R": "shin_R"}

func _dev_gun(which: int, aim: bool) -> void:
	await get_tree().create_timer(2.0).timeout
	if which != player.weapon.current or player.weapon.away:
		player.weapon.select(which)
	if "--bloody" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.0).timeout
		player.weapon.bloody(1.0)
	if aim:
		await get_tree().create_timer(1.5).timeout
		player.aiming = true
	if "--stab" in OS.get_cmdline_user_args():
		var base := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				base = a.substr(7).trim_suffix(".png")
		var cam := player.camera
		var ahead := -cam.global_basis.z
		ahead.y = 0
		ahead = ahead.normalized()
		var who: Npc = people[0]
		who.global_position = player.global_position + ahead * 0.85
		who.look_at(player.global_position, Vector3.UP)
		who.rotate_y(PI)
		who.force_update_transform()
		who.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png("%s_k0.png" % base)
		player.weapon.shoot()
		for i in 3:
			await get_tree().create_timer(0.15).timeout
			get_viewport().get_texture().get_image().save_png("%s_k%d.png" % [base, i + 1])
		print("STAB knife in: ", is_instance_valid(player.weapon.knife_in), " at ", player.weapon.knife_in.global_position if is_instance_valid(player.weapon.knife_in) else Vector3.ZERO)
		await get_tree().create_timer(0.5).timeout
		player.weapon._wait = 0.0
		player.weapon.shoot()
		for i in 3:
			await get_tree().create_timer(0.25).timeout
			get_viewport().get_texture().get_image().save_png("%s_p%d.png" % [base, i])
		print("PULL knife in: ", is_instance_valid(player.weapon.knife_in))
		get_tree().quit()
		return
	if "--smoke" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.5).timeout
		var base := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				base = a.substr(7).trim_suffix(".png")
		for i in 5:
			player.weapon.shoot()
			await get_tree().create_timer(0.25).timeout
		for t: float in [0.6, 0.8, 1.0]:
			await get_tree().create_timer(t).timeout
			get_viewport().get_texture().get_image().save_png("%s_s%d.png" % [base, int(t * 10)])
		get_tree().quit()
		return
	if "--headshot" in OS.get_cmdline_user_args():
		while not ready_to_play:
			await get_tree().process_frame
		var base := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				base = a.substr(7).trim_suffix(".png")
		Settings.bullet_cam = 0
		await get_tree().create_timer(2.5).timeout
		if player.weapon.current != Weapon.SHOTGUN:
			player.weapon.select(Weapon.SHOTGUN)
		await get_tree().create_timer(1.5).timeout
		var ahead := -player.camera.global_basis.z
		ahead.y = 0
		ahead = ahead.normalized()
		var who: Npc = people[0]
		who.global_position = player.global_position + ahead * 3.0
		who.look_at(player.global_position, Vector3.UP)
		who.rotate_y(PI)
		who.rotate_y(PI if "--face" in OS.get_cmdline_user_args() else 0.0)
		who.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().create_timer(1.0).timeout
		var skel := who.body.skeleton
		var head_at := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("head")).origin + Vector3.UP * 0.09
		player.look_toward(head_at)
		await get_tree().create_timer(0.5).timeout
		player.weapon.shoot()
		for i in 4:
			await get_tree().create_timer(0.4).timeout
			get_viewport().get_texture().get_image().save_png("%s_h%d.png" % [base, i])
		print("HEADSHOT dead ", who.state == Npc.State.DEAD)
		get_tree().quit()
		return
	if "--bulletcam" in OS.get_cmdline_user_args():
		while not ready_to_play:
			await get_tree().process_frame
		var base := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				base = a.substr(7).trim_suffix(".png")
		Settings.bullet_cam = 3
		if "--plain" in OS.get_cmdline_user_args():
			Settings.upscaling = 0
			Settings.changed.emit()
		var ahead := -player.camera.global_basis.z
		ahead.y = 0
		ahead = ahead.normalized()
		var who: Npc = people[0]
		who.global_position = player.global_position + ahead * 6.0
		who.look_at(player.global_position, Vector3.UP)
		who.rotate_y(PI)
		who.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().create_timer(1.0).timeout
		player.look_toward(who.middle_of() + Vector3.UP * 0.3)
		await get_tree().create_timer(0.5).timeout
		player.weapon.shoot()
		print("BULLETCAM running ", BulletCam.running != null)
		var began := Time.get_ticks_msec()
		var n := 0
		while n < 10:
			await get_tree().process_frame
			if Time.get_ticks_msec() - began > n * 260:
				get_viewport().get_texture().get_image().save_png("%s_b%d.png" % [base, n])
				n += 1
		print("BULLETCAM after ", BulletCam.running != null, " scale ", Engine.time_scale, " dead ", who.state == Npc.State.DEAD)
		get_tree().quit()
		return
	if "--throw" in OS.get_cmdline_user_args():
		while not ready_to_play:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		var base := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				base = a.substr(7).trim_suffix(".png")
		get_viewport().get_texture().get_image().save_png("%s_g0.png" % base)
		player.weapon.shoot()
		for i in 8:
			await get_tree().create_timer(0.1).timeout
			get_viewport().get_texture().get_image().save_png("%s_g%d.png" % [base, i + 1])
		await get_tree().create_timer(4.0).timeout
		get_viewport().get_texture().get_image().save_png("%s_g9.png" % base)
		print("THROW ammo ", player.weapon.ammo[Weapon.GRENADE])
		get_tree().quit()
		return
	if "--fire" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.5).timeout
		var base := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				base = a.substr(7).trim_suffix(".png")
		player.weapon.shoot()
		for i in 6:
			await get_tree().create_timer(0.05).timeout
			get_viewport().get_texture().get_image().save_png("%s_f%d.png" % [base, i])
		get_tree().quit()
		return
	var act := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--act="):
			act = a.substr(6)
	if "--reload" in OS.get_cmdline_user_args() or act != "":
		await get_tree().create_timer(1.5).timeout
		var gun := player.weapon
		if act == "":
			gun.ammo[which] = 0
			gun.reload()
		else:
			gun.ammo[which] = 7
			gun.ak_do(act)
			gun.reloading = AkHands.ACTION_LEN[act]
			get_tree().create_timer(0.01).timeout.connect(func() -> void: gun.reloading = 0.0)
		var path := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				path = a.substr(7).trim_suffix(".png")
		var steps := 10
		for i in steps:
			await get_tree().create_timer(gun.reloading / float(steps - i) if i > 0 else 0.05).timeout
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path, i])
		get_tree().quit()

func _log_upscaling() -> void:
	await get_tree().create_timer(3.0).timeout
	var view := get_viewport()
	print("UPSCALING setting %d, Godot mode %d scale %.2f, window %s" % [Settings.upscaling, view.scaling_3d_mode, view.scaling_3d_scale, str(view.get_visible_rect().size)])
	if Engine.has_singleton("LatencyUpscaling"):
		var nv := Engine.get_singleton("LatencyUpscaling")
		print("UPSCALING dlss %s, render %s of %s, preset %d, quality %d, fg %s, reflex %s" % [nv.get_dlss_status(), str(nv.get_render_size()), str(nv.get_target_size()),
			nv.get_dlss_preset(), nv.get_dlss_quality(), nv.get_frame_generation_status(), nv.get_reflex_status()])

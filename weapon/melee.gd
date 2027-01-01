class_name Melee
extends RefCounted

const REACH := {Weapon.KNIFE: 1.6, Weapon.BAT: 2.0, Weapon.SPIKED: 2.0, Weapon.AXE: 1.9, Weapon.SAW: 1.6}
const TIME := {Weapon.KNIFE: 0.42, Weapon.BAT: 0.62, Weapon.SPIKED: 0.64, Weapon.AXE: 0.80, Weapon.GRENADE: 0.65}
const MEETS := {Weapon.KNIFE: 0.40, Weapon.BAT: 0.46, Weapon.SPIKED: 0.46, Weapon.AXE: 0.50, Weapon.GRENADE: 0.48}

var weapon: Weapon
var _rest: Array[Transform3D] = []
var _fists := Node3D.new()
var _arms: Array = []
var _punch := -1.0
var _side := 0
var _hit_yet := false
var _which := -1
var _time := -1.0
var _met := true
var _quiet := false
var _throws := false
var _out := 1.0
var _revs := 0.0
var _ticks := 0
var _told := 0.0
var _bites := 0.0
var _gone_for := 0.0
var _fps_hit := -1.0
var _pull := -1.0
var _pulling := false

func setup(p_weapon: Weapon) -> void:
	weapon = p_weapon
	_fists.visible = false
	var arms: Node3D = load("res://weapon/arms.glb").instantiate()
	_fists.add_child(arms)
	_arms = [arms.find_child("ArmR", true, false), arms.find_child("ArmL", true, false)]
	for m: MeshInstance3D in _fists.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 4
	weapon._rigs[Weapon.PISTOL].get_parent().add_child(_fists)
	for gun in weapon._guns:
		_rest.append(gun.transform)

static func in_the_fist(which: int) -> Basis:
	var a := 0.72 if which == Weapon.KNIFE else 0.93
	var up := Vector3(0, a, -sqrt(1.0 - a * a))
	var edge := Vector3(0, up.z, -a)
	if which == Weapon.KNIFE:
		edge = -edge
	return Basis(up, edge, up.cross(edge))

func taken(which: int) -> void:
	_time = -1.0
	_fps_hit = -1.0
	_met = true
	_throws = false
	_gone_for = 0.0
	if which == Weapon.KNIFE:
		_out = 0.0
		weapon._sounds.flick.play()
	elif which == Weapon.SAW:
		weapon._sounds.saw_start.play()

func strike(which: int) -> void:
	if which == Weapon.KNIFE and weapon.views.has(which) and is_instance_valid(weapon.knife_in):
		_reach_for_knife()
		return
	if weapon.views.has(which):
		if which == Weapon.GRENADE:
			weapon._sounds.pin.play()
		var t: Array = weapon.views[which].strike()
		_fps_hit = t[0]
		_which = which
		return
	if which == Weapon.SAW:
		_saw()
		return
	if _gone_for > 0.0:
		return
	_which = which
	_time = 0.0
	_met = false
	_throws = which == Weapon.GRENADE
	_quiet = false
	if which == Weapon.KNIFE:
		var them := _first(REACH[which])
		_quiet = them.size() > 0 and them[0].off_guard(-weapon.player.camera.global_basis.z)
	if which == Weapon.GRENADE:
		weapon._sounds.pin.play()

func throw_knife() -> void:
	if weapon._wait > 0.0 or _gone_for > 0.0 or _time >= 0.0 or weapon.away or weapon._switch > 0.0 or weapon.player.is_down():
		return
	weapon._wait = 0.5
	_which = Weapon.KNIFE
	_time = 0.0
	_met = false
	_throws = true
	_quiet = false

func _first(reach: float) -> Array:
	var cam := weapon.player.camera
	var from := cam.global_position
	for off: Vector2 in [Vector2.ZERO, Vector2(0, -0.08), Vector2(0.07, 0), Vector2(-0.07, 0), Vector2(0, 0.08), Vector2(0.15, -0.05), Vector2(-0.15, -0.05), Vector2(0, -0.2)]:
		var dir := (-cam.global_basis.z + cam.global_basis.x * off.x + cam.global_basis.y * off.y).normalized()
		var wall := weapon._wall(from, dir, reach)
		var hurt := weapon._exactly_along(from, dir, from.distance_to(wall.position) if wall else reach, 0.0)
		if hurt:
			return [hurt[0][0], hurt[0][1][0], dir]
	return []

func punch() -> void:
	if _punch >= 0.0 and _punch < 0.30 or weapon._gone < 1.0 or weapon.player.is_down():
		return
	_punch = 0.0
	_hit_yet = false
	_side = 1 - _side

func _box(delta: float) -> void:
	_fists.visible = _punch >= 0.0 and weapon.away
	if _punch < 0.0:
		return
	_punch += delta
	var t := _punch / 0.46
	_fists.basis = weapon.basis.inverse()
	_fists.position = _fists.basis * -weapon.position
	for side in 2:
		var out := _key(t, [[0.0, 0.0], [0.30, 1.0], [0.42, 0.9], [0.85, 0.0]]) if side == _side else 0.0
		var up := smoothstep(0.0, 0.12, t) - smoothstep(0.8, 1.0, t)
		var sign_ := 1.0 if side == 0 else -1.0
		var at := Vector3(sign_ * lerpf(0.17, 0.02, out), lerpf(-0.42, lerpf(-0.22, -0.10, out), up), lerpf(-0.36, -0.66, out))
		var shoulder := Vector3(sign_ * 0.24, -0.38, 0.22)
		var was := (HANDS[side] - ELBOWS[side]).normalized()
		var along := (at - shoulder).normalized()
		var b := Basis(along, sign_ * 1.2 * out) * Basis(Quaternion(was, along))
		(_arms[side] as Node3D).transform = Transform3D(b, at - b * HANDS[side])
	if not _hit_yet and t >= 0.28:
		_hit_yet = true
		weapon._sounds.whoosh.pitch_scale = randf_range(1.5, 1.8)
		weapon._sounds.whoosh.play()
		var one := _first(1.35)
		if one:
			_hit(Weapon.FIST, one[0], one[1], one[2])
			weapon.player.shake(0.006)
	if t >= 1.0:
		_punch = -1.0

func process(delta: float) -> void:
	_box(delta)
	var which := weapon.current
	_gone_for -= delta
	var rig := weapon._rigs[which]
	var animated := weapon.views.has(which)
	if which == Weapon.KNIFE and animated:
		_run_pull(delta)
	if which == Weapon.KNIFE and not animated:
		_out = move_toward(_out, 1.0, delta * 7.0)
		var blade: Array = weapon._parts.blade
		blade[0].transform = Transform3D(Basis(Vector3.BACK, (1.0 - _out) * PI), blade[1])
		weapon._guns[which].visible = _gone_for <= 0.0
		weapon._left[which].visible = _quiet and _time >= 0.0
	if which == Weapon.GRENADE:
		weapon._guns[which].visible = weapon.ammo[which] > 0 or weapon.reloading > 0.0 and weapon.reloading < 0.5
		if animated and _fps_hit < 0.0:
			weapon.views[which].holding(weapon.ammo[which] > 0)
	if which == Weapon.SAW:
		_run_saw(delta)
		return
	if _fps_hit >= 0.0:
		_fps_hit -= delta
		if _fps_hit < 0.0 and _which == which and not weapon.away:
			_fps_land(which)
	if weapon._sounds.saw_idle.playing or weapon._sounds.saw.playing:
		weapon._sounds.saw_idle.stop()
		weapon._sounds.saw.stop()
	if animated or not which in TIME:
		return
	if _time < 0.0 or _which != which:
		_hold(rig, which, Basis.IDENTITY, Vector3.ZERO)
		_time = -1.0
		return
	_time += delta
	var t := _time / float(TIME[which])
	if not _met and t >= MEETS[which]:
		_met = true
		if _throws:
			_let_fly(which)
		else:
			_land(which)
	_pose(rig, which, t)
	if t >= 1.0:
		_time = -1.0

static func _key(t: float, way: Array) -> float:
	for i in range(1, way.size()):
		if t < way[i][0]:
			return lerpf(way[i - 1][1], way[i][1], smoothstep(way[i - 1][0], way[i][0], t))
	return way[-1][1]

func _pose(rig: Node3D, which: int, t: float) -> void:
	var m: float = MEETS[which]
	var pitch := 0.0
	var yaw := 0.0
	var by := Vector3.ZERO
	match which:
		Weapon.KNIFE when _throws:
			pitch = _key(t, [[0.0, 0.0], [m * 0.6, -0.9], [m, 0.5], [0.75, 0.9], [1.0, 0.0]])
			by = Vector3(0.02, _key(t, [[0.0, 0.0], [m * 0.6, 0.16], [m, 0.10], [1.0, 0.0]]), _key(t, [[0.0, 0.0], [m * 0.6, 0.16], [m, -0.2], [1.0, 0.0]]))
		Weapon.KNIFE:
			pitch = _key(t, [[0.0, 0.0], [m * 0.5, 0.35], [m, 0.75], [0.6, 0.75], [1.0, 0.0]])
			by.z = _key(t, [[0.0, 0.0], [m * 0.5, 0.13], [m, -0.24], [0.6, -0.20], [1.0, 0.0]])
			by.x = _key(t, [[0.0, 0.0], [m, -0.13], [0.6, -0.12], [1.0, 0.0]])
			by.y = _key(t, [[0.0, 0.0], [m * 0.5, -0.02], [m, 0.07], [0.6, 0.06], [1.0, 0.0]])
			if _quiet:
				weapon._left[which].position = Vector3(-0.10, 0.10, _key(t, [[0.0, 0.25], [m * 0.6, -0.16], [0.8, -0.14], [1.0, 0.25]]))
		Weapon.GRENADE:
			pitch = _key(t, [[0.0, 0.0], [m * 0.65, -1.1], [m, 0.4], [1.0, 0.8]])
			by = Vector3(0.0, _key(t, [[0.0, 0.0], [m * 0.65, 0.22], [m, 0.16], [1.0, -0.3]]), _key(t, [[0.0, 0.0], [m * 0.65, 0.22], [m, -0.25], [1.0, 0.0]]))
		Weapon.AXE:
			pitch = _key(t, [[0.0, 0.0], [m * 0.62, -0.75], [m, 1.25], [0.68, 1.55], [1.0, 0.0]])
			yaw = _key(t, [[0.0, 0.0], [m * 0.62, -0.35], [m, 0.1], [0.68, 0.35], [1.0, 0.0]])
			by = Vector3(_key(t, [[0.0, 0.0], [m * 0.62, 0.03], [m, -0.16], [0.68, -0.2], [1.0, 0.0]]), _key(t, [[0.0, 0.0], [m * 0.62, 0.2], [m, 0.08], [0.68, 0.0], [1.0, 0.0]]), _key(t, [[0.0, 0.0], [m * 0.62, 0.12], [m, -0.12], [1.0, 0.0]]))
		_:
			pitch = _key(t, [[0.0, 0.0], [m * 0.6, 0.15], [m, 1.35], [0.66, 1.25], [1.0, 0.0]])
			yaw = _key(t, [[0.0, 0.0], [m * 0.6, -1.15], [m, 0.0], [0.66, 1.25], [1.0, 0.0]])
			by = Vector3(_key(t, [[0.0, 0.0], [m * 0.6, 0.08], [m, -0.10], [0.66, -0.26], [1.0, 0.0]]), _key(t, [[0.0, 0.0], [m * 0.6, 0.10], [m, 0.09], [1.0, 0.0]]), _key(t, [[0.0, 0.0], [m * 0.6, 0.08], [m, -0.14], [1.0, 0.0]]))
	_hold(rig, which, Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch), by)

const HANDS: Array[Vector3] = [Vector3(0.1765, -0.273, -0.459), Vector3(0.120, -0.284, -0.400)]
const ELBOWS: Array[Vector3] = [Vector3(0.204, -0.502, 0.030), Vector3(-0.115, -0.377, 0.030)]

func _hold(rig: Node3D, which: int, turn: Basis, by: Vector3) -> void:
	rig.transform = Transform3D(Basis.IDENTITY, weapon._hip[which] + by)
	var fist: Vector3 = weapon._hand[which]
	var rest: Transform3D = _rest[which]
	weapon._guns[which].transform = Transform3D(turn, fist - turn * fist) * rest
	for side in 2:
		var arm: Node3D = weapon._right[which] if side == 0 else weapon._left[which]
		if side == 1 and not arm.visible or side == 1 and which == Weapon.KNIFE:
			continue
		var shift: Vector3 = Weapon.LEFT_AT.get(which, Vector3.ZERO) if side == 1 else Vector3.ZERO
		var hand: Vector3 = HANDS[side] + shift
		var was := (hand - ELBOWS[side] - shift).normalized()
		var shoulder := hand - was * 0.62 - by
		var now := fist + turn * (hand - fist)
		var along := (now - shoulder).normalized()
		var b := Basis(Quaternion(was, along))
		var up := rest.basis.x.normalized()
		var from := (b * up).slide(along)
		var to := (turn * up).slide(along)
		if from.length() > 0.05 and to.length() > 0.05:
			b = Basis(along, clampf(from.signed_angle_to(to, along), -1.7, 1.7) * smoothstep(0.1, 0.5, to.length())) * b
		arm.transform = Transform3D(b, now - b * HANDS[side])

func _fps_land(which: int) -> void:
	if which == Weapon.KNIFE and not is_instance_valid(weapon.knife_in):
		_stab()
		return
	if which == Weapon.GRENADE:
		weapon.views[which].holding(false)
		_let_fly(which)
		return
	var cam := weapon.player.camera
	var from := cam.global_position
	var ahead := -cam.global_basis.z
	weapon._sounds.whoosh.pitch_scale = randf_range(1.5, 1.8)
	weapon._sounds.whoosh.play()
	_tell(which, from, from + ahead * 1.35)
	var one := _first(1.35)
	if one:
		_hit(Weapon.FIST, one[0], one[1], one[2])
		weapon.bloody(0.03)
		weapon.player.shake(0.006)
		return
	var wall := weapon._wall(from, ahead, 1.0)
	if wall:
		weapon.player.shake(0.008)
		Gore.here.sound("weapon/hit_wall.wav", wall.position, -6.0, randf_range(0.7, 0.85))

func _stab() -> void:
	var cam := weapon.player.camera
	var from := cam.global_position
	var ahead := -cam.global_basis.z
	weapon._sounds.whoosh.pitch_scale = randf_range(1.4, 1.65)
	weapon._sounds.whoosh.play()
	_tell(Weapon.KNIFE, from, from + ahead * REACH[Weapon.KNIFE])
	var one := _first(REACH[Weapon.KNIFE])
	if one:
		var person: Npc = one[0]
		var hit: Dictionary = one[1]
		_hit(Weapon.KNIFE, person, hit, one[2])
		var loose: Array = weapon.views[Weapon.KNIFE].loose_knife()
		if loose[0]:
			weapon.knife_in = Thrown.lodge(person, hit, one[2], loose[1] - randf_range(0.1, 0.14), loose[0])
		else:
			weapon.knife_in = Thrown.lodge(person, hit, one[2], randf_range(0.075, 0.1))
		weapon.views[Weapon.KNIFE].holding(false)
		weapon.bloody(0.08)
		weapon.player.shake(0.006)
		return
	var wall := weapon._wall(from, ahead, REACH[Weapon.KNIFE])
	if wall:
		weapon.player.shake(0.004)
		Gore.here.sound("weapon/hit_wall.wav", wall.position, -12.0, randf_range(0.55, 0.7))

func _reach_for_knife() -> void:
	if _pulling:
		return
	var view: FpsArms = weapon.views[Weapon.KNIFE]
	var cam := weapon.player.camera
	var to: Vector3 = weapon.knife_in.global_position - cam.global_position
	if to.length() < 1.5 and to.normalized().dot(-cam.global_basis.z) > 0.5:
		var how: Dictionary = view.pack.get("pull", {"reach": "take_start", "speed": 1.4, "at": -1.0, "back": "take_stop"})
		var length := view.play_once(how.reach, how.speed, 0.08)
		_pull = length if how.at < 0.0 else how.at / how.speed
		_pulling = true
		return
	var t: Array = view.strike()
	_fps_hit = t[0]
	_which = Weapon.KNIFE

func _run_pull(delta: float) -> void:
	if not _pulling:
		return
	_pull -= delta
	if _pull > 0.0:
		return
	_pulling = false
	var view: FpsArms = weapon.views[Weapon.KNIFE]
	if is_instance_valid(weapon.knife_in):
		var at := weapon.knife_in.global_position
		if Settings.blood:
			for i in 4:
				Drops.here.toss(at, (cam_back() + Vector3(randfn(0, 0.3), randf_range(0.2, 0.6), randfn(0, 0.3))) * randf_range(1.0, 2.2), randf_range(0.0008, 0.0015))
		Gore.here.sound("weapon/hit_wall.wav", at, -18.0, randf_range(1.3, 1.5))
		weapon.knife_in.queue_free()
	weapon.knife_in = null
	view.holding(true)
	weapon.bloody(0.04)
	var back: String = view.pack.get("pull", {"back": "take_stop"}).get("back", "")
	if back != "":
		view.play_once(back, 1.3, 0.05)

func cam_back() -> Vector3:
	return weapon.player.camera.global_basis.z

func _land(which: int) -> void:
	var cam := weapon.player.camera
	var from := cam.global_position
	var ahead := -cam.global_basis.z
	var reach: float = REACH[which]
	weapon._sounds.whoosh.pitch_scale = randf_range(0.9, 1.1) * (1.5 if which == Weapon.KNIFE else 1.0)
	weapon._sounds.whoosh.play()
	_cast_off(which, cam)
	var met := []
	if which in [Weapon.BAT, Weapon.SPIKED]:
		for i in 11:
			var off := (5 - i) * 0.1
			var dir := (ahead + cam.global_basis.x * off).normalized()
			var wall := weapon._wall(from, dir, reach)
			for pair: Array in weapon._exactly_along(from, dir, from.distance_to(wall.position) if wall else reach, 0.0):
				var known := met.filter(func(m: Array) -> bool: return m[0] == pair[0])
				if known.is_empty() and met.size() < 2:
					met.append([pair[0], pair[1][0], dir, absf(off)])
				elif known and absf(off) < known[0][3]:
					known[0][1] = pair[1][0]
					known[0][2] = dir
					known[0][3] = absf(off)
	else:
		var one := _first(reach)
		if one:
			met.append(one)
	for m: Array in met:
		_hit(which, m[0], m[1], m[2])
	_tell(which, from, from + ahead * reach)
	if met:
		weapon.bloody(0.10 if which != Weapon.BAT else 0.04)
		weapon.player.recoil(0.02)
		weapon.player.shake(0.012 if which != Weapon.KNIFE else 0.004)
		return
	var wall := weapon._wall(from, ahead, reach)
	if which != Weapon.KNIFE:
		weapon._birds(from, from + ahead * reach)
	if wall:
		weapon.player.shake(0.015 if which != Weapon.KNIFE else 0.004)
		Gore.here.sound("weapon/hit_wall.wav", wall.position, 0.0 if which != Weapon.KNIFE else -12.0, randf_range(0.55, 0.7))

func _cast_off(which: int, cam: Camera3D) -> void:
	if weapon.blood < 0.06 or not Settings.blood:
		return
	var b := cam.global_basis
	var tip := cam.global_position + (-b.z) * 0.55 + b.x * 0.25
	var way: Vector3
	match which:
		Weapon.AXE: way = (b.y * 0.7 + b.z * 0.7).normalized()
		Weapon.BAT, Weapon.SPIKED: way = (-b.x + b.z * 0.25).normalized()
		_: way = (-b.x * 0.8 - b.y * 0.3).normalized()
	var heavy := which in [Weapon.AXE, Weapon.BAT, Weapon.SPIKED]
	var count := int(clampf(weapon.blood, 0.0, 1.0) * (22.0 if heavy else 10.0)) + 3
	for i in count:
		var t := float(i) / count
		var at := tip + way * (t - 0.5) * 0.6
		var fling := (way + Vector3(randfn(0, 0.08), randfn(0, 0.08), randfn(0, 0.08))).normalized() * randf_range(3.0, 7.5) * (1.0 if heavy else 0.6)
		Drops.here.toss(at, fling, randf_range(0.0006, 0.0016) * (1.3 if heavy else 0.9))
	weapon.bloody(-0.02)

func _hit(which: int, person: Npc, hit: Dictionary, dir: Vector3) -> void:
	var cam := weapon.player.camera
	var line := cam.global_basis.y
	match which:
		Weapon.KNIFE: line = cam.global_basis.y + cam.global_basis.x * randf_range(-0.5, 0.5)
		Weapon.AXE: line = cam.global_basis.y - cam.global_basis.x * 0.35
		Weapon.SAW: line = cam.global_basis.y + cam.global_basis.x * randf_range(-0.2, 0.2)
	hit.melee = which
	hit.line = line.normalized()
	person.shot(hit, dir)

func _run_saw(delta: float) -> void:
	var out := weapon.away or weapon._switch > 0.0
	var on := weapon.trigger and not out
	_revs = move_toward(_revs, 1.0 if on else 0.0, delta * (5.0 if on else 2.5))
	_bites = maxf(0.0, _bites - delta * 4.0)
	var idle: AudioStreamPlayer = weapon._sounds.saw_idle
	var loud: AudioStreamPlayer = weapon._sounds.saw
	if out or weapon._sounds.saw_start.playing:
		idle.stop()
		loud.stop()
	elif _revs < 0.05:
		loud.stop()
		if not idle.playing:
			idle.play()
	else:
		idle.stop()
		if not loud.playing:
			loud.play()
		loud.volume_db = lerpf(-16.0, -3.0, _revs)
		loud.pitch_scale = lerpf(0.65, 1.0, _revs) * (1.0 - 0.16 * _bites)
	var rig := weapon._rigs[Weapon.SAW]
	var shaking := (0.0011 + 0.0016 * _revs + 0.003 * _bites) if not out else 0.0
	var push := smoothstep(0.0, 1.0, _revs)
	var turn := Basis.from_euler(Vector3(0.20 + 0.04 * push, 0.40 + 0.08 * push, -0.30))
	var hand: Vector3 = weapon._hand[Weapon.SAW]
	rig.transform = Transform3D(turn, weapon._hip[Weapon.SAW] + Vector3(-0.07, 0.05, -0.12) * push + hand - turn * hand + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * shaking)

func _saw() -> void:
	if _revs < 0.45 or weapon._sounds.saw_start.playing:
		return
	_ticks += 1
	var cam := weapon.player.camera
	var from := cam.global_position
	var ahead := -cam.global_basis.z
	var reach: float = REACH[Weapon.SAW]
	var one := _first(reach)
	if one:
		_bites = 1.0
		_hit(Weapon.SAW, one[0], one[1], one[2])
		weapon.bloody(0.025)
		weapon.player.shake(0.008)
		if _ticks % 3 == 0:
			Gore.here.splashed.emit(1)
	else:
		var wall := weapon._wall(from, ahead, reach)
		if wall:
			_bites = 0.6
			if _ticks % 4 == 0:
				weapon._impact(wall.position, wall.normal, false)
				weapon._birds(from, from + ahead * reach)
	_told -= Weapon.FIRE_INTERVAL[Weapon.SAW]
	if _told <= 0.0:
		_told = 0.6
		_tell(Weapon.SAW, from, from + ahead * reach)
		weapon.fired.emit(from, Weapon.LOUDNESS[Weapon.SAW])

func _let_fly(which: int) -> void:
	var cam := weapon.player.camera
	var from := cam.global_position + cam.global_basis.x * 0.12 - cam.global_basis.z * 0.25
	if weapon._wall(cam.global_position, (from - cam.global_position).normalized(), 0.4):
		from = cam.global_position
	var speed := -cam.global_basis.z * (21.0 if which == Weapon.KNIFE else 13.0) + Vector3.UP * (0.8 if which == Weapon.KNIFE else 2.2) + weapon.player.velocity * 0.6
	weapon._sounds.whoosh.pitch_scale = 1.3
	weapon._sounds.whoosh.play()
	Thrown.new().launch(weapon.player.game, which, from, speed, weapon.player.friend, true)
	_tell(which, from, speed, 1.0)
	if which == Weapon.GRENADE:
		weapon.ammo[which] = 0
	else:
		_gone_for = 0.55
		_out = 0.0

func _tell(which: int, from: Vector3, end: Vector3, thrown := 0.0) -> void:
	if Net.online:
		Net.tell_fired({"weapon": Weapon.like(which), "from": from, "end": end, "normal": Vector3.ZERO, "stain": thrown, "target": -1, "holes": [], "silenced": false})

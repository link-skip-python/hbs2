class_name Brain
extends Node

static var here: Brain
static var on := false

const CTX := {"auto": 0, "idle": 1, "danger": 2, "alert": 3, "wounded": 4, "after": 5, "body": 6, "injured": 7, "recognise": 8, "group": 9, "next": 10}
const REL := {"couple": 1, "friends": 2, "cowork": 3, "family": 4}
const GO := ["flee", "wounded_move", "group_flee", "hide", "group_huddle"]
const LOUD := {"panic": 4.0, "warn": 4.0, "mate_run": 3.0, "fight": 4.0, "shout_at": 4.0, "throw": 3.0, "help_friend": 4.0, "help_alone": 2.0, "gun": 2.0, "beg": 1.0, "hiding": -5.0}

var core: Object
var game: Node3D
var npcs: Array[Npc] = []
var log_choices := false
var _ready_done := false
var _pos := PackedVector3Array()
var _info := PackedFloat32Array()
var _flags := PackedInt32Array()
var _wounds := PackedInt32Array()
var _frame := 0
var _slow := 0.0
var _zig := {}
var _test := false
var _test_t := 0.0
var _test_step := 0
var _off := false
var _spent := 0

var b_name := PackedStringArray()
var b_exec := PackedStringArray()
var b_clip := PackedStringArray()
var b_gait := PackedStringArray()
var b_target := PackedStringArray()
var b_look := PackedStringArray()
var b_voice := PackedStringArray()
var b_then := PackedStringArray()
var b_near := PackedFloat32Array()
var b_lo := PackedFloat32Array()
var b_hi := PackedFloat32Array()

static func ensure(g: Node3D) -> Brain:
	if here and is_instance_valid(here):
		return here if on else null
	if not ClassDB.class_exists("G2Brain"):
		return null
	here = Brain.new()
	here._off = "--noai" in OS.get_cmdline_user_args()
	here.name = "Brain"
	here.game = g
	g.add_child(here)
	on = here.core != null
	return here if on else null

func _enter_tree() -> void:
	if core or _off:
		return
	core = ClassDB.instantiate("G2Brain")
	add_child(core)
	var count: int = core.load_library("res://people/ai")
	var lib: Object = core.get_library()
	for i in count:
		var d: Dictionary = lib.behaviour(i)
		b_name.append(d.name)
		b_exec.append(d.exec)
		b_clip.append(d.clip)
		b_gait.append(d.gait)
		b_target.append(d.target)
		b_look.append(d.look)
		b_voice.append(d.voice)
		b_then.append(d.then)
		b_near.append(d.near)
		b_lo.append(d.dur_lo)
		b_hi.append(d.dur_hi)
	var args := OS.get_cmdline_user_args()
	log_choices = "--ailog" in args
	_test = "--aitest" in args
	print("[ai] %d behaviours, %d archetypes" % [count, (lib.report() as Dictionary).archetypes])
	process_physics_priority = -10

func _exit_tree() -> void:
	if here == self:
		here = null
		on = false

func register(npc: Npc) -> void:
	if npc is Friend or npc.brain_id >= 0:
		return
	var n := npc.nature
	var traits := PackedFloat32Array([n.brave, n.nosy, n.kind, n.temper, n.social, n.lively, n.calm, n.drinker, n.homebody])
	npc.brain_id = core.add_agent(1 if npc.officer or npc is Officer else 0, traits, npc.get_instance_id())
	npcs.append(npc)
	_pos.resize(npcs.size())
	_info.resize(npcs.size() * 3)
	_flags.resize(npcs.size())
	_wounds.append(0)

func _get_ready() -> void:
	_ready_done = true

	var town: Node = game.town
	var seen := {}
	if town.has_method("ai_places"):
		for p: Dictionary in town.ai_places():
			core.add_place(p.at, int(p.get("tags", 0)))
	else:
		var far := 0.0
		var all: Array[Vector3] = []
		for i in 900:
			var at: Vector3 = game.random_place()
			var key := Vector3i(roundi(at.x), 0, roundi(at.z))
			if seen.has(key):
				continue
			seen[key] = true
			all.append(at)
			far = maxf(far, maxf(absf(at.x), absf(at.z)))
		for at in all:
			var tags := 0
			if maxf(absf(at.x), absf(at.z)) > far - 2.5:
				tags |= 16
			for lawn: Rect2 in Town.lawns:
				if lawn.has_point(Vector2(at.x, at.z)):
					tags |= 8
			core.add_place(at, tags)
	_relations()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crowd="):
			_more_people(a.substr(8).to_int())

func _relations() -> void:
	var group := 0
	var grouped := {}
	for npc in npcs:
		if npc.mate and is_instance_valid(npc.mate) and npc.mate.brain_id >= 0 and not grouped.has(npc) and not grouped.has(npc.mate):
			var roll := hash(npc.person_name + npc.mate.person_name) % 100
			var rel: int = REL.couple if roll < 40 else REL.friends if roll < 75 else REL.family
			core.set_relation(npc.brain_id, npc.mate.brain_id, rel)
			var lead := npc if npc.nature.social >= npc.mate.nature.social else npc.mate
			core.set_group(npc.brain_id, group, lead == npc, rel)
			core.set_group(npc.mate.brain_id, group, lead == npc.mate, rel)
			grouped[npc] = true
			grouped[npc.mate] = true
			group += 1
	var jobs := {}
	for npc in npcs:
		if grouped.has(npc) or npc.officer or npc.cleaner:
			continue
		var job: String = npc._job
		if not jobs.has(job):
			jobs[job] = []
		(jobs[job] as Array).append(npc)
	for job: String in jobs:
		var same: Array = jobs[job]
		var i := 0
		while i + 1 < same.size():
			var size := mini(3, same.size() - i)
			for k in size:
				core.set_group((same[i + k] as Npc).brain_id, group, k == 0, REL.cowork)
			group += 1
			i += size

func _more_people(count: int) -> void:
	var infos := Person.infos().filter(func(i: Dictionary) -> bool: return String(i.name).contains("_Adult_") or String(i.name).begins_with("Business") or String(i.name).begins_with("Sports"))
	var names := {"female": Npc.NAMES.female.duplicate(), "male": Npc.NAMES.male.duplicate()}
	for i in count:
		var info: Dictionary = Person.info_of(infos[i % infos.size()].name)
		var npc := Npc.new()
		npc.net_id = game.people.size()
		npc.position = game.town.random_place()
		npc.rotation.y = randf() * TAU
		game.add_child(npc)
		var pool: Array = names[info.sex]
		npc.setup(game, info, pool.pick_random() if pool else "Alex")
		npc.body.get_ready()
		game.people.append(npc)
		if i % 4 == 3:
			await get_tree().process_frame
	print("[ai] %d more people: %d in all" % [count, game.people.size()])

func _physics_process(delta: float) -> void:
	if _off and not _ready_done and game.get("ready_to_play"):
		_ready_done = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--crowd="):
				_more_people(a.substr(8).to_int())
	if _off and _test:
		_test_run(delta)
	if core == null or npcs.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	if not _ready_done:
		if not game.get("ready_to_play"):
			return
		_get_ready()
	_frame += 1
	var many := npcs.size() > 48
	if not many or _frame % 2 == 0:
		_sense()
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		_world()
	core.tick(delta)
	var asks: PackedInt32Array = core.take_requests()
	for i in range(0, asks.size(), 2):
		_asked(asks[i], asks[i + 1])
	if not _zig.is_empty():
		_zigzag(delta)
	_spent += Time.get_ticks_usec() - t0
	if _test:
		_test_run(delta)

func _sense() -> void:
	var armed: Array = game.armed()
	var blood := 0.0
	if game.player and game.player.get("weapon"):
		blood = float(game.player.weapon.get("blood"))
	for a: Dictionary in armed:
		a.bloody = blood
	core.set_players(armed)
	for i in npcs.size():
		var n := npcs[i]
		if not is_instance_valid(n):
			_flags[i] = 0
			continue
		_pos[i] = n.global_position
		_info[i * 3] = n.rotation.y
		_info[i * 3 + 1] = n.health / 100.0
		_info[i * 3 + 2] = n.bleeding
		var f := 0
		var dead := n.state == Npc.State.DEAD
		if not dead and not n.zombie:
			f |= 1
		if n.visible and not n.stashed and n.process_mode != Node.PROCESS_MODE_DISABLED:
			f |= 2
		match n.state:
			Npc.State.FLEE:
				f |= 4
			Npc.State.COWER:
				f |= 8
			Npc.State.STUNNED, Npc.State.GETUP:
				f |= 16384
		if n._voice.playing:
			f |= 16
		if n._in_view and n._in_view.is_on_screen():
			f |= 32
		if n.home:
			f |= 32768
			if n.inside():
				f |= 64
		if n is Officer and (n as Officer).duty:
			f |= 128
		if not dead and (n.wounded != "" or n.bleeding > 0.0):
			f |= 256
			_wound(i, n)
		if n.wounded == "crawl":
			f |= 512
		if n._fighting > 0.0:
			f |= 1024
		if n._act == "film":
			f |= 2048
		if n.mind and n.mind.phoning > 0.0:
			f |= 4096
		if n._hiding:
			f |= 8192
		if n._tending or n._helping or n._mourning:
			f |= 65536
		_flags[i] = f
	core.update(_pos, _info, _flags)

func _wound(i: int, n: Npc) -> void:
	var bone: String = n._worst[0] if n._worst.size() > 0 else ("thigh_L" if n.wounded in ["limp", "drag_leg", "crawl"] else "spine")
	var region := 3
	if bone.contains("arm") or bone.begins_with("hand"):
		region = 1
	elif bone.begins_with("thigh") or bone.begins_with("shin") or bone.begins_with("foot"):
		region = 2
	elif bone == "chest":
		region = 4
	elif bone == "neck":
		region = 5
	elif bone == "head":
		region = 6
	var side := 1 if bone.ends_with("_L") else 2 if bone.ends_with("_R") else 0
	var code := region * 4 + side
	if _wounds[i] != code:
		_wounds[i] = code
		core.set_wound(i, region, side)

func _world() -> void:
	var police: Node = game.get("police")
	var cops := false
	if police:
		for c: Officer in police.cops:
			if c.duty:
				cops = true
	var weather: Node = game.get("weather")
	core.set_world(Town.kind == "night", weather != null and float(weather.get("amount")) > 0.4, not Net.online, game.quiet_for(), cops)
	var at := PackedVector3Array()
	for m: Memorial in Memorial.all:
		at.append(m.global_position)
	core.set_memorials(at)

func _asked(id: int, ctx: int) -> void:
	if id < 0 or id >= npcs.size():
		return
	var n := npcs[id]
	if not _free(n, ctx):
		return
	if ctx == CTX.body:
		n.scream(0.3)
		if n.partner:
			n.end_chat()
	var b: int = core.decide(id, ctx)
	run(n, b, ctx)

func _free(n: Npc, ctx: int) -> bool:
	if not is_instance_valid(n) or not n.visible or n.zombie or n.officer or n.cleaner or n.stashed or n.alight or n is Friend:
		return false
	if n.state in [Npc.State.DEAD, Npc.State.STUNNED, Npc.State.GETUP, Npc.State.HOME]:
		return false
	if n._fighting > 0.0 or n._helping or n.mind.phoning > 0.0 or n.mind.now() < n.mind.rigid_until:
		return false
	if ctx == CTX.wounded:
		return n.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.FLEE, Npc.State.COWER] and not n._begging
	if n._tending or n._mourning or n._begging:
		return false
	if ctx in [CTX.danger, CTX.group]:
		return n.state < Npc.State.FLEE
	return n.state in [Npc.State.WALK, Npc.State.IDLE] and n._act_then == ""

func react(n: Npc) -> bool:
	if n.brain_id < 0:
		return false
	if n._brain_at > 0.0 and Time.get_ticks_msec() / 1000.0 - n._brain_at < 2.5 and n.state == Npc.State.IDLE and n._act_then != "":
		return true
	return run(n, core.decide(n.brain_id, CTX.danger), CTX.danger)

func idle(n: Npc) -> bool:
	if n.brain_id < 0:
		return false
	var need := n.nature.needs
	core.set_needs(n.brain_id, PackedFloat32Array([need.bored, need.hungry, need.thirsty, need.tired, need.lonely, maxf(need.smoke, 0.0), need.fit, need.tidy, 1.0 if need.smoke >= 0.0 else 0.0]))
	var b: int = core.decide(n.brain_id, CTX.idle)
	if b >= 0 and b_name[b].begins_with("everyday/"):
		nature_did(n, b)
	return run(n, b, CTX.idle)

func nature_did(n: Npc, b: int) -> void:
	var act := b_name[b].get_slice("/", 1)
	for row: Array in Acts.ALL:
		if row[0] == act:
			n._last_act = row
			n.nature.did(row[4])
			return

func heard(n: Npc, sound: int, from: Vector3, scary := 0.5) -> int:
	if core == null or not is_instance_valid(n) or n.brain_id < 0:
		return 2
	if not from.is_finite():
		return 0
	return core.hear(n.brain_id, sound, from, scary)

func alert(n: Npc, from: Vector3) -> bool:
	if n.brain_id < 0:
		return false
	var b: int = core.decide(n.brain_id, CTX.alert)
	if not run(n, b, CTX.alert):
		return false
	if b_look[b] == "sound":
		n._face = from
	return true

func next(n: Npc) -> void:
	if n.brain_id < 0 or not run(n, core.decide(n.brain_id, CTX.next), CTX.next):
		n._stroll()

func run(n: Npc, b: int, ctx := 0) -> bool:
	if b < 0 or b >= b_exec.size() or not is_instance_valid(n):
		return false
	var id := n.brain_id
	var exec := b_exec[b]
	var to: Vector3 = core.target_of(id)
	var oi: int = core.other_of(id)
	var other: Npc = npcs[oi] if oi >= 0 and oi < npcs.size() and is_instance_valid(npcs[oi]) else null
	if log_choices:
		print("[ai] %6.1fs %-8s %-12s %-9s %s" % [Time.get_ticks_msec() / 1000.0, n.person_name, core.archetype_of(id), CTX.find_key(ctx), b_name[b]])
	n._brain_other = other
	n._brain_at = Time.get_ticks_msec() / 1000.0
	n._brain_focus = core.focus_of(id)
	if n.partner:
		n.end_chat()
	n._talking = false
	n.mind.leader = null
	if b_target[b] == "home" and n.home:
		to = n.home.farthest(game.nearest_player(n.global_position))
	if b_look[b] == "leader" and other and exec in ["group_flee", "group_huddle", "group_wait"]:
		var side := other.global_basis.x * b_near[b] * (1.0 if id % 2 == 0 else -1.0)
		to = (other._agent.target_position if other.state == Npc.State.FLEE else other.global_position) + side
	match exec:
		"tend", "comfort":
			if other == null:
				return false
			n._pose_anim = _anim_of(n, b_clip[b])
			n._tend_say = b_voice[b] if b_voice[b] != "" else "-"
			n._tend_gait = b_gait[b]
			n._tend_call = b_clip[b] == "dial"
			n._come_to(other)
			return n._tending != null
		"fight":
			var first := b_then[b]
			if first in ["threaten", "ready"]:
				n.act_out(first, 3.0, "flee", true)
				_say(n, b)
				n._react(1.4, func() -> void:
					if n.state == Npc.State.IDLE and n._fighting <= 0.0:
						_fight(n, b))
			else:
				_fight(n, b)
			if b_look[b] == "mob":
				for m: int in core.group_members(id):
					var mate := npcs[m]
					if is_instance_valid(mate) and mate.state < Npc.State.FLEE and mate.global_position.distance_to(n.global_position) < 12.0 and mate.nature.brave > 0.35 and not mate.wounded:
						mate._react(randf_range(0.4, 1.2), func() -> void:
							if mate.state < Npc.State.FLEE:
								_fight(mate, b))
			return true
	var far := Vector2(to.x - n.global_position.x, to.z - n.global_position.z).length()
	if exec in GO or (b_target[b] != "here" and far > 1.5):
		_go(n, b, to)
	else:
		_do(n, b)
	if exec.begins_with("group_") and b_look[b] == "group":
		var action := b_name[b].get_slice("/", 1)
		for m: int in core.group_members(id):
			var mate := npcs[m]
			if is_instance_valid(mate) and _free(mate, CTX.group) and mate.global_position.distance_to(n.global_position) < 25.0:
				var mb: int = core.decide_in(m, "group", "action", action)
				run(mate, mb, CTX.group)
	return true

func _go(n: Npc, b: int, to: Vector3) -> void:
	var exec := b_exec[b]
	var map := n.get_world_3d().navigation_map
	var snap := NavigationServer3D.map_get_closest_point(map, to)
	if snap.distance_to(to) < 3.0:
		to = snap
	var fast := exec in GO or b_gait[b] in ["run", "walk_quick", "scared", "creep", "sneak", "limp", "drag_leg", "hold_belly", "crawl", "drunk_a", "drunk_b", "walk_old"] or n.mind.fear > 0.5
	if exec in ["flee", "wounded_move", "group_flee"]:
		n._run_away()
	n._act = ""
	n._act_then = ""
	n._act_watch = false
	n._begging = false
	n._mourning = false
	n._face = Vector3.ZERO
	n.state = Npc.State.FLEE if fast else Npc.State.WALK
	n._hiding = exec in ["hide", "group_huddle"]
	n._crowd_at = Vector3.ZERO
	n._agent.target_position = to
	n._stuck_time = 0.0
	n._stuck_pos = n.global_position
	n._timer = randf_range(b_lo[b], b_hi[b])
	n._brain_next = b
	_gait(n, b_gait[b] if b_gait[b] != "" else ("run" if fast else "walk"))
	if b_target[b] == "zigzag":
		_zig[n] = [to, randf_range(0.6, 1.2), 1.0 if randf() < 0.5 else -1.0]
	if exec in GO:
		_look(n, b)
		_say(n, b)
	elif b_voice[b] in ["mate_run", "panic", "warn", "scream"]:
		_say(n, b)

func arrived(n: Npc) -> bool:
	var b := n._brain_next
	n._brain_next = -1
	if b < 0 or b >= b_exec.size():
		return false
	_zig.erase(n)
	var exec := b_exec[b]
	if exec in ["hide", "group_huddle"]:
		n._hiding = false
		n.state = Npc.State.COWER
		n._pose_anim = _anim_of(n, b_clip[b])
		n._timer = randf_range(b_lo[b], b_hi[b])
		n._act_then = "brain"
		_look(n, b)
		if b_voice[b] == "#text":
			n.mind._phone_on()
		elif b_voice[b] != "":
			_say(n, b)
		return true
	if exec in GO:
		if b_then[b] == "next":
			next(n)
			return true
		return false
	_do(n, b)
	return true

func _do(n: Npc, b: int) -> void:
	var exec := b_exec[b]
	var clip := b_clip[b]
	var time := randf_range(b_lo[b], b_hi[b])
	var then := _then(b)
	var watch := b_look[b] in ["threat", "player", "mob"]
	match exec:
		"beg":
			n.mind.beg()
			if b_voice[b] not in ["beg", ""]:
				_say(n, b)
			return
		"lie", "collapse":
			if b_then[b].begins_with("up_"):
				n._up_gait = b_then[b].substr(3)
			n.faint(clip != "faint" and exec != "collapse")
			_say(n, b)
			return
		"call":
			n.state = Npc.State.IDLE
			n._act = ""
			n.mind.call_police("" if b_voice[b] == "" else b_voice[b])
			n._phone_anim = _anim_of(n, clip)
			_look(n, b)
			return
		"throw":
			n.act_out("throw", time, "flee", true)
			n.mind._throw_in = 0.4
			_say(n, b)
			return
		"crawl_stay":
			n.state = Npc.State.IDLE
			n._act = ""
			n._timer = time
			n._act_then = "brain"
			n._tended = time
			_look(n, b)
			_say(n, b)
			return
		"mourn":
			if b_target[b] in ["mate_body", "body"] and n._brain_other and n._brain_other.state == Npc.State.DEAD:
				n._pose_anim = _anim_of(n, clip)
				n._mourn(n._brain_other)
				n._timer = time
				n._act_then = "brain"
				if b_voice[b] != "mourning":
					n._words.hush()
					_say(n, b)
				return
			n.state = Npc.State.COWER
			n._mourning = true
			n._pose_anim = _anim_of(n, clip)
			n._timer = time
			n._act_then = "brain"
			n._face = n._brain_focus
			_say(n, b)
			return
		"warn":
			_say(n, b)
			var from: Vector3 = game.nearest_player(n.global_position)
			for other: Npc in game.people:
				if other != n and other.visible and not other.officer and other.state < Npc.State.FLEE and other.global_position.distance_to(n.global_position) < 18.0:
					other._heard = from
					other._react(Npc.HEARS + randf_range(0.3, 1.0), other.panic)
			n.act_out(clip, time * (2.5 if b_then[b] == "stay" else 1.0), "flee" if b_then[b] in ["flee", "stay"] else "brain", false)
			n._act = n._act if n._act else _act_of(n, clip)
			_look(n, b)
			return
		"group_shield":
			n.act_out(clip, time, "brain", true)
			_look(n, b)
			_say(n, b)
			return
		"group_search":
			n.act_out(clip, time, "brain", false)
			var lost: Npc = null
			for m: int in core.group_members(n.brain_id):
				if is_instance_valid(npcs[m]) and npcs[m].state != Npc.State.DEAD:
					lost = npcs[m]
			n.speak("mate_run", 4.0, true, lost)
			return
		"barricade", "barricade_both":
			n.act_out(clip, time, "brain", false)
			_look(n, b)
			_say(n, b)
			if exec == "barricade_both" and n.mate and is_instance_valid(n.mate) and n.mate.state < Npc.State.FLEE:
				n.mate.act_out("guard", time, "brain", true)
			return

	n.act_out(clip, time, then, watch)
	if n._act == "" and clip != "":
		n._act = _act_of(n, clip)
	_look(n, b)
	_say(n, b)

func _fight(n: Npc, b: int) -> void:
	n.fight()
	n._act = b_clip[b] if b_clip[b] != "" else n._act
	_gait(n, b_gait[b])
	if b_voice[b] != "fight":
		n._words.hush()
		_say(n, b)

func _then(b: int) -> String:
	match b_then[b]:
		"stroll", "":
			return ""
		"flee":
			return "flee"
	return "brain"

func _gait(n: Npc, g: String) -> void:
	if g == "":
		return
	if n.wounded == "crawl":
		g = "crawl"
	var key := g
	if g == "scared" and not n._gaits.has("scared"):
		key = "walk"
	if not n._gaits.has(key):
		var speeds := Person.moves()
		if not speeds.has(g):
			key = "walk"
		else:
			n._gaits[key] = ["moves/" + g, speeds[g]]
	n._gait = key
	var speed: float = n._gaits[key][1]
	n._speed = speed * randf_range(0.95, 1.08)
	if key == "walk":
		n._speed = clampf(n._speed, 0.75, 1.7)
	elif key == "crawl":
		n._speed = randf_range(0.3, 0.42)
	elif key in ["limp", "drag_leg", "hold_belly"]:
		n._speed *= 1.2
	n._speed = maxf(n._speed, 0.3)

func _look(n: Npc, b: int) -> void:
	match b_look[b]:
		"ahead":
			n._curious = -10.0
		"back":
			n._curious = 5.0
		"threat", "player", "mob":
			n._act_watch = true
			n._face = game.nearest_player(n.global_position)
			n._curious = 5.0
		"mate":
			if n.mate and is_instance_valid(n.mate):
				n._face = n.mate.global_position + Vector3(0, 1.0, 0)
		"other", "leader", "group":
			if n._brain_other and is_instance_valid(n._brain_other):
				n._face = n._brain_other.middle_of()
		"body", "scene", "sound":
			n._face = n._brain_focus
		"ground":
			n._face = n.global_position - n.global_basis.z * 0.8
		"around":
			n._curious = randf_range(-2.0, 2.0)

func _say(n: Npc, b: int) -> void:
	var v := b_voice[b]
	match v:
		"":
			return
		"scream":
			n.scream(1.0)
		"shock":
			n.scream(1.0, true)
		"#text":
			n.mind._phone_on()
		"pain":
			var bone: String = n._worst[0] if n._worst.size() > 0 else ""
			n.speak("hurt_arm" if bone.contains("arm") or bone.begins_with("hand") else "hurt_leg" if n.wounded in ["limp", "drag_leg", "crawl"] else "hurt", 2.0, true)
		"help":
			if n.mate and is_instance_valid(n.mate) and n.mate.state < Npc.State.STUNNED and n.mate.global_position.distance_to(n.global_position) < 40.0:
				n.speak("help_friend", 4.0, true, n.mate)
				n.mate._react(Npc.HEARS + randf_range(0.3, 1.2), n.mate._come_to.bind(n))
			else:
				n.speak("help_alone", 2.0, true)
		"mate_run":
			n.speak("mate_run", 3.0, true, n.mate if n.mate and is_instance_valid(n.mate) else n._brain_other)
		_:
			n.speak(v, LOUD.get(v, 1.0), true)

func _act_of(n: Npc, clip: String) -> String:
	if n._anim.has_animation("moves/" + clip):
		return clip
	if n._anim.has_animation(clip):
		return "@" + clip
	return ""

func _anim_of(n: Npc, clip: String) -> String:
	if clip == "":
		return ""
	if n._anim.has_animation("moves/" + clip):
		return "moves/" + clip
	return clip if n._anim.has_animation(clip) else ""

func _zigzag(delta: float) -> void:
	for n: Npc in _zig.keys():
		var z: Array = _zig[n]
		if not is_instance_valid(n) or n.state != Npc.State.FLEE or n._brain_next < 0:
			_zig.erase(n)
			continue
		z[1] -= delta
		if z[1] > 0.0:
			continue
		z[1] = randf_range(0.7, 1.3)
		z[2] = -float(z[2])
		var goal: Vector3 = z[0]
		var way := goal - n.global_position
		way.y = 0.0
		if way.length() < 4.0:
			n._agent.target_position = goal
			_zig.erase(n)
			continue
		var side := way.normalized().cross(Vector3.UP) * 3.0 * float(z[2])
		var at := NavigationServer3D.map_get_closest_point(n.get_world_3d().navigation_map, n.global_position + way.normalized() * 4.0 + side)
		n._agent.target_position = at

func _test_run(delta: float) -> void:
	_test_t += delta
	var live := (game.people as Array).filter(func(n: Npc) -> bool: return is_instance_valid(n) and n.state != Npc.State.DEAD and not n.officer and not n.cleaner and n.visible)
	if live.is_empty():
		return
	var player: Node3D = game.player
	if _test_step == 0 and _test_t > 5.0:
		_test_step = 1
		print("[aitest] a shot at the player")
		game.shot_heard(player.global_position + Vector3(0, 1.5, 0), 60.0)
	elif _test_step == 1 and _test_t > 9.0:
		_test_step = 2
		var who: Npc = live[0]
		print("[aitest] %s dies" % who.person_name)
		who.die(who.middle_of(), Vector3(0, 2, -18))
	elif _test_step == 2 and _test_t > 13.0 and live.size() > 1:
		_test_step = 3
		var who: Npc = live[1]
		print("[aitest] %s is shot in the left thigh" % who.person_name)
		var at := who.body.rest_of("thigh_L")
		who.wounded = "limp"
		who.bleeding = 30.0
		who._clot = 20.0
		who._worst = ["thigh_L", at, Vector3.BACK]
		who._show("_hold_at", [at, "thigh_L"])
		who.scream()
		who.panic()
	if int(_test_t * 2.0) != int((_test_t - delta) * 2.0) and int(_test_t * 2.0) % 6 == 0:
		if core == null:
			return
		var s: Dictionary = core.stats()
		print("[aitest] brain.gd %.2f ms a physics frame on average" % [_spent / 1000.0 / maxf(1.0, _frame)])
		print("[aitest] t=%.0f thinks %d decisions %d rays %d  %.0f us/tick" % [_test_t, s.thinks, s.decisions, s.rays, s.usec_per_tick])
		for n in npcs.slice(0, 6):
			if is_instance_valid(n):
				print("    %-8s %-6s %s" % [n.person_name, Npc.State.find_key(n.state), core.describe(n.brain_id)])

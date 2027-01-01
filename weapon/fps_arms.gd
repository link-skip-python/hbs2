class_name FpsArms
extends Node3D

const PACKS := {
	Weapon.RIFLE: {
		"file": "fps_ak", "eye_node": "Camera", "gun": "Object_15", "eject_bone": "bolt_03",
		"loops": ["idle", "walk", "run", "aim_idle", "aim_walk"],
		"aim_clips": true, "reload_speed": 1.3, "draw_speed": 1.8,
		"aim_turn": Vector3(0.062, 0.0, 0.0),
		"events": {"reload": [[0.9, "clink"], [2.05, "clink"], [2.9, "bolt"]], "draw": [[0.7, "cock"]]},
	},
	Weapon.PISTOL: {
		"file": "fps_pistol", "eye_bone": "DEF-spine.006_0", "gun": "Object_938", "eject_mesh": "Object_938",
		"sights": "Object_938", "front": [0.0, 0.12], "rear": [0.88, 1.0], "eye_relief": [0.30, 0.42], "slide": "Slidder_919",
		"dull": ["Gloves"],
		"loops": ["idle", "walk", "run"],
		"reload_speed": 1.0, "draw_speed": 1.5,
		"events": {"reload": [[0.4, "clink"], [1.42, "clink"]], "reload_empty": [[0.4, "clink"], [1.42, "clink"], [2.88, "cock"]]},
	},
	Weapon.RPG: {
		"file": "fps_rpg", "eye_node": "Camera", "gun": "Object_184", "rocket": "Object_185",
		"loops": ["idle", "walk_fwd"], "walk": "walk_fwd", "run": "walk_fwd",
		"reload_speed": 1.0, "draw_speed": 1.4, "after_fire": "after_fire",
		"sights": "Object_184", "front": [0.0, 0.25], "rear": [0.25, 0.5], "eye_relief": [0.25, 0.6],
		"events": {"reload": [[0.75, "clink"], [1.65, "clink"], [2.6, "cock"]]},
	},

	Weapon.HANDGUN: {
		"file": "fps_handgun", "eye_bone": "DEF-spine.006_019", "gun": "Object_20", "eject_bone": "DEF_Corredera_00",
		"loops": ["idle", "walk", "run", "aim_idle", "aim_walk"],
		"aim_clips": true, "reload_speed": 1.0, "draw_speed": 1.4,
		"events": {"reload": [[0.6, "clink"], [1.5, "clink"], [2.2, "cock"]], "draw": [[0.6, "cock"]]},
	},

	Weapon.SPAS: {
		"file": "fps_spas", "eye_node": "Camera", "gun": "Object_124", "eject_bone": "DEF-Bolt_0114",
		"loops": ["idle", "walk", "run"], "shells": true, "case_after": 0.5,
		"reload_speed": 1.0, "draw_speed": 1.2,
		"events": {"reload": [[0.7, "shell_in"]], "fire": [[0.45, "pump"]], "draw": [[0.6, "cock"]]},
	},

	Weapon.MINIGUN: {
		"file": "fps_minigun", "eye_node": "Camera", "gun": "Object_12",
		"loops": ["idle", "walk", "run", "fire_loop"], "spin": true,
		"reload_speed": 1.0, "draw_speed": 1.3,
		"events": {"reload": [[1.2, "clink"], [3.0, "clink"], [4.6, "cock"]]},
	},

	Weapon.SNIPER: {
		"file": "fps_sniper", "eye_node": "Camera", "gun": "Object_89", "eject_bone": "Bolt_059",
		"scope": ["Object_89", "Object_90"], "scope_band": 0.07, "eye_relief": [0.07, 0.10],
		"loops": ["idle", "walk"], "run": "walk", "case_after": 0.62,
		"reload_speed": 1.0, "draw_speed": 1.0,
		"events": {"fire": [[0.55, "bolt"], [0.98, "cock"]], "aim_fire": [[0.55, "bolt"], [0.98, "cock"]],
			"reload": [[0.7, "clink"], [1.3, "clink"]],
			"reload_empty": [[0.62, "bolt"], [0.8, "clink"], [2.1, "clink"], [4.05, "cock"]]},
	},

	Weapon.SMG: {
		"file": "fps_scorpion", "eye_bone": "DEF-spine.006_027", "gun": "Object_11", "eject_bone": "Changing_handle_0726",
		"hide": ["Object_19"], "dull": ["Gloves", "Watch_Emission"],
		"sights": "Object_11", "front": [0.0, 0.12], "rear": [0.36, 0.48], "eye_relief": [0.10, 0.18],
		"loops": ["idle", "walk", "run"],
		"reload_speed": 1.0, "draw_speed": 1.6,
		"events": {"reload": [[0.8, "clink"], [1.9, "clink"]], "reload_empty": [[0.8, "clink"], [1.9, "clink"], [2.9, "cock"]],
			"draw": [[1.3, "cock"]]},
	},

	Weapon.KNIFE: {
		"file": "fps_knife", "eye_at": Vector3(0.0, 0.12, -0.1), "eye_look": Vector3(0.0, 0.02, 1.0),
		"split": {"all": {"idle": [0.0, 1.33], "stab": [1.33, 2.03], "inspect": [2.03, 4.83]}},
		"loops": ["idle"], "walk": "idle", "run": "idle",
		"attacks": [["stab", 0.17]], "attack_speed": 1.0,
		"held": "knife", "pull": {"reach": "stab", "speed": 1.0, "at": 0.2},
		"reload_speed": 1.0, "draw_speed": 1.0,
		"events": {},
	},

	Weapon.GRENADE: {
		"file": "fps_throw", "eye_at": Vector3(0.0, 0.2, -0.66), "eye_look": Vector3(0.0, 0.0, 0.5),
		"split": {"throw": {"idle": [0.0, 0.02], "throw": [0.0, 0.667]}},
		"loops": ["idle"], "walk": "idle", "run": "idle",
		"attacks": [["throw", 0.2]], "attack_speed": 1.0,
		"hold": {"bone": "R_wrist_025", "model": Weapon.GRENADE, "point": Vector3.FORWARD, "tilt": Vector3(0.3, 0.0, 0.4), "at": Vector3(0.005, 0.035, 0.01),
			"between": ["R_wrist_025", "R_point1_030", "R_middle1_034", "R_pink1_042", "R_thumb2_027"]},
		"reload_speed": 1.0, "draw_speed": 1.0,
		"events": {},
	},

	Weapon.FISTS: {
		"file": "fps_fists", "eye_node": "Camera",
		"loops": ["idle", "walk", "run", "block_loop"], "block": true,
		"attacks": [["punch_r", 0.25], ["punch_l", 0.25]], "attack_speed": 1.0,
		"reload_speed": 1.0, "draw_speed": 1.0,
		"events": {},
	},
}
const BLEND := 0.18

const RATED := ["reload", "reload_empty", "reload_start"]

var which := 0
var pack: Dictionary
var sounds: Dictionary
var model: Node3D
var player: AnimationPlayer
var loaded := true
var empty := false
var _eye_node: Node3D
var _eye_skel: Skeleton3D
var _eye_bone := -1
var _muzzle := {}
var _eject := {}
var _rear := {}
var _front := {}
var _rocket: MeshInstance3D
var _slide := -1
var _slide_back := Vector3.ZERO
var _slide_skel: Skeleton3D
var _once := ""
var _after := ""
var _events := []
var _heard := {}
var _aim := 0.0
var _shelling := false
var stopping := false
var _spin := 0
var _blocking := false
var _attack := 0
var scope_size := 0.0
var clip_rate := 1.0

var held: Node3D

func setup(p_which: int, p_sounds: Dictionary) -> void:
	which = p_which
	pack = PACKS[which]
	sounds = p_sounds
	name = "Fps" + String(pack.file).capitalize()
	model = load("res://weapon/%s.glb" % pack.file).instantiate()
	add_child(model)
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for whole: String in pack.get("split", {}):
		_split(whole, pack.split[whole])
	for clip: String in pack.loops:
		if player.has_animation(clip):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if pack.has("eye_node"):
		_eye_node = model.find_child(pack.eye_node, true, false)
	elif pack.has("eye_bone"):
		for s: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
			if s.find_bone(pack.eye_bone) >= 0:
				_eye_skel = s
				_eye_bone = s.find_bone(pack.eye_bone)
	player.play("idle")
	player.seek(0.0, true)
	_place()

	var gun: MeshInstance3D = model.find_child(pack.gun, true, false) if pack.has("gun") else null
	if gun:
		_muzzle = _marker(gun, func(v: PackedVector3Array, box: AABB) -> PackedInt32Array:
			return _where(v, func(p: Vector3) -> bool: return p.z <= box.position.z + box.size.z * 0.01))
	for clip: String in pack.get("hide", []):
		var n := model.find_child(clip, true, false) as Node3D
		if n:
			n.visible = false
	if pack.has("eject_bone"):
		var s: Skeleton3D = gun.get_node(gun.skeleton)
		if not gun.skeleton.is_empty():
			s = gun.get_node(gun.skeleton)
		for each: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
			if each.find_bone(pack.eject_bone) >= 0:
				s = each
		_eject = {"skel": s, "bone": s.find_bone(pack.eject_bone), "at": Vector3.ZERO}
	elif pack.has("eject_mesh"):
		_eject = _marker(model.find_child(pack.eject_mesh, true, false), func(v: PackedVector3Array, _box: AABB) -> PackedInt32Array:
			return _where(v, func(_p: Vector3) -> bool: return true))
	if pack.has("sights"):
		var slide: MeshInstance3D = model.find_child(pack.sights, true, false)
		var rear: Array = pack.rear
		var front: Array = pack.front
		_rear = _marker(slide, func(v: PackedVector3Array, box: AABB) -> PackedInt32Array:
			return _top(v, func(p: Vector3) -> bool: return _between(p.z, box, rear), box))
		_front = _marker(slide, func(v: PackedVector3Array, box: AABB) -> PackedInt32Array:
			return _top(v, func(p: Vector3) -> bool: return _between(p.z, box, front), box))
	if pack.has("scope"):

		var info := {"top": -INF}
		for each: String in pack.scope:
			var m := model.find_child(each, true, false) as MeshInstance3D
			if m:
				_marker(m, func(_v: PackedVector3Array, box: AABB) -> PackedInt32Array:
					if box.end.y > info.top:
						info.top = box.end.y
						info.mesh = m
					return PackedInt32Array([0]))
		var band: float = pack.get("scope_band", 0.07)
		_rear = _marker(info.mesh, func(v: PackedVector3Array, box: AABB) -> PackedInt32Array:
			return _scope_end(v, box, band, true, info))
		_front = _marker(info.mesh, func(v: PackedVector3Array, box: AABB) -> PackedInt32Array:
			return _scope_end(v, box, band, false, {}))
		scope_size = info.get("width", 0.04)
	if "--probe" in OS.get_cmdline_user_args():
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if m.skin:
				_marker(m, func(_v: PackedVector3Array, box: AABB) -> PackedInt32Array:
					print("PROBE ", name, " ", m.name, " ", box)
					return PackedInt32Array([0]))
		if not _rear.is_empty():
			print("PROBE scope rear ", point(_rear), " front ", point(_front), " width ", scope_size)
	if pack.has("hold"):
		_take_in_hand(pack.hold)
	if pack.has("held"):
		held = model.find_child(pack.held, true, false)
	if pack.has("rocket"):
		_rocket = model.find_child(pack.rocket, true, false)
	if pack.has("slide"):
		for s: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
			if s.find_bone(pack.slide) >= 0:
				_slide_skel = s
				_slide = s.find_bone(pack.slide)
		player.play("reload_empty")
		player.seek(0.0, true)
		_slide_back = _slide_skel.get_bone_pose_position(_slide)
	player.play("idle")
	player.seek(0.0, true)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.5
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			if mat and mat.resource_name in pack.get("dull", []):
				mat.emission_enabled = false
			if mat:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_place()

func _take_in_hand(hold: Dictionary) -> void:
	for s: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		var bone := s.find_bone(hold.bone)
		if bone < 0:
			continue
		var on := BoneAttachment3D.new()
		on.bone_name = hold.bone
		s.add_child(on)
		held = Weapon.model_of(hold.get("model", Weapon.KNIFE))
		on.add_child(held)
		var hand: Transform3D = model.transform * _skeleton_in_model(s) * s.get_bone_global_pose(bone)
		var point := (hold.point as Vector3).normalized()

		var palm := _drawn_middle(hold.bone)
		if hold.has("between"):
			palm = Vector3.ZERO
			for b: String in hold.between:
				palm += (model.transform * _skeleton_in_model(s) * s.get_bone_global_pose(s.find_bone(b))).origin
			palm /= float(hold.between.size())
		var turn := Basis.looking_at(point, Vector3.UP) * Thrown.ALONG
		if hold.has("model"):
			turn = Basis.from_euler(hold.get("tilt", Vector3.ZERO))
		var want := Transform3D(turn, palm + (hold.at as Vector3))
		on.transform = s.get_bone_global_pose(bone)
		held.transform = hand.affine_inverse() * want
		return

func _drawn_middle(bone_name: String) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	var to_here := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not m.skin or m.skeleton.is_empty():
			continue
		var skel: Skeleton3D = m.get_node(m.skeleton)
		var arrays := m.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty() or bones.is_empty():
			continue
		var per := bones.size() / verts.size()
		var wanted := -1
		for b in m.skin.get_bind_count():
			if m.skin.get_bind_name(b) == bone_name or (m.skin.get_bind_bone(b) >= 0 and skel.get_bone_name(m.skin.get_bind_bone(b)) == bone_name):
				wanted = b
		if wanted < 0:
			continue
		var bone := m.skin.get_bind_bone(wanted)
		if bone < 0:
			bone = skel.find_bone(bone_name)
		var drawn: Transform3D = (to_here * skel.global_transform if is_inside_tree() else model.transform * _skeleton_in_model(skel)) \
				* skel.get_bone_global_pose(bone) * m.skin.get_bind_pose(wanted)
		for i in verts.size():
			var best := 0
			for k in range(1, per):
				if weights[i * per + k] > weights[i * per + best]:
					best = k
			if bones[i * per + best] == wanted and weights[i * per + best] > 0.5:
				sum += drawn * verts[i]
				count += 1
	return sum / count if count > 0 else Vector3.ZERO

func _skeleton_in_model(s: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = s
	while n != model and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func _split(whole: String, parts: Dictionary) -> void:
	if not player.has_animation(whole):
		return
	var src := player.get_animation(whole)
	var lib := player.get_animation_library("")
	for clip: String in parts:
		var from: float = parts[clip][0]
		var to: float = parts[clip][1]
		var a := Animation.new()
		a.length = to - from
		for k in src.get_track_count():
			var type := src.track_get_type(k)
			var t := a.add_track(type)
			a.track_set_path(t, src.track_get_path(k))
			a.track_set_interpolation_type(t, src.track_get_interpolation_type(k))

			var times := [from]
			for j in src.track_get_key_count(k):
				var kt := src.track_get_key_time(k, j)
				if kt > from + 0.0005 and kt < to - 0.0005:
					times.append(kt)
			times.append(to)
			for kt: float in times:
				var v: Variant
				match type:
					Animation.TYPE_POSITION_3D: v = src.position_track_interpolate(k, kt)
					Animation.TYPE_ROTATION_3D: v = src.rotation_track_interpolate(k, kt)
					Animation.TYPE_SCALE_3D: v = src.scale_track_interpolate(k, kt)
					_: v = src.value_track_interpolate(k, kt)
				a.track_insert_key(t, kt - from, v)
		lib.add_animation(clip, a)

func loose_knife() -> Array:
	var shown: MeshInstance3D = held.find_children("*", "MeshInstance3D", true, false)[0] if held else null
	if not shown:
		return [null, 0.0]
	var size := (model.global_transform.affine_inverse() * shown.global_transform).basis.get_scale().x
	var box := shown.get_aabb()
	var ax := box.get_longest_axis_index()
	var copy := MeshInstance3D.new()
	copy.mesh = shown.mesh
	for i in shown.mesh.get_surface_count():
		var mat := shown.mesh.surface_get_material(i).duplicate() as BaseMaterial3D
		if mat:
			mat.use_z_clip_scale = false
			copy.set_surface_override_material(i, mat)
	var along := Vector3.ZERO
	along[ax] = 1.0
	copy.basis = Basis(Quaternion(along, Vector3.RIGHT)).scaled(Vector3.ONE * size)
	var left := Node3D.new()
	left.add_child(copy)
	return [left, box.end[ax] * size]

func holding(yes: bool) -> void:
	if held:
		held.visible = yes

static func _where(v: PackedVector3Array, test: Callable) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in v.size():
		if test.call(v[i]):
			out.append(i)
	return out

static func _between(z: float, box: AABB, part: Array) -> bool:
	return z >= box.position.z + box.size.z * float(part[0]) and z <= box.position.z + box.size.z * float(part[1])

static func _scope_end(v: PackedVector3Array, box: AABB, band: float, rear: bool, info: Dictionary) -> PackedInt32Array:
	var high := _where(v, func(p: Vector3) -> bool: return p.y >= box.end.y - band)
	var near := -INF
	var far := INF
	for i in high:
		near = maxf(near, v[i].z)
		far = minf(far, v[i].z)
	var out := PackedInt32Array()
	var left := INF
	var right := -INF
	for i in high:
		if (v[i].z >= near - 0.02) if rear else (v[i].z <= far + 0.02):
			out.append(i)
			left = minf(left, v[i].x)
			right = maxf(right, v[i].x)
	info.width = right - left
	return out

static func _top(v: PackedVector3Array, test: Callable, box: AABB) -> PackedInt32Array:
	var some := _where(v, test)
	var high := -INF
	for i in some:
		high = maxf(high, v[i].y)
	var out := PackedInt32Array()
	for i in some:
		if v[i].y >= high - box.size.y * 0.02:
			out.append(i)
	return out

func _marker(m: MeshInstance3D, pick: Callable) -> Dictionary:
	var arrays := m.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var skel_: Skeleton3D = m.get_node(m.skeleton)
	var to_here := global_transform.affine_inverse() * skel_.global_transform
	var binds := []
	for b in m.skin.get_bind_count():
		var bone_ := m.skin.get_bind_bone(b)
		if bone_ < 0:
			bone_ = skel_.find_bone(m.skin.get_bind_name(b))
		binds.append(to_here * skel_.get_bone_global_pose(bone_) * m.skin.get_bind_pose(b))
	var seen := PackedVector3Array()
	seen.resize(verts.size())
	for i in verts.size():
		var best := 0
		for k in range(1, per):
			if weights[i * per + k] > weights[i * per + best]:
				best = k
		seen[i] = (binds[bones[i * per + best]] as Transform3D) * verts[i]
	var box := AABB(seen[0], Vector3.ZERO)
	for p in seen:
		box = box.expand(p)
	var chosen: PackedInt32Array = pick.call(seen, box)
	var middle := Vector3.ZERO
	var votes := {}
	for i in chosen:
		middle += verts[i]
		for k in per:
			votes[bones[i * per + k]] = votes.get(bones[i * per + k], 0.0) + weights[i * per + k]
	middle /= maxf(1.0, chosen.size())
	var bind: int = votes.keys().reduce(func(a: int, b: int) -> int: return a if votes[a] >= votes[b] else b)
	var skel: Skeleton3D = m.get_node(m.skeleton)
	var bone := m.skin.get_bind_bone(bind)
	if bone < 0:
		bone = skel.find_bone(m.skin.get_bind_name(bind))
	return {"skel": skel, "bone": bone, "at": m.skin.get_bind_pose(bind) * middle}

func point(marker: Dictionary) -> Vector3:
	if marker.is_empty():
		return Vector3.ZERO
	var s: Skeleton3D = marker.skel
	return global_transform.affine_inverse() * (s.global_transform * (s.get_bone_global_pose(marker.bone) * marker.at))

func scope_eye() -> Vector3:
	return point(_rear)

func muzzle() -> Vector3:
	return point(_muzzle)

func eject() -> Vector3:
	return point(_eject) if not _eject.is_empty() else muzzle()

func _eye() -> Transform3D:
	var at: Transform3D
	var view: Vector3
	var up: Vector3
	var into_model := model.global_transform.affine_inverse()
	if pack.has("eye_at"):
		at = Transform3D(Basis.IDENTITY, pack.eye_at)
		view = pack.eye_look - pack.eye_at
		up = Vector3.UP
	elif _eye_node:
		at = into_model * _eye_node.global_transform
		view = at.basis.x
		up = at.basis.y
	else:
		at = into_model * _eye_skel.global_transform * _eye_skel.get_bone_global_pose(_eye_bone)
		view = at.basis.z
		up = at.basis.y
		if pack.has("eye_axes"):
			var axes: Array = pack.eye_axes
			view = at.basis * (axes[0] as Vector3)
			up = at.basis * (axes[1] as Vector3)
		at.origin += at.basis.orthonormalized() * (pack.get("eye_shift", Vector3.ZERO) as Vector3)
	var back := -view.normalized()
	var right := up.cross(back).normalized()
	return Transform3D(Basis(right, back.cross(right), back), at.origin)

func _place() -> void:
	model.transform = _eye().affine_inverse()
	var eased := smoothstep(0.0, 1.0, _aim)
	if eased <= 0.001:
		return
	if not _rear.is_empty():
		var rear := point(_rear)
		var front := point(_front)
		var turn := Basis(Quaternion((front - rear).normalized(), Vector3.FORWARD))
		var distance := clampf(-(turn * rear).z, pack.eye_relief[0], pack.eye_relief[1])
		var line_up := Transform3D(turn, Vector3(0, 0, -distance) - turn * rear)
		model.transform = Transform3D.IDENTITY.interpolate_with(line_up, eased) * model.transform
	if pack.has("aim_turn"):
		model.transform = Transform3D(Basis.from_euler(pack.aim_turn * eased), Vector3.ZERO) * model.transform

func has_clip(clip: String) -> bool:
	return player.has_animation(clip)

func play_once(clip: String, speed := 1.0, blend := 0.08, then := "") -> float:
	if not player.has_animation(clip):
		return 0.0
	_once = clip
	_after = then
	_events = pack.events.get(clip, [])
	_heard.clear()
	player.play(clip, blend, speed)
	player.seek(0.0, false)
	return player.get_animation(clip).length / speed

func busy() -> bool:
	return _once != ""

func fire(aimed: bool) -> void:
	if pack.get("spin", false):
		return
	var clip := "aim_fire" if aimed and pack.get("aim_clips", false) else "fire"
	play_once(clip, pack.get("fire_speed", 1.0), 0.03, pack.get("after_fire", ""))

func reload(is_empty: bool) -> float:
	if shells():
		if _shelling:
			return play_once("reload", pack.reload_speed, 0.05)
		_shelling = true
		stopping = false
		var first := play_once("reload_start", pack.reload_speed, 0.15, "reload")
		return first + player.get_animation("reload").length / pack.reload_speed
	var clip := "reload_empty" if is_empty and player.has_animation("reload_empty") else "reload"
	return play_once(clip, pack.reload_speed, 0.15)

func shells() -> bool:
	return pack.get("shells", false)

func shells_done() -> float:
	_shelling = false
	stopping = false
	return play_once("reload_end", pack.reload_speed, 0.05)

func last_shell() -> void:
	stopping = true

func spun() -> bool:
	if not pack.get("spin", false):
		return true
	if _spin == 0:
		_spin = 1
		play_once("fire_start", 1.0, 0.08)
	return _spin == 2

func unspin() -> void:
	if _spin == 0:
		return
	_spin = 0
	play_once("fire_stop", 1.0, 0.05)

func strike() -> Array:
	var attacks: Array = pack.attacks
	var one: Array = attacks[_attack % attacks.size()]
	_attack += 1
	var speed: float = pack.get("attack_speed", 1.0)
	var length := play_once(one[0], speed, 0.05)
	return [float(one[1]) / speed, length]

func draw() -> void:
	play_once("draw", pack.draw_speed, 0.0)

func stop() -> void:
	_once = ""
	_after = ""
	_shelling = false
	stopping = false
	_spin = 0
	_blocking = false
	clip_rate = 1.0

func run(delta: float, speed: float, aim: float, running: bool) -> void:
	_aim = aim
	if _once != "":
		var pos := player.current_animation_position if player.current_animation == _once else INF
		for e: Array in _events:
			if pos >= float(e[0]) and not _heard.has(e[0]):
				_heard[e[0]] = true
				if sounds.has(e[1]):
					sounds[e[1]].play()
		if player.current_animation != _once or not player.is_playing() or pos >= player.get_animation(_once).length - 0.001:
			if _once == "fire_start" and _spin == 1:
				_spin = 2
			_once = ""
			if _after != "":
				play_once(_after, pack.reload_speed if _after == "reload" else 1.0)
	if pack.get("block", false) and not busy():
		if aim > 0.5 and not _blocking:
			_blocking = true
			play_once("block_start", 1.0, 0.1)
		elif aim <= 0.5 and _blocking:
			_blocking = false
			play_once("block_stop", 1.0, 0.1)
	if _once == "":
		var aimed: bool = aim > 0.5 and pack.get("aim_clips", false)
		var loop := "idle"
		var rate := 1.0
		if speed > 0.6 and not (aim > 0.5 and not aimed) and not _blocking:
			loop = pack.get("run", "run") if running else pack.get("walk", "walk")
			rate = clampf(speed / (5.2 if running else 2.6), 0.6, 1.4) * float(pack.get("walk_rate", 1.0))
		if aimed:
			loop = "aim_walk" if speed > 0.6 else "aim_idle"
		if _spin == 2:
			loop = "fire_loop"
			rate = 1.0
		elif _blocking:
			loop = "block_loop"
			rate = 1.0
		if not player.has_animation(loop):
			loop = "idle"
			rate = 1.0
		if player.current_animation != loop:
			player.play(loop, BLEND * 1.5, rate)
	if clip_rate != 1.0 and _once in RATED and player.current_animation == _once:
		if clip_rate < 0.0:
			var back := maxf(player.current_animation_position + delta * clip_rate, 0.0)
			for e: Array in _events:
				if float(e[0]) > back:
					_heard.erase(e[0])
			player.seek(back, true)
		else:
			player.advance(delta * clip_rate)
	else:
		player.advance(delta)
	if _rocket:

		_rocket.visible = loaded and not (_once == "reload" and player.current_animation_position < 0.35)
	if _slide >= 0 and empty and not _once.begins_with("reload"):
		_slide_skel.set_bone_pose_position(_slide, _slide_back)
	_place()

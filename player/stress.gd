class_name Stress
extends Node

const QUIET := 3.0
const FALL := 0.05
const SLOWER := 0.45
const BACK := -0.75
const HESITATE := 0.2

var player: Player
var level := 0.0
var _quiet := 0.0
var _look := 0.0
var _time := 0.0
var _phase := Vector3.ZERO
var _breath := 0.0
var _fumble_at := -1.0
var _back_left := 0.0
var _slow_left := 0.0
var _shots_seen := {}
var _forced := -1.0
var _always := false
var _layer: CanvasLayer
var _edge: ColorRect
var _edge_mat: ShaderMaterial

const EDGE_SHADER := """
shader_type canvas_item;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float pulse = 0.0;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.6, 1.0);
	float r = length(d);
	float inner = mix(0.85, 0.32, amount) - pulse * 0.03 * amount;
	float dark = smoothstep(inner, inner + 0.55, r) * mix(0.0, 0.88, amount);
	COLOR = vec4(0.015, 0.0, 0.0, dark);
}
"""

func setup(p_player: Player) -> void:
	player = p_player
	name = "Stress"
	_phase = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stress="):
			_forced = clampf(a.substr(9).to_float(), 0.0, 1.0)
	_always = _forced >= 0.0 and "--fumble" in OS.get_cmdline_user_args()
	player.weapon.fired.connect(_on_fired)

func on() -> bool:
	return Settings.stress or _forced >= 0.0

func _on_fired(_from: Vector3, loudness: float) -> void:
	_raise(0.018 * clampf(loudness / 60.0, 0.2, 1.4), 0.45)

func hurt(hard: float) -> void:
	_raise(0.28 * hard, 1.0)

func near_miss(miss: float) -> void:
	_raise(lerpf(0.22, 0.05, clampf(miss / 5.0, 0.0, 1.0)), 1.0)

func jolt(amount: float) -> void:
	if amount > 0.016:
		_raise(clampf(amount * 4.0, 0.06, 0.45), 1.0)

func _raise(by: float, ceiling: float) -> void:
	if not on():
		return
	_quiet = 0.0
	if level < ceiling:
		level = minf(level + by, ceiling)

func _process(delta: float) -> void:
	if not on():
		level = 0.0
		_fumble_at = -1.0
		_back_left = 0.0
		_slow_left = 0.0
		if _layer:
			_layer.visible = false
		return
	_time += delta
	_quiet += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		_listen(0.3)
	if _quiet > QUIET:
		level = move_toward(level, 0.0, delta * FALL)
	if player.is_down():
		level = move_toward(level, 0.0, delta * 0.3)
	if _forced >= 0.0:
		level = _forced
	_breath += delta * lerpf(1.5, 5.5, level)
	_show(delta)

func _listen(dt: float) -> void:
	var people = player.game.get("people")
	var me := player.global_position
	var now := Time.get_ticks_msec() / 1000.0
	if people is Array:
		var running := 0
		for p: Npc in people:
			if not is_instance_valid(p) or p.state == Npc.State.DEAD:
				continue
			var far := p.global_position.distance_to(me)
			if p is Officer:
				var cop := p as Officer
				if cop.medic:
					continue
				if cop._fired_at > now - 1.0 and cop._fired_at != _shots_seen.get(cop, -1.0) and far < 60.0:
					_shots_seen[cop] = cop._fired_at
					_raise(lerpf(0.12, 0.03, far / 60.0), 0.9)
				elif cop.duty and far < 25.0:
					_raise((0.06 if cop._drawn else 0.025) * dt * lerpf(1.0, 0.4, far / 25.0), 0.7 if cop._drawn else 0.5)
			elif p.state == Npc.State.FLEE and far < 15.0 and running < 4:
				running += 1
				_raise(0.012 * dt, 0.35)
	for v in Npc._screaming:
		if is_instance_valid(v) and v.playing and v.is_inside_tree():
			var far := v.global_position.distance_to(me)
			if far < 20.0:
				_raise(lerpf(0.09, 0.02, far / 20.0) * dt, 0.6)

func tremor() -> Vector3:
	if level <= 0.001:
		return Vector3.ZERO
	var t := _time
	var shake := level * level * 0.0028 * (1.0 + 1.3 * player.weapon.aim_amount())
	var fast := Vector3(sin(t * 9.1 + _phase.x) + 0.6 * sin(t * 13.7 + _phase.y),
		sin(t * 8.3 + _phase.y) + 0.6 * sin(t * 15.1 + _phase.z), 0.4 * sin(t * 7.3 + _phase.z))
	var drift := Vector3(sin(t * 0.9 + _phase.z), sin(t * 0.7 + _phase.x), 0) * 1.6
	return (fast + drift) * shake

func hands() -> Array:
	if level <= 0.001:
		return [Vector3.ZERO, Vector3.ZERO]
	var t := _time
	var much := level * level
	var at := Vector3(sin(t * 11.3 + _phase.x), sin(t * 9.7 + _phase.z), 0) * 0.0016 * much
	var turn := Vector3(sin(t * 10.1 + _phase.y), sin(t * 12.9 + _phase.x), sin(t * 8.9 + _phase.z)) * 0.010 * much
	return [at, turn]

func sway() -> float:
	return 1.0 + 0.9 * level

func breath() -> float:
	if level <= 0.001:
		return 0.0
	return sin(_breath) * 0.006 * level

func reload_started() -> void:
	_back_left = 0.0
	_slow_left = 0.0
	_fumble_at = -1.0
	if on() and (_always or randf() < smoothstep(0.25, 1.0, level) * 0.65):
		_fumble_at = randf_range(0.3, 0.62)

func reload_rate(delta: float, done: float) -> float:
	if not on():
		return 1.0
	if _back_left > 0.0:
		_back_left -= delta
		if _back_left <= 0.0:
			_slow_left = randf_range(0.12, 0.25)
		return BACK
	if _slow_left > 0.0:
		_slow_left -= delta
		return HESITATE
	if _fumble_at >= 0.0 and done >= _fumble_at:
		_fumble_at = -1.0
		_back_left = randf_range(0.22, 0.38)
		_raise(0.04, 1.0)
		if _forced >= 0.0:
			print("stress: the hands fumble at %d%% of the reload" % roundi(done * 100.0))
		return BACK
	return 1.0 / (1.0 + SLOWER * level)

func fumbling() -> bool:
	return _back_left > 0.0 or _slow_left > 0.0

func _show(_delta: float) -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 0
		_edge = ColorRect.new()
		_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_edge_mat = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = EDGE_SHADER
		_edge_mat.shader = shader
		_edge.material = _edge_mat
		_layer.add_child(_edge)
		_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_layer)
	var amount := smoothstep(0.15, 1.0, level)
	_layer.visible = amount > 0.005 and not player.is_down()
	if _layer.visible:
		_edge_mat.set_shader_parameter("amount", amount)
		_edge_mat.set_shader_parameter("pulse", sin(_breath))

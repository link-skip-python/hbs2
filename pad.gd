extends Node

const DEAD := 0.25
const LOOK := 950.0
const BUTTONS := {
	JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_B: KEY_C, JOY_BUTTON_X: KEY_E, JOY_BUTTON_Y: KEY_R,
	JOY_BUTTON_DPAD_UP: KEY_L, JOY_BUTTON_DPAD_DOWN: KEY_F, JOY_BUTTON_DPAD_LEFT: KEY_X, JOY_BUTTON_DPAD_RIGHT: KEY_Q,
	JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_BACK: KEY_F1, JOY_BUTTON_LEFT_STICK: KEY_SHIFT,
}

var _held := {}
var _run := false
var _triggers := [false, false]
var _pad := -1
var _virtual := false
var _sticks := [Vector2.ZERO, Vector2.ZERO]
const NAMES := {"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y, "lb": JOY_BUTTON_LEFT_SHOULDER,
	"rb": JOY_BUTTON_RIGHT_SHOULDER, "start": JOY_BUTTON_START, "back": JOY_BUTTON_BACK, "up": JOY_BUTTON_DPAD_UP,
	"down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "l3": JOY_BUTTON_LEFT_STICK}
var _virtual_triggers := [false, false]

func virtual_sticks(left: Vector2, right: Vector2) -> void:
	_virtual = true
	_sticks = [left.limit_length(1.0), right.limit_length(1.0)]

func virtual_button(name_: String, down: bool) -> void:
	_virtual = true
	if name_ in ["rt", "lt"]:
		_virtual_triggers[0 if name_ == "rt" else 1] = down
	elif name_ == "g":
		_key(KEY_G, down)
	elif NAMES.has(name_):
		var e := InputEventJoypadButton.new()
		e.device = -2
		e.button_index = NAMES[name_]
		e.pressed = down
		_button(e)

func virtual_off() -> void:
	if not _virtual:
		return
	_sticks = [Vector2.ZERO, Vector2.ZERO]
	_virtual_triggers = [false, false]
	_tick(0.0)
	_virtual = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _input(event: InputEvent) -> void:
	if Engine.has_meta("dev"):
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad = event.device
	if event is InputEventJoypadButton:
		_button(event)

func _button(event: InputEventJoypadButton) -> void:
	if true:
		if event.button_index == JOY_BUTTON_LEFT_STICK:
			if event.pressed:
				_run = not _run
				_key(KEY_SHIFT, _run)
		elif BUTTONS.has(event.button_index):
			_key(BUTTONS[event.button_index], event.pressed)
		elif event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else MOUSE_BUTTON_WHEEL_UP
			wheel.pressed = true
			wheel.position = get_viewport().get_visible_rect().size / 2
			Input.parse_input_event(wheel)

func _process(delta: float) -> void:
	if Engine.has_meta("dev"):
		return
	if _pad >= 0 or _virtual:
		_tick(delta)

func _tick(delta: float) -> void:
	var pad := _pad
	var walk: Vector2 = _sticks[0] if _virtual else Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	_stick(KEY_D, walk.x > 0.4)
	_stick(KEY_A, walk.x < -0.4)
	_stick(KEY_S, walk.y > 0.4)
	_stick(KEY_W, walk.y < -0.4)
	if _virtual and (walk.length() > 0.93) != _run:
		_run = walk.length() > 0.93
		_key(KEY_SHIFT, _run)
	elif _run and walk.length() < DEAD:
		_run = false
		_key(KEY_SHIFT, false)
	var look: Vector2 = _sticks[1] if _virtual else Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	if look.length() > DEAD and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var much := (look.length() - DEAD) / (1.0 - DEAD)
		var move := InputEventMouseMotion.new()
		move.relative = look.normalized() * much * much * LOOK * delta
		move.position = get_viewport().get_visible_rect().size / 2
		Input.parse_input_event(move)
	for i in 2:
		var down: bool = _virtual_triggers[i] if _virtual else Input.get_joy_axis(pad, [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT][i]) > 0.5
		if down != _triggers[i]:
			_triggers[i] = down
			var click := InputEventMouseButton.new()
			click.button_index = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT][i]
			click.pressed = down
			click.position = get_viewport().get_visible_rect().size / 2
			Input.parse_input_event(click)

func _stick(key: Key, on: bool) -> void:
	if _held.get(key, false) != on:
		_held[key] = on
		_key(key, on)

func _key(key: Key, on: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.keycode = key
	press.pressed = on
	Input.parse_input_event(press)

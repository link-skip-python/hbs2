class_name Loading
extends CanvasLayer

const RED := Color(0.78, 0.05, 0.05)
const TIPS := [
	"M slows everything down to a tenth of its speed. M again to go back.",
	"8 is the sniper rifle. Right mouse to look through the scope, hold Shift to hold your breath.",
	"F1 shows every key.",
	"Esc opens the menu: every setting is in there.",
	"Stress (Settings, Game): loud fights make your hands shake and your reloads fumble.",
	"The hospital is north-west of the park, the police station south-east, the mall to the north-east.",
	"The beach is south of the city, the docks east.",
	"Q puts your hands empty. R reloads: the hands do every step of it.",
	"X screws a silencer on the pistol: fewer people hear you.",
]

var game: Node
var _bar := ColorRect.new()
var _bar_back := ColorRect.new()
var _doing := Label.new()
var _percent := Label.new()
var _tip := Label.new()
var _root := Control.new()
var _shown := 0.0
var _tip_time := 0.0
var _tip_at := 0

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var black := ColorRect.new()
	black.color = Color(0.015, 0.008, 0.008)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(black)

	var middle := VBoxContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	middle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	middle.grow_vertical = Control.GROW_DIRECTION_BOTH
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 14)
	_root.add_child(middle)
	var title := HBoxContainer.new()
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_theme_constant_override("separation", 18)
	middle.add_child(title)
	_text(title, "HUMAN BRUTALISING SIMULATOR", 40, Color(0.93, 0.9, 0.87))
	var two := _text(title, "2", 64, RED)
	two.add_theme_constant_override("outline_size", 8)
	two.add_theme_color_override("font_outline_color", Color(0.25, 0, 0))

	_bar_back.color = Color(1, 1, 1, 0.08)
	_bar_back.custom_minimum_size = Vector2(620, 6)
	middle.add_child(_bar_back)
	_bar.color = RED
	_bar.size = Vector2(0, 6)
	_bar_back.add_child(_bar)

	var row := HBoxContainer.new()
	middle.add_child(row)
	_doing = _text(row, "Building the city", 20, Color(0.75, 0.72, 0.7))
	_doing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_percent = _text(row, "0%", 20, Color(0.75, 0.72, 0.7))

	_tip = _text(_root, "", 19, Color(0.55, 0.52, 0.5))
	_tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.position.y -= 80
	_tip_at = randi() % TIPS.size()
	_tip.text = "Tip:  " + TIPS[_tip_at]

func _text(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _process(delta: float) -> void:
	if not is_instance_valid(game):
		queue_free()
		return
	var town = game.get("town")
	var goal: float = town.progress if town else 0.0
	_shown = move_toward(_shown, goal, delta * 0.8) if goal > _shown else _shown
	_bar.size = Vector2(_bar_back.size.x * _shown, 6)
	_percent.text = "%d%%" % int(_shown * 100.0)
	_doing.text = "Building the city" if goal < 0.5 else "Finding the pavements" if goal < 0.6 \
		else "Bringing people out" if goal < 0.95 else "Getting the blood ready"
	_tip_time += delta
	if _tip_time > 6.0:
		_tip_time = 0.0
		_tip_at = (_tip_at + 1) % TIPS.size()
		_tip.text = "Tip:  " + TIPS[_tip_at]
	if game.get("ready_to_play"):
		set_process(false)
		_bar.size.x = _bar_back.size.x
		_percent.text = "100%"
		var fade := create_tween()
		fade.tween_property(_root, "modulate:a", 0.0, 0.6)
		fade.tween_callback(queue_free)

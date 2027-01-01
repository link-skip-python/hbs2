extends Node

const RED := Color(0.78, 0.07, 0.06)
const GAME := "res://game/test.tscn"
const WARNING := "This game contains extreme graphic violence: shootings, blood and gore, dismemberment, exposed organs and people screaming. Everyone in it is a fictional adult. It also has bright flashes and loud sudden noises, which may affect people with photosensitive epilepsy."
const TERMS := """By choosing "I am 18 or older and I agree" you confirm that:
•  You are at least 18 years old, or the legal age for this kind of content where you live.
•  You are choosing to see this content, and you play at your own risk.
•  It is fiction. It does not encourage or approve of hurting anybody in real life.
•  You will stop playing if it upsets you. Gore can be turned down or off in Settings."""

var game: Node3D

var _layer := CanvasLayer.new()
var _page: Control
var _back: ColorRect
var _menu_open := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.layer = 10
	add_child(_layer)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not "--menu" in args:
		_play()
		return
	_backdrop()
	_warning()
	if "--menu" in args:
		_photograph(args)

func _photograph(args: PackedStringArray) -> void:
	var path := "user://menu"
	for a in args:
		if a.begins_with("--shot="):
			path = a.substr(7).trim_suffix(".png")
	var steps := [["warning", func() -> void: pass], ["main", main_menu], ["settings", func() -> void: _settings(main_menu)],
		["play", _play], ["pause", _pause]]
	for step: Array in steps:
		(step[1] as Callable).call()
		await get_tree().create_timer(8.0 if step[0] == "play" else (3.0 if step[0] == "main" else 1.5), true, false, true).timeout
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [path, step[0]])
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE and _menu_open:
		get_viewport().set_input_as_handled()
		_resume()

func _backdrop() -> void:
	_back = ColorRect.new()
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.12;
	vec2 glow_at = vec2(0.78 + sin(t) * 0.06, 0.62 + cos(t * 0.7) * 0.08);
	float glow = exp(-length((uv - glow_at) * vec2(1.6, 1.0)) * 3.2) * (0.75 + 0.25 * sin(TIME * 0.9));
	float side = smoothstep(0.75, 0.0, uv.x) * 0.5;
	vec3 c = vec3(0.018, 0.012, 0.012) + vec3(0.32, 0.02, 0.015) * glow;
	c *= 1.0 - side * 0.6;
	c *= 1.0 - smoothstep(0.35, 0.9, length(uv - 0.5)) * 0.7;
	COLOR = vec4(c, 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = shader
	_back.material = m
	_layer.add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _warning() -> void:
	var box := _new_page(Color(0, 0, 0, 0.0), 980)
	_label(box, "18+  WARNING", 54, RED)
	_label(box, WARNING, 24, Color(0.92, 0.90, 0.88))
	_space(box, 8)
	_label(box, TERMS, 19, Color(0.70, 0.68, 0.66))
	_space(box, 18)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_button(row, "I am 18 or older and I agree", main_menu, 460)
	_button(row, "Leave", get_tree().quit, 200)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func main_menu() -> void:
	_menu_open = false
	get_tree().paused = false
	if game:
		game.queue_free()
		game = null
	if _back == null:
		_backdrop()
	_back.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var page := _new_page(Color(0, 0, 0, 0.0), 1100, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 46)
	page.add_child(row)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var letters: Array[Label] = []
	for ch in "SIMULATOR2":
		var l := _label(column, ch, 84 if ch != "2" else 150, Color(0.95, 0.93, 0.90) if ch != "2" else RED)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if ch == "2":
			l.add_theme_constant_override("outline_size", 10)
			l.add_theme_color_override("font_outline_color", Color(0.25, 0.0, 0.0))

		var holder := Control.new()
		var tall := 82.0 if ch != "2" else 175.0
		holder.custom_minimum_size = Vector2(110, tall)
		column.add_child(holder)
		l.reparent(holder, false)
		var line := l.get_combined_minimum_size().y
		l.size = Vector2(110, line)
		l.set_meta("rest", (tall - line) / 2.0)
		l.position = Vector2(0, (tall - line) / 2.0)
		letters.append(l)
	var two: Label = letters[-1]

	var rule := ColorRect.new()
	rule.color = Color(RED, 0.8)
	rule.custom_minimum_size = Vector2(3, 0)
	rule.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(rule)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	row.add_child(box)
	var small := _label(box, "H U M A N    B R U T A L I S I N G", 30, Color(0.80, 0.77, 0.75))
	small.autowrap_mode = TextServer.AUTOWRAP_OFF
	var bar := ColorRect.new()
	bar.color = RED
	bar.custom_minimum_size = Vector2(420, 4)
	box.add_child(bar)
	_space(box, 30)
	var links: Array[Button] = [_link(box, "Play", _play),
		_link(box, "Settings", func() -> void: _settings(main_menu)),
		_link(box, "Quit", get_tree().quit)]
	_space(box, 60)
	_label(box, "Esc in the game for this menu.  F1 for the keys.", 17, Color(0.5, 0.48, 0.47))
	_title_in(letters, two, links)

func _title_in(letters: Array[Label], two: Label, links: Array[Button]) -> void:
	for l in letters:
		l.modulate.a = 0.0
	for b in links:
		b.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	for i in letters.size():
		var l := letters[i]
		var rest: float = l.get_meta("rest", 0.0)
		l.position.y = rest - 260.0
		var wait := 0.08 * i + (0.25 if l == two else 0.0)
		tw.tween_property(l, "position:y", rest, 0.45).set_delay(wait).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate:a", 1.0, 0.15).set_delay(wait)
	for i in links.size():
		tw.tween_property(links[i], "modulate:a", 1.0, 0.4).set_delay(1.2 + 0.12 * i)
	two.pivot_offset = two.size / 2
	var land := 0.08 * (letters.size() - 1) + 0.25 + 0.3
	tw.tween_property(two, "scale", Vector2(1.25, 1.25), 0.08).set_delay(land)
	tw.tween_property(two, "scale", Vector2.ONE, 0.35).set_delay(land + 0.08).set_trans(Tween.TRANS_BACK)
	tw.tween_property(two, "modulate", Color(2.2, 1.4, 1.4), 0.06).set_delay(land)
	tw.tween_property(two, "modulate", Color.WHITE, 0.6).set_delay(land + 0.06)
	await tw.finished
	while is_instance_valid(two) and two.is_inside_tree():
		await get_tree().create_timer(randf_range(0.6, 2.2), true, false, true).timeout
		if not is_instance_valid(two) or not two.is_inside_tree():
			return
		var l: Label = letters[randi() % (letters.size() - 1)]
		var flick := create_tween()
		for n in randi_range(2, 4):
			flick.tween_property(l, "modulate", Color(1.0, 0.25, 0.2, 0.35), 0.04)
			flick.tween_property(l, "modulate", Color.WHITE, 0.06)
		two.modulate = Color(1.0 + randf() * 0.4, 1.0, 1.0)

func _play() -> void:
	_close()
	if _back:
		_back.visible = false
	game = (load(GAME) as PackedScene).instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	var loading := Loading.new()
	loading.game = game
	add_child(loading)
	if game.has_signal("paused"):
		game.paused.connect(_pause)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pause() -> void:
	if _menu_open:
		return
	_menu_open = true
	get_tree().paused = true
	if game.get("player"):
		game.player.busy = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause_menu()

func _pause_menu() -> void:
	var box := _new_page(Color(0, 0, 0, 0.6), 600, true)
	_label(box, "PAUSED", 64, Color(0.95, 0.93, 0.90))
	var bar := ColorRect.new()
	bar.color = RED
	bar.custom_minimum_size = Vector2(260, 4)
	box.add_child(bar)
	_space(box, 30)
	_link(box, "Resume", _resume)
	_link(box, "Settings", func() -> void: _settings(_pause_menu))
	_link(box, "Main menu", main_menu)
	_link(box, "Quit", get_tree().quit)

func _resume() -> void:
	_menu_open = false
	if game and game.get("player"):
		game.player.busy = false
	get_tree().paused = false
	_close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _settings(back: Callable) -> void:
	Options.new().open(self, back)

func _link(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(420, 64)
	b.add_theme_font_size_override("font_size", 36)
	b.add_theme_color_override("font_color", Color(0.86, 0.84, 0.82))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.25, 0.2))
	b.add_theme_color_override("font_pressed_color", RED)
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.25, 0.2))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0, 0, 0, 0) if state == "normal" else Color(0.78, 0.07, 0.06, 0.10)
		s.content_margin_left = 22
		if state != "normal":
			s.border_width_left = 6
			s.border_color = RED
		b.add_theme_stylebox_override(state, s)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _close() -> void:
	if _page:
		_page.queue_free()
		_page = null

func _new_page(shade: Color, width: float, left := false) -> VBoxContainer:
	_close()
	var back := ColorRect.new()
	back.color = shade
	_layer.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = back
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 110 if left and side == "left" else 30)
	back.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(holder)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if left else Control.SIZE_SHRINK_CENTER
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	holder.add_child(box)
	return box

func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _space(parent: Control, height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	parent.add_child(space)

func _button(parent: Control, text: String, action: Callable, width := 0.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 58)
	_style(button, 25)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _style(button: Button, size: int) -> void:
	button.add_theme_font_size_override("font_size", size)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": Color(0.12, 0.10, 0.10, 0.92), "hover": RED.darkened(0.25), "pressed": RED.darkened(0.5), "focus": Color.TRANSPARENT}[state]
		box.set_corner_radius_all(4)
		box.content_margin_left = 20
		box.content_margin_right = 20
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		if state == "focus":
			box.set_border_width_all(2)
			box.border_color = Color(1, 1, 1, 0.5)
		button.add_theme_stylebox_override(state, box)

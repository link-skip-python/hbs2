class_name ScreenBlood
extends ColorRect

const MOST := 24

var _drops: Array[Vector4] = []
var _look := ShaderMaterial.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.shader = load("res://gore/screen_blood.gdshader")
	material = _look
	visible = false

func splash(amount: int) -> void:
	if not Settings.blood or not Settings.screen_blood:
		return

	var where := Vector2(randf_range(0.1, 0.9), randf_range(0.05, 0.75))
	for i in clampi(amount / 3 + 1, 1, 6):
		if _drops.size() >= MOST:
			_drops.pop_front()
		var at := where + Vector2(randfn(0.0, 0.18), randfn(0.0, 0.14))
		var size := randf_range(0.003, 0.008) if randf() < 0.7 else randf_range(0.009, 0.018)
		_drops.append(Vector4(clampf(at.x, 0.0, 1.0), clampf(at.y, 0.0, 0.9), size, randf_range(0.0, 0.1)))
	visible = true

func clear() -> void:
	_drops.clear()

func _process(delta: float) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		_drops[i].w += delta
		if _drops[i].w > 13.0:
			_drops.remove_at(i)
	visible = not _drops.is_empty()
	if visible:
		_look.set_shader_parameter("count", _drops.size())
		_look.set_shader_parameter("drops", PackedVector4Array(_drops))
		_look.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))

extends Node

signal changed

enum Level { OFF, REDUCED, FULL, CUSTOM }

const FILE := "user://settings.cfg"
const PRESETS := {
	Level.OFF: [false, false, false, false],
	Level.REDUCED: [true, true, false, false],
	Level.FULL: [true, true, true, true],
}

const LOOK := ["upscaling", "sharpen", "clear_motion", "frame_gen", "reflex", "bounce", "detail", "shadows", "mirrors", "beams", "lens", "depth_blur", "hair"]
const LOOKS := [
	[3, 0, 0.4, 0, false, false, false, false, false],
	[3, 0, 0.6, 1, false, false, true, false, false],
	[2, 0, 0.8, 2, true, false, true, true, false],
	[1, 0, 1.0, 3, true, true, true, true, true],
	[1, 1, 2.0, 3, true, true, true, true, true],
]

const KEYS := ["map", "shadows", "mirrors", "blood", "wounds", "brains", "limbs", "screen_blood", "real_insides", "stress", "slow_motion", "bullet_cam", "upscaling", "sharpen", "clear_motion", "frame_gen", "reflex", "bounce", "detail", "brightness", "beams", "lens", "depth_blur", "hair", "body_cam", "look_v", "cam_text", "gray", "show_fps", "volume", "screams", "voices", "guns", "steps", "town", "song_volume", "subtitles", "mouse", "movement", "police", "cant_die", "endless", "big_magazines", "crosshair", "dot", "sniper_assist", "sound_sim", "hrtf", "film", "motion_blur", "sound_arrows", "ear_ringing", "music", "fullscreen", "discord", "discord_calls", "player_name", "internet", "head", "clothes", "weapon", "hints", "hints_seen", "intro_seen", "setup_done"]

var map := "town"

var _gore := {"blood": true, "wounds": true, "brains": true, "limbs": true, "screen_blood": true}
var stream_safe := false
var blood: bool:
	get: return _gore.blood and not stream_safe
	set(on): _gore.blood = on
var wounds: bool:
	get: return _gore.wounds and not stream_safe
	set(on): _gore.wounds = on
var brains: bool:
	get: return _gore.brains and not stream_safe
	set(on): _gore.brains = on
var limbs: bool:
	get: return _gore.limbs and not stream_safe
	set(on): _gore.limbs = on
var screen_blood: bool:
	get: return _gore.screen_blood and not stream_safe
	set(on): _gore.screen_blood = on

func wanted(key: String) -> Variant:
	return _gore[key] if _gore.has(key) else get(key)
var real_insides := false
var stress := false
var bullet_cam := 2
var slow_motion := true
var upscaling := 5
var sharpen := 0.6
var clear_motion := true
var frame_gen := 1
var reflex := 2
var bounce := 0
var detail := 1.0
var brightness := 1.6
var shadows := 3
var mirrors := true
var beams := true
var lens := true
var hair := true
var depth_blur := true
var body_cam := 0
var look_v := 0
var cam_text := false
var gray := false
var show_fps := false
var discord := true
var discord_calls := true
var volume := 0.8
var screams := 0.8
var voices := 0.9
var guns := 0.9
var steps := 0.8
var town := 0.8
var song_volume := 0.9
var subtitles := true
var mouse := 1.0
var movement := 1.0
var police := true
var cant_die := false
var endless := true
var big_magazines := false
var crosshair := false
var dot := true
var sound_sim := true
var film := 0
var motion_blur := false
var sound_arrows := false
var ear_ringing := true
var hrtf := true
var sniper_assist := false
var music := 1
var fullscreen := false
var player_name := ""
var internet := false
var head := "Male_Adult_05"
var clothes := "Male_Adult_05"
var weapon := 0
var hints := true
var hints_seen := ""
var intro_seen := false
var setup_done := false
var had_file := false
var keep_file := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _poor_start():
		return

	var world := AudioServer.bus_count
	AudioServer.add_bus(world)
	AudioServer.set_bus_name(world, "World")
	AudioServer.add_bus(world + 1)
	AudioServer.set_bus_name(world + 1, "Song")
	get_tree().node_added.connect(_to_world)
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Screams")
	AudioServer.add_bus(bus + 1)
	AudioServer.set_bus_name(bus + 1, "Voices")
	AudioServer.add_bus(bus + 2)
	AudioServer.set_bus_name(bus + 2, "Guns")
	AudioServer.add_bus(bus + 3)
	AudioServer.set_bus_name(bus + 3, "Outside")
	AudioServer.add_bus_effect(bus + 3, AudioEffectLowPassFilter.new())
	(AudioServer.get_bus_effect(bus + 3, 0) as AudioEffectLowPassFilter).cutoff_hz = 20000.0
	for b: int in [bus, bus + 1, bus + 2, bus + 3]:
		AudioServer.set_bus_send(b, &"World")
	AudioServer.add_bus(bus + 4)
	AudioServer.set_bus_name(bus + 4, "Megaphone")
	AudioServer.set_bus_send(bus + 4, &"Voices")
	var thin := AudioEffectBandPassFilter.new()
	thin.cutoff_hz = 1500.0
	thin.resonance = 0.8
	var rough := AudioEffectDistortion.new()
	rough.mode = AudioEffectDistortion.MODE_OVERDRIVE
	rough.drive = 0.55
	rough.post_gain = -6.0
	AudioServer.add_bus_effect(bus + 4, rough)
	AudioServer.add_bus_effect(bus + 4, thin)
	AudioServer.add_bus(bus + 5)
	AudioServer.set_bus_name(bus + 5, "Steps")
	AudioServer.set_bus_send(bus + 5, &"World")
	var echo := AudioEffectReverb.new()
	echo.wet = 0.0
	AudioServer.add_bus_effect(bus + 2, echo)

	for b: int in [bus, bus + 2]:
		var squeeze := AudioEffectCompressor.new()
		squeeze.threshold = -16.0
		squeeze.ratio = 6.0
		squeeze.attack_us = 200.0
		squeeze.release_ms = 180.0
		AudioServer.add_bus_effect(b, squeeze)
	var top := AudioEffectHardLimiter.new()
	top.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, top)
	var file := ConfigFile.new()
	if file.load(FILE) == OK or file.load(OS.get_user_data_dir().get_base_dir() + "/Town Square/settings.cfg") == OK:
		had_file = true
		for key: String in KEYS:
			set(key, file.get_value("settings", key, get(key)))
	if look_v < 3:
		body_cam = 0
		look_v = 3
	apply()

func _poor_start() -> bool:
	if not OS.has_feature("template") or DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return false
	if not "--again" in OS.get_cmdline_user_args():
		print("poor graphics: starting again")
		if OS.create_process(OS.get_executable_path(), ["--", "--again"]) > 0:
			get_tree().quit()
			return true
	OS.alert("Your graphics card did not start properly, so the game will look much worse than it should.\n\nRestart your PC. If that does not help, update your graphics driver.", "Human Brutalising Simulator")
	return false

func _to_world(node: Node) -> void:
	if node is AudioStreamPlayer3D or node is AudioStreamPlayer or node is AudioStreamPlayer2D:
		if node.bus == &"Master":
			node.bus = &"World"

func level() -> Level:
	for preset: int in PRESETS:
		if PRESETS[preset] == [_gore.blood, _gore.wounds, _gore.brains, _gore.limbs]:
			return preset as Level
	return Level.CUSTOM

func use_preset(preset: Level) -> void:
	if PRESETS.has(preset):
		blood = PRESETS[preset][0]
		wounds = PRESETS[preset][1]
		brains = PRESETS[preset][2]
		limbs = PRESETS[preset][3]

func look_level() -> int:
	for i in LOOKS.size():
		if _look(i) == LOOK.map(func(key: String) -> Variant: return get(key)):
			return i
	return LOOKS.size()

func use_look(which: int) -> void:
	if which < LOOKS.size():
		for i in LOOK.size():
			set(LOOK[i], _look(which)[i])

func _look(which: int) -> Array:
	var out: Array = LOOKS[which].duplicate()
	if Look.has_dlss():
		var screen := DisplayServer.screen_get_size()

		out[0] = {3: 7, 2: 6, 1: 4 if screen.x * screen.y <= 1920 * 1200 else 5}[out[0]]
	return out

func apply() -> void:
	RenderingServer.global_shader_parameter_set(&"depth_now", 1.0 if detail >= 0.8 else 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Screams"), linear_to_db(maxf(screams, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voices"), linear_to_db(maxf(voices, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Guns"), linear_to_db(maxf(guns, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Steps"), linear_to_db(maxf(steps, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Song"), linear_to_db(maxf(song_volume, 0.0001)))

	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != fullscreen:
		DisplayServer.window_set_mode(mode)
	changed.emit()

func save() -> void:
	if keep_file:
		return
	var file := ConfigFile.new()
	for key: String in KEYS:
		file.set_value("settings", key, wanted(key))
	file.save(FILE)

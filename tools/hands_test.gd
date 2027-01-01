extends Node3D

var _frames := 0
var _out := ""
var _hands: Hands
var _cams: Array[Camera3D] = []
var _shots := ["eye", "side", "top", "right", "left"]

func _ready() -> void:
	_out = OS.get_cmdline_user_args()[0]
	get_window().size = Vector2i(1600, 1000)
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	_hands = Hands.new()
	world.add_child(_hands)
	var gun := Weapon._make_ak()
	world.add_child(gun)
	Grips.hold_ak(_hands, gun, Grips.AK_HIP)
	for i in 5:
		var c := Camera3D.new()
		c.near = 0.01
		world.add_child(c)
		_cams.append(c)
	_cams[0].fov = 75
	_cams[1].projection = Camera3D.PROJECTION_ORTHOGONAL
	_cams[1].size = 1.1
	_cams[1].look_at_from_position(Vector3(2, -0.15, -0.25), Vector3(0, -0.15, -0.25))
	_cams[2].projection = Camera3D.PROJECTION_ORTHOGONAL
	_cams[2].size = 1.1
	_cams[2].look_at_from_position(Vector3(0, 2, -0.25), Vector3(0, -0.15, -0.25), Vector3.FORWARD)
	await get_tree().process_frame
	await get_tree().process_frame
	print(_hands.pose.last)
	var r := _hands.target_r.global_position
	var l := _hands.target_l.global_position
	_cams[3].fov = 40
	_cams[3].look_at_from_position(r + Vector3(0.35, 0.05, 0.05), r)
	_cams[4].fov = 40
	_cams[4].look_at_from_position(l + Vector3(-0.2, -0.25, 0.1), l)

func _process(_delta: float) -> void:
	_frames += 1
	var shot := _frames / 4
	if shot >= _shots.size():
		get_tree().quit()
		return
	if _frames % 4 == 1:
		_cams[shot].make_current()
	if _frames % 4 == 3:
		get_viewport().get_texture().get_image().save_png("%s/hands_%s.png" % [_out, _shots[shot]])

extends SceneTree

var _root: Node3D
var _frames := 0
var _args: PackedStringArray

func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	get_root().size = Vector2i(2400, 1000)
	_root = load(_args[0]).instantiate()
	get_root().add_child(_root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.75, 0.78, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.8
	get_root().add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 60, 0)
	get_root().add_child(sun)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		var only := _args[3].split(",") if _args.size() > 3 else PackedStringArray()
		var all := AABB()
		var parts := {}
		for m: MeshInstance3D in _root.find_children("*", "MeshInstance3D", true, false):
			var key := String(m.get_parent().name)
			if not only.is_empty() and key not in only:
				m.visible = false
				continue
			var box := m.global_transform * m.mesh.get_aabb()
			parts[key] = (parts[key] as AABB).merge(box) if parts.has(key) else box
			all = box if all.size == Vector3.ZERO else all.merge(box)
		var side: Vector3 = {"x": Vector3.RIGHT, "-x": Vector3.LEFT, "y": Vector3.UP}[_args[2] if _args.size() > 2 else "x"]
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = all.size.z * 0.42
		cam.far = 10000
		get_root().add_child(cam)
		cam.look_at_from_position(all.get_center() + side * 1000.0, all.get_center(), Vector3.UP if side != Vector3.UP else Vector3.FORWARD)
		var i := 0
		for key: String in parts:
			var l := Label3D.new()
			l.text = key.replace("_low", "").replace("_001", "")
			l.font_size = 22
			l.pixel_size = all.size.z / 2400.0 * 0.9
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.modulate = Color.from_hsv(fmod(i * 0.13, 1.0), 0.9, 0.55)
			l.outline_size = 6
			get_root().add_child(l)
			l.global_position = (parts[key] as AABB).get_center() + side * 200.0 + Vector3(0, (i % 3) * all.size.y * 0.03, 0)
			i += 1
	if _frames == 6:
		get_root().get_texture().get_image().save_png(_args[1])
		return true
	return false

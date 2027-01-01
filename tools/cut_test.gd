extends Node3D

func _ready() -> void:
	var kinds := ["thigh", "shin", "upper_arm", "forearm", "neck", "waist"]
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.15, 0.15, 0.16)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	for i in kinds.size():
		var kind: String = kinds[i]
		var r: float = Anatomy.SECTIONS[kind].ref
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SIDES := 96
		var rows := [1.0, 0.99, 0.975, 0.95, 0.92, 0.88, 0.83, 0.76, 0.66, 0.55, 0.42, 0.28, 0.14]
		for row in rows.size():
			for k in SIDES:
				var a := TAU * k / SIDES
				var rad := r * (1.0 + 0.06 * sin(a * 2.0)) * (1.0 if kind != "waist" else 1.0)
				var p: Vector2 = Vector2(cos(a), sin(a)) * rad * float(rows[row])
				st.set_uv(p)
				st.set_uv2(Vector2(rad * (1.0 - float(rows[row])), 0))
				st.add_vertex(Vector3(p.x, p.y, 0))
		st.set_uv(Vector2.ZERO)
		st.set_uv2(Vector2(1, 0))
		st.add_vertex(Vector3.ZERO)
		for row in rows.size():
			for k in SIDES:
				var a := row * SIDES + k
				var b := row * SIDES + (k + 1) % SIDES
				var tris := [a, a + SIDES, b, b, a + SIDES, b + SIDES] if row < rows.size() - 1 else [a, rows.size() * SIDES, b]
				for v: int in tris:
					st.add_index(v)
		st.generate_normals()
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = Anatomy.material(kind, 1.0, 0.35)
		m.scale = Vector3.ONE * (0.09 / r)
		m.position = Vector3((i % 3) * 0.2 - 0.2, 0.1 - (i / 3) * 0.2, 0)
		add_child(m)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 0.62)
	cam.fov = 40
	add_child(cam)
	await get_tree().create_timer(1.0).timeout
	var path := "user://cut_test.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()

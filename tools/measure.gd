extends SceneTree

var _root: Node3D

func _initialize() -> void:
	_root = load(OS.get_cmdline_user_args()[0]).instantiate()
	get_root().add_child(_root)

func _process(_delta: float) -> bool:
	var parts := {}
	var all := AABB()
	var first := true
	for m: MeshInstance3D in _root.find_children("*", "MeshInstance3D", true, false):
		var box := _root.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()
		var key := String(m.get_parent().name)
		parts[key] = (parts[key] as AABB).merge(box) if parts.has(key) else box
		all = box if first else all.merge(box)
		first = false
	for key: String in parts:
		var b: AABB = parts[key]
		print("%-16s from %s to %s" % [key, b.position.snapped(Vector3.ONE * 0.001), b.end.snapped(Vector3.ONE * 0.001)])
	print("ALL ", all)
	return true

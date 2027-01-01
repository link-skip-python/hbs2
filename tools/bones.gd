extends SceneTree

var _root: Node

func _initialize() -> void:
	_root = load(OS.get_cmdline_user_args()[0]).instantiate()
	get_root().add_child(_root)

func _process(_delta: float) -> bool:
	for s: Skeleton3D in _root.find_children("*", "Skeleton3D", true, false):
		print(s.get_path(), " bones ", s.get_bone_count())
		for b in s.get_bone_count():
			var p := s.get_bone_parent(b)
			print("%3d %-22s parent %-18s at %s" % [b, s.get_bone_name(b), s.get_bone_name(p) if p >= 0 else "-", s.get_bone_global_rest(b).origin.snapped(Vector3.ONE * 0.001)])
	for m: MeshInstance3D in _root.find_children("*", "MeshInstance3D", true, false):
		print("mesh ", m.name, " surfaces ", m.mesh.get_surface_count())
	return true

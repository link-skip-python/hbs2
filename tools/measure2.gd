extends SceneTree

var _root: Node3D

func _initialize() -> void:
	_root = load(OS.get_cmdline_user_args()[0]).instantiate()
	get_root().add_child(_root)

func _process(_delta: float) -> bool:
	for m: MeshInstance3D in _root.find_children("*", "MeshInstance3D", true, false):
		var v: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var lo := INF
		for p in v:
			lo = minf(lo, p.z)
		var sum := Vector3.ZERO
		var n := 0
		for p in v:
			if p.z < lo + 0.09:
				sum += p
				n += 1
		print(m.name, " aabb ", m.mesh.get_aabb(), " hand middle ", (sum / n).snapped(Vector3.ONE * 0.001))
	return true

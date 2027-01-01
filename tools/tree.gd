extends SceneTree

var _root: Node

func _initialize() -> void:
	_root = load(OS.get_cmdline_user_args()[0]).instantiate()
	get_root().add_child(_root)

func _process(_delta: float) -> bool:
	_show(_root, 0)
	return true

func _show(n: Node, depth: int) -> void:
	var extra := ""
	if n is Node3D:
		extra = " at %s (global %s)" % [(n as Node3D).position.snapped(Vector3.ONE * 0.001), (n as Node3D).global_position.snapped(Vector3.ONE * 0.001)]
	if n is Skeleton3D:
		var s := n as Skeleton3D
		for b in s.get_bone_count():
			if "hand" in s.get_bone_name(b).to_lower() or "arm" in s.get_bone_name(b).to_lower():
				extra += "\n%s  bone %s %s" % ["  ".repeat(depth), s.get_bone_name(b), s.get_bone_global_pose(b).origin.snapped(Vector3.ONE * 0.001)]
	print("  ".repeat(depth), n.name, " [", n.get_class(), "]", extra)
	for c in n.get_children():
		_show(c, depth + 1)

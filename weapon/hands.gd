class_name Hands
extends Node3D

const EYE := Vector3(0.0, 1.686, 0.10)
const ARM_BONES := ["UpperArm", "Forearm", "Hand", "Finger"]

static var _arms_mesh: ArrayMesh
static var _skin: Skin

var skeleton: Skeleton3D
var view: MeshInstance3D
var pose: HandsPose
var target_l: Node3D
var target_r: Node3D
static var GRIP_R := PackedFloat32Array([0.9, 0.45, 1.5, 1.55, 1.6])

var curl_l := PackedFloat32Array([0.5, 1.2, 1.3, 1.35, 1.4])
var curl_r := GRIP_R
var reach_l := 1.0
var reach_r := 1.0

var stance := -0.55

var shoulder_l := Vector3(-0.02, 0.0, 0.06)
var shoulder_r := Vector3(0.0, 0.0, 0.0)

var follow: Node3D

func _init() -> void:
	name = "Hands"
	var body: Node3D = load("res://player/Male_Adult_05.fbx").instantiate()
	var found: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var source: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	if _arms_mesh == null:
		_skin = source.skin
		_arms_mesh = _only_arms(source, found)
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	for b in found.get_bone_count():
		skeleton.add_bone(found.get_bone_name(b))
	for b in found.get_bone_count():
		skeleton.set_bone_parent(b, found.get_bone_parent(b))
		skeleton.set_bone_rest(b, found.get_bone_rest(b))
		skeleton.set_bone_pose(b, found.get_bone_rest(b))
	body.free()
	add_child(skeleton)
	view = MeshInstance3D.new()
	view.name = "Arms"
	view.mesh = _arms_mesh
	view.skin = _skin
	skeleton.add_child(view)
	view.skeleton = NodePath("..")
	var look := StandardMaterial3D.new()
	look.resource_name = "arms_m009_body"
	look.albedo_texture = load("res://player/m009_body_color.webp")
	look.roughness = 0.75
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	view.material_override = look
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pose = HandsPose.new()
	pose.hands = self
	skeleton.add_child(pose)
	target_l = Node3D.new()
	target_l.name = "TargetL"
	target_r = Node3D.new()
	target_r.name = "TargetR"
	add_child(target_l)
	add_child(target_r)
	_place_body()

func _place_body() -> void:
	var turn := Basis(Vector3.UP, PI + stance)
	skeleton.transform = Transform3D(turn, -(turn * EYE))

func _process(_delta: float) -> void:
	_place_body()
	if follow:
		global_transform = follow.global_transform

static func _only_arms(source: MeshInstance3D, skel: Skeleton3D) -> ArrayMesh:
	var arm := {}
	for i in source.skin.get_bind_count():
		var bone_name := String(source.skin.get_bind_name(i))
		var b := source.skin.get_bind_bone(i) if bone_name.is_empty() else skel.find_bone(bone_name)
		bone_name = skel.get_bone_name(b)
		arm[i] = ARM_BONES.any(func(part: String) -> bool: return part in bone_name)
	var out := ArrayMesh.new()
	for s in source.mesh.get_surface_count():
		var a := source.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / verts.size()
		var keep := PackedByteArray()
		keep.resize(verts.size())
		for v in verts.size():
			var on := 0.0
			for k in per:
				if arm.get(bones[v * per + k], false):
					on += weights[v * per + k]
			keep[v] = 1 if on > 0.5 else 0
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, index.size(), 3):
			if keep[index[t]] and keep[index[t + 1]] and keep[index[t + 2]]:
				kept.append_array([index[t], index[t + 1], index[t + 2]])
		if kept.is_empty():
			continue
		a[Mesh.ARRAY_INDEX] = kept
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	return out

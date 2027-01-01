class_name Inner
extends MeshInstance3D

const BONES := ["pelvis", "spine", "chest", "neck", "head", "upper_arm_L", "forearm_L", "hand_L", "thigh_L", "shin_L", "foot_L",
	"upper_arm_R", "forearm_R", "hand_R", "thigh_R", "shin_R", "foot_R"]
const FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT \
	| Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT \
	| Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT

const PLANE_BONES := ["neck", "", "", "", "", "spine", ""]

static var _base := {}
static var _meshes := {}
static var _building := {}
static var _shader: Shader
static var _back_shader: Shader
static var _loading := Mutex.new()
static var _volumes := {}
static var _volume_waits := {}

var body: Body
var shares: Array[ShaderMaterial] = []
var frozen: Array[Transform3D] = []
var plane_bones: Array[int] = [-1, -1, -1, -1, -1, -1, -1]
var _cams := PackedVector4Array()
var _to_world: Array[Projection] = []
var _to_rest: Array[Projection] = []
var _centers := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _sides := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _ups := _sides.duplicate()
var _ring := PackedFloat32Array()
var _volume := {}

func set_ring(i: int, ring: Dictionary) -> void:
	if _ring.is_empty():
		_ring.resize(252)
	var c: Vector3 = ring.center
	_centers[i] = Vector4(c.x, c.y, c.z, 1.0)
	_sides[i] = ring.side
	_ups[i] = ring.up
	for k in 36:
		_ring[i * 36 + k] = ring.radii[k]

func copy_rings(from: Inner) -> void:
	_centers = from._centers.duplicate()
	_sides = from._sides.duplicate()
	_ups = from._ups.duplicate()
	_ring = from._ring.duplicate()

func _share(m: ShaderMaterial) -> void:
	if not _volume.is_empty() and m.get_shader_parameter("anat_atlas") != _volume.atlas:
		m.set_shader_parameter("anat_index", _volume.index)
		m.set_shader_parameter("anat_atlas", _volume.atlas)
		m.set_shader_parameter("anat_origin", _volume.origin)
		m.set_shader_parameter("anat_bricks", _volume.bricks)
		m.set_shader_parameter("anat_atlas_n", _volume.atlas_n)
	m.set_shader_parameter("cams", _cams)
	m.set_shader_parameter("cap_world", _to_world)
	m.set_shader_parameter("cap_rest", _to_rest)
	m.set_shader_parameter("cap_center", _centers)
	m.set_shader_parameter("cap_side", _sides)
	m.set_shader_parameter("cap_up", _ups)
	if not _ring.is_empty():
		m.set_shader_parameter("cap_ring", _ring)

static func available(avatar: String) -> bool:
	return has_volume(avatar) or FileAccess.file_exists("res://gore/anatomy/base.bin") and FileAccess.file_exists("res://gore/anatomy/%s.bin" % avatar)

static func has_volume(avatar: String) -> bool:
	return FileAccess.file_exists("res://gore/anatomy/%s.vox" % avatar)

static func _wants_mesh(avatar: String) -> bool:
	return not has_volume(avatar) or "--innermesh" in OS.get_cmdline_user_args()

static func warm(avatar: String) -> void:
	if has_volume(avatar):
		volume_of(avatar, func(_v: Dictionary) -> void: pass)
	if _wants_mesh(avatar):
		mesh_of(avatar, func(_m: ArrayMesh) -> void: pass)

static func volume_of(avatar: String, done: Callable) -> void:
	if _volumes.has(avatar):
		done.call(_volumes[avatar])
		return
	if _volume_waits.has(avatar):
		_volume_waits[avatar].append(done)
		return
	_volume_waits[avatar] = [done]
	WorkerThreadPool.add_task(func() -> void:
		var read := _read_volume(avatar)
		(func() -> void:
			var v := {}
			if not read.is_empty():
				var head: Dictionary = read.head
				var nb: Array = head.bricks
				var an: Array = head.atlas
				var b: int = head.brick
				var index := ImageTexture3D.new()
				index.create(Image.FORMAT_RF, int(nb[0]), int(nb[1]), int(nb[2]), false, read.index)
				var atlas := ImageTexture3D.new()
				atlas.create(Image.FORMAT_R8, int(an[0]) * b, int(an[1]) * b, int(an[2]) * b, false, read.atlas)
				var o: Array = head.origin
				v = {"index": index, "atlas": atlas, "origin": Vector4(o[0], o[1], o[2], head.voxel),
					"bricks": Vector3(nb[0], nb[1], nb[2]), "atlas_n": Vector3(an[0], an[1], an[2])}
			_volumes[avatar] = v
			for wait: Callable in _volume_waits[avatar]:
				if wait.is_valid():
					wait.call(v)
			_volume_waits.erase(avatar)).call_deferred())

static func _read_volume(avatar: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes("res://gore/anatomy/%s.vox" % avatar)
	if bytes.is_empty():
		return {}
	var size := bytes.decode_u32(0)
	var head: Dictionary = JSON.parse_string(bytes.slice(4, 4 + size).get_string_from_utf8())
	var raw := bytes.slice(4 + size).decompress(int(head.size), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(head.size):
		push_warning("anatomy volume of %s did not unpack" % avatar)
		return {}
	var nb: Array = head.bricks
	var an: Array = head.atlas
	var b: int = head.brick
	var index: Array[Image] = []
	var plane := int(nb[0]) * int(nb[1]) * 4
	for z in int(nb[2]):
		index.append(Image.create_from_data(int(nb[0]), int(nb[1]), false, Image.FORMAT_RF, raw.slice(z * plane, (z + 1) * plane)))
	var at := plane * int(nb[2])
	var w := int(an[0]) * b
	var h := int(an[1]) * b
	var atlas: Array[Image] = []
	for z in int(an[2]) * b:
		atlas.append(Image.create_from_data(w, h, false, Image.FORMAT_R8, raw.slice(at + z * w * h, at + (z + 1) * w * h)))
	return {"head": head, "index": index, "atlas": atlas}

func _use_volume(avatar: String) -> void:
	if not has_volume(avatar):
		return
	var id := get_instance_id()
	volume_of(avatar, func(v: Dictionary) -> void:
		if is_instance_id_valid(id):
			(instance_from_id(id) as Inner)._volume = v)

static func mesh_of(avatar: String, done: Callable, part := -1) -> void:
	var key := "%s/%d" % [avatar, part]
	if _meshes.has(key):
		done.call(_meshes[key])
		return
	if _building.has(key):
		_building[key].append(done)
		return
	_building[key] = [done]
	WorkerThreadPool.add_task(func() -> void:
		var built := _build(avatar, part)
		(func() -> void:
			_meshes[key] = built
			for wait: Callable in _building[key]:
				if wait.is_valid():
					wait.call(built)
			_building.erase(key)).call_deferred())

static func _load_base() -> Dictionary:
	_loading.lock()
	if _base.is_empty():
		var bytes := FileAccess.get_file_as_bytes("res://gore/anatomy/base.bin")
		var size := bytes.decode_u32(0)
		var head: Dictionary = JSON.parse_string(bytes.slice(4, 4 + size).get_string_from_utf8())
		var v: int = head.vertices
		var t: int = head.triangles
		var at := 4 + size
		var out := {"head": head}
		out.index = bytes.slice(at, at + t * 12).to_int32_array()
		at += t * 12
		out.bones = bytes.slice(at, at + v * 16).to_int32_array()
		at += v * 16
		out.weights = bytes.slice(at, at + v * 16).to_float32_array()
		at += v * 16
		out.positions = bytes.slice(at, at + v * 12).to_vector3_array()
		at += v * 12
		out.normals = bytes.slice(at, at + v * 12).to_vector3_array()
		at += v * 12
		out.limbs = bytes.slice(at, at + v * 16).to_float32_array()
		at += v * 16
		out.extra = bytes.slice(at, at + v * 16).to_float32_array()
		at += v * 16
		out.parts = []
		for k in 5:
			var count := bytes.decode_s32(at)
			var tris := bytes.decode_s32(at + 4)
			at += 8
			var ids := bytes.slice(at, at + count * 4).to_int32_array()
			at += count * 4
			out.parts.append([ids, bytes.slice(at, at + tris * 12).to_int32_array()])
			at += tris * 12
		_base = out
	_loading.unlock()
	return _base

static func _build(avatar: String, part := -1) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(avatar, part), [], {}, FORMAT)
	return mesh

static func _arrays(avatar: String, part := -1) -> Array:
	var base := _load_base()
	var v: int = base.head.vertices
	var positions: PackedVector3Array = base.positions
	if avatar != base.head.reference:
		positions = positions.duplicate()
		var bytes := FileAccess.get_file_as_bytes("res://gore/anatomy/%s.bin" % avatar)
		var moved := Image.create_from_data(v, 1, false, Image.FORMAT_RGBH, bytes)
		moved.convert(Image.FORMAT_RGBF)
		var by := moved.get_data().to_vector3_array()
		for i in v:
			positions[i] += by[i]
	var normals: PackedVector3Array = base.normals
	var bones: PackedInt32Array = base.bones
	var weights: PackedFloat32Array = base.weights
	var limbs: PackedFloat32Array = base.limbs
	var extra: PackedFloat32Array = base.extra
	var index: PackedInt32Array = base.index
	if part >= 0:
		var ids: PackedInt32Array = base.parts[part][0]
		index = base.parts[part][1]
		var n := ids.size()
		var p2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var b2 := PackedInt32Array()
		var w2 := PackedFloat32Array()
		var l2 := PackedFloat32Array()
		var e2 := PackedFloat32Array()
		p2.resize(n)
		n2.resize(n)
		b2.resize(n * 4)
		w2.resize(n * 4)
		l2.resize(n * 4)
		e2.resize(n * 4)
		for i in n:
			var from := ids[i]
			p2[i] = positions[from]
			n2[i] = normals[from]
			for k in 4:
				b2[i * 4 + k] = bones[from * 4 + k]
				w2[i * 4 + k] = weights[from * 4 + k]
				l2[i * 4 + k] = limbs[from * 4 + k]
				e2[i * 4 + k] = extra[from * 4 + k]
		positions = p2
		normals = n2
		bones = b2
		weights = w2
		limbs = l2
		extra = e2
	var rest := Image.create_from_data(positions.size(), 1, false, Image.FORMAT_RGBF, positions.to_byte_array())
	rest.convert(Image.FORMAT_RGBAF)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_CUSTOM0] = rest.get_data().to_float32_array()
	arrays[Mesh.ARRAY_CUSTOM1] = limbs
	arrays[Mesh.ARRAY_CUSTOM2] = extra
	arrays[Mesh.ARRAY_INDEX] = index
	return arrays

static func into(p_body: Body) -> Inner:
	var inner := Inner.new()
	inner.body = p_body
	inner.name = "Inner"
	inner.layers = 2
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner.visibility_range_end = 45.0
	p_body.skeleton.add_child(inner)
	inner.skeleton = NodePath("..")
	inner.skin = _skin_of(p_body.skeleton)
	inner.material_override = material()
	inner._use_volume(p_body.avatar)
	if not _wants_mesh(p_body.avatar):
		return inner
	var id := inner.get_instance_id()
	mesh_of(p_body.avatar, func(m: ArrayMesh) -> void:
		if is_instance_id_valid(id):
			(instance_from_id(id) as Inner).mesh = m)
	return inner

static func on_piece(piece: Node3D, from: Body, skins: Array[Transform3D], limb: int) -> Inner:
	var inner := Inner.new()
	inner.name = "Inner"
	inner.layers = 2
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner.visibility_range_end = 45.0
	inner.material_override = material()
	inner.frozen = skins
	if from.inner:
		inner.plane_bones = from.inner.plane_bones.duplicate()
		inner.copy_rings(from.inner)
	piece.add_child(inner)
	inner._use_volume(from.avatar)
	if not _wants_mesh(from.avatar):
		return inner
	var to_skeleton := PackedInt32Array()
	for b: String in BONES:
		to_skeleton.append(from.skeleton.find_bone(b))
	var avatar := from.avatar
	var id := inner.get_instance_id()
	WorkerThreadPool.add_task(func() -> void:
		var arrays := _arrays(avatar, limb)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for i in points.size():
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			for k in range(i * 4, i * 4 + 4):
				var w := weights[k]
				if w > 0.0:
					var t := skins[to_skeleton[bones[k]]]
					p += t * points[i] * w
					n += t.basis * normals[i] * w
			points[i] = p
			normals[i] = n.normalized()
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, FORMAT)
		(func() -> void:
			if is_instance_id_valid(id):
				(instance_from_id(id) as Inner).mesh = mesh).call_deferred())
	return inner

static func material() -> ShaderMaterial:
	if _shader == null:
		var code: String = (load("res://gore/inner.gdshader") as Shader).code
		_shader = Shader.new()
		_shader.code = code.replace("cull_disabled", "cull_back")
		_back_shader = Shader.new()
		_back_shader.code = code.replace("render_mode cull_disabled", "#define BACK\nrender_mode cull_front")
	var m := ShaderMaterial.new()
	m.shader = _shader
	if "--noback" in OS.get_cmdline_user_args():
		return m
	m.next_pass = ShaderMaterial.new()
	(m.next_pass as ShaderMaterial).shader = _back_shader
	return m

func param(key: String, value: Variant) -> void:
	var m := material_override as ShaderMaterial
	while m:
		m.set_shader_parameter(key, value)
		m = m.next_pass as ShaderMaterial

static func _skin_of(skeleton: Skeleton3D) -> Skin:
	var skin := Skin.new()
	for b: String in BONES:
		skin.add_named_bind(b, skeleton.get_bone_global_rest(skeleton.find_bone(b)).affine_inverse())
	return skin

func _ready() -> void:
	var skeleton := get_parent() as Skeleton3D
	if skeleton:
		skeleton.skeleton_updated.connect(_posed)
	_cams.resize(7)
	for i in 7:
		_to_world.append(Projection.IDENTITY)
		_to_rest.append(Projection.IDENTITY)

var _bones := {}

func _posed() -> void:
	var skeleton := get_parent() as Skeleton3D
	for b in plane_bones:
		if b >= 0:
			_bones[b] = skeleton.global_transform * skeleton.get_bone_global_pose(b) * skeleton.get_bone_global_rest(b).affine_inverse()

func plane_to_world(i: int) -> Transform3D:
	return Transform3D(_to_world[i])

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or (mesh == null and _volume.is_empty()):
		return
	var eye := camera.global_position
	var skeleton := get_parent() as Skeleton3D
	for i in 7:
		var b := plane_bones[i]
		if b < 0:
			_cams[i] = Vector4.ZERO
			continue
		var to_world: Transform3D
		if not frozen.is_empty():
			to_world = global_transform * frozen[b]
		elif skeleton:
			if not _bones.has(b):
				_posed()
			to_world = _bones[b]
		else:
			continue
		var at := to_world.affine_inverse() * eye
		_cams[i] = Vector4(at.x, at.y, at.z, 1.0)
		_to_world[i] = Projection(to_world)
		_to_rest[i] = Projection(to_world.affine_inverse())
	var m := material_override as ShaderMaterial
	while m:
		_share(m)
		m = m.next_pass as ShaderMaterial
	if body:
		for s in body.mesh.mesh.get_surface_count():
			var skin_m := body.mesh.get_surface_override_material(s) as ShaderMaterial
			if skin_m:
				_share(skin_m)
	for shared in shares:
		_share(shared)

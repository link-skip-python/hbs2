class_name GunSmoke
extends Node3D

const SOOT := {Weapon.PISTOL: 0.17, Weapon.HANDGUN: 0.17, Weapon.SMG: 0.07, Weapon.RIFLE: 0.09, Weapon.MG: 0.05,
		Weapon.MINIGUN: 0.035, Weapon.REVOLVER: 0.30, Weapon.SNIPER: 0.45, Weapon.SHOTGUN: 0.45, Weapon.SPAS: 0.45,
		Weapon.RPG: 1.0}
const LIFE := 2.6
const EVERY := 1.0 / 45.0
const MOST := 130
const STRANDS := [[0.0, 1.0], [0.0035, 0.55]]

var _soot := 0.0
var _clock := 0.0
var _due := 0.0
var _air := FastNoiseLite.new()
var _mesh := ImmediateMesh.new()
var _view := MeshInstance3D.new()

var _at: Array[PackedVector3Array] = []
var _age: Array[PackedFloat32Array] = []
var _strength: Array[PackedFloat32Array] = []
var _born: Array[PackedFloat32Array] = []
var _joined: Array[PackedByteArray] = []
var _last := Vector3.INF
const FOG_POINTS := 24
const PUFFS := 4
var _fog := FogVolume.new()
var _fog_mat := ShaderMaterial.new()
var _foggy := false
var _owed := 0.0

var _puffs: Array = []

func _init() -> void:
	_air.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_air.frequency = 1.0
	_air.seed = 7
	for s in STRANDS.size():
		_at.append(PackedVector3Array())
		_age.append(PackedFloat32Array())
		_strength.append(PackedFloat32Array())
		_born.append(PackedFloat32Array())
		_joined.append(PackedByteArray())
	_view.mesh = _mesh
	_view.top_level = true
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.extra_cull_margin = 4.0
	_view.material_override = _material()
	add_child(_view)
	_fog_mat.shader = _fog_shader()
	_fog.material = _fog_mat
	_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_fog.top_level = true
	_fog.visible = false
	add_child(_fog)

static func _fog_shader() -> Shader:
	var shader := Shader.new()
	shader.code = """
shader_type fog;
uniform vec4 points[24];          // along the stream: where, and how wide
uniform float strengths[24];
uniform int count = 0;
uniform vec4 puffs[4];            // the clouds a shot leaves: where, and how wide
uniform float puff_strengths[4];
uniform float thickness = 300.0;
uniform vec3 lift = vec3(0.05);   // a little light of its own, so it is not black in the shade

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fog() {
	vec3 p = WORLD_POSITION;
	float d = 0.0;
	for (int i = 0; i < count - 1; i++) {
		vec3 a = points[i].xyz;
		vec3 ab = points[i + 1].xyz - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-7), 0.0, 1.0);
		float r = mix(points[i].w, points[i + 1].w, t);
		vec3 q = a + ab * t - p;
		d += mix(strengths[i], strengths[i + 1], t) * exp(-dot(q, q) / (r * r));
	}
	for (int i = 0; i < 4; i++) {
		if (puff_strengths[i] > 0.0) {
			vec3 q = p - puffs[i].xyz;
			d += puff_strengths[i] * exp(-dot(q, q) / (puffs[i].w * puffs[i].w));
		}
	}
	vec3 n = p * 26.0 - vec3(0.0, TIME * 1.1, 0.0);
	float torn = smoothstep(0.22, 0.8, noise(n) * 0.6 + noise(n * 2.3 + 7.1) * 0.4);
	DENSITY = thickness * d * torn;
	ALBEDO = vec3(0.82, 0.82, 0.84);
	EMISSION = lift * DENSITY;    // light given off per metre, so it has to grow with the smoke for it to look this bright
}
"""
	return shader

static func _material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
varying float strength;

void vertex() {
	strength = COLOR.a;
}

void fragment() {
	// across the ribbon: soft at both edges; along it the texture moves with the smoke, so the wisps stay put on it
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float edge = smoothstep(0.0, 0.85, across);
	float big = texture(wisps, vec2(UV.x * 0.35 + UV.y * 0.11, UV.y * 0.9)).r;
	float fine = texture(wisps, vec2(UV.x * 0.9 - UV.y * 0.05, UV.y * 2.7 + 0.37)).r;
	float torn = smoothstep(0.12, 0.7, big * 0.65 + fine * 0.45);
	ALBEDO = vec3(0.74, 0.745, 0.76);
	NORMAL = vec3(0.0, 0.0, 1.0);
	ROUGHNESS = 1.0;
	ALPHA = clamp(strength * edge * torn, 0.0, 1.0);
}
"""
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var texture := NoiseTexture2D.new()
	texture.width = 128
	texture.height = 256
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wisps", texture)
	return mat

func shot(which: int) -> void:
	_soot = minf(1.0, _soot + float(SOOT.get(which, 0.0)))
	_owed = minf(1.0, _owed + 0.25 + 1.6 * float(SOOT.get(which, 0.0)))

func clear() -> void:
	_soot = 0.0
	for s in STRANDS.size():
		_at[s].clear()
		_age[s].clear()
		_strength[s].clear()
		_born[s].clear()
		_joined[s].clear()
	_last = Vector3.INF
	_mesh.clear_surfaces()
	_puffs.clear()
	_owed = 0.0
	_fog.visible = false

func run(delta: float, at: Vector3) -> void:
	position = at
	_clock += delta
	_soot = maxf(0.0, _soot - delta * lerpf(0.045, 0.12, _soot))
	var mouth := global_position
	_due -= delta
	if _soot > 0.02 and _due <= 0.0:
		_due = EVERY
		var jumped := _last == Vector3.INF or _last.distance_to(mouth) > 0.25
		_last = mouth
		for s in STRANDS.size():
			var spin := _clock * 5.0 + s * PI
			var off := Vector3(cos(spin), 0.0, sin(spin)) * float(STRANDS[s][0])
			_let_go(s, mouth + off, _soot * float(STRANDS[s][1]), not jumped)
	elif _soot <= 0.02:
		_last = Vector3.INF
	_drift(delta)
	var world := get_viewport().find_world_3d()
	_foggy = world != null and world.environment != null and world.environment.volumetric_fog_enabled
	if _foggy:

		var env := world.environment
		var base := env.ambient_light_color if env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR else Color(0.62, 0.64, 0.68)
		var lift := base * 1.5 * env.ambient_light_energy * (0.3 + 0.7 * env.ambient_light_sky_contribution)
		_fog_mat.set_shader_parameter("lift", Vector3(lift.r, lift.g, lift.b))
	_puff(delta, mouth)
	_draw()
	_cloud()

func _let_go(s: int, where: Vector3, strength: float, joins: bool) -> void:
	if _at[s].size() >= MOST:
		_at[s].remove_at(0)
		_age[s].remove_at(0)
		_strength[s].remove_at(0)
		_born[s].remove_at(0)
		_joined[s].remove_at(0)
	_at[s].append(where)
	_age[s].append(0.0)
	_strength[s].append(strength)
	_born[s].append(_clock)
	_joined[s].append(1 if joins and _at[s].size() > 1 else 0)

func _drift(delta: float) -> void:
	var slow := _clock * 0.45
	for s in STRANDS.size():
		var gone := 0
		for i in _at[s].size():
			var age := _age[s][i] + delta
			_age[s][i] = age
			if age > LIFE:
				gone = i + 1
				continue
			var p := _at[s][i]

			var rise := 0.05 + 0.16 * minf(age, 1.4)
			var curl := 0.06 + 0.32 * age
			var q := p * 5.0
			var side := Vector3(_air.get_noise_3d(q.x, q.y - slow, q.z + 11.0), 0.0,
					_air.get_noise_3d(q.x + 23.0, q.y - slow, q.z))
			_at[s][i] = p + (Vector3(0.012, rise, 0.0) + side * curl) * delta
		if gone > 0:
			_at[s] = _at[s].slice(gone)
			_age[s] = _age[s].slice(gone)
			_strength[s] = _strength[s].slice(gone)
			_born[s] = _born[s].slice(gone)
			_joined[s] = _joined[s].slice(gone)
			if not _joined[s].is_empty():
				_joined[s][0] = 0

func _draw() -> void:
	_mesh.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var begun := false
	for s in STRANDS.size():
		var at := _at[s]
		for i in range(1, at.size()):
			if _joined[s][i] == 0:
				continue
			if not begun:
				_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
				begun = true
			var a := _edge(s, i - 1, at[i] - at[i - 1], eye)
			var b := _edge(s, i, at[mini(i + 1, at.size() - 1)] - at[i - 1], eye)
			_quad(a, b)
	if begun:
		_mesh.surface_end()

func _edge(s: int, i: int, along: Vector3, eye: Vector3) -> Array:
	var p := _at[s][i]
	var age := _age[s][i]
	var width := 0.0018 + 0.016 * age + 0.006 * age * age
	var side := along.cross(eye - p).normalized() * width
	var fade := smoothstep(0.0, 0.12, age) * pow(maxf(0.0, 1.0 - age / LIFE), 1.4)

	var alpha := minf(1.0, _strength[s][i] * 1.6) * fade / (1.0 + 1.2 * age)
	if _foggy:
		alpha *= lerpf(0.8, 0.12, smoothstep(0.15, 0.9, age))
	return [p - side, p + side, Color(1, 1, 1, alpha), _born[s][i] * 1.1]

func _quad(a: Array, b: Array) -> void:
	var corners := [[a[0], 0.0, a], [a[1], 1.0, a], [b[1], 1.0, b], [a[0], 0.0, a], [b[1], 1.0, b], [b[0], 0.0, b]]
	for c: Array in corners:
		_mesh.surface_set_color(c[2][2])
		_mesh.surface_set_uv(Vector2(c[1], c[2][3]))
		_mesh.surface_add_vertex(c[0])

func _puff(delta: float, mouth: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if _owed > 0.0 and camera:
		var ahead := -camera.global_basis.z
		if _puffs.size() >= PUFFS:
			_puffs.pop_front()
		_puffs.append([mouth + ahead * 0.05, ahead * randf_range(0.5, 0.8) + Vector3.UP * 0.05, 0.0, _owed])
		_owed = 0.0
	for i in range(_puffs.size() - 1, -1, -1):
		var puff: Array = _puffs[i]
		puff[2] += delta
		if puff[2] > 2.2:
			_puffs.remove_at(i)
			continue
		puff[1] = (puff[1] as Vector3) * exp(-3.5 * delta) + Vector3(0.01, 0.12, 0.0) * delta
		puff[0] = (puff[0] as Vector3) + (puff[1] as Vector3) * delta

func _puff_width(puff: Array) -> float:
	return 0.025 + 0.22 * pow(float(puff[2]), 0.7)

func _cloud() -> void:
	if not _foggy:
		_fog.visible = false
		return
	var at := _at[0]
	var points := PackedVector4Array()
	var strengths := PackedFloat32Array()
	points.resize(FOG_POINTS)
	strengths.resize(FOG_POINTS)
	var low := Vector3.INF
	var high := -Vector3.INF
	var count := 0
	var step := maxi(1, ceili(at.size() / float(FOG_POINTS)))
	var i := 0
	while i < at.size() and count < FOG_POINTS:
		var age := _age[0][i]
		var width := 0.005 + 0.024 * age + 0.012 * age * age
		var fade := smoothstep(0.0, 0.1, age) * pow(maxf(0.0, 1.0 - age / LIFE), 1.2)
		var strength := _strength[0][i] * fade * 0.007 / width
		if _joined[0][i] == 0:
			strength = 0.0
		points[count] = Vector4(at[i].x, at[i].y, at[i].z, width)
		strengths[count] = strength
		low = low.min(at[i] - Vector3.ONE * width * 2.5)
		high = high.max(at[i] + Vector3.ONE * width * 2.5)
		count += 1
		i += step
	var puffs := PackedVector4Array()
	var puff_strengths := PackedFloat32Array()
	puffs.resize(PUFFS)
	puff_strengths.resize(PUFFS)
	for k in _puffs.size():
		var puff: Array = _puffs[k]
		var width := _puff_width(puff)
		var where: Vector3 = puff[0]
		puffs[k] = Vector4(where.x, where.y, where.z, width)
		puff_strengths[k] = float(puff[3]) * pow(maxf(0.0, 1.0 - float(puff[2]) / 2.2), 2.0) * 0.01 / width
		low = low.min(where - Vector3.ONE * width * 2.5)
		high = high.max(where + Vector3.ONE * width * 2.5)
	if count < 2 and _puffs.is_empty():
		_fog.visible = false
		return
	_fog.visible = true
	_fog.global_transform = Transform3D(Basis.IDENTITY, (low + high) * 0.5)
	_fog.size = (high - low).max(Vector3.ONE * 0.05)
	_fog_mat.set_shader_parameter("points", points)
	_fog_mat.set_shader_parameter("strengths", strengths)
	_fog_mat.set_shader_parameter("count", count)
	_fog_mat.set_shader_parameter("puffs", puffs)
	_fog_mat.set_shader_parameter("puff_strengths", puff_strengths)

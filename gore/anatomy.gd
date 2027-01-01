class_name Anatomy

enum { ARTERY = 1, VEIN, NERVE, BONE, TRACHEA, GULLET, CORD, VERTEBRA, THYROID, GUT, KIDNEY, CAVITY, TENDON }

const SECTIONS := {
	"thigh": {"ref": 0.075, "fat": 0.011,
		"items": [
			[0.004, 0.004, 0.0145, BONE],
			[0.030, 0.018, 0.0042, ARTERY],
			[0.027, 0.008, 0.0055, VEIN],
			[0.036, 0.023, 0.0012, NERVE],
			[0.014, -0.014, 0.0028, ARTERY],
			[0.018, -0.017, 0.0032, VEIN],
			[-0.004, -0.036, 0.0065, NERVE],
			[-0.012, -0.020, 0.0014, ARTERY],
			[0.064, -0.004, 0.0028, VEIN],
		],
		"muscles": [
			[0.0, 0.052, 0.9], [-0.004, 0.026, 1.0], [-0.042, 0.018, 0.95], [0.030, 0.036, 1.05],
			[0.050, 0.020, 1.1], [0.060, -0.020, 1.0], [0.040, 0.000, 0.92], [0.030, -0.030, 0.97],
			[0.020, -0.050, 1.08], [0.004, -0.060, 0.9], [-0.024, -0.050, 1.0], [-0.030, -0.025, 0.93],
		]},
	"shin": {"ref": 0.050, "fat": 0.005,
		"items": [
			[0.014, 0.022, 0.0125, BONE],
			[-0.022, -0.002, 0.0065, BONE],
			[-0.006, 0.008, 0.0018, ARTERY], [-0.003, 0.006, 0.0016, VEIN], [-0.009, 0.010, 0.0012, NERVE],
			[0.010, -0.012, 0.0022, ARTERY], [0.013, -0.011, 0.0019, VEIN], [0.006, -0.015, 0.0022, NERVE],
			[-0.014, -0.012, 0.0016, ARTERY],
			[0.040, 0.012, 0.0022, VEIN],
			[-0.004, -0.044, 0.0018, VEIN], [-0.001, -0.043, 0.0010, NERVE],
		],
		"muscles": [
			[-0.008, 0.026, 1.0], [-0.020, 0.016, 0.92], [-0.034, 0.004, 0.97], [0.0, -0.004, 1.05],
			[0.014, -0.004, 0.95], [-0.014, -0.012, 1.0], [0.0, -0.026, 0.9], [0.018, -0.040, 1.05], [-0.016, -0.040, 1.0],
		]},
	"upper_arm": {"ref": 0.045, "fat": 0.006,
		"items": [
			[0.0, -0.002, 0.0105, BONE],
			[0.020, 0.004, 0.0028, ARTERY],
			[0.023, 0.001, 0.0016, VEIN], [0.017, 0.007, 0.0015, VEIN],
			[0.028, -0.004, 0.0030, VEIN],
			[0.022, 0.010, 0.0024, NERVE],
			[0.022, -0.010, 0.0020, NERVE],
			[0.004, 0.016, 0.0014, NERVE],
			[-0.010, -0.012, 0.0020, NERVE],
			[-0.008, -0.014, 0.0013, ARTERY],
			[-0.026, 0.026, 0.0022, VEIN],
		],
		"muscles": [
			[0.004, 0.028, 0.95], [-0.010, 0.026, 1.0], [0.0, 0.012, 1.05],
			[0.010, -0.024, 1.0], [-0.020, -0.016, 0.93], [0.004, -0.014, 1.08],
		]},
	"forearm": {"ref": 0.035, "fat": 0.004,
		"items": [
			[-0.012, 0.0, 0.0068, BONE], [0.011, -0.004, 0.0072, BONE],
			[-0.014, 0.015, 0.0017, ARTERY], [-0.012, 0.016, 0.0012, VEIN],
			[0.010, 0.010, 0.0018, ARTERY], [0.012, 0.009, 0.0012, VEIN], [0.014, 0.012, 0.0016, NERVE],
			[0.0, 0.012, 0.0019, NERVE],
			[0.0, 0.0, 0.0010, ARTERY],
			[-0.018, 0.010, 0.0010, NERVE],
			[-0.024, 0.010, 0.0018, VEIN], [0.024, -0.004, 0.0018, VEIN],
			[-0.004, 0.020, 0.0016, TENDON], [0.006, 0.022, 0.0014, TENDON],
		],
		"muscles": [
			[0.002, 0.020, 1.0], [0.010, 0.004, 1.05], [0.020, 0.006, 0.95], [-0.006, 0.022, 0.9], [-0.006, 0.008, 1.0],
			[-0.022, 0.012, 0.95], [-0.022, -0.004, 1.0], [-0.006, -0.016, 0.92], [0.010, -0.016, 1.0], [-0.014, -0.010, 1.05],
		]},
	"neck": {"ref": 0.055, "fat": 0.004,
		"items": [
			[0.0, -0.004, 0.0095, VERTEBRA],
			[0.0, -0.020, 0.0065, CORD],
			[0.0, -0.031, 0.0032, BONE], [0.0, -0.038, 0.0030, BONE],
			[0.009, -0.024, 0.0034, BONE], [-0.009, -0.024, 0.0034, BONE],
			[0.016, -0.008, 0.0040, BONE], [-0.016, -0.008, 0.0040, BONE],
			[0.014, -0.006, 0.0017, ARTERY], [-0.014, -0.006, 0.0017, ARTERY],
			[0.0, 0.030, 0.0105, TRACHEA],
			[0.0, 0.0125, 0.0062, GULLET],
			[0.016, 0.031, 0.0068, THYROID], [-0.016, 0.031, 0.0068, THYROID], [0.0, 0.0415, 0.0038, THYROID],
			[0.024, 0.016, 0.0036, ARTERY], [-0.024, 0.016, 0.0036, ARTERY],
			[0.032, 0.013, 0.0060, VEIN], [-0.032, 0.013, 0.0060, VEIN],
			[0.028, 0.008, 0.0016, NERVE], [-0.028, 0.008, 0.0016, NERVE],
			[0.007, 0.020, 0.0008, NERVE], [-0.007, 0.020, 0.0008, NERVE],
			[0.043, 0.010, 0.0022, VEIN], [-0.043, 0.010, 0.0022, VEIN],
		],
		"muscles": [
			[0.036, 0.026, 1.0], [-0.036, 0.026, 1.0], [0.010, 0.043, 0.88], [-0.010, 0.043, 0.88],
			[0.008, 0.006, 1.05], [-0.008, 0.006, 1.05], [0.026, -0.004, 0.95], [-0.026, -0.004, 0.95],
			[0.032, -0.020, 1.0], [-0.032, -0.020, 1.0], [0.018, -0.034, 0.93], [-0.018, -0.034, 0.93],
			[0.007, -0.042, 1.0], [-0.007, -0.042, 1.0], [0.030, -0.040, 0.9], [-0.030, -0.040, 0.9],
		]},
	"waist": {"ref": 0.14, "fat": 0.018,
		"items": [
			[0.0, -0.058, 0.022, VERTEBRA],
			[0.0, -0.088, 0.009, CORD],
			[0.0, -0.106, 0.007, BONE], [0.0, -0.118, 0.006, BONE],
			[0.038, -0.074, 0.007, BONE], [-0.038, -0.074, 0.007, BONE],
			[0.014, -0.030, 0.0105, ARTERY],
			[-0.019, -0.031, 0.0120, VEIN],
			[0.066, -0.062, 0.022, KIDNEY], [-0.066, -0.066, 0.022, KIDNEY],
			[0.078, -0.014, 0.020, GUT], [-0.082, -0.010, 0.021, GUT],
			[0.028, 0.022, 0.017, GUT], [-0.028, 0.030, 0.018, GUT], [0.0, 0.054, 0.016, GUT],
			[0.058, 0.030, 0.016, GUT], [-0.060, 0.026, 0.017, GUT], [0.030, 0.068, 0.015, GUT],
			[-0.030, 0.072, 0.015, GUT], [0.0, 0.004, 0.014, GUT], [0.048, -0.006, 0.013, GUT], [-0.044, 0.002, 0.013, GUT],
			[0.060, 0.064, 0.012, GUT], [-0.058, 0.060, 0.012, GUT], [0.0, 0.088, 0.012, GUT], [0.018, 0.040, 0.010, GUT],
			[0.0, 0.022, 0.088, CAVITY],
		],
		"muscles": [
			[0.030, 0.118, 1.0], [-0.030, 0.118, 1.0], [0.112, 0.040, 0.95], [-0.112, 0.040, 0.95],
			[0.120, -0.012, 1.0], [-0.120, -0.012, 1.0], [0.036, -0.062, 1.05], [-0.036, -0.062, 1.05],
			[0.072, -0.090, 0.95], [-0.072, -0.090, 0.95], [0.030, -0.112, 1.0], [-0.030, -0.112, 1.0],
		]},
}

static func kind_of(bone: String) -> String:
	if bone == "" or bone in ["spine", "pelvis", "chest"]:
		return "waist"
	var k := bone.trim_suffix("_L").trim_suffix("_R")
	return k if SECTIONS.has(k) else ""

static func frame(center: Vector3, out: Vector3, kind: String) -> Array:
	var front := Vector3.BACK - out * out.z
	if front.length() < 0.2:
		front = Vector3.UP - out * out.y
	front = front.normalized()
	var inward := Vector3(-signf(center.x) if kind not in ["neck", "waist"] and absf(center.x) > 0.01 else 1.0, 0, 0)
	inward = (inward - out * out.dot(inward) - front * front.dot(inward)).normalized()
	if inward == Vector3.ZERO:
		inward = out.cross(front).normalized()
	return [inward, front]

static func material(kind: String, scale: float, blood: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://gore/cut.gdshader")
	var s: Dictionary = SECTIONS[kind]
	var items := PackedVector4Array()
	for it: Array in s.items:
		items.append(Vector4(it[0], it[1], it[2], it[3]))
	var muscles := PackedVector4Array()
	for mu: Array in s.muscles:
		muscles.append(Vector4(mu[0], mu[1], mu[2], 0.0))
	m.set_shader_parameter("items", items)
	m.set_shader_parameter("item_count", items.size())
	m.set_shader_parameter("muscles", muscles)
	m.set_shader_parameter("muscle_count", muscles.size())
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("fat", float(s.fat))
	m.set_shader_parameter("blood", blood if Settings.blood else 0.0)
	return m

static func long_bones(kind: String) -> Array:
	var out := []
	if kind in ["neck", "waist"]:
		return out
	for it: Array in SECTIONS[kind].items:
		if it[3] == BONE and it[2] > 0.006:
			out.append([Vector2(it[0], it[1]), float(it[2])])
	return out

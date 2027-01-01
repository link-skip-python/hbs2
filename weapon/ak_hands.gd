class_name AkHands

const MAG_PIVOT := Vector3(-0.05, 0.03, 0.0)
const MAG_ROCK := 0.38

const MAG_GRIP := [Vector3(-0.112, -0.048, -0.026), Vector3(0.75, -0.65, 0.0), Vector3(0, 0, 1)]

const HANDLE := Vector3(-0.081, 0.063, 0.035)
const HANDLE_GRIP := [Vector3(-0.072, 0.040, 0.062), Vector3(0.1, 0.75, -0.65), Vector3(-1, 0, 0)]
const BOLT_TRAVEL := 0.10

const POUCH := Vector3(-0.02, -0.42, -0.16)
const LEN_FULL := 2.4
const LEN_EMPTY := 3.1

static var HAND_CURL := PackedFloat32Array([0.5, 1.2, 1.3, 1.35, 1.4])
static var MAG_CURL := PackedFloat32Array([0.6, 1.0, 1.1, 1.15, 1.2])
static var PULL_CURL := PackedFloat32Array([0.3, 1.25, 1.35, 1.4, 1.45])

const EVENTS_FULL := [[0.16, "clink"], [0.60, "clink"], [0.74, "cock"]]
const EVENTS_EMPTY := [[0.13, "clink"], [0.48, "clink"], [0.58, "cock"], [0.77, "bolt"]]

static func length(empty: bool) -> float:
	return LEN_EMPTY if empty else LEN_FULL

static func events(empty: bool) -> Array:
	return EVENTS_EMPTY if empty else EVENTS_FULL

static func _mag_at(rock: float, drop := Vector3.ZERO) -> Transform3D:
	var turn := Basis(Vector3.BACK, rock)
	return Transform3D(turn, MAG_PIVOT - turn * MAG_PIVOT + drop)

static func _ease(a: float, b: float, t: float) -> float:
	return smoothstep(a, b, t)

static func moment(r: float, empty: bool) -> Dictionary:
	var rest_hand := Grips.frame(Grips.AK_LEFT)
	var on_mag := Grips.frame(MAG_GRIP)

	var k := [0.0, 0.11, 0.19, 0.33, 0.45, 0.55, 0.62, 0.70, 0.80, 0.88, 0.90, 1.0] if empty \
		else [0.0, 0.14, 0.24, 0.40, 0.55, 0.67, 0.76, 0.76, 0.76, 0.76, 0.76, 1.0]
	var hooked := _mag_at(MAG_ROCK, Vector3(0.004, -0.012, 0))
	var away := Transform3D(Basis(Vector3.BACK, 0.9) * Basis(Vector3.UP, 0.4), POUCH)
	var mag := Transform3D()
	var hand := rest_hand
	var curl := HAND_CURL
	var bolt := 0.0
	if r < k[1]:
		hand = rest_hand.interpolate_with(on_mag, _ease(k[0], k[1], r))
		curl = _lerp_curl(HAND_CURL, MAG_CURL, _ease(k[0], k[1], r))
	elif r < k[2]:
		mag = _mag_at(MAG_ROCK * _ease(k[1], k[2], r), Vector3(0, -0.012, 0) * _ease(k[1], k[2], r))
		hand = mag * on_mag
		curl = MAG_CURL
	elif r < k[3]:
		mag = hooked.interpolate_with(away, _ease(k[2], k[3], r))
		hand = mag * on_mag
		curl = MAG_CURL
	elif r < k[4]:
		mag = away.interpolate_with(hooked, _ease(k[3], k[4], r))
		hand = mag * on_mag
		curl = MAG_CURL
	elif r < k[5]:
		mag = _mag_at(MAG_ROCK * (1.0 - _ease(k[4], k[5], r)), Vector3(0.004, -0.012, 0) * (1.0 - _ease(k[4], k[5], r)))
		hand = mag * on_mag
		curl = MAG_CURL
	elif empty and r < k[6]:
		var t := _ease(k[5], k[6], r)
		hand = on_mag.interpolate_with(Grips.frame(HANDLE_GRIP), t)
		curl = _lerp_curl(MAG_CURL, PULL_CURL, t)
	elif empty and r < k[8]:
		var back := _ease(k[6], k[7], r) - 0.15 * _ease(k[7], k[8], r)
		bolt = BOLT_TRAVEL * _ease(k[6], k[7], r) if r < k[7] else 0.0
		hand = Grips.frame(HANDLE_GRIP).translated(Vector3(-BOLT_TRAVEL * back, -0.01 * back, 0))
		curl = PULL_CURL
	elif empty and r < k[9]:
		hand = Grips.frame(HANDLE_GRIP).translated(Vector3(-BOLT_TRAVEL * 0.85, -0.01, 0.01))
		curl = _lerp_curl(PULL_CURL, MAG_CURL, _ease(k[8], k[9], r))
	else:
		var from := Grips.frame(HANDLE_GRIP).translated(Vector3(-BOLT_TRAVEL * 0.85, -0.01, 0.01)) if empty else on_mag
		var t := _ease(k[10] if empty else k[5], 1.0, r)
		hand = from.interpolate_with(rest_hand, t)
		curl = _lerp_curl(MAG_CURL, HAND_CURL, t)

	if empty and r >= k[7] and r < k[7] + 0.02:
		bolt = BOLT_TRAVEL * (1.0 - (r - k[7]) / 0.02)
	var tilt := _ease(0.0, 0.12, r) - _ease(0.88, 1.0, r)
	return {"hand": hand, "mag": mag, "bolt": bolt, "curl": curl, "tilt": tilt}

static func _lerp_curl(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in a.size():
		out.append(lerpf(a[i], b[i], t))
	return out

const SELECTOR_PIVOT := Vector3(-0.245, 0.05, 0.022)
const SELECTOR_ANGLES := [0.0, -0.22, -0.42]
const MODE_NAMES := ["safe", "auto", "single"]
const SELECTOR_TIP := Vector3(-0.162, 0.046, 0.030)

const SELECTOR_PUSH := [Vector3(-0.222, 0.010, 0.050), Vector3(1.0, 0.15, -0.3), Vector3(-0.15, 0.25, -1.0)]

const MAG_LOOK := Vector3(-0.15, -0.07, -0.10)
const ACTION_LEN := {"selector": 0.55, "mag_check": 1.8, "chamber_check": 1.4}
const ACTION_EVENTS := {"selector": [[0.5, "flick"]], "mag_check": [[0.2, "clink"], [0.86, "clink"]],
	"chamber_check": [[0.42, "clink"], [0.78, "cock"]]}
static var PUSH_CURL := PackedFloat32Array([0.6, 0.15, 0.9, 1.1, 1.2])

static func lever(mode: float) -> Transform3D:
	var angle: float
	if mode <= 1.0:
		angle = lerpf(SELECTOR_ANGLES[0], SELECTOR_ANGLES[1], mode)
	else:
		angle = lerpf(SELECTOR_ANGLES[1], SELECTOR_ANGLES[2], mode - 1.0)
	var turn := Basis(Vector3.BACK, angle)
	return Transform3D(turn, SELECTOR_PIVOT - turn * SELECTOR_PIVOT)

static func action(kind: String, r: float, from := 1, to := 1) -> Dictionary:
	var rest_l := Grips.frame(Grips.AK_LEFT)
	var on_mag := Grips.frame(MAG_GRIP)
	var out := {}
	match kind:
		"selector":
			var rest_r := Grips.frame(Grips.AK_RIGHT)
			var push := Grips.frame(SELECTOR_PUSH)
			var turned := _ease(0.35, 0.6, r)
			var mode := lerpf(from, to, turned)
			var moved := lever(mode) * SELECTOR_TIP - lever(from) * SELECTOR_TIP
			if r < 0.35:
				out.hand_r = rest_r.interpolate_with(push, _ease(0.0, 0.35, r))
				out.curl_r = _lerp_curl(Hands.GRIP_R, PUSH_CURL, _ease(0.0, 0.35, r))
			elif r < 0.6:
				out.hand_r = push.translated(moved)
				out.curl_r = PUSH_CURL
			else:
				out.hand_r = push.translated(moved).interpolate_with(rest_r, _ease(0.6, 1.0, r))
				out.curl_r = _lerp_curl(PUSH_CURL, Hands.GRIP_R, _ease(0.6, 1.0, r))
			out.lever = lever(mode)
		"mag_check":
			var hooked := _mag_at(MAG_ROCK, Vector3(0.004, -0.012, 0))
			var look := Transform3D(Basis(Vector3.BACK, 1.05) * Basis(Vector3.RIGHT, -0.7), MAG_LOOK)
			var mag := Transform3D()
			if r < 0.15:
				out.hand_l = rest_l.interpolate_with(on_mag, _ease(0.0, 0.15, r))
				out.curl_l = _lerp_curl(HAND_CURL, MAG_CURL, _ease(0.0, 0.15, r))
			else:
				if r < 0.25:
					mag = _mag_at(MAG_ROCK * _ease(0.15, 0.25, r), Vector3(0.004, -0.012, 0) * _ease(0.15, 0.25, r))
				elif r < 0.42:
					mag = hooked.interpolate_with(look, _ease(0.25, 0.42, r))
				elif r < 0.68:
					mag = look.rotated_local(Vector3.UP, sin((r - 0.42) / 0.26 * PI) * 0.25)
				elif r < 0.82:
					mag = look.interpolate_with(hooked, _ease(0.68, 0.82, r))
				elif r < 0.9:
					mag = _mag_at(MAG_ROCK * (1.0 - _ease(0.82, 0.9, r)), Vector3(0.004, -0.012, 0) * (1.0 - _ease(0.82, 0.9, r)))
				out.hand_l = mag * on_mag if r < 0.9 else on_mag.interpolate_with(rest_l, _ease(0.9, 1.0, r))
				out.curl_l = MAG_CURL if r < 0.9 else _lerp_curl(MAG_CURL, HAND_CURL, _ease(0.9, 1.0, r))
			out.mag = mag
			out.tilt = 0.6 * (_ease(0.0, 0.2, r) - _ease(0.85, 1.0, r))
		"chamber_check":
			var grip := Grips.frame(HANDLE_GRIP)
			var back := 0.035 * (_ease(0.28, 0.45, r) - _ease(0.7, 0.78, r))
			if r < 0.28:
				out.hand_l = rest_l.interpolate_with(grip, _ease(0.0, 0.28, r))
				out.curl_l = _lerp_curl(HAND_CURL, PULL_CURL, _ease(0.0, 0.28, r))
			elif r < 0.8:
				out.hand_l = grip.translated(Vector3(-back, 0, 0))
				out.curl_l = PULL_CURL
			else:
				out.hand_l = grip.interpolate_with(rest_l, _ease(0.8, 1.0, r))
				out.curl_l = _lerp_curl(PULL_CURL, HAND_CURL, _ease(0.8, 1.0, r))
			out.bolt = back
			out.tilt = 0.8 * (_ease(0.1, 0.35, r) - _ease(0.75, 0.95, r))
	return out

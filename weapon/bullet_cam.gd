class_name BulletCam
extends Node

const COOLDOWN := 3000
const SPEED := 14.0
const HOLD := 1.1

static var running: BulletCam
static var _next_ok := 0

var game: Node
var from: Vector3
var to: Vector3
var land: Callable
var _cam := Camera3D.new()
const BULLET := preload("res://weapon/bullet.glb")
const TWIST := 9.0
var _bullet: Node3D
var _trail := MeshInstance3D.new()
var _bars: CanvasLayer
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _flight := 1.0
var _t := 0.0
var _landed := false
var _last := 0
var _side := Vector3.RIGHT

static func wants(weapon: Weapon, hurt: Array) -> bool:
	if Settings.bullet_cam == 0 or Net.online or running or hurt.is_empty() or Time.get_ticks_msec() < _next_ok:
		return false
	var person: Npc = hurt[0][0]
	var hit: Dictionary = hurt[0][1][0]
	if person.state == Npc.State.DEAD:
		return false
	var sniper := weapon.current == Weapon.SNIPER
	var bone := person.body.skeleton.get_bone_name(int(hit.get("bone_in", 0))).to_lower()
	var head := bone.contains("head") or bone.contains("neck")
	match Settings.bullet_cam:
		1: return sniper
		2: return sniper or head
		_: return true

static func follow(p_game: Node, p_from: Vector3, p_to: Vector3, p_land: Callable) -> void:
	var cam := BulletCam.new()
	cam.game = p_game
	cam.from = p_from
	cam.to = p_to
	cam.land = p_land
	running = cam
	p_game.add_child(cam)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dir := (to - from).normalized()
	_side = dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.95 else Vector3.RIGHT
	_flight = clampf(from.distance_to(to) / SPEED, 0.7, 2.4)

	_bullet = BULLET.instantiate()
	_bullet.top_level = true
	add_child(_bullet)
	for part: MeshInstance3D in _bullet.find_children("*", "MeshInstance3D", true, false):
		var copper: StandardMaterial3D = part.mesh.surface_get_material(0).duplicate()
		copper.metallic = 0.85
		copper.roughness = 1.0
		part.material_override = copper

	var streak := CylinderMesh.new()
	streak.top_radius = 0.003
	streak.bottom_radius = 0.0005
	streak.height = 1.0
	var air := StandardMaterial3D.new()
	air.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	air.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	air.albedo_color = Color(1, 1, 1, 0.18)
	streak.material = air
	_trail.mesh = streak
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	_cam.top_level = true
	_cam.fov = 55.0
	_cam.near = 0.01
	add_child(_cam)
	_cam.make_current()

	_bars = CanvasLayer.new()
	_bars.layer = 5
	add_child(_bars)
	for bar: ColorRect in [_top, _bottom]:
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bars.add_child(bar)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_last = Time.get_ticks_usec()
	_place(0.0)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real := minf((now - _last) / 1000000.0, 0.15)
	_last = now
	if get_tree().paused:
		return
	_t += real

	Engine.time_scale = 0.02 if not _landed else 0.15
	AudioServer.playback_speed_scale = 0.45
	var bar_h := get_viewport().get_visible_rect().size.y * 0.11 * smoothstep(0.0, 0.25, minf(_t, _flight + HOLD - _t + 0.25))
	_top.size.y = bar_h
	_bottom.size.y = bar_h
	_bottom.position.y = get_viewport().get_visible_rect().size.y - bar_h
	var k := clampf(_t / _flight, 0.0, 1.0)
	_place(k)
	if "--bulletcam" in OS.get_cmdline_user_args():
		print("BC k %.2f bullet on screen %s current %s" % [k, str(_cam.unproject_position(_bullet.global_position)), str(get_viewport().get_camera_3d() == _cam)])
	if k >= 1.0 and not _landed:
		_landed = true
		_bullet.visible = false
		_trail.visible = false
		if land.is_valid():
			land.call()
	if _t >= _flight + HOLD:
		_finish()

func _place(k: float) -> void:
	var dir := (to - from).normalized()
	var at := from.lerp(to, k)
	var aim := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT, true) * Basis(Vector3.BACK, _t * TWIST)
	_bullet.global_transform = Transform3D(aim, at - dir * 0.0134)
	var tail := minf(1.2, from.distance_to(at))
	if tail > 0.02:
		_trail.visible = not _landed
		_trail.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3(1, tail, 1)), at - dir * (0.035 + tail * 0.5))

	var ride := minf(k, maxf(0.0, 1.0 - 0.9 / maxf(from.distance_to(to), 1.0)))
	var spin := _t * 0.35
	var off := (_side.rotated(dir, spin) * 0.04 + Vector3.UP * 0.012) * (1.0 + 10.0 * smoothstep(0.85, 1.0, k))
	var eye := from.lerp(to, ride) - dir * 0.05 + off
	_cam.global_position = eye
	var look := at if not _landed else to
	if eye.distance_to(look) > 0.01:
		_cam.look_at(look, Vector3.UP if absf((look - eye).normalized().y) < 0.95 else Vector3.RIGHT)

func _finish() -> void:
	running = null
	_next_ok = Time.get_ticks_msec() + COOLDOWN
	var player = game.get("player")
	if player and player.camera:
		player.camera.make_current()
	queue_free()

func _exit_tree() -> void:
	if running == self:
		running = null

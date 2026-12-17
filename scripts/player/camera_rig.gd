class_name CameraRig
extends Node3D
## Third-person chase camera with smoothing, speed-reactive FOV and shake.
##
## The rig node itself is moved/slerped toward the target; the child Camera3D
## only carries shake and FOV so gameplay framing never fights the shake.

const FOLLOW_RATE := 7.5
const LOOK_RATE := 9.0
const BASE_OFFSET := Vector3(0.0, 2.8, 5.5)
const LOOK_AHEAD := -11.0
const LOOK_HEIGHT := 1.15
const BASE_FOV := 66.0
const MAX_FOV := 80.0
const BOOST_FOV_BONUS := 5.0
const LANE_FOLLOW := 0.62

var camera: Camera3D
var target: Node3D

var _look_point := Vector3.ZERO
var _shake_strength: float = 0.0
var _shake_decay: float = 2.4
var _shake_offset := Vector3.ZERO
var _noise_time: float = 0.0
var _fov: float = BASE_FOV


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = BASE_FOV
	camera.near = 0.08
	camera.far = 420.0
	add_child(camera)


func reset(snap: bool = true) -> void:
	if target == null:
		return
	var desired := _desired_position()
	if snap:
		global_position = desired
		_look_point = _desired_look()
	else:
		global_position = desired
	_look_point = _desired_look()
	_apply_look(1.0)
	camera.fov = BASE_FOV
	_fov = BASE_FOV
	_shake_strength = 0.0


func shake(strength: float, decay: float = 2.4) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_decay = decay


func _process(delta: float) -> void:
	if target == null:
		return
	position = position.lerp(_desired_position(), 1.0 - exp(-FOLLOW_RATE * delta))
	_look_point = _look_point.lerp(_desired_look(), 1.0 - exp(-LOOK_RATE * delta))
	_apply_look(1.0)

	# Speed-reactive FOV for a sense of velocity.
	var speed := GameState.movement_speed()
	var t := clampf((speed - GameState.START_SPEED) / (GameState.MAX_SPEED - GameState.START_SPEED), 0.0, 1.0)
	var wanted := lerpf(BASE_FOV, MAX_FOV, t)
	if GameState.has_boost():
		wanted += BOOST_FOV_BONUS
	_fov = lerpf(_fov, wanted, 1.0 - exp(-3.5 * delta))
	camera.fov = _fov

	# Shake, applied only to the camera child so framing stays stable.
	_noise_time += delta * 26.0
	if _shake_strength > 0.001:
		_shake_strength = maxf(0.0, _shake_strength - _shake_decay * delta * _shake_strength)
		_shake_offset = Vector3(
			sin(_noise_time * 1.7) * _shake_strength,
			sin(_noise_time * 2.3) * _shake_strength * 0.7,
			sin(_noise_time * 1.1) * _shake_strength * 0.4
		)
	else:
		_shake_offset = _shake_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
	camera.position = _shake_offset


func _desired_position() -> Vector3:
	if target == null:
		return position
	var p := target.global_position
	return Vector3(p.x * LANE_FOLLOW, BASE_OFFSET.y + maxf(p.y, -0.2) * 0.28, p.z + BASE_OFFSET.z)


func _desired_look() -> Vector3:
	if target == null:
		return _look_point
	var p := target.global_position
	return Vector3(p.x * 0.8, LOOK_HEIGHT + maxf(p.y, -0.2) * 0.35, p.z + LOOK_AHEAD)


func _apply_look(weight: float) -> void:
	var desired := Basis.looking_at(_look_point - global_position, Vector3.UP)
	global_basis = global_basis.slerp(desired, clampf(weight, 0.0, 1.0))
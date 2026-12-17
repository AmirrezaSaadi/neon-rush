class_name Player
extends Node3D
## The runner: three-lane movement, jumping, sliding, input buffering and
## death handling. All motion is scripted (no physics body) for frame-exact,
## responsive control — collisions are still real physics via Area3D.

signal crashed()
signal jumped()
signal landed()
signal slid()
signal lane_changed(lane: int)

const LANE_X: Array[float] = [-2.4, 0.0, 2.4]
const LANE_BLEND := 18.0          ## exponential lane-snap rate (higher = snappier)
const JUMP_VELOCITY := 12.4
const GRAVITY := 36.0
const FAST_FALL := 1.9            ## extra gravity when the player taps slide mid-air
const SLIDE_TIME := 0.62
const INPUT_BUFFER := 0.16        ## an action pressed this early still fires
const COYOTE_TIME := 0.09         ## grace window to jump after leaving the ground
const MAX_LANE_TILT := 0.22

var lane: int = 1
var vertical_velocity: float = 0.0
var grounded: bool = true
var sliding: bool = false
var dying: bool = false
var controls_enabled: bool = true
var collisions_enabled: bool = true

var visuals: PlayerVisuals
var _hitbox: Area3D
var _hitbox_shape: CollisionShape3D
var _body_shape: BoxShape3D
var _slide_shape: BoxShape3D

var _slide_left: float = 0.0
var _jump_buffer: float = 0.0
var _slide_buffer: float = 0.0
var _coyote: float = 0.0
var _land_squash: float = 0.0
var _death_speed: float = 0.0
var _x_velocity: float = 0.0
var _drag_start: Vector2 = Vector2.ZERO
var _dragging: bool = false


func _ready() -> void:
	add_to_group("player")
	# Collision and visuals live in player.tscn; the matches in reset() keep the
	# player safe to instance without the scene (used by the test harness).
	_hitbox = get_node_or_null("Hitbox") as Area3D
	visuals = get_node_or_null("Visuals") as PlayerVisuals
	_slide_shape = BoxShape3D.new()
	_slide_shape.size = Vector3(0.78, 0.72, 1.0)
	if _hitbox != null:
		_hitbox.area_entered.connect(_on_area_entered)
		_hitbox_shape = _hitbox.get_node_or_null("Shape") as CollisionShape3D
		if _hitbox_shape != null:
			_body_shape = _hitbox_shape.shape as BoxShape3D
	if _body_shape == null:
		_body_shape = BoxShape3D.new()
		_body_shape.size = Vector3(0.78, 1.5, 0.9)


# --- Lifecycle -------------------------------------------------------------

func reset() -> void:
	lane = 1
	position = Vector3.ZERO
	vertical_velocity = 0.0
	grounded = true
	sliding = false
	dying = false
	_slide_left = 0.0
	_jump_buffer = 0.0
	_slide_buffer = 0.0
	_death_speed = 0.0
	_x_velocity = 0.0
	controls_enabled = true
	collisions_enabled = true
	_hitbox_shape.shape = _body_shape
	_hitbox_shape.position = Vector3(0, 0.82, 0)
	_hitbox.monitoring = true
	visuals.reset()
	visuals.set_shield(false)
	visuals.set_magnet(false)
	visuals.set_boost(false)


func begin_death() -> void:
	if dying:
		return
	dying = true
	sliding = false
	grounded = false
	_death_speed = 7.0
	visuals.set_dying(true)
	_hitbox.set_deferred("monitoring", false)


# --- Input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if dying:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.echo:
			return
	if event.is_action_pressed("move_left"):
		_change_lane(-1)
	elif event.is_action_pressed("move_right"):
		_change_lane(1)
	elif event.is_action_pressed("jump"):
		_request_jump()
	elif event.is_action_pressed("slide"):
		_request_slide()


func _input(event: InputEvent) -> void:
	# Swipe / drag support (touch screens and mouse-drag on desktop).
	if event is InputEventScreenDrag:
		_handle_swipe((event as InputEventScreenDrag).relative)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_drag_start = touch.position
			_dragging = true
		else:
			_dragging = false
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag_start = mb.position
				_dragging = true
			elif _dragging:
				_dragging = false
				var delta := mb.position - _drag_start
				if delta.length() > 42.0:
					_drag_start = mb.position
					_handle_swipe(delta)


func _handle_swipe(delta: Vector2) -> void:
	if delta.length() < 30.0 or not controls_enabled:
		return
	if absf(delta.x) > absf(delta.y):
		_change_lane(1 if delta.x > 0.0 else -1)
	elif delta.y < 0.0:
		_request_jump()
	else:
		_request_slide()


func _change_lane(direction: int) -> void:
	if not controls_enabled:
		return
	var next := clampi(lane + direction, 0, LANE_X.size() - 1)
	if next == lane:
		return
	lane = next
	lane_changed.emit(lane)


func _request_jump() -> void:
	if not controls_enabled:
		return
	if sliding:
		_end_slide()          # jumping out of a slide is always allowed
	_jump_buffer = INPUT_BUFFER


func _request_slide() -> void:
	if not controls_enabled:
		return
	if sliding:
		_slide_left = SLIDE_TIME      # refresh an active slide
		return
	if grounded:
		_start_slide()
	else:
		_slide_buffer = INPUT_BUFFER  # slide the moment we touch down
		vertical_velocity -= 6.0 * FAST_FALL


func _start_slide() -> void:
	sliding = true
	_slide_left = SLIDE_TIME
	_hitbox_shape.shape = _slide_shape
	_hitbox_shape.position = Vector3(0, 0.38, 0)
	slid.emit()
	AudioBank.play("slide", randf_range(0.95, 1.05))


func _end_slide() -> void:
	if not sliding:
		return
	sliding = false
	_hitbox_shape.shape = _body_shape
	_hitbox_shape.position = Vector3(0, 0.82, 0)


# --- Simulation ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_tick_timers(delta)

	if dying:
		_simulate_death(delta)
		visuals.animate(delta, 0.0, 0.0, vertical_velocity, true)
		return

	var speed := GameState.movement_speed()
	if GameState.state == GameState.State.DEAD:
		speed = 0.0
	position.z -= speed * delta

	_simulate_lane(delta)
	_simulate_vertical(delta)
	visuals.animate(delta, speed, _x_velocity / maxf(speed, 8.0), vertical_velocity, false)
	_sync_powerup_visuals()


func _tick_timers(delta: float) -> void:
	if sliding:
		_slide_left -= delta
		if _slide_left <= 0.0:
			_end_slide()
	if _jump_buffer > 0.0:
		_jump_buffer -= delta
	if _slide_buffer > 0.0:
		_slide_buffer -= delta
	if _coyote > 0.0:
		_coyote -= delta
	if _land_squash > 0.0:
		_land_squash = maxf(0.0, _land_squash - delta * 5.0)

	if grounded and _jump_buffer > 0.0:
		_jump_buffer = 0.0
		_do_jump()


func _simulate_lane(delta: float) -> void:
	var target := LANE_X[lane]
	var previous := position.x
	var weight := 1.0 - exp(-LANE_BLEND * delta)
	position.x = lerpf(position.x, target, weight)
	_x_velocity = (position.x - previous) / maxf(delta, 0.0001)
	position.x = clampf(position.x, LANE_X[0], LANE_X[LANE_X.size() - 1])


func _simulate_vertical(delta: float) -> void:
	if not grounded:
		vertical_velocity -= GRAVITY * delta
		position.y += vertical_velocity * delta
		if position.y <= 0.0:
			position.y = 0.0
			vertical_velocity = 0.0
			grounded = true
			_land_squash = 1.0
			landed.emit()
			AudioBank.play("land", randf_range(0.96, 1.04))
			if _slide_buffer > 0.0:
				_slide_buffer = 0.0
				_start_slide()
	else:
		position.y = 0.0
		if sliding:
			return
		_coyote = COYOTE_TIME


func _do_jump() -> void:
	if not controls_enabled:
		return
	if not grounded and _coyote <= 0.0:
		return
	_end_slide()
	grounded = false
	_coyote = 0.0
	vertical_velocity = JUMP_VELOCITY
	position.y = maxf(position.y, 0.01)
	jumped.emit()
	AudioBank.play("jump", randf_range(0.97, 1.05))


func _simulate_death(delta: float) -> void:
	position.z -= _death_speed * delta
	_death_speed = maxf(0.0, _death_speed - 26.0 * delta)
	if position.y > -0.4:
		vertical_velocity -= GRAVITY * 0.55 * delta
		position.y = maxf(-0.4, position.y + vertical_velocity * delta)


func _sync_powerup_visuals() -> void:
	visuals.set_shield(GameState.has_boost())
	visuals.set_magnet(GameState.has_magnet())
	visuals.set_boost(GameState.has_boost())


# --- Collision -------------------------------------------------------------

func _on_area_entered(area: Area3D) -> void:
	if not collisions_enabled or dying:
		return
	if not area.is_in_group("obstacle"):
		return
	if GameState.has_boost():
		if area.has_method("smash"):
			area.call("smash")
		FX.burst(get_parent(), global_position + Vector3(0, 1.0, 0), Palette.CYAN, 26, 9.0, 0.6, 0.26)
		AudioBank.play("boost", 1.25, -6.0)
		return
	crashed.emit()

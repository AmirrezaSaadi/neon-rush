extends Node
## Autoload: single source of truth for the current run.
##
## The player, the track generator, the camera and the whole UI read their
## state from here and react to its signals, so no system reaches into
## another's internals.

enum State { MENU, PLAYING, PAUSED, DEAD }

const COIN_SCORE := 10
const START_SPEED := 15.0
const MAX_SPEED := 34.0
const RAMP_DISTANCE := 2800.0
const ATTRACT_SPEED := 9.0
const BOOST_SPEED_MULT := 1.32
const MAGNET_DURATION := 9.0
const BOOST_DURATION := 7.0
const MAGNET_RADIUS := 8.0

signal state_changed(state: int)
signal score_changed(score: int)
signal coins_changed(coins: int)
signal distance_changed(meters: float)
signal speed_changed(speed: float)
signal powerup_changed(id: String, remaining: float, duration: float)
signal run_ended(score: int, coins: int, distance: float, is_record: bool)

var state: int = State.MENU
var score: int = 0
var coins: int = 0
var distance: float = 0.0
var speed: float = START_SPEED
var magnet_left: float = 0.0
var boost_left: float = 0.0
var coin_streak: int = 0
var _streak_timer: float = 0.0

var _score_float: float = 0.0
var _emitted_score: int = -1
var _emitted_coins: int = -1
var _emitted_distance: float = -1.0


# --- Queries ---------------------------------------------------------------

func is_playing() -> bool:
	return state == State.PLAYING


func is_active_run() -> bool:
	return state == State.PLAYING or state == State.PAUSED


## Forward speed in metres/second, including the attract-mode drift used by the
## main menu backdrop and the boost multiplier.
func movement_speed() -> float:
	if state == State.MENU:
		return ATTRACT_SPEED
	if state == State.DEAD:
		return 0.0
	var s := speed
	if boost_left > 0.0:
		s *= BOOST_SPEED_MULT
	return s


## 0 → 1 progression used to scale spawn pressure and patterns.
func difficulty() -> float:
	return clampf(distance / RAMP_DISTANCE, 0.0, 1.0)


func has_magnet() -> bool:
	return magnet_left > 0.0


func has_boost() -> bool:
	return boost_left > 0.0


# --- Run lifecycle ---------------------------------------------------------

func reset_run() -> void:
	score = 0
	coins = 0
	distance = 0.0
	speed = START_SPEED
	magnet_left = 0.0
	boost_left = 0.0
	coin_streak = 0
	_streak_timer = 0.0
	_score_float = 0.0
	_emitted_score = -1
	_emitted_coins = -1
	_emitted_distance = -1.0


func start_run() -> void:
	reset_run()
	_set_state(State.PLAYING)
	_emit_all()


func enter_menu() -> void:
	reset_run()
	_set_state(State.MENU)
	_emit_all()


func set_paused(paused: bool) -> void:
	if paused and state == State.PLAYING:
		_set_state(State.PAUSED)
	elif not paused and state == State.PAUSED:
		_set_state(State.PLAYING)
	get_tree().paused = paused


func end_run() -> void:
	if state == State.DEAD:
		return
	_set_state(State.DEAD)
	get_tree().paused = false
	var is_record := SaveData.submit_run(score, distance, coins)
	run_ended.emit(score, coins, distance, is_record)


func _set_state(next: int) -> void:
	if state == next:
		return
	state = next
	state_changed.emit(state)


# --- Per-frame simulation -------------------------------------------------

func advance(delta: float) -> void:
	if state != State.PLAYING:
		return
	speed = lerpf(START_SPEED, MAX_SPEED, ease(difficulty(), 0.65))
	var mult := BOOST_SPEED_MULT if boost_left > 0.0 else 1.0
	var travelled := speed * mult * delta
	distance += travelled
	_score_float += travelled * (2.0 if boost_left > 0.0 else 1.0)

	# Coin-streak window (drives the rising-pitch coin sound).
	if _streak_timer > 0.0:
		_streak_timer -= delta
		if _streak_timer <= 0.0:
			coin_streak = 0

	if magnet_left > 0.0:
		magnet_left = maxf(0.0, magnet_left - delta)
		powerup_changed.emit("magnet", magnet_left, MAGNET_DURATION)
	if boost_left > 0.0:
		boost_left = maxf(0.0, boost_left - delta)
		powerup_changed.emit("boost", boost_left, BOOST_DURATION)

	_emit_all()


func _emit_all() -> void:
	var new_score := int(_score_float) + coins * COIN_SCORE
	if new_score != _emitted_score:
		_emitted_score = new_score
		score = new_score
		score_changed.emit(score)
	if coins != _emitted_coins:
		_emitted_coins = coins
		coins_changed.emit(coins)
	if absf(distance - _emitted_distance) >= 1.0:
		_emitted_distance = distance
		distance_changed.emit(distance)
	speed_changed.emit(movement_speed())


# --- Collectibles & power-ups ---------------------------------------------

## Registers a collected coin. Returns the current streak index, which the
## sound layer turns into a rising pitch for back-to-back pickups.
func add_coin(world_pos: Vector3) -> int:
	if state != State.PLAYING and state != State.MENU:
		return 0
	coins += 1
	coin_streak += 1
	_streak_timer = 0.9
	_emit_all()
	return maxi(coin_streak - 1, 0)


func activate_magnet() -> void:
	magnet_left = MAGNET_DURATION
	powerup_changed.emit("magnet", magnet_left, MAGNET_DURATION)


func activate_boost() -> void:
	boost_left = BOOST_DURATION
	powerup_changed.emit("boost", boost_left, BOOST_DURATION)

class_name TrackManager
extends Node3D
## Endless procedural corridor: ground chunks, obstacle rows, coin patterns and
## power-up drops, all served from pools so nothing is allocated mid-run.
##
## Fairness rules baked into generation:
##  * a row never blocks all three lanes with "must change lane" hazards,
##  * two consecutive rows keep a reaction gap that scales with the run speed,
##  * coins are only ever placed where they can actually be reached,
##  * trains only appear when they can be seen coming from far away.

const CHUNK_LENGTH := TrackChunk.LENGTH
const VISIBLE_CHUNKS := 8
const CHUNK_POOL_SIZE := VISIBLE_CHUNKS + 6
const ROW_AHEAD := 250.0
const ROW_START := 110.0
const TRAIN_LENGTH := 16.0
const VARIANT_COUNT := 8

const OBSTACLE_POOL_SIZE := {
	Obstacle.Kind.BARRIER: 8,
	Obstacle.Kind.OVERHEAD: 6,
	Obstacle.Kind.BLOCKER: 6,
	Obstacle.Kind.TRAIN: 2,
}
const COIN_POOL_SIZE := 150
const POWERUP_POOL_SIZE := 2

var player: Node3D
var obstacles_enabled: bool = true
var rng := RandomNumberGenerator.new()

var _variants: Array[Node3D] = []
var _chunk_pool: Array[TrackChunk] = []
var _active_chunks: Array[TrackChunk] = []
var _obstacle_pools: Dictionary = {}
var _active_obstacles: Array[Obstacle] = []
var _coin_pool: Array[Coin] = []
var _active_coins: Array[Coin] = []
var _powerup_pools: Dictionary = {}
var _active_powerups: Array[PowerUp] = []

var _chunk_cursor: float = 0.0
var _row_cursor: float = 0.0
var _next_powerup_distance: float = 0.0
var _last_template: String = ""
var _active_trains: int = 0
var _rows_spawned: int = 0
var _cleanup_timer: float = 0.0

## Test hook: when enabled, every generated row is recorded (kind per lane plus
## its z) so automated tests can verify the fairness rules offline.
var debug_capture_rows: bool = false
var debug_rows: Array = []


func _ready() -> void:
	name = "TrackManager"
	rng.randomize()
	_build_variants()
	_build_pools()


func set_player(node: Node3D) -> void:
	player = node


# --- Prebaked content ------------------------------------------------------

func _build_variants() -> void:
	# Deterministic art: the six corridor variants are always identical, which
	# keeps the world recognisable run after run.
	var variant_rng := RandomNumberGenerator.new()
	variant_rng.seed = 987654321
	for i in VARIANT_COUNT:
		_variants.append(TrackChunk.build_variant(variant_rng, i % 4, i))


func _build_pools() -> void:
	for i in CHUNK_POOL_SIZE:
		var chunk := TrackChunk.new()
		add_child(chunk)
		_chunk_pool.append(chunk)

	for kind in OBSTACLE_POOL_SIZE:
		var pool: Array[Obstacle] = []
		for i in OBSTACLE_POOL_SIZE[kind]:
			pool.append(_create_obstacle(kind))
		_obstacle_pools[kind] = pool

	for i in COIN_POOL_SIZE:
		var coin := Coin.new()
		add_child(coin)
		coin.released.connect(_on_coin_released)
		_coin_pool.append(coin)

	for kind in [PowerUp.Kind.MAGNET, PowerUp.Kind.BOOST]:
		var pool: Array[PowerUp] = []
		for i in POWERUP_POOL_SIZE:
			var powerup := PowerUp.new()
			add_child(powerup)
			powerup.configure(kind)
			powerup.released.connect(_on_powerup_released)
			pool.append(powerup)
		_powerup_pools[kind] = pool


func _create_obstacle(kind: int) -> Obstacle:
	var obstacle := Obstacle.new()
	obstacle.configure(kind)
	add_child(obstacle)
	obstacle.released.connect(_on_obstacle_released)
	return obstacle


# --- Run lifecycle ---------------------------------------------------------

func reset() -> void:
	var pz := player.position.z if player != null else 0.0
	for chunk in _active_chunks:
		chunk.recycle()
		_chunk_pool.append(chunk)
	_active_chunks.clear()
	for obstacle in _active_obstacles.duplicate():
		obstacle.deactivate()
	for coin in _active_coins.duplicate():
		coin.deactivate()
	for powerup in _active_powerups.duplicate():
		powerup.deactivate()
	_active_obstacles.clear()
	_active_coins.clear()
	_active_powerups.clear()
	_active_trains = 0
	_rows_spawned = 0
	_last_template = ""
	debug_rows.clear()
	_chunk_cursor = CHUNK_LENGTH
	_row_cursor = pz - ROW_START
	_next_powerup_distance = 420.0
	_cleanup_timer = 0.0
	_fill_ahead()


# --- Generation loop -------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null:
		return
	if GameState.state == GameState.State.DEAD:
		return      # run over: stop generating and recycling behind the wreck
	_fill_ahead()
	_cleanup_timer -= delta
	if _cleanup_timer <= 0.0:
		_cleanup_timer = 0.25
		_release_behind()


func _fill_ahead() -> void:
	var pz := player.position.z
	while _chunk_cursor > pz - float(VISIBLE_CHUNKS) * CHUNK_LENGTH:
		_spawn_chunk(_chunk_cursor)
		_chunk_cursor -= CHUNK_LENGTH
	while _row_cursor > pz - ROW_AHEAD:
		_spawn_row(_row_cursor)
		_row_cursor -= _row_spacing()


func _spawn_chunk(z_begin: float) -> void:
	if _chunk_pool.is_empty():
		# Out of pooled chunks: reclaim the one furthest behind the player so
		# the floor can never develop a hole.
		var rearmost_index := -1
		var rearmost_z := -INF
		for i in _active_chunks.size():
			if _active_chunks[i].begin_z > rearmost_z:
				rearmost_z = _active_chunks[i].begin_z
				rearmost_index = i
		if rearmost_index < 0:
			return
		var reclaimed: TrackChunk = _active_chunks[rearmost_index]
		_active_chunks.remove_at(rearmost_index)
		reclaimed.recycle()
		_chunk_pool.append(reclaimed)
	var chunk: TrackChunk = _chunk_pool.pop_back()
	var variant_id := rng.randi_range(0, _variants.size() - 1)
	chunk.spawn(z_begin, _variants[variant_id], variant_id, rng)
	_active_chunks.append(chunk)


func _release_behind() -> void:
	var pz := player.position.z
	var i := _active_chunks.size() - 1
	while i >= 0:
		var chunk := _active_chunks[i]
		if chunk.begin_z - CHUNK_LENGTH > pz + 15.0:
			chunk.recycle()
			_chunk_pool.append(chunk)
			_active_chunks.remove_at(i)
		i -= 1

	var j := _active_obstacles.size() - 1
	while j >= 0:
		if _active_obstacles[j].position.z > pz + 45.0:
			_active_obstacles[j].deactivate()
		j -= 1

	var k := _active_coins.size() - 1
	while k >= 0:
		if _active_coins[k].position.z > pz + 35.0:
			_active_coins[k].deactivate()
		k -= 1

	var m := _active_powerups.size() - 1
	while m >= 0:
		if _active_powerups[m].position.z > pz + 35.0:
			_active_powerups[m].deactivate()
		m -= 1


func _row_spacing() -> float:
	var base := maxf(GameState.speed, GameState.START_SPEED)
	var d := GameState.difficulty()
	return clampf(base * lerpf(1.95, 1.35, d), 24.0, 46.0)


# --- Row / pattern generation ---------------------------------------------

func _spawn_row(z: float) -> void:
	_rows_spawned += 1
	var d := GameState.difficulty()
	var template := _choose_template(d)
	var lanes: Array[int] = [0, 1, 2]
	_shuffle(lanes)
	var kinds: Array[int] = [-1, -1, -1]

	match template:
		"coins_only":
			pass
		"single":
			kinds[lanes[0]] = _pick_kind(d)
		"double":
			kinds[lanes[0]] = _pick_kind(d)
			kinds[lanes[1]] = _pick_kind(d)
		"triple_jump":
			kinds = [Obstacle.Kind.BARRIER, Obstacle.Kind.BARRIER, Obstacle.Kind.BARRIER]
		"triple_slide":
			kinds = [Obstacle.Kind.OVERHEAD, Obstacle.Kind.OVERHEAD, Obstacle.Kind.OVERHEAD]
		"triple_mixed":
			kinds[lanes[0]] = Obstacle.Kind.BARRIER
			kinds[lanes[1]] = Obstacle.Kind.BARRIER
			kinds[lanes[2]] = Obstacle.Kind.BLOCKER
		"train_row":
			kinds[lanes[0]] = -2      # -2 marks "train" inside the row table
			if d > 0.4 and rng.randf() < 0.5:
				kinds[lanes[1]] = Obstacle.Kind.BARRIER

	for lane in 3:
		var kind: int = kinds[lane]
		if kind == -2:
			_spawn_obstacle(Obstacle.Kind.TRAIN, lane, z - TRAIN_LENGTH * 0.5, TRAIN_LENGTH, 9.0 + d * 8.0)
		elif kind >= 0:
			_spawn_obstacle(kind, lane, z)

	_spawn_row_coins(z, kinds, d)
	_maybe_spawn_powerup(z, kinds, d)

	if debug_capture_rows:
		debug_rows.append({"z": z, "kinds": kinds.duplicate(), "template": template, "difficulty": d})


func _choose_template(d: float) -> String:
	if not obstacles_enabled:
		return "coins_only"
	var options: Array[String] = ["coins_only", "single", "single"]
	if d > 0.08:
		options.append("double")
	if d > 0.16:
		options.append("double")
	if d > 0.28:
		options.append("triple_jump")
	if d > 0.42:
		options.append("triple_slide")
	if d > 0.55:
		options.append("triple_mixed")
	if d > 0.20 and _active_trains == 0 and _rows_spawned % 4 == 3:
		options.append("train_row")

	var pick := options[rng.randi_range(0, options.size() - 1)]
	if pick != "coins_only" and pick == _last_template:
		pick = options[rng.randi_range(0, options.size() - 1)]
	_last_template = pick
	return pick


func _pick_kind(d: float) -> int:
	# Early on the game teaches jumping and sliding; blockers (lane changes)
	# only become common once the player has the rhythm.
	var w_barrier := lerpf(0.46, 0.36, d)
	var w_overhead := lerpf(0.36, 0.28, d)
	var w_blocker := lerpf(0.18, 0.36, d)
	var roll := rng.randf() * (w_barrier + w_overhead + w_blocker)
	if roll < w_barrier:
		return Obstacle.Kind.BARRIER
	if roll < w_barrier + w_overhead:
		return Obstacle.Kind.OVERHEAD
	return Obstacle.Kind.BLOCKER


func _shuffle(items: Array[int]) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := items[i]
		items[i] = items[j]
		items[j] = tmp


# --- Spawning primitives ---------------------------------------------------

func _spawn_obstacle(kind: int, lane: int, z: float, length: float = 0.0, speed: float = 0.0) -> void:
	var pool: Array = _obstacle_pools[kind]
	if pool.is_empty():
		pool.append(_create_obstacle(kind))
	var obstacle: Obstacle = pool.pop_back()
	obstacle.activate(lane, z, length, speed)
	_active_obstacles.append(obstacle)
	if kind == Obstacle.Kind.TRAIN:
		_active_trains += 1


func _spawn_coin(lane_x: float, height: float, z: float) -> void:
	if _coin_pool.is_empty():
		return
	var coin: Coin = _coin_pool.pop_back()
	coin.activate(lane_x, height, z)
	_active_coins.append(coin)


func _spawn_powerup(kind: int, lane: int, z: float) -> void:
	var pool: Array = _powerup_pools[kind]
	if pool.is_empty():
		return
	var powerup: PowerUp = pool.pop_back()
	powerup.activate(Player.LANE_X[lane], 1.15, z)
	_active_powerups.append(powerup)


# --- Coin patterns ---------------------------------------------------------

func _spawn_row_coins(z: float, kinds: Array[int], d: float) -> void:
	for lane in 3:
		var kind: int = kinds[lane]
		var lane_x: float = Player.LANE_X[lane]
		if kind == -1:
			var chance := 0.8 if not obstacles_enabled else 0.62
			if rng.randf() < chance:
				_coin_line(lane_x, z - 1.0, rng.randi_range(4, 6), 0.95, -2.6)
		elif kind == Obstacle.Kind.BARRIER:
			if rng.randf() < 0.5:
				_coin_arc(lane_x, z)
		elif kind == Obstacle.Kind.OVERHEAD:
			if rng.randf() < 0.55:
				_coin_line(lane_x, z, 4, 0.5, -2.4)

	if obstacles_enabled and rng.randf() < 0.13:
		var free_lanes := 0
		for lane in 3:
			if kinds[lane] == -1:
				free_lanes += 1
		if free_lanes >= 2:
			_coin_zigzag(z - 6.0)


func _coin_line(lane_x: float, z_start: float, count: int, height: float, step: float) -> void:
	for i in count:
		_spawn_coin(lane_x, height, z_start + step * float(i))


func _coin_arc(lane_x: float, z: float) -> void:
	## Coins laid out along the jump arc, rewarding the jump-over.
	var offsets := [-4.0, -2.0, 0.0, 2.0, 4.0]
	var heights := [1.15, 1.85, 2.3, 1.85, 1.15]
	for i in offsets.size():
		_spawn_coin(lane_x, heights[i], z + offsets[i])


func _coin_zigzag(z_start: float) -> void:
	var step := 2.6
	for i in 6:
		var t := float(i) / 5.0
		var lane_x := lerpf(Player.LANE_X[0], Player.LANE_X[2], t)
		_spawn_coin(lane_x, 0.95, z_start - step * float(i))


func _maybe_spawn_powerup(z: float, kinds: Array[int], d: float) -> void:
	if not obstacles_enabled:
		return
	if GameState.distance < _next_powerup_distance:
		return
	var free: Array[int] = []
	for lane in 3:
		if kinds[lane] == -1:
			free.append(lane)
	if free.is_empty():
		return
	var kind := PowerUp.Kind.MAGNET if rng.randf() < 0.5 else PowerUp.Kind.BOOST
	_spawn_powerup(kind, free[rng.randi_range(0, free.size() - 1)], z - 8.0)
	_next_powerup_distance = GameState.distance + rng.randf_range(430.0, 700.0)


# --- Pool callbacks --------------------------------------------------------

func _on_obstacle_released(node: Obstacle) -> void:
	_active_obstacles.erase(node)
	if node.kind == Obstacle.Kind.TRAIN:
		_active_trains = maxi(0, _active_trains - 1)
	var pool: Array = _obstacle_pools[node.kind]
	if not pool.has(node):
		pool.append(node)


func _on_coin_released(node: Coin) -> void:
	_active_coins.erase(node)
	if not _coin_pool.has(node):
		_coin_pool.append(node)


func _on_powerup_released(node: PowerUp) -> void:
	_active_powerups.erase(node)
	var pool: Array = _powerup_pools[node.kind]
	if not pool.has(node):
		pool.append(node)

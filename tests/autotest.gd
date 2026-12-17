extends Node
## Automated gameplay test harness.
##
## Boots the real game scene headlessly, drives it through simulated input and
## asserts on the state of every gameplay system (movement, generation,
## collectibles, power-ups, collisions, scoring, persistence, pooling).
##
## Run with:
##   Godot_v4.8-stable_win64_console.exe --headless --path <project> \
##       --scene res://tests/autotest.tscn
## Exit code 0 = all checks passed.

const MAIN_SCENE := preload("res://scenes/main/main.tscn")

var main: Node3D
var failures: Array[String] = []
var checks: int = 0
var _node_baseline: int = 0


func _ready() -> void:
	print("\n=== Neon Rush automated tests ===")
	# Watchdog: never leave a hung test run behind.
	var watchdog := Timer.new()
	watchdog.wait_time = 300.0
	watchdog.one_shot = true
	watchdog.process_mode = Node.PROCESS_MODE_ALWAYS
	watchdog.timeout.connect(func() -> void:
		push_error("autotest watchdog fired")
		print("=== RESULT: TIMEOUT ===")
		get_tree().quit(2)
	)
	add_child(watchdog)
	watchdog.start()
	await _run_suite()
	print("\n=== %d checks, %d failed ===" % [checks, failures.size()])
	for f in failures:
		print("  FAILED: ", f)
	print("=== RESULT: %s ===\n" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(1 if failures.size() > 0 else 0)


func check(condition: bool, label: String, detail: String = "") -> void:
	checks += 1
	if condition:
		print("  [ok]   ", label)
	else:
		failures.append(label + (" :: " + detail if detail != "" else ""))
		print("  [FAIL] ", label, (" :: " + detail if detail != "" else ""))


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func count_nodes(root: Node) -> int:
	var total := 1
	for child in root.get_children():
		total += count_nodes(child)
	return total


func _run_suite() -> void:
	# --- 1. Boot -----------------------------------------------------------
	main = MAIN_SCENE.instantiate()
	add_child(main)
	await frames(4)

	check(main.player != null, "player instance exists")
	check(main.track != null, "track manager exists")
	check(main.camera_rig != null and main.camera_rig.camera != null, "camera rig + camera exist")
	check(main.hud != null and main.main_menu != null and main.game_over != null, "UI screens exist")
	check(GameState.state == GameState.State.MENU, "boots into menu state")
	check(main.player.controls_enabled == false, "player ignores input on the menu")

	# --- 2. Attract mode ---------------------------------------------------
	var start_z: float = main.player.position.z
	await frames(30)
	check(main.player.position.z < start_z, "attract-mode runner moves forward")
	check(main.track._active_chunks.size() >= 6, "corridor chunks generated while idle",
		"got %d" % main.track._active_chunks.size())
	check(main.main_menu.visible, "main menu visible on boot")

	# --- 3. Menu has no hazards, but coins do spawn ------------------------
	var menu_hazards := 0
	for o in main.track._active_obstacles:
		if o.active:
			menu_hazards += 1
	check(menu_hazards == 0, "no obstacles in menu attract mode", "found %d" % menu_hazards)

	# --- 4. Start a run ----------------------------------------------------
	main._start_run()
	await frames(4)
	check(GameState.state == GameState.State.PLAYING, "PLAYING after start")
	check(main.hud.visible, "HUD visible during a run")
	check(not main.main_menu.visible, "menu hidden during a run")
	check(main.player.controls_enabled, "player accepts input in a run")
	check(absf(main.player.position.z) < 5.0 and GameState.distance < 5.0, "run restarts from the origin",
		"z=%.2f distance=%.2f" % [main.player.position.z, GameState.distance])

	# --- 5. Lane switching -------------------------------------------------
	main.player._change_lane(-1)
	await frames(30)
	check(main.player.lane == 0, "lane index moved left")
	check(absf(main.player.position.x - Player.LANE_X[0]) < 0.05, "player x snapped to left lane",
		"x=%f" % main.player.position.x)
	main.player._change_lane(2)
	await frames(40)
	check(main.player.lane == 2, "lane clamped to the right lane")
	check(absf(main.player.position.x - Player.LANE_X[2]) < 0.05, "player x snapped to right lane")
	main.player._change_lane(-1)
	await frames(30)

	# --- 6. Jump -----------------------------------------------------------
	main.player._request_jump()
	await frames(2)
	check(not main.player.grounded, "jump leaves the ground")
	var peak := 0.0
	for i in 40:
		await get_tree().physics_frame
		peak = maxf(peak, main.player.position.y)
	check(peak > 1.2, "jump reaches a usable height", "peak=%.2f" % peak)
	await frames(40)
	check(main.player.grounded, "player lands again")
	check(is_equal_approx(main.player.position.y, 0.0), "player rests on the road")

	# --- 7. Sliding --------------------------------------------------------
	main.player._request_slide()
	await frames(3)
	check(main.player.sliding, "slide starts on the ground")
	check(main.player._hitbox_shape.shape == main.player._slide_shape, "collider shrinks while sliding")
	await frames(50)
	check(not main.player.sliding, "slide ends on its own")
	check(main.player._hitbox_shape.shape == main.player._body_shape, "collider restored after the slide")

	# --- 8. Coins ----------------------------------------------------------
	var coins_before := GameState.coins
	main.track._spawn_coin(main.player.position.x, 0.95, main.player.position.z - 1.5)
	await frames(20)
	check(GameState.coins > coins_before, "coin collected on contact",
		"%d -> %d" % [coins_before, GameState.coins])

	# --- 9. Magnet ---------------------------------------------------------
	GameState.activate_magnet()
	check(GameState.has_magnet(), "magnet activates")
	var magnet_coin: Coin = null
	for c in main.track._active_coins:
		if not c.active:
			magnet_coin = c
			break
	if magnet_coin == null:
		main.track._spawn_coin(Player.LANE_X[0], 0.95, main.player.position.z - 4.0)
		magnet_coin = main.track._active_coins[main.track._active_coins.size() - 1]
	else:
		magnet_coin.activate(Player.LANE_X[0], 0.95, main.player.position.z - 4.0)
	var coin_x_before: float = magnet_coin.position.x
	var magnet_coins := GameState.coins
	await frames(25)
	check(magnet_coin.position.x != coin_x_before or GameState.coins > magnet_coins,
		"magnet pulls coins toward the player")
	await frames(30)

	# --- 10. Power-up pickup ----------------------------------------------
	GameState.boost_left = 0.0
	main.track._spawn_powerup(PowerUp.Kind.BOOST, main.player.lane, main.player.position.z - 2.0)
	await frames(20)
	check(GameState.has_boost(), "shield boost picked up")
	check(main.player.visuals._shield.visible, "shield bubble shown while boosted")

	# --- 10b. HUD pop must not drift (bug: coin label grew off-screen) -----
	for i in 8:
		FX.pop(main.hud._coin_label, 0.14, 0.2)
		main.hud._on_coins_changed(i)
		await frames(2)
	await frames(40)
	var coin_scale: Vector2 = main.hud._coin_label.scale
	var pop_base: Vector2 = main.hud._coin_label.get_meta("fx_pop_base", Vector2.ZERO)
	check(absf(pop_base.x - 1.0) < 0.001 and absf(pop_base.y - 1.0) < 0.001,
		"pop keeps a fixed resting scale", "base=%s" % str(pop_base))
	check(coin_scale.x < 1.2 and coin_scale.y < 1.2,
		"repeated HUD pops never compound", "scale=%s" % str(coin_scale))

	# --- 11. Boost smashes obstacles --------------------------------------
	var before_crash := GameState.state
	main.track._spawn_obstacle(Obstacle.Kind.BLOCKER, main.player.lane, main.player.position.z - 4.0)
	await frames(30)
	check(GameState.state == before_crash, "boost lets the player smash through a blocker")

	# --- 12. Crash + game over --------------------------------------------
	GameState.boost_left = 0.0
	main.track._spawn_obstacle(Obstacle.Kind.BLOCKER, main.player.lane, main.player.position.z - 5.0)
	var crashed := false
	for i in 60:
		await get_tree().physics_frame
		if GameState.state == GameState.State.DEAD:
			crashed = true
			break
	check(crashed, "hitting a blocker ends the run")
	check(main.player.dying, "player plays the death animation")

	# World must freeze: nothing may keep moving behind the game-over screen.
	await frames(30)
	var probe_coin: Coin = null
	for c in main.track._active_coins:
		if c.active:
			probe_coin = c
			break
	if probe_coin == null:
		main.track._spawn_coin(Player.LANE_X[0], 0.95, main.player.position.z - 12.0)
		probe_coin = main.track._active_coins[main.track._active_coins.size() - 1]
	var coin_spin_before: float = probe_coin._visual.rotation.y
	var player_z_before: float = main.player.position.z
	await frames(24)
	check(is_equal_approx(probe_coin._visual.rotation.y, coin_spin_before),
		"coins stop spinning once the run is over")
	check(absf(main.player.position.z - player_z_before) < 0.05,
		"player stays put once the run is over")

	await frames(90)
	check(main.game_over.visible, "game over screen appears")
	check(get_tree().paused, "world is frozen behind the game-over screen")
	check(SaveData.best_score > 0, "best score persisted from the finished run")
	check(SaveData.total_coins > 0, "lifetime coins persisted")

	# --- 13. Restart -------------------------------------------------------
	var best := SaveData.best_score
	main._start_run()
	await frames(6)
	check(GameState.state == GameState.State.PLAYING, "restart returns to PLAYING")
	check(GameState.distance < 5.0 and GameState.coins == 0 and GameState.score < 100,
		"restart clears the score",
		"distance=%.2f coins=%d score=%d" % [GameState.distance, GameState.coins, GameState.score])
	check(not main.game_over.visible, "game over screen hidden after restart")
	check(SaveData.best_score >= best, "high score survives a restart")

	# --- 14. Pause / resume ------------------------------------------------
	main._toggle_pause()
	await frames(3)
	check(GameState.state == GameState.State.PAUSED, "escape pauses the run")
	check(get_tree().paused, "scene tree pauses")
	check(main.pause_menu.visible, "pause menu visible")
	var paused_z: float = main.player.position.z
	await frames(20)
	check(absf(main.player.position.z - paused_z) < 0.001, "player frozen while paused")

	# Resume through the real input path: Main runs in PROCESS_MODE_ALWAYS, so
	# keys still arrive while the tree is paused.
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(5)
	check(GameState.state == GameState.State.PLAYING, "escape key resumes while paused")
	check(not get_tree().paused, "scene tree unpaused")

	# --- 15. Long run: generation, difficulty, pooling ---------------------
	main.track.debug_capture_rows = true
	main.track.debug_rows.clear()
	_node_baseline = count_nodes(main)
	var nodes_early := 0
	var obstacles_seen := 0
	for i in 2600:
		await get_tree().physics_frame
		if i == 900:
			nodes_early = count_nodes(main)
		if main.player.position.z < -1.0 and GameState.state != GameState.State.PLAYING:
			break
		# Survive the endurance run so generation keeps rolling.
		if GameState.has_boost() == false and i % 40 == 0:
			GameState.boost_left = 2.0
		if i % 30 == 0:
			main.player.position.x = Player.LANE_X[main.player.lane]
	if GameState.state == GameState.State.PLAYING:
		main.player.collisions_enabled = false
	await frames(2)

	check(GameState.distance > 400.0, "run covers real distance", "%.0f m" % GameState.distance)
	check(GameState.speed > GameState.START_SPEED + 1.0, "speed ramps up with distance",
		"%.1f m/s" % GameState.speed)
	check(main.track.debug_rows.size() > 12, "many rows generated", "%d" % main.track.debug_rows.size())

	# Fairness: a row may never block all three lanes with unavoidable hazards.
	var unfair := 0
	var min_spacing := 1000.0
	var prev_z := 0.0
	var jumpables := 0
	for row in main.track.debug_rows:
		var kinds: Array = row["kinds"]
		var unavoidable := 0
		var jumpable := 0
		for k in kinds:
			if k == Obstacle.Kind.BLOCKER or k == -2:
				unavoidable += 1
			elif k == Obstacle.Kind.BARRIER or k == Obstacle.Kind.OVERHEAD:
				jumpable += 1
		if unavoidable >= 3:
			unfair += 1
		if jumpable > 0:
			jumpables += 1
		var z: float = row["z"]
		if prev_z != 0.0:
			min_spacing = minf(min_spacing, absf(prev_z - z))
		prev_z = z
	check(unfair == 0, "no row blocks all three lanes unavoidably", "%d bad rows" % unfair)
	check(jumpables > 6, "obstacles the player can jump/slide over are common")
	check(min_spacing >= 20.0, "rows keep a fair reaction gap", "min %.1f m" % min_spacing)

	# Chunk continuity: no holes in the floor.
	var sorted_chunks: Array = main.track._active_chunks.duplicate()
	sorted_chunks.sort_custom(func(a, b): return a.begin_z > b.begin_z)
	var gap_ok := true
	for i in range(sorted_chunks.size() - 1):
		var dz: float = absf(sorted_chunks[i].begin_z - sorted_chunks[i + 1].begin_z)
		if absf(dz - TrackChunk.LENGTH) > 0.01:
			gap_ok = false
	check(sorted_chunks.size() >= 6, "chunks stay alive around the player", "%d" % sorted_chunks.size())
	check(gap_ok, "chunks are contiguous (no floor gaps)")

	# Pooling: the object budget must not grow without bound.
	var nodes_late := count_nodes(main)
	check(nodes_late < nodes_early * 1.35, "node count stays bounded during a long run",
		"%d -> %d (baseline %d)" % [nodes_early, nodes_late, _node_baseline])
	check(main.track._coin_pool.size() + main.track._active_coins.size() > 0, "coin pool intact")
	check(main.track._chunk_pool.size() + main.track._active_chunks.size() == TrackManager.CHUNK_POOL_SIZE,
		"chunk pool never leaks",
		"%d" % (main.track._chunk_pool.size() + main.track._active_chunks.size()))

	# Score integrity
	var expected_min := int(GameState.distance) + GameState.coins * GameState.COIN_SCORE - 4
	check(GameState.score >= expected_min, "score tracks distance + coins",
		"score=%d expected>=%d" % [GameState.score, expected_min])

	# --- 16. Back to menu --------------------------------------------------
	main.player.collisions_enabled = true
	main._enter_menu()
	await frames(6)
	check(GameState.state == GameState.State.MENU, "returns to menu")
	check(main.main_menu.visible, "main menu shown again")
	check(main.hud.visible == false, "HUD hidden in the menu")
	check(main.track.obstacles_enabled == false, "obstacles disabled in attract mode")

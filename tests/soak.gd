extends Node
## Windowed soak test: plays the game with a real renderer for ~20 seconds of
## wall-clock time while poking random inputs, then reports frame rate, node
## count and memory so performance and leak behaviour are measured, not guessed.
##
## Run with:
##   Godot_v4.8-stable_win64.exe --path <project> --scene res://tests/soak.tscn

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
const DURATION := 20.0

var main: Node3D
var _fps_samples: Array[float] = []
var _actions := 0


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main = MAIN_SCENE.instantiate()
	add_child(main)
	await _wait(1.5)

	main._start_run()
	main.player.collisions_enabled = false   # measure performance, not skill
	await _wait(0.5)

	var nodes_start := _count_nodes(main)
	var mem_start := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	print("=== soak: %.0fs of gameplay ===" % DURATION)

	var elapsed := 0.0
	while elapsed < DURATION:
		await _wait(1.0)
		elapsed += 1.0
		_poke_input()
		var fps := Engine.get_frames_per_second()
		_fps_samples.append(fps)
		print("  t=%2.0fs  fps=%3d  speed=%5.1f m/s  dist=%6.0f m  coins=%3d  lv=%d" % [
			elapsed, fps, GameState.movement_speed(), GameState.distance, GameState.coins,
			1 + int(GameState.difficulty() * 9.0)])

	var nodes_end := _count_nodes(main)
	var mem_end := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var total := 0.0
	var worst := 9999.0
	for s in _fps_samples:
		total += s
		worst = minf(worst, s)
	var average := total / maxf(1.0, float(_fps_samples.size()))
	print("--- summary ---")
	print("  average fps: %.1f   worst second: %.1f" % [average, worst])
	print("  nodes: %d -> %d   static memory: %.1f MB -> %.1f MB" % [nodes_start, nodes_end, mem_start, mem_end])
	print("  distance: %.0f m   coins: %d   score: %d   inputs: %d" % [
		GameState.distance, GameState.coins, GameState.score, _actions])
	print("  obstacles alive: %d   coins alive: %d   chunks alive: %d" % [
		main.track._active_obstacles.size(), main.track._active_coins.size(),
		main.track._active_chunks.size()])
	print("  HUD coin label scale: %s (must stay near 1,1)" % str(main.hud._coin_label.scale))
	print("=== soak done ===")
	get_tree().quit(0)


func _poke_input() -> void:
	## Random but legal player input, exercised through the public API.
	var roll := randf()
	if roll < 0.25:
		main.player._request_jump()
	elif roll < 0.45:
		main.player._request_slide()
	elif roll < 0.72:
		main.player._change_lane(-1)
	else:
		main.player._change_lane(1)
	_actions += 1


func _count_nodes(root: Node) -> int:
	var total := 1
	for child in root.get_children():
		total += _count_nodes(child)
	return total


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
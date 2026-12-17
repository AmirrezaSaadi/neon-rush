extends Node
## Screenshot harness: boots the real game with a real renderer, drives it
## through every screen and saves PNGs to res://screenshots/ so the visuals can
## be reviewed (and shader compilation can be validated) outside the game.
##
## Run with:
##   Godot_v4.8-stable_win64.exe --path <project> --scene res://tests/screenshot.tscn

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
const OUT_DIR := "res://screenshots"

var main: Node3D
var shots: int = 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	main = MAIN_SCENE.instantiate()
	add_child(main)
	await _wait(2.0)

	await _shot("01_main_menu")

	# --- Gameplay ---------------------------------------------------------
	main._start_run()
	main.player.collisions_enabled = false   # posed shots, no accidental deaths
	await _wait(3.0)
	await _shot("02_gameplay")

	_pose_hazard_row()
	await _wait(0.55)
	await _shot("03_obstacles")

	main.player._request_jump()
	await _wait(0.26)
	await _shot("04_jump")

	main.player._request_slide()
	await _wait(0.18)
	await _shot("05_slide")

	GameState.activate_boost()
	GameState.activate_magnet()
	await _wait(0.9)
	await _shot("06_powerups")

	# --- Menus ------------------------------------------------------------
	main._toggle_pause()
	await _wait(0.6)
	await _shot("07_pause_menu")

	main.credits_panel.show_menu()
	await _wait(0.6)
	await _shot("08_credits")

	main._close_credits()
	main.settings_panel.show_menu()
	await _wait(0.6)
	await _shot("09_settings")

	main._close_settings()
	main._set_paused(false)
	await _wait(0.4)

	# --- Death + game over ------------------------------------------------
	GameState.boost_left = 0.0
	main.player.collisions_enabled = true
	main.track._spawn_obstacle(Obstacle.Kind.BLOCKER, main.player.lane, main.player.position.z - 6.0)
	await _wait(3.4)
	await _shot("10_game_over")

	print("screenshot harness: wrote %d images to %s" % [shots, ProjectSettings.globalize_path(OUT_DIR)])
	get_tree().quit(0)


func _pose_hazard_row() -> void:
	## A representative hazard row + coin arc, framed the way it appears in play.
	var z: float = main.player.position.z
	main.track._spawn_obstacle(Obstacle.Kind.BARRIER, 0, z - 20.0)
	main.track._spawn_obstacle(Obstacle.Kind.BLOCKER, 2, z - 20.0)
	main.track._spawn_obstacle(Obstacle.Kind.OVERHEAD, 1, z - 34.0)
	main.track._coin_arc(Player.LANE_X[1], z - 44.0)
	main.track._coin_line(Player.LANE_X[1], z - 20.0, 5, 0.95, -2.6)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var err := image.save_png(path)
	if err == OK:
		shots += 1
		print("  saved ", path)
	else:
		push_error("failed to save %s (%d)" % [path, err])

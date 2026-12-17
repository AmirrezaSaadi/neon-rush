extends Node3D
## Neon Rush — game root.
##
## Owns the world (player, track generator, camera, sky), the whole UI layer and
## the run lifecycle (menu → play → pause → game over → restart).

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const SKY_SHADER := "res://assets/sky_neon.gdshader"

@onready var world: Node3D = $World
@onready var ui_layer: CanvasLayer = $UI

var player: Player
var track: TrackManager
var camera_rig: CameraRig

var ui_root: Control
var hud: HUD
var main_menu: MainMenu
var pause_menu: PauseMenu
var game_over: GameOverScreen
var settings_panel: SettingsPanel
var credits_panel: CreditsPanel

var _skyline: Skyline


func _ready() -> void:
	Palette.clear_caches()
	# Main and the UI must keep running while the tree is paused (pause menu,
	# frozen game-over screen), so the world subtree is explicitly pausable.
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_environment()
	_build_world()
	_build_ui()
	_wire_signals()
	_enter_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveData.save_profile()


# --- Construction ----------------------------------------------------------

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(SKY_SHADER)
	sky.sky_material = sky_material
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.15
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0

	# Neon bloom: the single most important post effect for this look. Kept
	# deliberately restrained so the horizon does not blow out to white.
	env.glow_enabled = true
	env.glow_intensity = 0.88
	env.glow_strength = 1.0
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE

	# Screen-space reflections are off on purpose: on a long metallic floor they
	# leave a hard seam where the screen-space data runs out.
	env.ssr_enabled = false
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.ssao_radius = 1.1

	# Distance haze sells the depth of the endless corridor.
	env.fog_enabled = true
	env.fog_light_color = Color("3b2064")
	env.fog_light_energy = 0.7
	env.fog_density = 0.0030
	env.fog_sky_affect = 0.55
	env.fog_aerial_perspective = 0.7

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.14
	env.adjustment_contrast = 1.05
	env.adjustment_brightness = 1.0

	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "MoonLight"
	sun.rotation_degrees = Vector3(-38, 152, 0)
	sun.light_color = Color("b7c6ff")
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	add_child(sun)


func _build_world() -> void:
	player = PLAYER_SCENE.instantiate()
	world.add_child(player)

	track = TrackManager.new()
	track.name = "Track"
	world.add_child(track)
	track.set_player(player)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	world.add_child(camera_rig)
	camera_rig.target = player
	camera_rig.reset(true)
	camera_rig.camera.current = true

	_skyline = Skyline.new()
	_skyline.name = "Skyline"
	world.add_child(_skyline)
	_skyline.setup(player)


func _build_ui() -> void:
	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = UITheme.make_theme()
	ui_layer.add_child(ui_root)

	hud = HUD.new()
	hud.name = "HUD"
	ui_root.add_child(hud)
	hud.visible = false

	main_menu = MainMenu.new()
	main_menu.name = "MainMenu"
	ui_root.add_child(main_menu)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	ui_root.add_child(pause_menu)

	game_over = GameOverScreen.new()
	game_over.name = "GameOver"
	ui_root.add_child(game_over)

	settings_panel = SettingsPanel.new()
	settings_panel.name = "Settings"
	ui_root.add_child(settings_panel)

	credits_panel = CreditsPanel.new()
	credits_panel.name = "Credits"
	ui_root.add_child(credits_panel)


func _wire_signals() -> void:
	player.crashed.connect(_on_player_crashed)

	hud.pause_pressed.connect(func() -> void: _toggle_pause())
	main_menu.play_pressed.connect(_start_run)
	main_menu.settings_pressed.connect(_open_settings)
	main_menu.credits_pressed.connect(_open_credits)
	main_menu.quit_pressed.connect(_quit)
	pause_menu.resume_pressed.connect(func() -> void: _set_paused(false))
	pause_menu.restart_pressed.connect(_start_run)
	pause_menu.settings_pressed.connect(_open_settings)
	pause_menu.menu_pressed.connect(_enter_menu)
	game_over.retry_pressed.connect(_start_run)
	game_over.menu_pressed.connect(_enter_menu)
	settings_panel.closed.connect(_close_settings)
	credits_panel.closed.connect(_close_credits)
	GameState.run_ended.connect(_on_run_ended)


# --- State transitions -----------------------------------------------------

func _enter_menu() -> void:
	get_tree().paused = false
	GameState.enter_menu()
	player.reset()
	player.controls_enabled = false
	player.collisions_enabled = false
	track.obstacles_enabled = false
	track.reset()
	camera_rig.reset(true)
	hud.hide_now()
	pause_menu.hide_now()
	game_over.hide_now()
	settings_panel.hide_now()
	credits_panel.hide_now()
	main_menu.show_menu()
	AudioBank.play_music("menu")


func _start_run() -> void:
	get_tree().paused = false
	settings_panel.hide_now()
	credits_panel.hide_now()
	main_menu.hide_now()
	pause_menu.hide_now()
	game_over.hide_now()

	player.reset()
	player.controls_enabled = true
	player.collisions_enabled = true
	track.obstacles_enabled = true
	track.reset()
	camera_rig.reset(true)

	GameState.start_run()
	hud.reset_display()
	hud.visible = true
	hud.modulate.a = 0.0
	UITheme.fade_in(hud, Vector2(0, -14), 0.3)
	AudioBank.play_music("run")


func _set_paused(paused: bool) -> void:
	if paused and GameState.state != GameState.State.PLAYING:
		return
	if not paused and GameState.state != GameState.State.PAUSED:
		return
	GameState.set_paused(paused)
	if paused:
		pause_menu.show_menu()
	else:
		pause_menu.hide_menu()


func _toggle_pause() -> void:
	if settings_panel.visible:
		_close_settings()
		return
	if GameState.state == GameState.State.PLAYING:
		_set_paused(true)
	elif GameState.state == GameState.State.PAUSED:
		_set_paused(false)


func _open_settings() -> void:
	get_tree().paused = GameState.state == GameState.State.PAUSED
	settings_panel.show_menu()


func _close_settings() -> void:
	settings_panel.hide_menu()
	get_tree().paused = GameState.state == GameState.State.PAUSED


func _open_credits() -> void:
	credits_panel.show_menu()


func _close_credits() -> void:
	credits_panel.hide_menu()

func _quit() -> void:
	SaveData.save_profile()
	get_tree().quit()


# --- Run events ------------------------------------------------------------

func _on_player_crashed() -> void:
	if GameState.state != GameState.State.PLAYING:
		return
	player.begin_death()
	camera_rig.shake(0.36, 3.2)
	AudioBank.play("crash")
	AudioBank.duck_music(10.0)
	var impact := player.global_position + Vector3(0, 1.0, 0)
	FX.burst(world, impact, Palette.RED, 36, 11.0, 0.85, 0.3)
	FX.burst(world, impact, Palette.AMBER, 18, 7.0, 0.6, 0.2)
	FX.ring(world, impact + Vector3(0, -0.4, 0), Palette.RED, 5.0, 0.7)
	GameState.end_run()


func _on_run_ended(score: int, coins: int, distance: float, is_record: bool) -> void:
	var timer := get_tree().create_timer(1.35)
	timer.timeout.connect(func() -> void:
		hud.hide_now()
		# Freeze-frame: the world is paused under the summary so nothing keeps
		# moving behind the game-over screen. `Main` and the UI run in
		# PROCESS_MODE_ALWAYS, so input and the fade still work.
		get_tree().paused = true
		game_over.show_result(score, coins, distance, SaveData.best_score, is_record)
		if is_record:
			AudioBank.play("record")
	)


# --- Input / frame loop ----------------------------------------------------

func _process(delta: float) -> void:
	GameState.advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return

	if event.is_action_pressed("toggle_fullscreen"):
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause"):
		if credits_panel.visible:
			_close_credits()
		elif GameState.state == GameState.State.DEAD:
			_enter_menu()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if settings_panel.visible or credits_panel.visible:
		return

	if event.is_action_pressed("restart") and GameState.is_active_run():
		_start_run()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_accept"):
		if GameState.state == GameState.State.MENU or GameState.state == GameState.State.DEAD:
			_start_run()
			get_viewport().set_input_as_handled()
		elif GameState.state == GameState.State.PAUSED:
			_set_paused(false)
			get_viewport().set_input_as_handled()


func _toggle_fullscreen() -> void:
	var mode := get_window().mode
	var toggled := mode != Window.MODE_FULLSCREEN
	get_window().mode = Window.MODE_FULLSCREEN if toggled else Window.MODE_WINDOWED
	SaveData.set_meta("fullscreen", toggled)

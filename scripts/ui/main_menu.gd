class_name MainMenu
extends MenuScreen
## Title screen. The live corridor runs behind it as an attract-mode backdrop,
## so the menu doubles as a preview of the game.

signal play_pressed()
signal settings_pressed()
signal credits_pressed()
signal quit_pressed()

var _content: VBoxContainer
var _best_label: Label
var _coins_label: Label
var _runs_label: Label
var _pulse: Tween


func _ready() -> void:
	_configure_root(false)
	_build()
	refresh_stats()


func _build() -> void:
	var center := CenterContainer.new()
	_passthrough(center)
	add_child(center)

	_content = VBoxContainer.new()
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 10)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_content)

	var title_wrap := VBoxContainer.new()
	title_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_wrap.add_theme_constant_override("separation", 0)
	var title := UITheme.title("NEON RUSH", 118, UITheme.CYAN, 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_wrap.add_child(title)
	var subtitle := UITheme.label("ENDLESS METRO RUNNER", 26, UITheme.MAGENTA)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_wrap.add_child(subtitle)
	_content.add_child(title_wrap)

	_pulse = create_tween().set_loops()
	_pulse.tween_property(title, "modulate:a", 0.78, 1.6).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(title, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE)

	_content.add_child(UITheme.spacer(22))

	# --- Stats chips ---
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 14)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_best_label = _stat_chip(stats, "BEST", "0", UITheme.CYAN)
	_coins_label = _stat_chip(stats, "COINS", "0", UITheme.AMBER)
	_runs_label = _stat_chip(stats, "RUNS", "0", UITheme.MAGENTA)
	_content.add_child(stats)

	_content.add_child(UITheme.spacer(26))

	# --- Buttons ---
	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var play := make_button("PLAY", 320.0, UITheme.CYAN)
	play.pressed.connect(func() -> void: play_pressed.emit())
	var settings := make_button("SETTINGS", 320.0, UITheme.PURPLE)
	settings.pressed.connect(func() -> void: settings_pressed.emit())
	var credits := make_button("CREDITS", 320.0, UITheme.MAGENTA)
	credits.pressed.connect(func() -> void: credits_pressed.emit())
	var quit := make_button("QUIT", 320.0, UITheme.RED)
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	for node in [play, settings, credits, quit]:
		buttons.add_child(node)
	_content.add_child(buttons)

	_content.add_child(UITheme.spacer(18))

	# --- Controls hint ---
	var hint := UITheme.label(
		"A / D  ·  ← / →   change lane        SPACE / W / ↑   jump        S / ↓   slide        ESC   pause",
		18, UITheme.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(hint)
	var hint2 := UITheme.label("Swipe or drag anywhere to play on touch screens · Gamepad supported", 16, Color(0.55, 0.58, 0.75))
	hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(hint2)


func _stat_chip(parent: Node, caption: String, value: String, color: Color) -> Label:
	var panel := UITheme.chip(color, 168.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var cap := UITheme.label(caption, 15, Color(color.r, color.g, color.b, 0.85))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var val := UITheme.label(value, 30, UITheme.TEXT)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(cap)
	box.add_child(val)
	panel.add_child(box)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return val


func refresh_stats() -> void:
	if _best_label == null:
		return
	_best_label.text = str(SaveData.best_score)
	_coins_label.text = str(SaveData.total_coins)
	_runs_label.text = str(SaveData.runs)


func show_menu() -> void:
	visible = true
	refresh_stats()
	UITheme.fade_in(self, Vector2.ZERO, 0.34)


func hide_menu() -> void:
	UITheme.fade_out(self)

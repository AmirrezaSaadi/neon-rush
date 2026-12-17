class_name PauseMenu
extends MenuScreen
## Pause overlay. Runs with PROCESS_MODE_ALWAYS so it stays interactive while
## the scene tree itself is paused.

signal resume_pressed()
signal restart_pressed()
signal settings_pressed()
signal menu_pressed()

var _content: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_configure_root(true, 0.62)
	_build()
	visible = false


func _build() -> void:
	var center := CenterContainer.new()
	_passthrough(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.94, Color(UITheme.MAGENTA.r, UITheme.MAGENTA.g, UITheme.MAGENTA.b, 0.5)))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var title := UITheme.title("PAUSED", 64, UITheme.MAGENTA, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var caption := UITheme.label("Take a breath. The metro waits.", 18, UITheme.MUTED)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption)
	column.add_child(UITheme.spacer(12))

	var resume := make_button("RESUME", 320.0, UITheme.CYAN)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	var restart := make_button("RESTART", 320.0, UITheme.LIME)
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	var settings := make_button("SETTINGS", 320.0, UITheme.PURPLE)
	settings.pressed.connect(func() -> void: settings_pressed.emit())
	var to_menu := make_button("MAIN MENU", 320.0, UITheme.RED)
	to_menu.pressed.connect(func() -> void: menu_pressed.emit())
	for node in [resume, restart, settings, to_menu]:
		column.add_child(node)

	_content = panel


func show_menu() -> void:
	visible = true
	UITheme.fade_in(self, Vector2.ZERO, 0.28)


func hide_menu() -> void:
	UITheme.fade_out(self)

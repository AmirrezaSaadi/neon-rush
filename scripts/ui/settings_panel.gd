class_name SettingsPanel
extends MenuScreen
## Audio + display settings. Lives on top of either the main menu or the pause
## menu, and writes straight through to SaveData so changes persist.

signal closed()

var _content: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_configure_root(true, 0.72)
	_build()
	visible = false


func _build() -> void:
	var center := CenterContainer.new()
	_passthrough(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.95, Color(UITheme.PURPLE.r, UITheme.PURPLE.g, UITheme.PURPLE.b, 0.5)))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	var title := UITheme.title("SETTINGS", 54, UITheme.PURPLE, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(UITheme.spacer(6))

	column.add_child(make_slider_row("MUSIC VOLUME", SaveData.music_volume,
		func(v: float) -> void: SaveData.set_music_volume(v), UITheme.CYAN))
	column.add_child(make_slider_row("SFX VOLUME", SaveData.sfx_volume,
		func(v: float) -> void: SaveData.set_sfx_volume(v), UITheme.MAGENTA))

	column.add_child(UITheme.spacer(4))

	var fullscreen := CheckButton.new()
	fullscreen.text = "  Fullscreen  (F11)"
	fullscreen.add_theme_font_size_override("font_size", 20)
	fullscreen.button_pressed = SaveData.get_meta("fullscreen", false)
	fullscreen.toggled.connect(func(on: bool) -> void:
		SaveData.set_meta("fullscreen", on)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	)
	column.add_child(fullscreen)

	var note := UITheme.label("Audio settings and progress are saved automatically.", 16, UITheme.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	column.add_child(UITheme.spacer(6))

	var back := make_button("BACK", 320.0, UITheme.CYAN)
	back.pressed.connect(func() -> void: closed.emit())
	column.add_child(back)

	_content = panel


func show_menu() -> void:
	visible = true
	UITheme.fade_in(self, Vector2.ZERO, 0.26)


func hide_menu() -> void:
	UITheme.fade_out(self)

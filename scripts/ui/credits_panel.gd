class_name CreditsPanel
extends MenuScreen
## Credits + asset provenance, mirrored by ASSET_CREDITS.md at the project root.

signal closed()

var _content: Control

const CREDITS_TEXT := """[center][font_size=40][b]NEON RUSH[/b][/font_size][/center]

[center]An original 3D endless runner built with [b]Godot 4.8[/b] and GDScript.[/center]

[center][color=#8f97c9]-----------------------------[/color][/center]

[b]Art[/b]
Every mesh, material, neon strip, sign and character part is generated procedurally
in code from Godot primitives (boxes, spheres, cylinders, torus). No third-party
3D models, textures or fonts are used, so the whole look is licence-free.

[b]Audio[/b]
All music and sound effects were digitally synthesised for this project
(additive/subtractive synthesis + noise shaping) and exported as OGG Vorbis.
No sample packs or libraries were used.

[b]Engine[/b]
Godot Engine 4.8 (MIT licence) — https://godotengine.org

[b]Design[/b]
Inspired by the endless-runner genre; no copyrighted assets or code from any
commercial game are included.

[center][color=#8f97c9]Built by an AI agent from a human brief — then play-tested and verified by hand.[/color][/center]
"""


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
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.95, Color(UITheme.AMBER.r, UITheme.AMBER.g, UITheme.AMBER.b, 0.45)))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = true
	body.custom_minimum_size = Vector2(760, 430)
	body.add_theme_font_size_override("normal_font_size", 18)
	body.add_theme_color_override("default_color", UITheme.TEXT)
	body.text = CREDITS_TEXT
	column.add_child(body)

	var back := make_button("BACK", 320.0, UITheme.CYAN)
	back.pressed.connect(func() -> void: closed.emit())
	column.add_child(back)

	_content = panel


func show_menu() -> void:
	visible = true
	UITheme.fade_in(self, Vector2.ZERO, 0.26)


func hide_menu() -> void:
	UITheme.fade_out(self)
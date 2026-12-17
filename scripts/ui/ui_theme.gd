class_name UITheme
extends RefCounted
## Builds the game's Theme and small factory helpers for the menus.
##
## Everything is code-generated (no external font/style assets) and stays on
## one neon-on-glass visual language: translucent panels, 1-2 px neon borders,
## emboldened default font for a heavier, more "game-like" weight.

const BG := Color("0b0a18")
const TEXT := Color("eaf2ff")
const MUTED := Color("8f97c9")
const CYAN := Palette.CYAN
const MAGENTA := Palette.MAGENTA
const AMBER := Palette.AMBER
const LIME := Palette.LIME
const RED := Palette.RED
const PURPLE := Palette.PURPLE

static var _bold_font: FontVariation
static var _heavy_font: FontVariation


## GDScript resolves static calls in declaration order, so the factory comes
## first here.
static func _make_font(embolden: float) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = embolden
	return fv


static func bold_font() -> FontVariation:
	if _bold_font == null:
		_bold_font = _make_font(0.35)
	return _bold_font


static func heavy_font() -> FontVariation:
	if _heavy_font == null:
		_heavy_font = _make_font(0.9)
	return _heavy_font


# --- Style boxes -----------------------------------------------------------

static func panel_style(alpha: float = 0.9, border: Color = Color(0.18, 0.9, 1.0, 0.45), radius: int = 20) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.043, 0.043, 0.105, alpha)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	sb.content_margin_left = 34.0
	sb.content_margin_right = 34.0
	sb.content_margin_top = 28.0
	sb.content_margin_bottom = 28.0
	return sb


static func button_style(bg: Color, border: Color, border_width: int = 2, radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 34.0
	sb.content_margin_right = 34.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	return sb


static func chip_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.1, 0.72)
	sb.border_color = Color(color.r, color.g, color.b, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


# --- Theme -----------------------------------------------------------------

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = bold_font()
	theme.default_font_size = 20

	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.65))
	theme.set_constant("outline_size", "Label", 0)

	# Buttons: neon outline, darker fill, bright hover.
	theme.set_stylebox("normal", "Button", button_style(Color(0.07, 0.07, 0.16, 0.85), Color(CYAN.r, CYAN.g, CYAN.b, 0.55)))
	theme.set_stylebox("hover", "Button", button_style(Color(0.12, 0.16, 0.32, 0.95), CYAN))
	theme.set_stylebox("pressed", "Button", button_style(Color(0.2, 0.3, 0.5, 1.0), Palette.WHITE))
	theme.set_stylebox("focus", "Button", button_style(Color(0, 0, 0, 0), Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.9)))
	theme.set_stylebox("disabled", "Button", button_style(Color(0.05, 0.05, 0.1, 0.6), Color(0.3, 0.3, 0.4, 0.4)))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Palette.WHITE)
	theme.set_color("font_pressed_color", "Button", Color(0.7, 0.95, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.6))
	theme.set_font_size("font_size", "Button", 26)

	# Panel container background
	theme.set_stylebox("panel", "PanelContainer", panel_style())

	# Sliders
	theme.set_stylebox("slider", "HSlider", button_style(Color(0.08, 0.08, 0.18, 0.9), Color(0.3, 0.35, 0.5, 0.6), 2, 8))
	theme.set_stylebox("grabber_area", "HSlider", button_style(Color(0.15, 0.55, 0.75, 1.0), CYAN, 0, 8))
	theme.set_stylebox("grabber_area_highlight", "HSlider", button_style(Color(0.25, 0.75, 0.95, 1.0), Palette.WHITE, 0, 8))
	theme.set_constant("center_grabber", "HSlider", 1)

	theme.set_stylebox("background", "ProgressBar", button_style(Color(0.06, 0.06, 0.14, 0.8), Color(0.25, 0.3, 0.45, 0.5), 1, 8))
	theme.set_stylebox("fill", "ProgressBar", button_style(Color(0.16, 0.72, 0.95, 0.95), CYAN, 0, 8))

	return theme


# --- Widget factories ------------------------------------------------------

static func label(text: String, size: int = 20, color: Color = TEXT, font: Font = null) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_font_override("font", font if font != null else bold_font())
	return node


## Big display text with a neon outline — used for the title and score.
static func title(text: String, size: int, color: Color = CYAN, outline: int = 12) -> Label:
	var node := label(text, size, color, heavy_font())
	node.add_theme_constant_override("outline_size", outline)
	node.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.08, 0.9))
	node.add_theme_color_override("font_shadow_color", Color(color.r, color.g, color.b, 0.35))
	node.add_theme_constant_override("shadow_offset_x", 0)
	node.add_theme_constant_override("shadow_offset_y", 0)
	node.add_theme_constant_override("shadow_outline_size", 22)
	return node


static func button(text: String, min_width: float = 300.0, accent: Color = CYAN) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(min_width, 62)
	node.add_theme_stylebox_override("normal", button_style(Color(0.07, 0.07, 0.16, 0.85), Color(accent.r, accent.g, accent.b, 0.5)))
	node.add_theme_stylebox_override("hover", button_style(Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.35, 0.95), accent))
	node.add_theme_stylebox_override("pressed", button_style(Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.5, 1.0), Palette.WHITE))
	node.add_theme_stylebox_override("focus", button_style(Color(0, 0, 0, 0), Color(accent.r, accent.g, accent.b, 0.85)))
	node.add_theme_color_override("font_hover_color", Palette.WHITE)
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return node


static func chip(color: Color, min_width: float = 0.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", chip_style(color))
	if min_width > 0.0:
		panel.custom_minimum_size = Vector2(min_width, 0)
	return panel


static func spacer(height: float) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(0, height)
	return node


static func margin(all: float) -> MarginContainer:
	var node := MarginContainer.new()
	node.add_theme_constant_override("margin_left", int(all))
	node.add_theme_constant_override("margin_right", int(all))
	node.add_theme_constant_override("margin_top", int(all))
	node.add_theme_constant_override("margin_bottom", int(all))
	return node


## Full-screen dimmer used behind menus.
static func dimmer(alpha: float = 0.55) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.02, 0.02, 0.06, alpha)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	return rect


## Toggles input handling for a whole widget subtree. Menus fade out while
## still being in the tree, and a transparent Button would otherwise keep
## swallowing clicks.
static func set_interactive(root: Node, enabled: bool) -> void:
	var filter := Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if root is Button or root is Range or root is LineEdit or root is TextEdit:
		(root as Control).mouse_filter = filter
	for child in root.get_children():
		set_interactive(child, enabled)


## Fade a control in. Used for every screen transition.
## Only `modulate` is animated: these controls are laid out by containers, and
## tweening `position` would fight the container and leave panels off-centre.
static func fade_in(node: Control, from_offset: Vector2 = Vector2(0, 0), duration: float = 0.32) -> void:
	set_interactive(node, true)
	node.modulate.a = 0.0
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 1.0, duration)


## Fade a control out and call `on_done` when finished (used when closing UI).
## Input is switched off immediately, before the first faded frame is drawn.
static func fade_out(node: Control, duration: float = 0.18, on_done: Callable = Callable()) -> void:
	set_interactive(node, false)
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, duration)
	tween.tween_callback(func() -> void:
		node.visible = false
		node.modulate.a = 1.0
		if on_done.is_valid():
			on_done.call()
	)

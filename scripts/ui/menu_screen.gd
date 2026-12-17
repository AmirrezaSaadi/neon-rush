class_name MenuScreen
extends Control
## Shared behaviour for every full-screen menu: pass-through root, click sounds
## on buttons and the fade/slide transitions used between screens.

var _dim: ColorRect


func _configure_root(with_dimmer: bool = true, dim_alpha: float = 0.58) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if with_dimmer and _dim == null:
		_dim = UITheme.dimmer(dim_alpha)
		add_child(_dim)


## Mouse-transparent wrapper for layout containers that should not eat clicks.
func _passthrough(node: Control) -> Control:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func make_button(text: String, min_width: float = 300.0, accent: Color = UITheme.CYAN) -> Button:
	var node := UITheme.button(text, min_width, accent)
	node.mouse_entered.connect(func() -> void: AudioBank.play_ui("hover"))
	node.pressed.connect(func() -> void: AudioBank.play_ui("click"))
	return node


## Instantly shows/hides a screen (used when a run starts and the UI must get
## out of the way on the very next frame).
func show_now() -> void:
	UITheme.set_interactive(self, true)
	visible = true
	modulate.a = 1.0


func hide_now() -> void:
	UITheme.set_interactive(self, false)
	visible = false
	modulate.a = 1.0


func make_slider_row(caption: String, value: float, on_change: Callable, accent: Color = UITheme.CYAN) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)

	var header := HBoxContainer.new()
	header.add_child(UITheme.label(caption, 20, UITheme.MUTED))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var readout := UITheme.label("%d%%" % int(value * 100.0), 20, accent)
	header.add_child(readout)
	box.add_child(header)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size = Vector2(320, 26)
	slider.value_changed.connect(func(v: float) -> void:
		readout.text = "%d%%" % int(v * 100.0)
		on_change.call(v)
	)
	box.add_child(slider)
	return box

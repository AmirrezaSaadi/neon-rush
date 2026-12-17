class_name HUD
extends MenuScreen
## In-run heads-up display: score, coins, distance, speed meter, active
## power-ups with countdowns and the pause button.

signal pause_pressed()

var _score_label: Label
var _distance_label: Label
var _coin_label: Label
var _streak_label: Label
var _speed_bar: ProgressBar
var _level_label: Label
var _popup: Label
var _magnet_chip: PanelContainer
var _magnet_bar: ProgressBar
var _magnet_time: Label
var _boost_chip: PanelContainer
var _boost_bar: ProgressBar
var _boost_time: Label
var _popup_tween: Tween


class CoinIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 17.0, Color(1.0, 0.76, 0.28, 0.22))
		draw_arc(c, 15.5, 0.0, TAU, 48, UITheme.AMBER, 3.2, true)
		draw_circle(c, 6.0, UITheme.AMBER)


func _ready() -> void:
	_configure_root(false)
	_build()
	_connect_state()
	_set_visible_powerups(false, false)


func _build() -> void:
	var margin := UITheme.margin(30.0)
	_passthrough(margin)
	add_child(margin)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	# --- Top row -----------------------------------------------------------
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 18)
	column.add_child(top)

	var score_box := VBoxContainer.new()
	score_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_box.add_theme_constant_override("separation", 2)
	_score_label = UITheme.title("0", 62, UITheme.CYAN, 12)
	score_box.add_child(_score_label)
	var underline := ColorRect.new()
	underline.color = Color(UITheme.CYAN.r, UITheme.CYAN.g, UITheme.CYAN.b, 0.5)
	underline.custom_minimum_size = Vector2(0, 4)
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_box.add_child(underline)
	_distance_label = UITheme.label("0 m", 22, UITheme.MUTED)
	score_box.add_child(_distance_label)
	top.add_child(score_box)

	var expand := Control.new()
	expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(expand)

	# --- Coins + streak ----------------------------------------------------
	var coin_box := HBoxContainer.new()
	coin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_box.add_theme_constant_override("separation", 8)
	var coin_chip := UITheme.chip(UITheme.AMBER, 190.0)
	var coin_row := HBoxContainer.new()
	coin_row.add_theme_constant_override("separation", 10)
	coin_row.add_child(CoinIcon.new())
	_coin_label = UITheme.title("0", 44, UITheme.AMBER, 10)
	coin_row.add_child(_coin_label)
	coin_chip.add_child(coin_row)
	coin_box.add_child(coin_chip)
	_streak_label = UITheme.title("", 26, UITheme.LIME, 8)
	coin_box.add_child(_streak_label)
	top.add_child(coin_box)

	var pause_button := UITheme.button("II", 76.0, UITheme.MAGENTA)
	pause_button.custom_minimum_size = Vector2(76, 62)
	pause_button.tooltip_text = "Pause (Esc)"
	pause_button.mouse_entered.connect(func() -> void: AudioBank.play_ui("hover"))
	pause_button.pressed.connect(func() -> void:
		AudioBank.play_ui("click")
		pause_pressed.emit()
	)
	top.add_child(pause_button)

	# --- Middle: power-up activation popup --------------------------------
	# The popup sits above the runner's head, never over the play area.
	var mid_expand := Control.new()
	mid_expand.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_expand.size_flags_stretch_ratio = 0.7
	mid_expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(mid_expand)

	_popup = UITheme.title("", 54, UITheme.CYAN, 14)
	_popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup.modulate.a = 0.0
	_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.resized.connect(func() -> void: _popup.pivot_offset = _popup.size * 0.5)
	column.add_child(_popup)

	var lower_expand := Control.new()
	lower_expand.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lower_expand.size_flags_stretch_ratio = 2.4
	lower_expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(lower_expand)

	# --- Bottom row: power-ups + speed ------------------------------------
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 18)
	column.add_child(bottom)

	var powerup_box := VBoxContainer.new()
	powerup_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	powerup_box.add_theme_constant_override("separation", 8)
	_magnet_chip = _powerup_chip(powerup_box, "MAGNET", UITheme.MAGENTA)
	_boost_chip = _powerup_chip(powerup_box, "SHIELD", UITheme.CYAN)
	bottom.add_child(powerup_box)

	var expand2 := Control.new()
	expand2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expand2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(expand2)

	# --- Speed meter -------------------------------------------------------
	var speed_box := VBoxContainer.new()
	speed_box.custom_minimum_size = Vector2(320, 0)
	speed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_box.add_theme_constant_override("separation", 4)
	var speed_header := HBoxContainer.new()
	speed_header.add_child(UITheme.label("SPEED", 18, UITheme.MUTED))
	var hs := Control.new()
	hs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_header.add_child(hs)
	_level_label = UITheme.label("LV 1", 18, UITheme.LIME)
	speed_header.add_child(_level_label)
	speed_box.add_child(speed_header)
	_speed_bar = ProgressBar.new()
	_speed_bar.max_value = GameState.MAX_SPEED * GameState.BOOST_SPEED_MULT
	_speed_bar.value = 0
	_speed_bar.show_percentage = false
	_speed_bar.custom_minimum_size = Vector2(320, 14)
	_speed_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_box.add_child(_speed_bar)
	bottom.add_child(speed_box)


func _powerup_chip(parent: Node, caption: String, color: Color) -> PanelContainer:
	var panel := UITheme.chip(color, 300.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var header := HBoxContainer.new()
	header.add_child(UITheme.label(caption, 21, color))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var time_label := UITheme.label("0.0s", 21, UITheme.TEXT)
	header.add_child(time_label)
	box.add_child(header)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(270, 12)
	box.add_child(bar)
	panel.add_child(box)
	parent.add_child(panel)
	if caption == "MAGNET":
		_magnet_bar = bar
		_magnet_time = time_label
	else:
		_boost_bar = bar
		_boost_time = time_label
	return panel


func _connect_state() -> void:
	GameState.score_changed.connect(_on_score_changed)
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.distance_changed.connect(_on_distance_changed)
	GameState.speed_changed.connect(_on_speed_changed)
	GameState.powerup_changed.connect(_on_powerup_changed)


# --- Signal handlers -------------------------------------------------------

func _on_score_changed(score: int) -> void:
	_score_label.text = _thousands(score)


func _on_coins_changed(coins: int) -> void:
	_coin_label.text = str(coins)
	FX.pop(_coin_label, 0.14, 0.2)
	if GameState.coin_streak >= 3:
		_streak_label.text = "x%d" % GameState.coin_streak
		_streak_label.modulate.a = 1.0
	elif GameState.coin_streak == 0:
		_streak_label.text = ""


func _on_distance_changed(meters: float) -> void:
	_distance_label.text = "%d m" % int(meters)


func _on_speed_changed(speed: float) -> void:
	_speed_bar.value = speed
	var level := 1 + int(GameState.difficulty() * 9.0)
	_level_label.text = "LV %d" % level


func _on_powerup_changed(id: String, remaining: float, duration: float) -> void:
	var just_started := remaining >= duration - 0.15
	if id == "magnet":
		_magnet_chip.visible = remaining > 0.0
		_magnet_bar.value = remaining / duration
		_magnet_time.text = "%.1fs" % remaining
		if just_started:
			_show_popup("COIN MAGNET", UITheme.MAGENTA)
	else:
		_boost_chip.visible = remaining > 0.0
		_boost_bar.value = remaining / duration
		_boost_time.text = "%.1fs" % remaining
		if just_started:
			_show_popup("SHIELD BOOST", UITheme.CYAN)


func _show_popup(text: String, color: Color) -> void:
	_popup.text = text
	_popup.add_theme_color_override("font_color", color)
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
	_popup.modulate.a = 1.0
	_popup.scale = Vector2(0.8, 0.8)
	_popup_tween = create_tween().set_parallel(true)
	_popup_tween.tween_property(_popup, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 1.5).set_delay(0.7)


func _set_visible_powerups(magnet: bool, boost: bool) -> void:
	_magnet_chip.visible = magnet
	_boost_chip.visible = boost


func _process(_delta: float) -> void:
	if _streak_label.text != "" and GameState.coin_streak < 3:
		_streak_label.modulate.a = maxf(0.0, _streak_label.modulate.a - _delta * 2.0)


func reset_display() -> void:
	_score_label.text = "0"
	_coin_label.text = "0"
	_distance_label.text = "0 m"
	_speed_bar.value = GameState.START_SPEED
	_streak_label.text = ""
	_popup.modulate.a = 0.0
	_set_visible_powerups(false, false)


func _thousands(value: int) -> String:
	var s := str(value)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out

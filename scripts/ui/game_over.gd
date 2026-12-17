class_name GameOverScreen
extends MenuScreen
## End-of-run summary: score breakdown, personal best and the "new record"
## badge, plus one-button restart.

signal retry_pressed()
signal menu_pressed()

var _score_value: Label
var _coins_value: Label
var _distance_value: Label
var _best_value: Label
var _record_badge: Label
var _content: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_configure_root(true, 0.66)
	_build()
	visible = false


func _build() -> void:
	var center := CenterContainer.new()
	_passthrough(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.94, Color(UITheme.RED.r, UITheme.RED.g, UITheme.RED.b, 0.55)))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var title := UITheme.title("RUN OVER", 66, UITheme.RED, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	_record_badge = UITheme.title("★ NEW RECORD ★", 30, UITheme.AMBER, 10)
	_record_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_record_badge.visible = false
	column.add_child(_record_badge)

	column.add_child(UITheme.spacer(10))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	_score_value = _stat(grid, "SCORE", UITheme.CYAN, 46)
	_best_value = _stat(grid, "BEST", UITheme.MAGENTA, 46)
	_coins_value = _stat(grid, "COINS", UITheme.AMBER, 46)
	_distance_value = _stat(grid, "DISTANCE", UITheme.LIME, 46)

	column.add_child(UITheme.spacer(16))

	var retry := make_button("RUN AGAIN  (Enter)", 340.0, UITheme.CYAN)
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	var to_menu := make_button("MAIN MENU", 340.0, UITheme.MUTED)
	to_menu.pressed.connect(func() -> void: menu_pressed.emit())
	column.add_child(retry)
	column.add_child(to_menu)

	_content = panel


func _stat(grid: GridContainer, caption: String, color: Color, value_size: int) -> Label:
	var cap := UITheme.label(caption, 18, UITheme.MUTED)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(cap)
	var value := UITheme.title("0", value_size, color, 10)
	grid.add_child(value)
	return value


func show_result(score: int, coins: int, distance: float, best: int, is_record: bool) -> void:
	_score_value.text = str(score)
	_coins_value.text = str(coins)
	_distance_value.text = "%d m" % int(distance)
	_best_value.text = str(best)
	_record_badge.visible = is_record
	visible = true
	UITheme.fade_in(self, Vector2.ZERO, 0.45)
	if is_record:
		var tween := create_tween().set_loops(4)
		tween.tween_property(_record_badge, "modulate:a", 0.45, 0.35)
		tween.tween_property(_record_badge, "modulate:a", 1.0, 0.35)


func hide_menu() -> void:
	UITheme.fade_out(self)

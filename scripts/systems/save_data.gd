extends Node
## Persistent player profile (high score, lifetime coins, audio settings).
## Stored with ConfigFile in Godot's user:// directory so it survives restarts.

const SAVE_PATH := "user://neon_rush_profile.cfg"

signal settings_changed()

var best_score: int = 0
var best_distance: float = 0.0
var total_coins: int = 0
var runs: int = 0
var music_volume: float = 0.65
var sfx_volume: float = 0.85

var _cfg := ConfigFile.new()


func _ready() -> void:
	load_profile()


func load_profile() -> void:
	var err := _cfg.load(SAVE_PATH)
	if err != OK:
		# First launch (or unreadable file): keep defaults.
		return
	best_score = int(_cfg.get_value("progress", "best_score", 0))
	best_distance = float(_cfg.get_value("progress", "best_distance", 0.0))
	total_coins = int(_cfg.get_value("progress", "total_coins", 0))
	runs = int(_cfg.get_value("progress", "runs", 0))
	music_volume = clampf(float(_cfg.get_value("audio", "music", 0.65)), 0.0, 1.0)
	sfx_volume = clampf(float(_cfg.get_value("audio", "sfx", 0.85)), 0.0, 1.0)


func save_profile() -> void:
	_cfg.set_value("progress", "best_score", best_score)
	_cfg.set_value("progress", "best_distance", best_distance)
	_cfg.set_value("progress", "total_coins", total_coins)
	_cfg.set_value("progress", "runs", runs)
	_cfg.set_value("audio", "music", music_volume)
	_cfg.set_value("audio", "sfx", sfx_volume)
	_cfg.save(SAVE_PATH)


## Records a finished run. Returns true when it is a new personal best.
func submit_run(score: int, distance: float, coins: int) -> bool:
	var is_record := score > best_score
	best_score = maxi(best_score, score)
	best_distance = maxf(best_distance, distance)
	total_coins += coins
	runs += 1
	save_profile()
	return is_record


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	save_profile()
	settings_changed.emit()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	save_profile()
	settings_changed.emit()

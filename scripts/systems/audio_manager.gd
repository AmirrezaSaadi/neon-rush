extends Node
## Autoload: every sound in the game, behind one tiny API.
##
## Audio is played from a pool of pre-created AudioStreamPlayers so nothing is
## allocated mid-run, and the Music/SFX buses are created in code so the volume
## sliders in the settings menu map directly onto them.

const SFX_DEFS := {
	"coin": "res://assets/audio/sfx_coin.ogg",
	"jump": "res://assets/audio/sfx_jump.ogg",
	"land": "res://assets/audio/sfx_land.ogg",
	"slide": "res://assets/audio/sfx_slide.ogg",
	"crash": "res://assets/audio/sfx_crash.ogg",
	"magnet": "res://assets/audio/sfx_magnet.ogg",
	"boost": "res://assets/audio/sfx_boost.ogg",
	"click": "res://assets/audio/sfx_click.ogg",
	"hover": "res://assets/audio/sfx_hover.ogg",
	"record": "res://assets/audio/sfx_record.ogg",
}

const MUSIC_DEFS := {
	"menu": "res://assets/audio/music_menu.ogg",
	"run": "res://assets/audio/music_run.ogg",
}

## Per-sound gain trim (dB) so nothing clips or blares.
const SFX_GAIN := {
	"coin": -5.0,
	"jump": -7.0,
	"land": -9.0,
	"slide": -9.0,
	"crash": -1.0,
	"magnet": -4.0,
	"boost": -3.0,
	"click": -11.0,
	"hover": -19.0,
	"record": -4.0,
}

const SFX_VOICES := 14
const MUSIC_FADE := 1.2

var _sfx_streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []
var _active_music: int = 0
var _current_track: String = ""
var _voice_cursor: int = 0


func _ready() -> void:
	_ensure_bus("Music", "Master")
	_ensure_bus("SFX", "Master")

	for i in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)

	_load_streams()
	_apply_volumes()
	SaveData.settings_changed.connect(_apply_volumes)


func _ensure_bus(bus_name: String, send: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, send)
	return idx


func _load_streams() -> void:
	for key in SFX_DEFS:
		var path: String = SFX_DEFS[key]
		if ResourceLoader.exists(path):
			_sfx_streams[key] = load(path)
		else:
			push_warning("Neon Rush: missing sound %s" % path)
	for key in MUSIC_DEFS:
		var path: String = MUSIC_DEFS[key]
		if ResourceLoader.exists(path):
			_music_streams[key] = _make_looping(load(path))
		else:
			push_warning("Neon Rush: missing music %s" % path)


func _make_looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamOggVorbis:
		var ogg := stream as AudioStreamOggVorbis
		ogg.loop = true
		return ogg
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = 0  # 0 → end of stream
		return wav
	if stream is AudioStreamMP3:
		var mp3 := stream as AudioStreamMP3
		mp3.loop = true
		return mp3
	return stream


func _apply_volumes() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(SaveData.music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(SaveData.sfx_volume, 0.0001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), SaveData.music_volume <= 0.001)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), SaveData.sfx_volume <= 0.001)


# --- Public API ------------------------------------------------------------

## Plays a one-shot sound. Safe to call every frame; already-playing voices
## simply rotate so rapid sounds (coins) layer instead of cutting each other.
func play(sound: String, pitch: float = 1.0, volume_offset_db: float = 0.0) -> void:
	if not _sfx_streams.has(sound):
		return
	var voice := _free_voice()
	voice.stream = _sfx_streams[sound]
	voice.pitch_scale = pitch
	voice.volume_db = float(SFX_GAIN.get(sound, 0.0)) + volume_offset_db
	voice.play()


func play_coin_chain(index: int) -> void:
	## Raising pitch for consecutive coins — the classic "coin streak" feel.
	var semitone := mini(index, 12) * 0.7
	play("coin", pow(2.0, semitone / 12.0))


func play_ui(sound: String = "click") -> void:
	play(sound, 1.0)


func play_music(track: String) -> void:
	if track == _current_track:
		return
	if not _music_streams.has(track):
		return
	_current_track = track
	var from := _music[_active_music]
	_active_music = 1 - _active_music
	var to := _music[_active_music]
	to.stream = _music_streams[track]
	to.volume_db = -26.0
	to.play()

	var tween := create_tween().set_parallel(true)
	tween.tween_property(to, "volume_db", 0.0, MUSIC_FADE)
	if from.playing:
		tween.tween_property(from, "volume_db", -40.0, MUSIC_FADE)
		tween.chain().tween_callback(from.stop)


func stop_music() -> void:
	_current_track = ""
	for m in _music:
		m.stop()


func duck_music(amount_db: float) -> void:
	for m in _music:
		if m.playing:
			m.volume_db = -absf(amount_db)


func _free_voice() -> AudioStreamPlayer:
	for i in _voices.size():
		_voice_cursor = (_voice_cursor + 1) % _voices.size()
		var v := _voices[_voice_cursor]
		if not v.playing:
			return v
	return _voices[_voice_cursor]

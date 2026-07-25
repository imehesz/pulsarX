extends Node
## Central audio. Loads sounds/music from assets/audio if present; missing
## files are silently skipped so placeholders can be dropped in later.
##
## Expected files (drop into res://assets/audio/):
##   sfx/unit_spawn.wav|ogg      - short blip when a unit spawns
##   sfx/unit_hit.wav|ogg        - unit absorbed by a core
##   sfx/core_captured.wav|ogg   - core changes faction
##   sfx/junction_switch.wav|ogg - junction toggled
##   sfx/game_win.wav|ogg        - victory sting
##   sfx/game_lose.wav|ogg       - defeat sting
##   music/pulsarx_music_menu.ogg        - main menu loop
##   music/pulsarx_morning-space-whisper.ogg - gameplay loop

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const EXTENSIONS := ["ogg", "wav", "mp3"]

var _sfx_players: Array[AudioStreamPlayer] = []
const SFX_CHANNELS := 8
var _sfx_next := 0
var _sfx_cache: Dictionary = {}

var _music_player: AudioStreamPlayer


func _ready() -> void:
	for i in SFX_CHANNELS:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		add_child(p)
		_sfx_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	add_child(_music_player)


func play_sfx(sfx_name: String) -> void:
	var stream := _load_audio(SFX_DIR, sfx_name)
	if stream == null:
		return
	var player := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % SFX_CHANNELS
	player.stream = stream
	player.play()


func play_music(track_name: String) -> void:
	var stream := _load_audio(MUSIC_DIR, track_name)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_music_player.stream = stream
	_music_player.play()


func stop_music() -> void:
	_music_player.stop()


func _load_audio(dir: String, track_name: String) -> AudioStream:
	var key := dir + track_name
	if _sfx_cache.has(key):
		return _sfx_cache[key]
	for ext in EXTENSIONS:
		var path := "%s%s.%s" % [dir, track_name, ext]
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path)
			_sfx_cache[key] = stream
			return stream
	_sfx_cache[key] = null
	return null

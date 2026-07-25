extends Node
## Persistent user settings + leaderboard. Autoloaded as `Settings`.
## Saves to user://pulsarx.cfg so volumes, chosen color, and high scores
## survive app restarts.

const SAVE_PATH := "user://pulsarx.cfg"
const MAX_SCORES := 10

var music_volume: float = 1.0  # linear 0.0–1.0
var sfx_volume: float = 1.0
var player_color_index: int = 0
var unlocked_levels: int = 1  # Level 1 open by default (1–9)

var _scores: Array = []  # Array of { points: int, datetime: String }


func _ready() -> void:
	load_settings()
	_apply_volumes()
	_apply_color()


# --- Volumes ---

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	save_settings()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	save_settings()


func _apply_volumes() -> void:
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.get_bus_index("Master")
	if idx == -1:
		return
	var db := linear_to_db(maxf(linear, 0.0001))  # avoid -inf at 0
	AudioServer.set_bus_volume_db(idx, db)
	if linear <= 0.0001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)


# --- Player color ---

func set_player_color_index(i: int) -> void:
	if i < 0 or i >= GameState.PLAYER_PALETTE.size():
		return
	player_color_index = i
	_apply_color()
	save_settings()


func _apply_color() -> void:
	var c: Color = GameState.PLAYER_PALETTE[player_color_index]
	GameState.set_player_color(c)


# --- Leaderboard ---

func add_score(points: int) -> void:
	var entry := {
		"points": points,
		"datetime": Time.get_datetime_string_from_system(false, true),
	}
	_scores.append(entry)
	_scores.sort_custom(func(a, b): return a["points"] > b["points"])
	if _scores.size() > MAX_SCORES:
		_scores = _scores.slice(0, MAX_SCORES)
	save_settings()


func get_scores() -> Array:
	return _scores


# --- Level progress ---

## Unlock levels up to `index` (1-based count). Winning level N calls this
## with N+1 so the next box opens. Clamped to the 9-level catalog.
func unlock_level(count: int) -> void:
	unlocked_levels = clampi(maxi(unlocked_levels, count), 1, 9)
	save_settings()


# --- Persistence ---

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("color", "player_color_index", player_color_index)
	cfg.set_value("progress", "unlocked_levels", unlocked_levels)
	cfg.set_value("leaderboard", "scores", _scores)
	cfg.save(SAVE_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	music_volume = cfg.get_value("audio", "music_volume", 1.0)
	sfx_volume = cfg.get_value("audio", "sfx_volume", 1.0)
	player_color_index = cfg.get_value("color", "player_color_index", 0)
	unlocked_levels = cfg.get_value("progress", "unlocked_levels", 1)
	_scores = cfg.get_value("leaderboard", "scores", [])

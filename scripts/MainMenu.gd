extends Control
class_name MainMenu
## Welcome / main menu. Home page with PLAY / SETTINGS / LEADERBOARD / ABOUT;
## each sub-page has a BACK button (top-left) returning to Home.

const LEVEL_SCENE := "res://scenes/Level.tscn"

@onready var _home: Control = $Home
@onready var _settings_page: Control = $SettingsPage
@onready var _leaderboard_page: Control = $LeaderboardPage
@onready var _about_page: Control = $AboutPage

@onready var _music_slider: HSlider = $SettingsPage/Center/VBox/MusicSlider
@onready var _sfx_slider: HSlider = $SettingsPage/Center/VBox/SfxSlider
@onready var _color_grid: GridContainer = $SettingsPage/Center/VBox/ColorGrid
@onready var _cpu_preview: Label = $SettingsPage/Center/VBox/CpuPreview
@onready var _lb_rows: VBoxContainer = $LeaderboardPage/Center/VBox/Rows

var _swatches: Array[Button] = []


func _ready() -> void:
	AudioManager.play_music("pulsarx_music_menu")
	# Home buttons
	$Home/VBox/PlayButton.pressed.connect(_on_play)
	$Home/VBox/SettingsButton.pressed.connect(show_settings)
	$Home/VBox/LeaderboardButton.pressed.connect(show_leaderboard)
	$Home/VBox/AboutButton.pressed.connect(show_about)
	# Back buttons
	$SettingsPage/BackButton.pressed.connect(show_home)
	$LeaderboardPage/BackButton.pressed.connect(show_home)
	$AboutPage/BackButton.pressed.connect(show_home)
	# Settings widgets
	_music_slider.value = Settings.music_volume * 100.0
	_sfx_slider.value = Settings.sfx_volume * 100.0
	_music_slider.value_changed.connect(_on_music_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_build_color_swatches()
	_refresh_cpu_preview()
	show_home()


# --- Page switching ---

func _show_only(page: Control) -> void:
	_home.visible = page == _home
	_settings_page.visible = page == _settings_page
	_leaderboard_page.visible = page == _leaderboard_page
	_about_page.visible = page == _about_page


func show_home() -> void:
	_show_only(_home)


func show_settings() -> void:
	_show_only(_settings_page)


func show_leaderboard() -> void:
	_populate_leaderboard()
	_show_only(_leaderboard_page)


func show_about() -> void:
	_show_only(_about_page)


# --- Actions ---

func _on_play() -> void:
	get_tree().change_scene_to_file(LEVEL_SCENE)


func _on_music_changed(v: float) -> void:
	Settings.set_music_volume(v / 100.0)


func _on_sfx_changed(v: float) -> void:
	Settings.set_sfx_volume(v / 100.0)


# --- Color picker ---

func _build_color_swatches() -> void:
	for i in GameState.PLAYER_PALETTE.size():
		var c: Color = GameState.PLAYER_PALETTE[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 96)
		b.toggle_mode = true
		var style := StyleBoxFlat.new()
		style.bg_color = c
		style.set_corner_radius_all(8)
		style.set_border_width_all(4)
		style.border_color = Color(1, 1, 1, 0.9) if i == Settings.player_color_index else Color(0, 0, 0, 0)
		b.add_theme_stylebox_override("normal", style)
		b.add_theme_stylebox_override("hover", style)
		b.add_theme_stylebox_override("pressed", style)
		b.pressed.connect(_on_swatch.bind(i))
		_color_grid.add_child(b)
		_swatches.append(b)


func _on_swatch(i: int) -> void:
	Settings.set_player_color_index(i)
	_refresh_swatches()
	_refresh_cpu_preview()


func _refresh_swatches() -> void:
	for i in _swatches.size():
		var style := _swatches[i].get_theme_stylebox("normal") as StyleBoxFlat
		if style != null:
			style.border_color = Color(1, 1, 1, 0.9) if i == Settings.player_color_index else Color(0, 0, 0, 0)


func _refresh_cpu_preview() -> void:
	var cpu: Color = GameState.FACTION_COLORS[GameState.Faction.ENEMY]
	_cpu_preview.text = "CPU color:  "
	_cpu_preview.modulate = cpu


# --- Leaderboard ---

func _populate_leaderboard() -> void:
	for child in _lb_rows.get_children():
		child.queue_free()
	var scores := Settings.get_scores()
	if scores.is_empty():
		_add_lb_row("---", "0 pts", "no games yet")
		_add_lb_row("---", "0 pts", "no games yet")
		_add_lb_row("---", "0 pts", "no games yet")
		return
	for i in scores.size():
		var e: Dictionary = scores[i]
		_add_lb_row(str(i + 1), "%d pts" % e["points"], e["datetime"])


func _add_lb_row(rank: String, points: String, dt: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var r := Label.new()
	r.text = rank
	r.custom_minimum_size = Vector2(48, 0)
	r.add_theme_font_size_override("font_size", 26)
	var p := Label.new()
	p.text = points
	p.custom_minimum_size = Vector2(140, 0)
	p.add_theme_font_size_override("font_size", 26)
	var d := Label.new()
	d.text = dt
	d.add_theme_font_size_override("font_size", 22)
	d.modulate = Color(0.7, 0.7, 0.8)
	row.add_child(r)
	row.add_child(p)
	row.add_child(d)
	_lb_rows.add_child(row)

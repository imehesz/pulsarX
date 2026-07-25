extends Control
class_name MainMenu
## Welcome / main menu. Home page with PLAY / SETTINGS / LEADERBOARD / ABOUT;
## each sub-page has a BACK button (top-left) returning to Home.

const LEVEL_SCENE := "res://scenes/Level.tscn"

# Bump this on each deploy — shown faded at the bottom of the welcome screen
# so you can confirm which build is live. Digits only (YYYYMMDDHHMM).
const BUILD_DATETIME := "202607251852"

# Home menu button styling: original palette blue, border dimmed to 50%,
# buttons gently float and pulsate between 50% and 100% opacity.
const MENU_BLUE := Color(0.25, 0.75, 1.0)
const PULSE_MIN := 0.25
const PULSE_MAX := 1.0
const PULSE_PERIOD := 2.4  # seconds per pulse cycle
const FLOAT_AMPLITUDE := 6.0  # pixels
const FLOAT_PERIOD := 4.8  # seconds per float cycle (half the pulse speed)

var _menu_buttons: Array[Button] = []
var _menu_styles: Array[StyleBoxFlat] = []
var _float_origins: Array[float] = []
var _pulse_time: float = 0.0
var _level_styles: Array[StyleBoxFlat] = []  # unlocked level boxes (glowing border)

@onready var _home: Control = $Home
@onready var _settings_page: Control = $SettingsPage
@onready var _leaderboard_page: Control = $LeaderboardPage
@onready var _about_page: Control = $AboutPage
@onready var _levels_page: Control = $LevelsPage
@onready var _level_grid: GridContainer = $LevelsPage/Center/VBox/Grid

@onready var _music_slider: HSlider = $SettingsPage/Center/VBox/MusicSlider
@onready var _sfx_slider: HSlider = $SettingsPage/Center/VBox/SfxSlider
@onready var _color_grid: GridContainer = $SettingsPage/Center/VBox/ColorGrid
@onready var _cpu_preview: Label = $SettingsPage/Center/VBox/CpuPreview
@onready var _lb_rows: VBoxContainer = $LeaderboardPage/Center/VBox/Rows

var _swatches: Array[Button] = []


func _ready() -> void:
	AudioManager.play_music("pulsarx_music_menu")
	$VersionLabel.text = "v0.1" + BUILD_DATETIME
	# Home buttons
	$Home/VBox/PlayButton.pressed.connect(_on_play)
	$Home/VBox/SettingsButton.pressed.connect(show_settings)
	$Home/VBox/LeaderboardButton.pressed.connect(show_leaderboard)
	$Home/VBox/AboutButton.pressed.connect(show_about)
	_menu_buttons = [
		$Home/VBox/PlayButton,
		$Home/VBox/SettingsButton,
		$Home/VBox/LeaderboardButton,
		$Home/VBox/AboutButton,
	]
	for b in _menu_buttons:
		_style_menu_button(b)
		_wrap_for_float(b)
		_float_origins.append(b.position.y)
	# Back buttons
	$SettingsPage/BackButton.pressed.connect(show_home)
	$LeaderboardPage/BackButton.pressed.connect(show_home)
	$AboutPage/BackButton.pressed.connect(show_home)
	$LevelsPage/BackButton.pressed.connect(show_home)
	_build_level_grid()
	# Settings widgets
	_music_slider.value = Settings.music_volume * 100.0
	_sfx_slider.value = Settings.sfx_volume * 100.0
	_music_slider.value_changed.connect(_on_music_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_build_color_swatches()
	_refresh_cpu_preview()
	show_home()


func _process(delta: float) -> void:
	_pulse_time += delta
	var phase := TAU * _pulse_time / PULSE_PERIOD
	# Gentle pulsation of the FRAME only — fonts stay at 100%.
	var t := (sin(phase) + 1.0) * 0.5
	var frame_alpha := lerpf(PULSE_MIN, PULSE_MAX, t)
	if not _menu_buttons.is_empty() and _home.visible:
		var float_phase := TAU * _pulse_time / FLOAT_PERIOD
		for i in _menu_buttons.size():
			var b := _menu_buttons[i]
			var style := _menu_styles[i]
			var c := style.border_color
			c.a = frame_alpha
			style.border_color = c
			# Gentle vertical float inside its wrapper, offset per button so they
			# don't move in lockstep. The VBox lays out the wrappers, so writing
			# to the button's own position here is safe.
			b.position.y = _float_origins[i] + sin(float_phase + i * PI * 0.5) * FLOAT_AMPLITUDE
	# Same glow on the unlocked level boxes.
	if _levels_page.visible:
		for style in _level_styles:
			var c := style.border_color
			c.a = frame_alpha
			style.border_color = c


func _style_menu_button(b: Button) -> void:
	var border_color := MENU_BLUE
	border_color.a = 0.5
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_color = border_color
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	# Reuse the same stylebox for every state so the frame pulse (which
	# mutates `normal.border_color`) shows up regardless of hover/press.
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, normal)
	_menu_styles.append(normal)
	# Font always at full opacity.
	b.add_theme_color_override("font_color", MENU_BLUE)
	b.add_theme_color_override("font_hover_color", MENU_BLUE)
	b.add_theme_color_override("font_pressed_color", MENU_BLUE)
	b.add_theme_color_override("font_focus_color", MENU_BLUE)
	b.add_theme_color_override("font_disabled_color", MENU_BLUE.darkened(0.4))


## Reparent a VBox button into a fixed-size Control wrapper. The VBox then
## lays out the wrapper (a stable slot), leaving the button free to float
## vertically inside it without fighting the container layout.
func _wrap_for_float(b: Button) -> void:
	var vbox := b.get_parent()
	var idx := b.get_index()
	var slot := Control.new()
	slot.custom_minimum_size = b.custom_minimum_size + Vector2(0, FLOAT_AMPLITUDE * 2.0)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.remove_child(b)
	vbox.add_child(slot)
	vbox.move_child(slot, idx)
	slot.add_child(b)
	# Center the button in the slot; float oscillates around this origin.
	b.position = Vector2(0, FLOAT_AMPLITUDE)


# --- Page switching ---

func _show_only(page: Control) -> void:
	_home.visible = page == _home
	_settings_page.visible = page == _settings_page
	_leaderboard_page.visible = page == _leaderboard_page
	_about_page.visible = page == _about_page
	_levels_page.visible = page == _levels_page


func show_home() -> void:
	_show_only(_home)


func show_settings() -> void:
	_show_only(_settings_page)


func show_leaderboard() -> void:
	_populate_leaderboard()
	_show_only(_leaderboard_page)


func show_about() -> void:
	_show_only(_about_page)


func show_levels() -> void:
	_refresh_level_grid()
	_show_only(_levels_page)


# --- Actions ---

func _on_play() -> void:
	show_levels()


func _start_level(index: int) -> void:
	GameState.current_level_index = index
	get_tree().change_scene_to_file(LEVEL_SCENE)


# --- Level select grid ---

func _build_level_grid() -> void:
	for i in 9:
		var b := Button.new()
		b.custom_minimum_size = Vector2(180, 180)
		b.add_theme_font_size_override("font_size", 40)
		b.pressed.connect(_start_level.bind(i))
		_level_grid.add_child(b)
	_refresh_level_grid()


func _refresh_level_grid() -> void:
	_level_styles.clear()
	var buttons := _level_grid.get_children()
	for i in buttons.size():
		var b := buttons[i] as Button
		var unlocked := i < Settings.unlocked_levels
		if unlocked:
			b.text = "LEVEL\n%d" % (i + 1)
			b.disabled = false
			_style_level_box(b, MENU_BLUE, false)
		else:
			# Oxanium has no emoji glyphs — use text instead of a lock emoji.
			b.text = "LOCKED"
			b.disabled = true
			_style_level_box(b, Color(0.5, 0.5, 0.55), true)


func _style_level_box(b: Button, color: Color, locked: bool) -> void:
	b.add_theme_font_size_override("font_size", 24 if locked else 40)
	var border := color
	border.a = 0.25 if locked else PULSE_MAX
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, style)
	if not locked:
		_level_styles.append(style)  # pulsed in _process
	var font_color := color
	font_color.a = 0.4 if locked else 1.0
	b.add_theme_color_override("font_color", font_color)
	b.add_theme_color_override("font_disabled_color", font_color)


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

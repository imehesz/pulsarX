extends CanvasLayer
class_name Hud
## Responsive HUD: unit counts top bar, game-over overlay, restart button,
## zoom controls. Uses anchors so it adapts to portrait and landscape.

@onready var player_count: Label = $TopBar/PlayerCount
@onready var enemy_count: Label = $TopBar/EnemyCount
@onready var game_over_panel: Control = $GameOver
@onready var result_label: Label = $GameOver/Center/VBox/ResultLabel
@onready var restart_button: Button = $GameOver/Center/VBox/RestartButton
@onready var menu_button: Button = $GameOver/Center/VBox/MenuButton
@onready var zoom_in_button: Button = $ZoomControls/ZoomInButton
@onready var zoom_out_button: Button = $ZoomControls/ZoomOutButton

var _level: Level


func _ready() -> void:
	_level = get_parent() as Level
	game_over_panel.visible = false
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	zoom_in_button.pressed.connect(_level.zoom_in)
	zoom_out_button.pressed.connect(_level.zoom_out)


func _process(_delta: float) -> void:
	if _level == null:
		return
	var p := 0
	var e := 0
	for core in _level.get_cores():
		if core.faction == GameState.Faction.PLAYER:
			p += core.health
		elif core.faction == GameState.Faction.ENEMY:
			e += core.health
	player_count.text = "YOU  %d" % p
	enemy_count.text = "CPU  %d" % e


func show_game_over(winner: int) -> void:
	if game_over_panel.visible:
		return  # already shown — don't record the score twice
	game_over_panel.visible = true
	game_over_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var points := _player_points()
	Settings.add_score(points)
	if winner == GameState.Faction.PLAYER:
		result_label.text = "VICTORY"
		result_label.modulate = GameState.FACTION_COLORS[GameState.Faction.PLAYER]
	else:
		result_label.text = "DEFEAT"
		result_label.modulate = GameState.FACTION_COLORS[GameState.Faction.ENEMY]


func _player_points() -> int:
	var p := 0
	for core in _level.get_cores():
		if core.faction == GameState.Faction.PLAYER:
			p += core.health
	return p


func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

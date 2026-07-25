extends Node2D
class_name Level
## Main scene. Builds the map graph (cores, junctions, tracks) from the
## selected LevelCatalog definition, wires up routing, draws track lines,
## and watches for win/loss.

const CoreScene := preload("res://scenes/Core.tscn")
const JunctionScene := preload("res://scenes/Junction.tscn")

# The selected level definition (cores/junctions/edges/flags), read in _ready.
var _def: Dictionary = {}

var _nodes: Dictionary = {}  # id -> Core or Junction
var _cores: Array[Core] = []
var _junctions: Array[Junction] = []

# Tutorial hint nodes (Level 1 only).
var _hint_label: Label = null
var _hint_line: Line2D = null
var _hint_time: float = 0.0
var _hint_base_pos: Vector2 = Vector2.ZERO

@onready var cores_container: Node2D = $Cores
@onready var junctions_container: Node2D = $Junctions
@onready var unit_pool: UnitPool = $Units/UnitPool
@onready var tracks: Node2D = $Tracks
@onready var hud: CanvasLayer = $UI
@onready var camera: Camera2D = $Camera2D
@onready var cpu_ai: CpuAI = $CpuAI


func _ready() -> void:
	_def = LevelCatalog.get_level(GameState.current_level_index)
	_build_graph()
	_draw_tracks()
	cpu_ai.claims_enabled = _def.get("cpu_claims", true)
	for core in _cores:
		core.faction_changed.connect(_on_core_faction_changed)
	GameState.game_over.connect(_on_game_over)
	camera.make_current()
	AudioManager.play_music(_def.get("music", "pulsarx_morning-space-whisper"))
	if _def.get("tutorial", false):
		_setup_tutorial_hint()
	if _def.get("multi_claim_hint", false):
		_setup_multi_claim_hint()
	if _def.has("timed_hint"):
		_setup_timed_hint(_def["timed_hint"])


const TAP_RADIUS: float = 80.0  # whole circle + comfortable touch margin; world units
var _held_junction: Junction = null

# --- Zoom & pan ---
const ZOOM_STEP: float = 1.25  # 25% per step
const ZOOM_MIN_LEVEL: int = -3
const ZOOM_MAX_LEVEL: int = 3
const DRAG_THRESHOLD: float = 15.0  # screen px before a drag becomes a pan
const PAN_MARGIN: float = 200.0  # world units beyond map edge
const REF_SIZE := Vector2(720, 1280)

var _zoom_level: int = 0
var _zoom_tween: Tween = null
var _pointer_down: bool = false
var _is_panning: bool = false
var _drag_start_screen: Vector2 = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	# --- Press / release ---
	var is_press := false
	var is_release := false
	var screen_pos := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		is_press = event.pressed
		is_release = not event.pressed
		screen_pos = event.position
	elif event is InputEventScreenTouch:
		is_press = event.pressed
		is_release = not event.pressed
		screen_pos = event.position

	if is_press:
		if _pointer_down:
			return  # Ignore extra touches
		_pointer_down = true
		_is_panning = false
		_drag_start_screen = screen_pos
		var world_pos := _screen_to_world(screen_pos)
		_held_junction = _nearest_junction(world_pos)
		if _held_junction != null:
			_held_junction.begin_player_claim()
		return

	if is_release:
		_pointer_down = false
		if _held_junction != null:
			_held_junction.cancel_player_claim()
			_held_junction = null
		_is_panning = false
		return

	# --- Drag / motion (pan) ---
	var drag_relative := Vector2.ZERO
	var drag_position := Vector2.ZERO
	var is_drag := false
	if event is InputEventMouseMotion and _pointer_down:
		is_drag = true
		drag_relative = event.relative
		drag_position = event.position
	elif event is InputEventScreenDrag:
		is_drag = true
		drag_relative = event.relative
		drag_position = event.position

	if not is_drag:
		return

	if not _is_panning:
		if drag_position.distance_to(_drag_start_screen) > DRAG_THRESHOLD:
			_is_panning = true
			if _held_junction != null:
				_held_junction.cancel_player_claim()
				_held_junction = null

	if _is_panning:
		_pan_camera(drag_relative)


func zoom_in() -> void:
	_set_zoom_level(_zoom_level + 1)


func zoom_out() -> void:
	_set_zoom_level(_zoom_level - 1)


func _set_zoom_level(level: int) -> void:
	_zoom_level = clampi(level, ZOOM_MIN_LEVEL, ZOOM_MAX_LEVEL)
	var target := pow(ZOOM_STEP, _zoom_level)
	var target_vec := Vector2(target, target)
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_zoom_tween = create_tween()
	_zoom_tween.tween_property(camera, "zoom", target_vec, 0.2) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var clamped := _get_clamped_position(camera.position, target)
	_zoom_tween.parallel().tween_property(camera, "position", clamped, 0.2) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _pan_camera(screen_delta: Vector2) -> void:
	var canvas_scale: Vector2 = get_viewport().get_canvas_transform().get_scale()
	camera.position -= screen_delta / canvas_scale
	camera.position = _get_clamped_position(camera.position, camera.zoom.x)


func _get_clamped_position(pos: Vector2, p_zoom: float) -> Vector2:
	var half := REF_SIZE / p_zoom / 2.0
	var map_min := Vector2(-PAN_MARGIN, -PAN_MARGIN) + half
	var map_max := REF_SIZE + Vector2(PAN_MARGIN, PAN_MARGIN) - half
	var result := pos
	result.x = 360.0 if map_min.x > map_max.x else clampf(pos.x, map_min.x, map_max.x)
	result.y = 640.0 if map_min.y > map_max.y else clampf(pos.y, map_min.y, map_max.y)
	return result


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	# Convert a viewport/screen position to this node's world coordinates,
	# accounting for the stretch transform (which includes the camera).
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos


func _nearest_junction(world_pos: Vector2) -> Junction:
	var best: Junction = null
	var best_dist := TAP_RADIUS
	for j in _junctions:
		var d := j.global_position.distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best = j
	return best


func _build_graph() -> void:
	for def in _def["cores"]:
		var core: Core = CoreScene.instantiate()
		core.name = def["id"]
		core.position = def["pos"]
		core.faction = def["faction"]
		core.start_health = def.get("health", 20)
		core.max_health = max(def.get("max_health", core.max_health), core.start_health)
		core.regeneration_rate = def.get("regen", core.regeneration_rate)
		cores_container.add_child(core)
		core.setup(unit_pool)
		_nodes[def["id"]] = core
		_cores.append(core)

	for def in _def["junctions"]:
		var junction: Junction = JunctionScene.instantiate()
		junction.name = def["id"]
		junction.position = def["pos"]
		junctions_container.add_child(junction)
		_nodes[def["id"]] = junction
		_junctions.append(junction)

	# Wire outgoing connections.
	for edge in _def["edges"]:
		var from_node: Node2D = _nodes[edge[0]]
		var to_node: Node2D = _nodes[edge[1]]
		if from_node is Core:
			from_node.outgoing_targets.append(to_node)
		elif from_node is Junction:
			from_node.connected_nodes.append(to_node)

	# Initial junction directions: point away from the player's side so the
	# player has to interact, and the CPU AI will manage its own.
	for junction in _junctions:
		junction.active_target_index = 0
		# Note: arrows now rotate automatically, no need to call _update_arrow()


func _draw_tracks() -> void:
	for edge in _def["edges"]:
		var line := Line2D.new()
		line.points = [_nodes[edge[0]].position, _nodes[edge[1]].position]
		line.default_color = Color(1, 1, 1, 0.15)
		line.width = 3.0
		tracks.add_child(line)


# --- Tutorial hint (Level 1) ---

# Always the original blue, independent of the player's chosen color.
const HINT_BLUE := Color(0.25, 0.75, 1.0)

func _setup_tutorial_hint() -> void:
	var junction := _nodes.get("j_mid") as Junction
	if junction == null:
		return
	var jp := junction.position
	# Pointer line from beside the junction toward it.
	_hint_line = Line2D.new()
	_hint_line.points = [jp + Vector2(180, 120), jp + Vector2(40, 26)]
	_hint_line.default_color = HINT_BLUE
	_hint_line.width = 1.5
	add_child(_hint_line)
	# Floating/glowing instruction label near the junction.
	_hint_label = Label.new()
	_hint_label.text = "Claim a Junction Point\nTAP + HOLD for 2 secs"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 24)
	_hint_label.add_theme_color_override("font_color", HINT_BLUE)
	add_child(_hint_label)
	_hint_base_pos = jp + Vector2(120, 150)
	_hint_label.position = _hint_base_pos
	# Remove the hint once the player claims the junction.
	junction.claim_completed.connect(_on_tutorial_claimed)


func _on_tutorial_claimed(_junction: Junction, faction: int) -> void:
	if faction != GameState.Faction.PLAYER:
		return
	if _hint_label != null:
		_hint_label.queue_free()
		_hint_label = null
	if _hint_line != null:
		_hint_line.queue_free()
		_hint_line = null


# --- Multi-claim hint (Level 2): shown once after the player's first claim ---

var _multi_hint_shown: bool = false

func _setup_multi_claim_hint() -> void:
	for junction in _junctions:
		junction.claim_completed.connect(_on_multi_hint_claimed)


func _on_multi_hint_claimed(junction: Junction, faction: int) -> void:
	if faction != GameState.Faction.PLAYER or _multi_hint_shown:
		return
	_multi_hint_shown = true
	for j in _junctions:
		if j.claim_completed.is_connected(_on_multi_hint_claimed):
			j.claim_completed.disconnect(_on_multi_hint_claimed)
	# Floating/glowing label near the just-claimed junction, same style as the
	# Level 1 hint. Reuses _hint_label/_hint_base_pos so _process animates it.
	_hint_label = Label.new()
	_hint_label.text = "You can claim multiple\nJunction Points for faster win."
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 24)
	_hint_label.add_theme_color_override("font_color", HINT_BLUE)
	add_child(_hint_label)
	_hint_base_pos = junction.position + Vector2(0, 110)
	_hint_label.position = _hint_base_pos


# --- Timed hint: a temporary centered message that fades out after N secs ---

var _timed_label: Label = null
var _timed_base_pos: Vector2 = Vector2.ZERO
var _timed_elapsed: float = 0.0
var _timed_duration: float = 0.0

func _setup_timed_hint(cfg: Dictionary) -> void:
	_timed_duration = cfg.get("duration", 8.0)
	_timed_label = Label.new()
	_timed_label.text = cfg.get("text", "")
	_timed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timed_label.add_theme_font_size_override("font_size", 24)
	_timed_label.add_theme_color_override("font_color", HINT_BLUE)
	# Fixed box centered on the anchor point, so text stays centered regardless
	# of line count. _animate_hint_label drives position from _timed_base_pos.
	_timed_label.size = Vector2(560, 90)
	_timed_base_pos = Vector2(360, 1280.0 / 3.0) - _timed_label.size / 2.0
	add_child(_timed_label)
	_timed_label.position = _timed_base_pos


func _process(delta: float) -> void:
	if _hint_label != null:
		_hint_time += delta
		_animate_hint_label(_hint_label, _hint_base_pos, _hint_time)
	if _timed_label != null:
		_timed_elapsed += delta
		_animate_hint_label(_timed_label, _timed_base_pos, _timed_elapsed)
		# Fade out over the final second, then remove.
		var remaining := _timed_duration - _timed_elapsed
		if remaining <= 0.0:
			_timed_label.queue_free()
			_timed_label = null
		elif remaining < 1.0:
			_timed_label.modulate.a = remaining


# Shared gentle float + glow pulse, same feel as the menu buttons.
func _animate_hint_label(label: Label, base_pos: Vector2, time: float) -> void:
	label.position = base_pos + Vector2(0, sin(time * 2.0) * 8.0)
	var t := (sin(time * 3.0) + 1.0) * 0.5
	var c: Color = HINT_BLUE
	c.a = lerpf(0.5, 1.0, t)
	label.add_theme_color_override("font_color", c)


func _on_core_faction_changed(_core: Core) -> void:
	_check_game_over()


func _check_game_over() -> void:
	var player_alive := false
	var enemy_alive := false
	for core in _cores:
		if core.faction == GameState.Faction.PLAYER:
			player_alive = true
		elif core.faction == GameState.Faction.ENEMY:
			enemy_alive = true
	if not player_alive:
		GameState.game_over.emit(GameState.Faction.ENEMY)
	elif not enemy_alive:
		GameState.game_over.emit(GameState.Faction.PLAYER)


func _on_game_over(winner: int) -> void:
	AudioManager.play_sfx("game_win" if winner == GameState.Faction.PLAYER else "game_lose")
	if winner == GameState.Faction.PLAYER:
		# Winning level N unlocks level N+1 (index is 0-based).
		Settings.unlock_level(GameState.current_level_index + 2)
	hud.show_game_over(winner)


func get_cores() -> Array[Core]:
	return _cores


func get_junctions() -> Array[Junction]:
	return _junctions

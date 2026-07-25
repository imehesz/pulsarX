extends Area2D
class_name Junction
## Track switch with a claim mechanic. Tap + HOLD for CLAIM_TIME seconds to
## claim the junction for your faction: the ring fills with the claimer's
## color as progress, and on completion the junction switches to its next
## target and takes the claimer's color. The CPU claims junctions the same
## way. A claimed junction can be stolen by the other faction holding it.

signal claim_completed(junction: Junction, faction: int)

const CLAIM_TIME: float = 2.0

# Filled by Level after graph construction.
var connected_nodes: Array[Node2D] = []
var active_target_index: int = 0

var owner_faction: int = GameState.Faction.NEUTRAL

var _press_valid: bool = false
var _claim_progress: float = 0.0
var _claiming_faction: int = GameState.Faction.NEUTRAL
var _tween: Tween = null

@onready var arrow: Sprite2D = $Arrow
@onready var ring: Sprite2D = $Sprite2D
@onready var fill: Sprite2D = $Fill


func _ready() -> void:
	_update_arrow()
	_update_ring_color()


## Called by Level when the player presses on/near this junction.
func begin_player_claim() -> void:
	_press_valid = true
	arrow.modulate = Color(1.6, 1.6, 1.6)
	_start_claim(GameState.Faction.PLAYER)


## Called by Level when the player releases before the claim completes.
func cancel_player_claim() -> void:
	if _claim_progress < 1.0:
		_cancel_claim()


func _process(delta: float) -> void:
	if not _press_valid:
		return
	_claim_progress += delta / CLAIM_TIME
	_update_fill()
	if _claim_progress >= 1.0:
		_complete_claim()


func on_unit_arrived(unit: Unit) -> void:
	# Redirect the unit; the pool is not involved — the unit stays active.
	if connected_nodes.is_empty():
		return
	var target := connected_nodes[active_target_index % connected_nodes.size()]
	unit.target_node = target


## Called by the CPU AI: starts (or continues) a claim without touch input.
func cpu_claim(delta: float) -> void:
	if _claiming_faction != GameState.Faction.ENEMY:
		_start_claim(GameState.Faction.ENEMY)
	_claim_progress += delta / CLAIM_TIME
	_update_fill()
	if _claim_progress >= 1.0:
		_complete_claim()


func set_target_index(idx: int) -> void:
	if connected_nodes.size() < 2:
		return
	active_target_index = idx % connected_nodes.size()
	_update_arrow()


func _start_claim(faction: int) -> void:
	_claiming_faction = faction
	_claim_progress = 0.0
	fill.modulate = GameState.FACTION_COLORS[faction]
	fill.visible = true


func _complete_claim() -> void:
	owner_faction = _claiming_faction
	_press_valid = false
	_claim_progress = 0.0
	fill.visible = false
	# Claiming switches the junction to its next target.
	if connected_nodes.size() >= 2:
		active_target_index = (active_target_index + 1) % connected_nodes.size()
	_update_arrow()
	_update_ring_color()
	_flash()
	if owner_faction == GameState.Faction.PLAYER:
		AudioManager.play_sfx("junction_switch")
	claim_completed.emit(self, owner_faction)


func _cancel_claim() -> void:
	_press_valid = false
	_claim_progress = 0.0
	_claiming_faction = GameState.Faction.NEUTRAL
	fill.visible = false
	arrow.modulate = Color(1, 1, 1, 0.9)


func _update_fill() -> void:
	# Fill grows from the center as claim progresses. The fill texture is
	# 64px and the ring 40px, so max scale ~0.6 keeps it inside the ring.
	var s := clampf(_claim_progress, 0.0, 1.0) * 0.6
	fill.scale = Vector2(maxf(s, 0.01), maxf(s, 0.01))


func _update_ring_color() -> void:
	if owner_faction == GameState.Faction.NEUTRAL:
		ring.modulate = Color(0.8, 0.8, 0.9)
	else:
		ring.modulate = GameState.FACTION_COLORS[owner_faction]


func _update_arrow() -> void:
	if not is_node_ready() or connected_nodes.is_empty():
		return
	var target := connected_nodes[active_target_index % connected_nodes.size()]
	var dir := (target.global_position - global_position).normalized()
	arrow.rotation = dir.angle()


func _flash() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	scale = Vector2(1.35, 1.35)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

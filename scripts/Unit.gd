extends Area2D
class_name Unit
## A single pulse/minion. Pooled by UnitPool — never freed during gameplay.
## Moves in a straight line toward `target_node`; on arrival, asks the node
## (Core or Junction) where to go next via `on_unit_arrived(unit)`.

var faction: int = GameState.Faction.NEUTRAL
var target_node: Node2D = null  # Core or Junction
var speed: float = GameState.UNIT_SPEED

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow: Sprite2D = $Glow


func setup(p_faction: int, p_target: Node2D) -> void:
	faction = p_faction
	target_node = p_target
	sprite.modulate = GameState.FACTION_COLORS[faction]
	glow.modulate = GameState.FACTION_COLORS[faction]


func _process(delta: float) -> void:
	if target_node == null or not is_instance_valid(target_node):
		return
	var to_target := target_node.global_position - global_position
	var dist := to_target.length()
	var step := speed * delta
	if step >= dist:
		global_position = target_node.global_position
		_arrive()
	else:
		global_position += to_target / dist * step


func _arrive() -> void:
	var node := target_node
	if node.has_method("on_unit_arrived"):
		node.on_unit_arrived(self)
		# Unit is now handled by the node (absorbed by junction or processed by core)
		# No need to do anything else here

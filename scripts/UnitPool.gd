extends Node
class_name UnitPool
## Pre-instantiates all units on level load. No instantiate()/queue_free()
## during gameplay — units are toggled via visibility and process_mode.

@export var pool_size: int = 1000
var unit_scene: PackedScene = preload("res://scenes/Unit.tscn")

var inactive_pool: Array[Unit] = []
var active_pool: Array[Unit] = []


func _ready() -> void:
	for i in range(pool_size):
		var unit: Unit = unit_scene.instantiate()
		unit.visible = false
		unit.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(unit)
		inactive_pool.append(unit)


func get_unit(spawn_position: Vector2, faction: int) -> Unit:
	if inactive_pool.is_empty():
		return null
	var unit: Unit = inactive_pool.pop_back()
	unit.global_position = spawn_position
	unit.visible = true
	unit.process_mode = Node.PROCESS_MODE_INHERIT
	active_pool.append(unit)
	return unit


func return_unit(unit: Unit) -> void:
	if not unit in active_pool:
		return
	unit.visible = false
	unit.process_mode = Node.PROCESS_MODE_DISABLED
	unit.target_node = null
	active_pool.erase(unit)
	inactive_pool.append(unit)


func return_all() -> void:
	# Used on level reset / game over.
	for unit in active_pool.duplicate():
		return_unit(unit)

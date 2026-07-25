extends Node
class_name CpuAI
## Phase-1 CPU with claim-based junctions. Every few seconds it picks a
## junction reachable from enemy cores and starts claiming it (same 2-second
## channel as the player's tap+hold). The claim is visible as a red fill,
## so the player can see — and contest — what the CPU is doing.

@export var evaluation_interval: float = 2.5

## When false the CPU never claims junctions (Level 1 tutorial), though its
## cores still emit units along the tracks.
var claims_enabled: bool = true

var _level: Level
var _timer: Timer
var _claiming: Junction = null  # junction currently being claimed


func setup(level: Level) -> void:
	_level = level


func _ready() -> void:
	if _level == null:
		_level = get_parent() as Level
	_timer = Timer.new()
	_timer.wait_time = evaluation_interval
	_timer.autostart = true
	_timer.timeout.connect(_evaluate)
	add_child(_timer)


func _process(delta: float) -> void:
	if _claiming != null:
		if not is_instance_valid(_claiming):
			_claiming = null
			return
		# Stop claiming if junction is releasing
		if _claiming.is_releasing:
			_claiming = null
			return
		_claiming.cpu_claim(delta)
		# Claim finished (ownership flipped to enemy) — stop channeling.
		if _claiming.owner_faction == GameState.Faction.ENEMY:
			_claiming = null


func _evaluate() -> void:
	if not claims_enabled:
		return
	if _claiming != null:
		return  # still channeling a previous claim
	var reachable := _reachable_junctions()
	if reachable.is_empty():
		return
	# Prefer junctions the enemy doesn't already own.
	var unclaimed: Array[Junction] = []
	for j in reachable:
		if j.owner_faction != GameState.Faction.ENEMY:
			unclaimed.append(j)
	var pool: Array[Junction] = unclaimed if not unclaimed.is_empty() else reachable
	_claiming = pool[randi() % pool.size()]


## BFS from enemy cores following each junction's CURRENT active direction.
## Only junctions enemy units can actually flow through are fair game.
func _reachable_junctions() -> Array[Junction]:
	var result: Array[Junction] = []
	var visited: Dictionary = {}
	var queue: Array[Node2D] = []
	for core in _level.get_cores():
		if core.faction == GameState.Faction.ENEMY:
			queue.append(core)
	while not queue.is_empty():
		var node: Node2D = queue.pop_front()
		if visited.has(node):
			continue
		visited[node] = true
		if node is Junction:
			result.append(node)
			if not node.connected_nodes.is_empty():
				queue.append(node.connected_nodes[node.active_target_index % node.connected_nodes.size()])
		elif node is Core:
			for target in node.outgoing_targets:
				queue.append(target)
	return result

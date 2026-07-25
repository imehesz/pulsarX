extends Area2D
class_name Junction
## Track switch with a claim mechanic. Tap + HOLD for CLAIM_TIME seconds to
## claim the junction for your faction: the ring fills with the claimer's
## color as progress, and on completion the junction switches to its next
## target and takes the claimer's color. The CPU claims junctions the same
## way. A claimed junction can be stolen by the other faction holding it.
##
## NEW MECHANICS:
## - Triangles rotate continuously (360°/~20s) regardless of claim status
## - Units arriving are absorbed and circle as particles (max 10 visual per color)
## - Release triggers when triangle aligns with a path direction
## - During release: rotation stops, only owner's dots are released, enemy dots destroyed
## - Unclaimed junctions hold dots indefinitely
## - Cannot claim during release state

signal claim_completed(junction: Junction, faction: int)

const CLAIM_TIME: float = 2.0
const ROTATION_SPEED: float = 360.0 / 20.0  # degrees per second
const MAX_VISUAL_DOTS: int = 10  # per faction
const RELEASE_ANGLE_TOLERANCE: float = 5.0  # degrees
const DOT_CIRCLE_RADIUS: float = 60.0
const DOT_CIRCLE_SPEED: float = 2.0  # radians per second

# Filled by Level after graph construction.
var connected_nodes: Array[Node2D] = []
var active_target_index: int = 0

var owner_faction: int = GameState.Faction.NEUTRAL

# New state tracking
var collected_units: Dictionary = {
	GameState.Faction.PLAYER: [],
	GameState.Faction.ENEMY: []
}
var is_releasing: bool = false
var release_target: Node2D = null
var release_direction: Vector2 = Vector2.ZERO

var _press_valid: bool = false
var _claim_progress: float = 0.0
var _claiming_faction: int = GameState.Faction.NEUTRAL
var _tween: Tween = null
var _current_rotation: float = 0.0
var _last_release_time: float = 0.0
var _release_cooldown: float = 1.0  # Minimum time between releases
var _visual_dots: Dictionary = {
	GameState.Faction.PLAYER: [],
	GameState.Faction.ENEMY: []
}
var _dot_angles: Dictionary = {
	GameState.Faction.PLAYER: 0.0,
	GameState.Faction.ENEMY: 0.0
}

@onready var arrow: Sprite2D = $Arrow
@onready var ring: Sprite2D = $Sprite2D
@onready var fill: Sprite2D = $Fill


func _ready() -> void:
	_update_ring_color()
	# Initialize visual dots arrays
	for faction in [GameState.Faction.PLAYER, GameState.Faction.ENEMY]:
		_visual_dots[faction] = []
	# Initialize rotation
	_current_rotation = 0.0
	if arrow != null:
		arrow.rotation = deg_to_rad(_current_rotation)
		# Ensure arrow is visible
		arrow.visible = true


## Called by Level when the player presses on/near this junction.
func begin_player_claim() -> void:
	if is_releasing:
		return  # Cannot claim during release
	_press_valid = true
	arrow.modulate = Color(1.6, 1.6, 1.6)
	_start_claim(GameState.Faction.PLAYER)
	# Progress is now handled in _process()


## Called by Level when the player releases before the claim completes.
func cancel_player_claim() -> void:
	if _claim_progress < 1.0:
		_cancel_claim()
	# Note: _press_valid is reset in _cancel_claim()


func _process(delta: float) -> void:
	# Handle rotation (only when not releasing)
	if not is_releasing and arrow != null:
		_current_rotation += ROTATION_SPEED * delta
		if _current_rotation >= 360.0:
			_current_rotation -= 360.0
		arrow.rotation = deg_to_rad(_current_rotation)
		
		# Check for release alignment
		_check_release_alignment()
	
	# Update dot circling animation
	_update_dot_positions(delta)
	
	# Handle claiming (both player and CPU)
	if not is_releasing and _claiming_faction != GameState.Faction.NEUTRAL:
		_claim_progress += delta / CLAIM_TIME
		_update_fill()
		if _claim_progress >= 1.0:
			_complete_claim()


func on_unit_arrived(unit: Unit) -> void:
	# Absorb the unit instead of redirecting
	_absorb_unit(unit)


func _absorb_unit(unit: Unit) -> void:
	# Add to collected units
	collected_units[unit.faction].append(unit)
	
	# Create visual dot if under limit
	if _visual_dots[unit.faction].size() < MAX_VISUAL_DOTS:
		_create_visual_dot(unit.faction)
	
	# Hide the unit but don't return to pool yet - we need to track it for potential release
	unit.visible = false
	unit.process_mode = Node.PROCESS_MODE_DISABLED
	unit.target_node = null


func _create_visual_dot(faction: int) -> void:
	# Create a simple visual dot (using a small sprite or drawn circle)
	var dot := Sprite2D.new()
	dot.texture = preload("res://assets/sprites/unit.png")  # Reuse unit sprite
	dot.modulate = GameState.FACTION_COLORS[faction]
	dot.scale = Vector2(0.3, 0.3)  # Smaller than regular units
	
	# Add some visual variety to make them look more like particles
	var alpha_variation = 0.7 + randf() * 0.3  # Random alpha between 0.7-1.0
	dot.modulate.a = alpha_variation
	
	# Add subtle glow effect
	var glow = Sprite2D.new()
	glow.texture = preload("res://assets/sprites/unit.png")
	glow.modulate = GameState.FACTION_COLORS[faction]
	glow.modulate.a = 0.3
	glow.scale = Vector2(0.6, 0.6)  # Larger, more transparent glow
	dot.add_child(glow)
	glow.position = Vector2.ZERO
	
	add_child(dot)
	_visual_dots[faction].append(dot)


func _update_dot_positions(delta: float) -> void:
	# Update circling animation for both factions
	for faction in [GameState.Faction.PLAYER, GameState.Faction.ENEMY]:
		if _visual_dots[faction].is_empty():
			continue
		
		_dot_angles[faction] += DOT_CIRCLE_SPEED * delta
		if _dot_angles[faction] > TAU:
			_dot_angles[faction] -= TAU
		
		# Position dots in a 3D-like orbital pattern
		var dots = _visual_dots[faction]
		for i in range(dots.size()):
			var base_angle = _dot_angles[faction] + (TAU * i / dots.size())
			
			# Create 3D orbital effect with multiple layers
			var layer = i % 3  # 3 different orbital layers
			var layer_radius = DOT_CIRCLE_RADIUS * (0.7 + layer * 0.3)  # Varying distances
			var vertical_oscillation = sin(base_angle * 2.0 + layer * PI / 3.0) * 15.0  # Vertical bobbing
			var perspective_scale = 0.8 + 0.4 * sin(base_angle + layer * PI / 2.0)  # Fake perspective
			
			# Add subtle pulsing effect
			var pulse = 1.0 + 0.2 * sin(Time.get_time_dict_from_system().second * 3.0 + i * 0.5)
			perspective_scale *= pulse
			
			# Calculate position with 3D effect
			var x = cos(base_angle) * layer_radius
			var y = sin(base_angle) * layer_radius * 0.6 + vertical_oscillation  # Flattened circle + vertical bob
			
			var offset = Vector2(x, y)
			dots[i].position = offset
			
			# Apply perspective scaling (closer dots appear larger)
			var scale_factor = perspective_scale * 0.3
			dots[i].scale = Vector2(scale_factor, scale_factor)
			
			# Add subtle rotation to the dots themselves for more dynamic look
			dots[i].rotation = base_angle * 0.5


func _check_release_alignment() -> void:
	if connected_nodes.is_empty() or is_releasing:
		return
	
	# Check cooldown - don't release too frequently
	var current_time = Time.get_time_dict_from_system()
	var current_seconds = current_time.hour * 3600 + current_time.minute * 60 + current_time.second
	if current_seconds - _last_release_time < _release_cooldown:
		return
	
	# Only release if we have collected units (or if neutral, check if we have any units)
	var has_units = false
	if owner_faction != GameState.Faction.NEUTRAL:
		has_units = collected_units[owner_faction].size() > 0
	else:
		# For neutral junctions, check if we have any units at all
		has_units = collected_units[GameState.Faction.PLAYER].size() > 0 or collected_units[GameState.Faction.ENEMY].size() > 0
	
	if not has_units:
		return  # Don't release empty junctions
	
	# Check if arrow points toward any connected node
	for i in range(connected_nodes.size()):
		var target = connected_nodes[i]
		var direction = (target.global_position - global_position).normalized()
		var target_angle := fmod(rad_to_deg(direction.angle()) + 360.0, 360.0)

		# Normalize angles to 0-360 range
		var angle_diff: float = abs(_current_rotation - target_angle)
		if angle_diff > 180.0:
			angle_diff = 360.0 - angle_diff
		
		if angle_diff <= RELEASE_ANGLE_TOLERANCE:
			_last_release_time = current_seconds
			_start_release(target, direction)
			break


func _start_release(target: Node2D, direction: Vector2) -> void:
	is_releasing = true
	release_target = target
	release_direction = direction

	# Stop rotation — sync _current_rotation so there's no jump on resume
	arrow.rotation = direction.angle()
	_current_rotation = fmod(rad_to_deg(direction.angle()) + 360.0, 360.0)
	
	# Release owner's units
	_release_owner_units()
	
	# Destroy enemy units
	_destroy_enemy_units()
	
	# Resume rotation after a brief pause using a timer
	var timer = Timer.new()
	timer.wait_time = 0.5
	timer.one_shot = true
	timer.timeout.connect(_on_release_timer_timeout)
	add_child(timer)
	timer.start()


func _on_release_timer_timeout() -> void:
	is_releasing = false
	release_target = null
	# Remove the timer
	for child in get_children():
		if child is Timer and child.one_shot:
			child.queue_free()


func _release_owner_units() -> void:
	if owner_faction == GameState.Faction.NEUTRAL:
		return
	
	var units_to_release = collected_units[owner_faction]
	for unit in units_to_release:
		if is_instance_valid(unit):
			# Reactivate unit and send toward release target
			unit.visible = true
			unit.process_mode = Node.PROCESS_MODE_INHERIT
			unit.target_node = release_target
			unit.global_position = global_position + release_direction * DOT_CIRCLE_RADIUS
			# Note: Unit is now active again and will be handled by the pool when it arrives somewhere
	
	# Clear the collection
	collected_units[owner_faction].clear()
	_clear_visual_dots(owner_faction)


func _destroy_enemy_units() -> void:
	var enemy_faction = GameState.Faction.ENEMY if owner_faction == GameState.Faction.PLAYER else GameState.Faction.PLAYER
	var units_to_destroy = collected_units[enemy_faction]
	
	for unit in units_to_destroy:
		if is_instance_valid(unit):
			# Return to pool properly - find the unit pool in the scene tree
			var pool = _find_unit_pool()
			if pool:
				pool.return_unit(unit)
	
	collected_units[enemy_faction].clear()
	_clear_visual_dots(enemy_faction)


func _find_unit_pool() -> UnitPool:
	# Search up the scene tree for the UnitPool
	var node = self
	while node != null:
		if node is Level:
			return node.get_node("Units/UnitPool") as UnitPool
		node = node.get_parent()
	return null


func _clear_visual_dots(faction: int) -> void:
	for dot in _visual_dots[faction]:
		if is_instance_valid(dot):
			dot.queue_free()
	_visual_dots[faction].clear()


## Called by the CPU AI: starts (or continues) a claim without touch input.
func cpu_claim(delta: float) -> void:
	if is_releasing:
		return  # Cannot claim during release
	
	if _claiming_faction != GameState.Faction.ENEMY:
		_start_claim(GameState.Faction.ENEMY)
	# Progress is now handled in _process()


func set_target_index(idx: int) -> void:
	if connected_nodes.size() < 2:
		return
	active_target_index = idx % connected_nodes.size()


func _start_claim(faction: int) -> void:
	_claiming_faction = faction
	_claim_progress = 0.0
	fill.modulate = GameState.FACTION_COLORS[faction]
	fill.visible = true


func _complete_claim() -> void:
	owner_faction = _claiming_faction
	_press_valid = false
	_claim_progress = 0.0
	_claiming_faction = GameState.Faction.NEUTRAL  # Reset claiming faction
	fill.visible = false
	# Claiming switches the junction to its next target.
	if connected_nodes.size() >= 2:
		active_target_index = (active_target_index + 1) % connected_nodes.size()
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


func _flash() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	scale = Vector2(1.35, 1.35)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

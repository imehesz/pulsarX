extends Area2D
class_name Core
## A base/node that spawns units over time, regenerates health, and can be
## captured. Neutral cores are inert until captured.

signal faction_changed(core: Core)

@export var faction: int = GameState.Faction.NEUTRAL:
	set(value):
		faction = value
		_refresh_visual()
@export var max_health: int = 50
@export var start_health: int = 20
@export var spawn_interval: float = 0.6      # seconds per unit
@export var regeneration_rate: float = 0.5   # health per second (owned cores only)
@export var spawn_offset: float = 40.0       # distance from center where units appear

var health: int = 0

# Set by Level after graph construction: nodes this core sends units toward.
var outgoing_targets: Array[Node2D] = []

var _regen_accum: float = 0.0
var _unit_pool: Node = null

# Per-core planet material (moon shader) so each can carry its own tint.
var _planet_material: ShaderMaterial = null
# Gentle spin, randomized per core (direction + speed).
var _spin_speed: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow: Sprite2D = $Glow
@onready var label: Label = $Label
@onready var spawn_timer: Timer = $SpawnTimer


func _ready() -> void:
	health = start_health
	spawn_timer.wait_time = spawn_interval
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	# Random direction (clockwise / counter-clockwise) and slight speed variety.
	_spin_speed = (6.0 + randf() * 6.0) * (1.0 if randf() < 0.5 else -1.0)  # deg/sec
	_refresh_visual()
	_update_spawn_state()


func setup(pool: Node) -> void:
	_unit_pool = pool


func _process(delta: float) -> void:
	# Gentle planet rotation — visible through the crater shading.
	sprite.rotation_degrees += _spin_speed * delta
	if faction == GameState.Faction.NEUTRAL:
		return
	if health < max_health and regeneration_rate > 0.0:
		_regen_accum += regeneration_rate * delta
		if _regen_accum >= 1.0:
			var whole := int(_regen_accum)
			_regen_accum -= whole
			health = mini(health + whole, max_health)
			_update_label()


func on_unit_arrived(unit: Unit) -> void:
	if unit.faction == faction:
		if faction != GameState.Faction.NEUTRAL:
			health = mini(health + 1, max_health)
	else:
		health -= 1
		AudioManager.play_sfx("unit_hit")
		if health <= 0:
			_capture(unit.faction)
	_update_label()
	_return_unit(unit)


func _capture(new_faction: int) -> void:
	faction = new_faction
	health = max(1, max_health / 4)
	AudioManager.play_sfx("core_captured")
	faction_changed.emit(self)
	_update_spawn_state()


func _on_spawn_timer_timeout() -> void:
	if _unit_pool == null or outgoing_targets.is_empty():
		return
	var target: Node2D = outgoing_targets[randi() % outgoing_targets.size()]
	var dir := (target.global_position - global_position).normalized()
	var unit: Unit = _unit_pool.get_unit(global_position + dir * spawn_offset, faction)
	if unit != null:
		unit.setup(faction, target)
		AudioManager.play_sfx("unit_spawn")


func _update_spawn_state() -> void:
	if faction == GameState.Faction.NEUTRAL:
		spawn_timer.stop()
	else:
		spawn_timer.start()


func _return_unit(unit: Unit) -> void:
	if _unit_pool != null:
		_unit_pool.return_unit(unit)


func _refresh_visual() -> void:
	if not is_node_ready():
		return
	# Every core runs the planet shader; owned cores tint it by faction.
	if _planet_material == null:
		_planet_material = ShaderMaterial.new()
		_planet_material.shader = preload("res://assets/shaders/moon.gdshader")
		sprite.material = _planet_material
	sprite.modulate = Color.WHITE  # shader owns the palette
	if faction == GameState.Faction.NEUTRAL:
		_planet_material.set_shader_parameter("use_tint", false)
		glow.visible = false
	else:
		var c: Color = GameState.FACTION_COLORS[faction]
		_planet_material.set_shader_parameter("use_tint", true)
		_planet_material.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
		glow.modulate = c
		glow.visible = true
	_update_label()


func _update_label() -> void:
	label.text = str(health)


func _notification(what: int) -> void:
	# Ensure visuals are correct when edited in the editor.
	if what == NOTIFICATION_READY:
		_refresh_visual()

extends Node
## Global game constants and faction definitions.
## Access via GameState (autoload name registered in project.godot).

enum Faction {
	NEUTRAL = 0,
	PLAYER = 1,
	ENEMY = 2,
}

## Runtime-overridable so the player can recolor their core (and the CPU gets
## the complementary color). Read via GameState.FACTION_COLORS[faction].
var FACTION_COLORS := {
	Faction.NEUTRAL: Color(0.55, 0.55, 0.6),
	Faction.PLAYER: Color(0.25, 0.75, 1.0),
	Faction.ENEMY: Color(1.0, 0.35, 0.3),
}

## 8 preset colors offered in the settings color picker.
const PLAYER_PALETTE: Array[Color] = [
	Color(0.25, 0.75, 1.0),  # blue (default)
	Color(0.2, 0.95, 0.85),  # cyan
	Color(0.35, 0.9, 0.4),   # green
	Color(0.98, 0.85, 0.25), # yellow
	Color(1.0, 0.6, 0.2),    # orange
	Color(1.0, 0.35, 0.3),   # red
	Color(0.95, 0.35, 0.85), # magenta
	Color(0.6, 0.45, 1.0),   # purple
]

const UNIT_SPEED: float = 120.0  # pixels per second, tuned later

## Which catalog level to load; set by MainMenu before entering Level.tscn.
var current_level_index: int = 0

signal game_over(winner_faction: int)


## Set the player's color; the CPU color becomes its complement (opposite hue).
func set_player_color(c: Color) -> void:
	FACTION_COLORS[Faction.PLAYER] = c
	FACTION_COLORS[Faction.ENEMY] = _complementary(c)


func get_player_color() -> Color:
	return FACTION_COLORS[Faction.PLAYER]


## Rotate the hue 180° (0.5 in HSV), keeping saturation and value.
func _complementary(c: Color) -> Color:
	var h := c.h
	var s := c.s
	var v := c.v
	h = fmod(h + 0.5, 1.0)
	return Color.from_hsv(h, s, v)

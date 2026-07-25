extends Node
## Global game constants and faction definitions.
## Access via GameState (autoload name registered in project.godot).

enum Faction {
	NEUTRAL = 0,
	PLAYER = 1,
	ENEMY = 2,
}

const FACTION_COLORS := {
	Faction.NEUTRAL: Color(0.55, 0.55, 0.6),
	Faction.PLAYER: Color(0.25, 0.75, 1.0),
	Faction.ENEMY: Color(1.0, 0.35, 0.3),
}

const UNIT_SPEED: float = 120.0  # pixels per second, tuned later

signal game_over(winner_faction: int)

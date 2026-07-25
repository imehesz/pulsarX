extends RefCounted
class_name LevelCatalog
## Data-driven catalog of all 9 levels. `Level.gd` builds its map from the
## selected definition instead of hardcoding cores/junctions/edges.
##
## Each level definition:
## {
##   "name": String,
##   "cores":     [ { id, pos, faction, health? } ],
##   "junctions": [ { id, pos } ],
##   "edges":     [ [from_id, to_id], ... ],
##   "cpu_claims": bool,   # whether the CPU tries to claim junctions
##   "tutorial":   bool,   # whether to show the Level-1 claim hint
## }

# --- The original free-play map, preserved for later placement ---
const _CLASSIC_CORES := [
	{"id": "player", "pos": Vector2(360, 1100), "faction": GameState.Faction.PLAYER, "health": 30},
	{"id": "enemy", "pos": Vector2(360, 180), "faction": GameState.Faction.ENEMY, "health": 30},
	{"id": "neutral_w", "pos": Vector2(150, 640), "faction": GameState.Faction.NEUTRAL, "health": 15},
	{"id": "neutral_e", "pos": Vector2(570, 640), "faction": GameState.Faction.NEUTRAL, "health": 15},
]
const _CLASSIC_JUNCTIONS := [
	{"id": "j_mid", "pos": Vector2(360, 640)},
	{"id": "j_nw", "pos": Vector2(200, 420)},
	{"id": "j_ne", "pos": Vector2(520, 420)},
	{"id": "j_sw", "pos": Vector2(200, 860)},
	{"id": "j_se", "pos": Vector2(520, 860)},
]
const _CLASSIC_EDGES := [
	["player", "j_sw"],
	["player", "j_se"],
	["enemy", "j_nw"],
	["enemy", "j_ne"],
	["j_sw", "j_mid"],
	["j_se", "j_mid"],
	["j_nw", "j_mid"],
	["j_ne", "j_mid"],
	["j_sw", "neutral_w"],
	["j_se", "neutral_e"],
	["j_nw", "neutral_w"],
	["j_ne", "neutral_e"],
	["j_mid", "enemy"],
	["j_mid", "player"],
	["neutral_w", "j_mid"],
	["neutral_e", "j_mid"],
]

# --- Level 1: tutorial. One core each, one junction, CPU does not claim. ---
const _LEVEL1 := {
	"name": "LEVEL 1",
	"cores": [
		{"id": "player", "pos": Vector2(360, 1100), "faction": GameState.Faction.PLAYER, "health": 30},
		{"id": "enemy", "pos": Vector2(360, 180), "faction": GameState.Faction.ENEMY, "health": 25, "max_health": 25, "regen": 0.0},
	],
	"junctions": [
		{"id": "j_mid", "pos": Vector2(360, 640)},
	],
	"edges": [
		["player", "j_mid"],
		["enemy", "j_mid"],
		["j_mid", "enemy"],
		["j_mid", "player"],
	],
	"cpu_claims": false,
	"tutorial": true,
}

const _CLASSIC := {
	"name": "CLASSIC",
	"cores": _CLASSIC_CORES,
	"junctions": _CLASSIC_JUNCTIONS,
	"edges": _CLASSIC_EDGES,
	"cpu_claims": true,
	"tutorial": false,
}

## All 9 levels. Level 1 is the tutorial; the rest currently reuse the classic
## map as a placeholder until their real layouts are designed.
const LEVELS: Array = [
	_LEVEL1,
	_CLASSIC,  # LEVEL 2 (placeholder = classic map)
	_CLASSIC,  # LEVEL 3
	_CLASSIC,  # LEVEL 4
	_CLASSIC,  # LEVEL 5
	_CLASSIC,  # LEVEL 6
	_CLASSIC,  # LEVEL 7
	_CLASSIC,  # LEVEL 8
	_CLASSIC,  # LEVEL 9
]


static func get_level(index: int) -> Dictionary:
	var i: int = clampi(index, 0, LEVELS.size() - 1)
	return LEVELS[i]

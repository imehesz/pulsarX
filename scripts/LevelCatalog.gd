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

# --- Level 2: same two cores, two junctions (left + right). CPU still does
# --- not claim; teaches claiming multiple junctions. ---
const _LEVEL2 := {
	"name": "LEVEL 2",
	"cores": [
		{"id": "player", "pos": Vector2(360, 1100), "faction": GameState.Faction.PLAYER, "health": 30},
		{"id": "enemy", "pos": Vector2(360, 180), "faction": GameState.Faction.ENEMY, "health": 25, "max_health": 25, "regen": 0.0},
	],
	"junctions": [
		{"id": "j_left", "pos": Vector2(200, 640)},
		{"id": "j_right", "pos": Vector2(520, 640)},
	],
	"edges": [
		["player", "j_left"],
		["player", "j_right"],
		["enemy", "j_left"],
		["enemy", "j_right"],
		["j_left", "enemy"],
		["j_left", "player"],
		["j_right", "enemy"],
		["j_right", "player"],
	],
	"cpu_claims": false,
	"tutorial": false,
	"multi_claim_hint": true,
}

# --- Level 3: Level 2 layout plus a neutral core in the middle. Capturing it
# --- gives a forward spawn point. CPU still does not claim junctions. ---
const _LEVEL3 := {
	"name": "LEVEL 3",
	"cores": [
		{"id": "player", "pos": Vector2(360, 1100), "faction": GameState.Faction.PLAYER, "health": 30},
		{"id": "enemy", "pos": Vector2(360, 180), "faction": GameState.Faction.ENEMY, "health": 25, "max_health": 25, "regen": 0.0},
		{"id": "neutral_mid", "pos": Vector2(360, 640), "faction": GameState.Faction.NEUTRAL, "health": 15},
	],
	"junctions": [
		{"id": "j_left", "pos": Vector2(200, 640)},
		{"id": "j_right", "pos": Vector2(520, 640)},
	],
	"edges": [
		["player", "j_left"],
		["player", "j_right"],
		["enemy", "j_left"],
		["enemy", "j_right"],
		["j_left", "neutral_mid"],
		["j_left", "enemy"],
		["j_left", "player"],
		["j_right", "neutral_mid"],
		["j_right", "enemy"],
		["j_right", "player"],
		["neutral_mid", "j_left"],
		["neutral_mid", "j_right"],
	],
	"cpu_claims": false,
	"tutorial": false,
	"timed_hint": {"text": "You can also grab\nmultiple cores", "duration": 8.0},
}

# --- Level 4: same layout as Level 3, but the CPU owns the middle core from
# --- the start (a forward spawn point). It still never claims junctions, so
# --- the player wins by claiming junctions and overrunning the enemy cores. ---
const _LEVEL4 := {
	"name": "LEVEL 4",
	"cores": [
		{"id": "player", "pos": Vector2(360, 1100), "faction": GameState.Faction.PLAYER, "health": 30},
		{"id": "enemy", "pos": Vector2(360, 180), "faction": GameState.Faction.ENEMY, "health": 25, "max_health": 25, "regen": 0.0},
		{"id": "mid", "pos": Vector2(360, 640), "faction": GameState.Faction.ENEMY, "health": 25, "max_health": 25},
	],
	"junctions": [
		{"id": "j_left", "pos": Vector2(200, 640)},
		{"id": "j_right", "pos": Vector2(520, 640)},
	],
	"edges": [
		["player", "j_left"],
		["player", "j_right"],
		["enemy", "j_left"],
		["enemy", "j_right"],
		["j_left", "mid"],
		["j_left", "enemy"],
		["j_left", "player"],
		["j_right", "mid"],
		["j_right", "enemy"],
		["j_right", "player"],
		["mid", "j_left"],
		["mid", "j_right"],
	],
	"cpu_claims": false,
	"tutorial": false,
	"timed_hint": {"text": "Of course the opponents can\ndo the same! Good luck!", "duration": 8.0},
	"music": "pulsarx_music_signals-drifting-away",
}

const _CLASSIC := {
	"name": "CLASSIC",
	"cores": _CLASSIC_CORES,
	"junctions": _CLASSIC_JUNCTIONS,
	"edges": _CLASSIC_EDGES,
	"cpu_claims": true,
	"tutorial": false,
	"music": "pulsarx_music_signals-drifting-away",
}

## All 9 levels. Levels 1–2 are tutorials; Level 3 adds a neutral middle core
## (CPU passive); Level 4 is the same with the CPU claiming enabled; Level 5 is
## the preserved original free-play map; the rest reuse it as a placeholder
## until their real layouts are designed.
const LEVELS: Array = [
	_LEVEL1,
	_LEVEL2,
	_LEVEL3,
	_LEVEL4,
	_CLASSIC,  # LEVEL 5
	_CLASSIC,  # LEVEL 6
	_CLASSIC,  # LEVEL 7
	_CLASSIC,  # LEVEL 8
	_CLASSIC,  # LEVEL 9
]


static func get_level(index: int) -> Dictionary:
	var i: int = clampi(index, 0, LEVELS.size() - 1)
	return LEVELS[i]

# PulsarX — Agent Guide

## Project overview

PulsarX is a 2D minimalist real-time strategy game built with **Godot 4.4**
(GDScript, no C#, no external dependencies). It is inspired by Auralux/Eufloria:
cores continuously emit units along tracks, and the player wins by redirecting
junctions so units flow into enemy cores. Phase 1 is single-player vs CPU only.

There is no package manager, build system, or test framework — the entire
project is a standard Godot project driven by `project.godot`.

- Main scene: `scenes/MainMenu.tscn` (set in `project.godot` →
  `run/main_scene`); PLAY opens the level-select grid, which transitions to
  `scenes/Level.tscn`.
- Renderer: `gl_compatibility` (chosen for Web/mobile compatibility)
- Reference resolution: 720x1280 portrait, stretch mode `canvas_items` +
  aspect `expand`, so the game scales to any screen. All map coordinates in
  `Level.gd` are in this 720x1280 reference space.
- Touch input is emulated from the mouse
  (`pointing/emulate_touch_from_mouse=true`).

## Run / build / export

- **Run the game**: open this folder in the Godot 4.4 editor and press F5,
  or headless: `godot --path .` (binary may be named `godot` or `godot4`;
  a 4.4.x version is required — `config/features` in `project.godot` pins 4.4).
- **Import/regenerate**: opening the project in the editor regenerates
  `.godot/` and `*.import` files. Both are git-ignored (note: `*.import` is
  ignored in this repo even though the sprite `.import` files are currently
  committed).
- **Web export**: `export_presets.cfg` defines a single **Web** preset
  outputting to `export/pulsarx.html`. Use Project → Export → Web → Export
  Project in the editor (requires the Godot 4.4 export templates), or CLI:
  `godot --headless --path . --export-release Web export/pulsarx.html`.
  Note: `export_presets.cfg` is listed in `.gitignore` but is committed —
  keep it in sync if you change export settings.
- **Tests**: there is no test suite and no test runner. Verification is
  manual — run the game and play. Keep it that way unless asked otherwise.

## Code organization

Everything lives in two directories, plus assets:

```
scenes/    MainMenu.tscn (main), Level.tscn, Core.tscn, Junction.tscn, Unit.tscn
scripts/   MainMenu.gd, Settings.gd, Level.gd, LevelCatalog.gd, Core.gd,
           Junction.gd, Unit.gd, UnitPool.gd, CpuAI.gd, Hud.gd, GameState.gd,
           AudioManager.gd
assets/    sprites/ (placeholder PNGs), fonts/ (Oxanium), themes/,
           audio/ (sfx/ + music/, see below)
export/    web export output (empty in repo)
requirements/  original design spec (git-ignored, reference only)
```

Each `.gd` script has a companion `.gd.uid` file — Godot 4.4 generates these;
commit them together with the script and never edit them by hand.

### Autoloads (registered in `project.godot`)

- **`GameState`** (`scripts/GameState.gd`) — global constants: the `Faction`
  enum (`NEUTRAL`/`PLAYER`/`ENEMY`), `FACTION_COLORS` (runtime-overridable via
  `set_player_color()`), the 8-color `PLAYER_PALETTE`, `UNIT_SPEED`,
  `current_level_index` (set by MainMenu before entering Level.tscn), and the
  `game_over(winner_faction)` signal.
- **`AudioManager`** (`scripts/AudioManager.gd`) — call
  `AudioManager.play_sfx("name")` / `play_music("name")` /
  `stop_music()` from anywhere. It looks up files under `assets/audio/sfx/`
  and `assets/audio/music/` trying `.ogg`, `.wav`, `.mp3`, caches streams, and
  **silently skips missing files** — the game must keep working without audio.
  It routes to `SFX`/`Music` buses if they exist, else `Master`. Music is
  started by the scenes, not the autoload: `MainMenu` plays
  `pulsarx_music_menu`, `Level` plays `pulsarx_morning-space-whisper`.
- **`Settings`** (`scripts/Settings.gd`) — persistent user settings +
  leaderboard, saved to `user://pulsarx.cfg`. Holds music/SFX volume, the
  chosen player color index, the top-10 score list, and `unlocked_levels`
  (1–9, level progress; `unlock_level(count)` raises it). Applied on `_ready()`.

### Scene scripts (all use `class_name`, so types are global)

- **`Level`** (`scripts/Level.gd`, root of `Level.tscn`) — owns everything.
  The map is a **data-driven directed graph** loaded from
  `LevelCatalog.get_level(GameState.current_level_index)`; `_build_graph()`
  instantiates nodes, wires `Core.outgoing_targets` /
  `Junction.connected_nodes`, and `_draw_tracks()` draws the `Line2D` tracks
  from the same data. Also handles player input in `_unhandled_input`
  (nearest-junction hit test within `TAP_RADIUS`, screen→world conversion via
  the canvas transform) and win/loss checks on `Core.faction_changed`. On a
  PLAYER win it calls `Settings.unlock_level(current_level_index + 2)`.
  Levels flagged `"tutorial"` get a floating/glowing hint label + pointer
  line near the junction, removed on the player's first claim.
- **`LevelCatalog`** (`scripts/LevelCatalog.gd`) — RefCounted catalog of the
  9 level definitions (`LEVELS` array of dicts: `cores`/`junctions`/`edges`/
  `cpu_claims`/`tutorial`/`multi_claim_hint`/`timed_hint`). Level 1 is the
  tutorial (2 cores + 1 junction, CPU never claims); Level 2 teaches claiming
  multiple junctions (2 cores + 2 junctions left/right, CPU never claims,
  shows a "claim multiple" hint after the player's first claim); Level 3 adds
  a neutral core in the middle (both junctions default to routing into it, so
  it's an early tug-of-war; CPU still never claims); Level 4 is the same
  layout but the CPU owns the middle core from the start (a forward spawn
  point; it still never claims junctions, so the player must capture both
  enemy cores to win); Level 5 is the preserved original free-play map
  (`_CLASSIC`); levels 6–9 reuse it as a placeholder.
  Edit this file to design maps.
- **`Core`** (`scripts/Core.gd`) — Area2D base. Spawns units on a `Timer`
  (picks a random `outgoing_targets` entry), regenerates health when owned,
  applies +1/-1 capture math in `on_unit_arrived()`, flips faction at 0
  health. Neutral cores are inert (no spawn, no regen) until captured.
- **`Junction`** (`scripts/Junction.gd`) — Area2D track switch with a
  **claim mechanic**: tap-and-hold for `CLAIM_TIME` (2s) fills a progress
  ring; on completion the junction cycles `active_target_index` and takes the
  claimer's color. `on_unit_arrived()` redirects the unit to the current
  active target — switching only affects *subsequent* units (input-buffering
  requirement from the spec). The CPU claims via `cpu_claim(delta)`.
- **`Unit`** (`scripts/Unit.gd`) — Area2D pulse. Straight-line movement in
  `_process` toward `target_node`; on arrival calls
  `target_node.on_unit_arrived(self)` — that polymorphic method is the entire
  routing contract between units and nodes.
- **`UnitPool`** (`scripts/UnitPool.gd`) — **critical performance
  requirement**: pre-instantiates 1000 `Unit.tscn` on `_ready()`. During
  gameplay never call `instantiate()`/`queue_free()` on units; use
  `get_unit()` / `return_unit()` (visibility + `process_mode` toggling).
- **`CpuAI`** (`scripts/CpuAI.gd`, child of Level) — every
  `evaluation_interval` (2.5s) picks a junction reachable from enemy cores
  (BFS following current junction directions) and channels a claim on it,
  preferring junctions it doesn't own. `claims_enabled = false` (set by Level
  from the catalog's `cpu_claims` flag) disables claiming entirely — cores
  still emit units (Level 1 tutorial).
- **`Hud`** (`scripts/Hud.gd`, the `UI` CanvasLayer in Level.tscn) — top-bar
  unit counts, game-over overlay (records the score to `Settings`), restart
  via `get_tree().reload_current_scene()`, and a MENU button back to
  `MainMenu.tscn`.
- **`MainMenu`** (`scripts/MainMenu.gd`, root of `MainMenu.tscn`) — home page
  (PLAY / SETTINGS / LEADERBOARD / ABOUT) plus sub-pages, each with a
  `< BACK` button. PLAY opens the **LevelsPage**: a 3x3 grid of level boxes —
  unlocked ones glow (border pulsed in `_process` via `_level_styles`) and
  start that level (`_start_level` sets `GameState.current_level_index`);
  locked ones show 🔒 and are disabled. Settings page edits `Settings`
  volumes and the player color swatch; leaderboard reads
  `Settings.get_scores()`. **Layout gotcha:** each page's `BackButton` is
  declared *after* its full-screen `Center` container in the `.tscn` so it
  stays on top and receives clicks — keep it last.

### Scene tree (Level.tscn)

`Level` (Node2D) → `Background` (ColorRect), `Tracks`, `Cores`, `Junctions`,
`Units/UnitPool`, `CpuAI`, `UI` (CanvasLayer with `TopBar` + `GameOver`).
Cores/junctions are instantiated at runtime by `Level._build_graph()` — they
are not placed in the editor.

## Conventions

- **GDScript, Godot 4 style**: static typing everywhere (`var x: int`,
  `-> void`), `class_name` on every gameplay class, tabs for indentation,
  snake_case members with a leading `_` for private fields/methods.
- Doc comments use `##` above the class/`extends`; section comments use `#`.
- Scenes reference scripts by `uid://` where available; keep `.gd.uid` files
  alongside scripts.
- Factions are always `GameState.Faction.*` ints; colors always come from
  `GameState.FACTION_COLORS` — never hardcode faction colors.
- Audio is always triggered by name through `AudioManager.play_sfx("name")`;
  the file-name mapping is documented in `assets/audio/AUDIO_NEEDED.md`.
- UI font is **Oxanium** (`assets/fonts/`), applied globally via
  `assets/themes/default_theme.tres` registered at `[gui] theme/custom` in
  `project.godot`. Don't set per-control font overrides — the theme covers it.
- In GDScript, theme overrides are method calls
  (`add_theme_font_size_override("font_size", N)`,
  `add_theme_constant_override("separation", N)`) — the
  `theme_override_font_sizes/font_size` path syntax is only valid inside
  `.tscn` files, not code.
- Collision layers: 1 = cores, 2 = units, 4 = junctions; masks are 0 —
  collisions are not actually used for gameplay (arrival is distance-based),
  layers exist only for input picking.
- Units are pooled — see the UnitPool note above. This is a hard requirement
  from `requirements/initial-requirements.md`, not a preference.

## Assets and audio

Sprites in `assets/sprites/` are tiny placeholder PNGs (core, junction, arrow,
unit). Two music tracks are committed under `assets/audio/music/`
(`pulsarx_music_menu.ogg`, `pulsarx_morning-space-whisper.ogg`); **no SFX are
committed** — `assets/audio/AUDIO_NEEDED.md` lists the expected file names and
when each plays. `.ogg` is preferred for web export size. Do not add code that
assumes an audio file exists.

## Gotchas

- `Core._capture()` sets health to `max(1, max_health / 4)` (integer
  division) — captured cores always restart with at least 1 health.
- The `.gitignore` ignores `requirements/`, `export_presets.cfg`, and
  `*.import`, yet all three have committed files. Treat the committed files
  as source of truth; don't delete them to "match" the gitignore.
- The `.gitignore` also mentions `server/`, `build/`, deploy scripts, etc.
  from a different project — none of those exist here.
- There is no CI, no linter config, and no formatter config. Match the
  existing style by reading neighboring code.

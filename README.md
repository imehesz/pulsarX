# PulsarX (Phase 1)

2D minimalist RTS in Godot 4.4 — continuous unit generation + path-switching,
inspired by Auralux/Eufloria. Single-player vs CPU. Portrait-first, responsive.

## Run

Open this folder in Godot 4.4 (`project.godot`) and press F5. Main scene:
`scenes/Level.tscn`.

## How to play

- Your core is the **blue** one at the bottom; the **red** CPU core is at the top.
- Cores continuously emit units along tracks. Friendly units reinforce a core
  (+1 health), enemy units damage it (-1). At 0 health the core is captured.
- **Tap/click a junction** to cycle which track it sends units to.
- **Swipe/drag across a junction** to point it in that direction.
- Capture all enemy cores to win; lose all yours and it's game over.

## Project layout

```
scenes/    Level.tscn (main), Core.tscn, Junction.tscn, Unit.tscn
scripts/   Level.gd, Core.gd, Junction.gd, Unit.gd, UnitPool.gd,
           CpuAI.gd, Hud.gd, GameState.gd (autoload), AudioManager.gd (autoload)
assets/    sprites/ (placeholder circles), audio/ (see AUDIO_NEEDED.md)
export/    web export output
```

## Architecture notes

- **Object pooling**: `UnitPool` pre-instantiates 1000 units; no
  `instantiate()`/`queue_free()` during gameplay.
- **Graph**: the map is a directed graph defined in `Level.gd` (`CORES`,
  `JUNCTIONS`, `EDGES` constants). Edit those to change the map — tracks,
  wiring, and routing are built from them automatically.
- **Routing**: junctions hold `connected_nodes` + `active_target_index`;
  units ask the junction where to go on arrival. Switching a junction only
  affects subsequent units (input buffering requirement).
- **Scaling room**: factions/colors/speeds live in `GameState`; audio file
  names are decoupled via `AudioManager.play_sfx("name")`; map is data-driven.

## Web export

`export_presets.cfg` contains a **Web** preset targeting `export/pulsarx.html`.
Project → Export → Web → Export Project (needs the 4.4 export templates
installed). Display is configured with stretch mode `canvas_items` + `expand`
so it fills any screen; portrait 720x1280 is the reference resolution.

## Audio

No audio files are committed — see `assets/audio/AUDIO_NEEDED.md` for the
list of files to create/source. The game runs fine without them.

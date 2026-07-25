# Audio Assets Needed

Drop files into the paths below. The game silently skips missing files, so you
can add them one at a time. `.ogg` preferred for web export (smaller); `.wav`
and `.mp3` also work.

## SFX — `assets/audio/sfx/`

| File | When it plays | Character suggestion |
|---|---|---|
| `unit_spawn.ogg` | A core emits a unit | Very short soft blip/pop, subtle — plays often |
| `unit_hit.ogg` | Enemy unit absorbed by a core | Short tick/thud, slightly percussive |
| `core_captured.ogg` | A core changes faction | Distinct chime/sweep, ~0.5-1s, satisfying |
| `junction_switch.ogg` | Junction toggled (tap/swipe/CPU) | Quick click/switch sound, snappy |
| `game_win.ogg` | Victory screen | Short triumphant sting, 1-2s |
| `game_lose.ogg` | Defeat screen | Short low/downbeat sting, 1-2s |

## Music — `assets/audio/music/`

| File | When it plays | Character suggestion |
|---|---|---|
| `ambient_loop.ogg` | Loops from game start | Calm ambient/electronic loop, 1-3 min, seamless loop point. Think Auralux: spacious, minimal, not distracting |

## Notes

- Keep SFX short (< 1s except stings) and normalized to similar loudness.
- `unit_spawn` plays very frequently — it should be quiet and unobtrusive.
- If you want separate buses later (SFX/Music volume sliders), the
  AudioManager already routes to `SFX` and `Music` buses when they exist.

# Save / time controls

Status: `Proposed`

## Purpose
Define game time, pause/speed, and save/load expectations.

## Confirmed / recorded rules
- One in-game day takes 5 real minutes at 1× speed; villagers experience a full
  day clock (D-48 proposed; clock detail).
- Pause stops time; speed only changes how fast days pass, not what happens in a day (AGENTS.md).
- Game is stored in a local SQLite file and continues after relaunch (draft/AGENTS).
- No in-game time passes while the game is not running (D-82).
- Game over is saved even if it occurs mid-day: reopening restores the
  game-over screen and the village state after the final death (D-152), rather
  than resuming from the last completed day.
- Saves/backups stay local per machine and are never committed.
- Starting a new game from game over requires confirmation and a local backup of
  the old game (D-150); the player can instead view the village (D-149).

## Open (`TODO(design)`)
- D-21 `v1`: Restart outside game over, backup retention/restoration and
  remaining player-control details.
- Whether pause/speed settings persist across relaunch; manual save/load UI.
- Exact mapping of real-time to in-world clock (D-48).

## Needed data-contract fields
- `day`, time-left/progress, paused/speed state (contract has some; review).
- `villageClockMinutes` / day phase (proposed D-48).

## Sources
- `roles/01-game-designer.md`: D-21, D-23, D-48
- `roles/shared/glossary.md`
- `AGENTS.md`

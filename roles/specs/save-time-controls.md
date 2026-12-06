# Save / time controls

Status: `Proposed`

## Purpose
Define game time, pause/speed, and save/load expectations.

## Confirmed / recorded rules
- One in-game day lasts 5 real minutes (draft line 21).
- One in-game day takes 5 real minutes; villagers experience a full day clock
  (D-48 proposed; clock detail).
- Pause stops time; speed only changes how fast days pass, not what happens in a day (AGENTS.md).
- Speed changes elapsed real time, not the outcome of a simulated day.
- Game is stored in a local SQLite file and continues after relaunch (draft/AGENTS).
- Saves/backups stay local per machine and are never committed.

## Open (`TODO(design)`)
- D-21 `v1`: Restart and any remaining player-control details.
- D-23 `v1`: Whether time advances while the app is closed. Persistence and QA
  currently assume no offline progress, but the designer has not decided this.
- Whether pause/speed settings persist across relaunch; manual save/load UI.
- Exact mapping of real-time to in-world clock (D-48).

## Needed data-contract fields
- `day`, time-left/progress, paused/speed state (contract has some; review).
- `villageClockMinutes` / day phase (proposed D-48).

## Sources
- `roles/01-game-designer.md`: D-21, D-23, D-48
- `roles/shared/glossary.md`
- `AGENTS.md`

# Save / time controls

Status: `Proposed`

## Purpose
Define game time, pause/speed, and save/load expectations.

## Confirmed / recorded rules
- One in-game day lasts 5 real minutes (draft line 21).
- 1 real day = 5 minutes, villagers have a full day clock (D-48 proposed; clock detail).
- Pause stops time; speed only changes how fast days pass, not what happens in a day (AGENTS.md).
- Speed is display-only multiplier (glossary).
- Game is stored in a local SQLite file and continues after relaunch (draft/AGENTS).
- Saves/backups stay local per machine and are never committed.

## Open (`TODO(design)`)
- D-16 `v1`: What happens to the 5-minute timer on pause? (pause/resume vs pause/reset remainder)
- D-23 `v1`: Which speeds exist in v1 (1×/2×/5×/60× mentioned in UI sketch) and whether pause persists across relaunch.
- D-24 `v1`: Autosave frequency (every finished day?) and manual save/load in v1?
- Exact mapping of real-time to in-world clock (D-48).

## Needed data-contract fields
- `day`, time-left/progress, paused/speed state (contract has some; review).
- `villageClockMinutes` / day phase (proposed D-48).

## Sources
- `roles/01-game-designer.md`: D-16, D-23, D-24, D-48
- `roles/shared/glossary.md`
- `AGENTS.md`

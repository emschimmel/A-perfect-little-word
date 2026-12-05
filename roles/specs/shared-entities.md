# Shared entities (proposal)

Status: `Proposed`

## Shared properties
- **ID**: stable `Int64`, never reused (see data contract).
- **Name**: display name. Village, houses, workers, and optionally animals are renameable (D-53 proposed). Renames are cosmetic and must stay consistent across map/tables.
- **Type/kind**: element-specific enum (worker kind, building type, farm type).
- **Level/status**: where applicable (building level, worker alive/dead, farm care status).

## Renameable entities (D-53 proposed)
- Village name
- House names
- Worker names
- Animal names (optional)

UI behavior: rename in place by clicking name on map or in tables (no separate map panel).

## Needed data-contract fields (when implemented)
- `villageName` on snapshot/world metadata
- animal entities/names if animals become first-class
- rename operations/events (design TBD)

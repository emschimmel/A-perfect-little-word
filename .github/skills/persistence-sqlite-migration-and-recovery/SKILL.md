---
name: Persistence SQLite Migration and Recovery
description: Use when changing save/load, SQLite schema, migrations, backups, or recovery in Persistence. Preserves local save safety and GameStore/SQLite house style.
---

# Persistence SQLite migration and recovery

## Use for
- `Persistence/Sources/Persistence/**`
- Schema changes, migrations, metadata/indexes, backup/recovery

## Read first
- `AGENTS.md` (save safety, local-only, no destructive actions)
- `roles/03-persistence-developer.md`
- `roles/shared/data-contract.md` (what is being saved/loaded)
- Representative code:
  - `Persistence/Sources/Persistence/GameStore.swift`
  - `Persistence/Sources/Persistence/SQLiteDatabase.swift`
  - `Persistence/Sources/Persistence/GameStoreQueries.swift`
  - `Persistence/Sources/Persistence/StoreModels.swift`

## House style
- Keep persistence local and offline; SQLite3 system library only (no packages).
- Never edit/delete user saves/backups destructively. Copy before risky inspection; preserve previous saves on failure.
- Use transactions for multi-step writes; keep migrations idempotent and forward-compatible.
- Keep `GameStore` as facade; put focused query/index helpers in extensions/files.
- Store schema version/metadata explicitly; validate paths and error clearly.
- Backups/recovery must follow D-150/D-152/D-210-D-216 behavior where applicable.
- Do not put game rules in persistence; it stores/loads state.

## Testing pattern
- Add tests under `Persistence/Tests/` for migration, round-trip, backup/recovery, and failure paths.
- Use temporary directories/files; never touch real user Application Support.
- Verify old DB versions open/migrate as supported.

## Avoid
- Rewriting history of saves in place without backup.
- Committing save files, DB sidecars, or secrets.

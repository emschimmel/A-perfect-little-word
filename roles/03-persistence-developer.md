# 03 — Persistence Developer

**You make the village survive quitting the app.** The draft asks for a SQLite
file so that every launch continues from the same point (line 153).

## Mission

Store every completed day in one SQLite database, restore it on launch, and never
lose or corrupt a save. The UI never reads this database; the simulation never
writes files itself.

## You own / you do not own

| You own | You do not own |
|---------|----------------|
| SQLite file, schema, migrations, indexes | Game rules and formulas |
| Save/load of the full world state | Snapshot shape (agree with sim) |
| RNG seed, IDs, name history | Balance numbers |
| Recovery from a corrupt or old file | Screen layout |

On a small team this role can be merged with role 02, but keep the code in a
separate `Persistence` module.

## Requirements

- Local SQLite file, no server and no cloud.
- Every launch continues exactly where the last **completed day** ended.
- Worker and house names, sexes, skills, budgets, inventories, building levels,
  upgrade progress, construction plans, markets and the event log all survive.
- The RNG seed survives, so a reloaded game continues deterministically.
- Preserve the simulation's gatherable-resource state, worker skills and any
  discovery/knowledge state once those rules are defined (D-62/D-66/D-68).
- Preserve each building's D-72 shared crafting skill-gain counter so that
  upgrades and seeded continuation remain consistent after reload.
- Preserve building occupancy/use state and any empty/in-use counters needed
  for deterministic continuation as D-88's counter details are resolved.
- Preserve mouse, cat and house proximity state and any nighttime food-loss
  state needed to resume deterministically once D-89 timing is defined.
- Preserve the state needed for individual eggs and incubation, coop food
  expiry, house furniture counters, crafted items and active tool effects
  (D-79/D-80/D-83), as their detailed rules are resolved.
- No game time passes while the game is not running (D-82).
- A crash mid-day may lose that partial day, but must never corrupt the save.
- Old saves must be upgradable via explicit schema migrations.
- No double-save of the same day (reopening the app must not advance time).

## File location

```
~/Library/Application Support/AIGame/game.sqlite
~/Library/Application Support/AIGame/backups/game-<day>.sqlite   (last N days)
```

Create the directory on first launch. Use WAL mode and `PRAGMA foreign_keys=ON`.
Keep `-wal`/`-shm` files in the same folder.

### Two machines

The path is per user account and per machine (D-26). The save is **not** synced by
git and must never be committed. To move a save between the front-end Mac and the
designer's Mac:

1. Close the app on both machines.
2. Copy `game.sqlite` (and its `-wal`/`-shm` files, or checkpoint first) while the
   schema versions match.
3. Record the source machine and day in the QA report.

If the target is an older schema, migrate it; never overwrite a save without
keeping a copy.

## Suggested schema

Normalized tables keep the save inspectable with the `sqlite3` CLI and match the
UI tables. Keep derived values (the snapshot) out of the database unless needed
for debugging.

```sql
schema_version(version INTEGER NOT NULL);

game(
  id INTEGER PRIMARY KEY CHECK (id = 1),
  day INTEGER NOT NULL,
  rng_seed INTEGER NOT NULL,
  is_paused INTEGER NOT NULL DEFAULT 0,
  speed REAL NOT NULL DEFAULT 1.0,
  created_at TEXT NOT NULL,
  saved_at TEXT NOT NULL
);

workers(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  sex TEXT NOT NULL CHECK (sex IN ('male','female')),
  kind TEXT NOT NULL CHECK (kind IN ('child','adult')),
  home_id INTEGER REFERENCES houses(id),
  workplace_id INTEGER REFERENCES buildings(id),
  activity TEXT NOT NULL,
  is_alive INTEGER NOT NULL DEFAULT 1,
  died_on INTEGER,
  death_cause TEXT
);

worker_skills(
  worker_id INTEGER NOT NULL REFERENCES workers(id) ON DELETE CASCADE,
  skill TEXT NOT NULL,
  level INTEGER NOT NULL,
  PRIMARY KEY (worker_id, skill)
);

houses(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  level INTEGER NOT NULL,
  household_budget INTEGER NOT NULL CHECK (household_budget >= 0),
  tax_per_day INTEGER NOT NULL DEFAULT 0
);

buildings(
  id INTEGER PRIMARY KEY,
  name TEXT,
  type TEXT NOT NULL,
  level INTEGER NOT NULL,
  upgrade_progress REAL NOT NULL DEFAULT 0,
  upgrade_target_level INTEGER,
  status TEXT NOT NULL,          -- idle, active, upgrading, building
  built_on INTEGER
);

building_workers(
  building_id INTEGER NOT NULL REFERENCES buildings(id) ON DELETE CASCADE,
  worker_id INTEGER NOT NULL REFERENCES workers(id) ON DELETE CASCADE,
  PRIMARY KEY (building_id, worker_id)
);

inventories(                     -- house or building stock
  owner_type TEXT NOT NULL CHECK (owner_type IN ('house','building')),
  owner_id INTEGER NOT NULL,
  resource TEXT NOT NULL,        -- wood, iron, stone, food, luxury...
  amount INTEGER NOT NULL CHECK (amount >= 0),
  PRIMARY KEY (owner_type, owner_id, resource)
);

markets(
  id INTEGER PRIMARY KEY,
  building_id INTEGER NOT NULL REFERENCES buildings(id),
  opened_on INTEGER NOT NULL
);

market_prices(
  market_id INTEGER NOT NULL REFERENCES markets(id) ON DELETE CASCADE,
  item TEXT NOT NULL,
  price INTEGER NOT NULL CHECK (price >= 0),
  PRIMARY KEY (market_id, item)
);

events(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  day INTEGER NOT NULL,
  kind TEXT NOT NULL,
  message TEXT NOT NULL,
  created_at TEXT NOT NULL
);

construction_queue(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  building_type TEXT NOT NULL,
  requested_on INTEGER NOT NULL,
  status TEXT NOT NULL
);
```

Adjust names to match the simulation's model; the contract is the snapshot, not
the table layout. Keep IDs stable for the whole game (`INTEGER PRIMARY KEY`
assigned once, never reused).

## Save and load flow

**Load on launch**

1. Open the file (create it if missing, then start a new world via the engine).
2. Check `schema_version`; migrate forward or refuse with a clear error.
3. Read `game` (day, seed, pause/speed), then all tables in foreign-key order.
4. Hand a fully built `World` to `GameEngine`; hand a snapshot to the UI.
5. Never advance the day during load.

**Save at the end of a day**

1. `advanceDay()` computes the new world in memory.
2. In **one transaction**: update `game`, upsert changed rows, delete removed
   workers/buildings, append events, write the backup.
3. Commit. Only then publish the snapshot to the UI.
4. On quit, normally save the last completed day (no partial day), except for
   the game-over state specified below.
5. Write before the UI updates, so a visible day is always a saved day.

**Game-over exception:** Persist the village state immediately after the last
villager dies, even mid-day, so reopening restores game over and that village
(D-152). Keep the previous save intact and notify the player if saving fails;
simultaneous-event ordering remains a design question.

Use prepared statements and a single serial queue/actor around the connection.

## Migrations

- `schema_version` starts at 1. Every change gets a numbered migration function
  (`v1 → v2`) plus a fixture test that opens an old save.
- Back up the file before migrating.
- If migration fails, keep the original untouched and show an error; never
  silently reset the village.

## Recovery

- On open failure: rename the broken file to `game.corrupt-<timestamp>.sqlite`,
  try the newest backup, and tell the user which file was used.
- Keep the last 3–5 day backups. Never back up more often than once per day.
- Run `PRAGMA integrity_check` at startup (cheap for this size).

## Tests

- Save day 1, reopen, and compare the snapshot field by field.
- Kill the process after 3 days, reopen, and confirm day 3 state.
- Open a v1 fixture save after adding v2 and confirm migration.
- Force a corrupt file and confirm the backup path and a visible error.
- Confirm that repeated open/close does not change the day or duplicate events.
- Confirm an empty/new database produces the exact starting state from the draft.
- Create a save on the front-end Mac, copy it manually to the designer's Mac (same
  schema), and confirm it loads at the same day. Never move it through git.

## Deliverables

- `Persistence` module with open/save/load/migrate.
- Schema SQL checked into the project (not inside the app binary only).
- Migration fixtures and the tests above.
- A note in `Persistence/README.md` on where the save lives and how to inspect it
  with `sqlite3`.

## Definition of done (v1)

- Loading the last completed save restores the identical village and day;
  no time advances while the app was closed (D-82).
- Mid-day crash loses at most the unfinished day, never the save.
- A 30-day save loads in under a second.
- The database can be inspected with `sqlite3` without custom tooling.
- A save created on one Mac loads on the other at the same day and schema.
- QA's persistence tests pass.

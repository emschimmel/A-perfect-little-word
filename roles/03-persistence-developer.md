# 03 — Persistence Developer

**You make the village survive quitting the app.** The draft asks for a SQLite
file so that every launch continues from the same point (line 153).

## Mission

Store each local game independently, restore its saved state, and never lose or
corrupt a save. The UI never reads the database; the simulation never writes
files itself.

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
- Autosave completed days; save the exact current state on normal quit and
  before switching games. On launch reopen the last active game from its latest
  successful save; game over is saved immediately (D-152/D-211/D-214).
- Provide each game's stable identity, creation time, last-played time, current
  day, game-over status and living villager count from its latest successful
  save. Count adults and children, not the queen (D-212/D-217). Save in-progress
  simulation state, game clock, pause/speed, RNG and current events at exact-save
  boundaries (D-211/D-214).
- Preserve gameplay-relevant positions and in-progress movement so an exact
  save resumes without advancing time, repeating movement or changing outcomes.
  Coordinate the representation with simulation; shared travel rules are
  decided in `specs/travel-distances.md` (D-211/D-392).
- Worker and house names, sexes, skills, budgets, inventories, building levels,
  upgrade progress, construction plans, markets and the event log all survive.
- Preserve each house's outstanding housing-tax debt and assessment state so
  exact saves and reloads neither lose debt nor charge twice (D-226–D-238).
  Preserve the day's unpaid-wage tax exemptions and their 00:00 house
  associations so later wage payments and tax collection remain correct
  across a save and reload (D-241/D-248).
- Store complete structured, language-neutral event history with event-time
  names, IDs, game timestamps and facts (D-204/D-209). Retain every event for
  the life of the game; page through it via an agreed engine/controller
  interface rather than giving the UI database access. Commit with the
  corresponding world state on autosave, exact save or game over. Per-Mac UI
  preferences are not part of the game save (D-205/D-211).
- Building appearance is per-game state, not a per-Mac UI preference; changes
  are saved immediately (D-376). See [`specs/building-customization.md`](specs/building-customization.md).
- Preserve the current RNG state, not just the initial seed, so a reloaded
  game continues deterministically.
- Preserve each student's per-skill school-learning remainder and completed
  learning/roll state as needed to resume without duplicate progress (D-259).
- Preserve builder-led project work progress and the material requirements
  fixed at project start, even if assignments or skills later change (D-268).
- Preserve each tool's first-use day and expiry state so unused days, transfers
  and save/reload do not restart its ten-day period (D-278/D-279).
- Preserve product-specific current-day sales, completed-day sales and stock,
  identifiable goods and goods in transit for D-482–D-486. Older unidentified
  goods stay intact and are excluded from product-specific counts; missing
  day records are not reconstructed as zero.
- Preserve the simulation's gatherable-resource state, worker skills and
  discovery/knowledge state (D-62/D-68/D-393).
- Preserve each building's D-72 shared crafting skill-gain counter so that
  upgrades and seeded continuation remain consistent after reload; a building
  at its maximum has no counter to preserve (D-250).
- Preserve building occupancy/use state and empty/in-use counters needed
  for deterministic continuation (D-281–D-289).
- Preserve workplace calendar-day work status and consecutive unused-day
  counts across exact save/reload so collapse is not missed or repeated
  (D-283).
- Preserve the start of continuous house occupancy and workplace consecutive
  worked-day counts for the buildings-table durations (D-289).
- Preserve the start of each house's continuous vacancy so its 48-hour
  collapse deadline resumes correctly after an exact save/reload (D-281).
- Preserve cat ownership or stray status, positions, roaming and rehoming state,
  and mouse positions, food-search state and missed-night counters alongside
  the clock, relevant house stocks and RNG (D-178–D-194/D-197–D-203).
- Preserve the state needed for individual eggs and incubation, coop food
  expiry, house furniture counters, crafted items and active tool effects
  (D-79/D-80/D-83), as their detailed rules are resolved.
- No game time passes while the game is not running (D-82).
- A crash may lose progress after the latest successful save but must never
  corrupt that save or any other game.
- Old saves must be upgradable via explicit schema migrations.
- Reopening a save must not advance time or repeat events. Exact saves can
  occur more than once in the same day (D-211).

## File location

```
~/Library/Application Support/A Perfect Little World/games/<game-id>/game.sqlite
~/Library/Application Support/A Perfect Little World/games/<game-id>/backups/
```

This per-game layout is an implementation proposal; the required isolation and
local storage are D-210–D-212. Create directories on first launch. Use WAL mode
and `PRAGMA foreign_keys=ON`. Keep `-wal`/`-shm` files in the same folder.

### Two machines

The path is per user account and per machine (D-26). The save is **not** synced by
git and must never be committed. To move a save between the front-end Mac and the
designer's Mac:

1. Close the app on both machines.
2. Copy the selected game and its SQLite files (including `-wal`/`-shm` or a
   checkpointed consistent database) while schema versions match. Never
   overwrite an existing game; resolve duplicate game IDs with a new ID.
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
  clock_time TEXT NOT NULL,       -- precise game clock; representation to be agreed
  rng_seed INTEGER NOT NULL,
  is_paused INTEGER NOT NULL DEFAULT 0,
  speed REAL NOT NULL DEFAULT 1.0,
  created_at TEXT NOT NULL,
  saved_at TEXT NOT NULL,
  last_played_at TEXT NOT NULL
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
  name TEXT NOT NULL,            -- player-chosen duplicates allowed (D-219)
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
  clock_minutes INTEGER NOT NULL,
  kind TEXT NOT NULL,
  facts TEXT NOT NULL
);

construction_queue(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  building_type TEXT NOT NULL,
  requested_on INTEGER NOT NULL,
  status TEXT NOT NULL
);
```

`facts` represents versioned structured event facts, including historical names;
it is not a pre-rendered localized message. The schema above is illustrative,
not an implemented migration.

Adjust names to match the simulation's model; the contract is the snapshot, not
the table layout. Keep IDs stable for the whole game (`INTEGER PRIMARY KEY`
assigned once, never reused).

## Save and load flow

**Load on launch**

1. Select the last active or user-selected game; create a separate game only
   after confirmation. Never overwrite another game.
2. Check `schema_version`; migrate forward or refuse with a clear error.
3. Read `game` (day, seed, pause/speed), then all tables in foreign-key order.
4. Hand a fully built `World` to `GameEngine`; hand a snapshot to the UI.
5. Never advance the day during load.

**Save during play**

1. The simulation resolves timed events and maintains the current world and
   clock. It may publish snapshots and events during the day; display does not
   depend on a save or a day-only `advanceDay()` call.
2. At each completed-day boundary, atomically save a consistent world, clock,
   RNG and event history, then manage that game's recovery backups (D-211/D-216).
   Only a successful commit marks the state saved.
3. On normal quit or before switching games, atomically save the exact current
   state, including in-progress work and movement, without advancing time.
   Report a failure and keep the current game available.
4. On game over, save the state immediately as described below. A crash can
   lose progress after the latest successful save, not that save itself.

**Game-over save:** Persist the village state immediately after the last
villager dies, even mid-day, so reopening restores game over and that village
(D-152). Keep the previous save intact and notify the player if saving fails;
simultaneous-event ordering follows D-389/D-397.

Use prepared statements and a single serial queue/actor around the connection.

## Migrations

- `schema_version` starts at 1. Every change gets a numbered migration function
  (`v1 → v2`) plus a fixture test that opens an old save.
- Back up the file before migrating.
- If migration fails, keep the original untouched and show an error; never
  silently reset the village.

## Recovery

- On open failure, preserve the original file and tell the user. Offer the
  selected game's backups; after confirmation restore the chosen backup to a
  new independent game, never overwriting the original (D-216).
- Keep up to five completed-day backups per game and a separate game-over
  backup until that game is explicitly deleted (D-150/D-216).
- Run `PRAGMA integrity_check` at startup (cheap for this size).

## Tests

- Save day 1, reopen, and compare the snapshot field by field.
- Kill the process after 3 days, reopen, and confirm day 3 state.
- Open a v1 fixture save after adding v2 and confirm migration.
- Force a corrupt file and confirm the backup path and a visible error.
- Confirm that repeated open/close does not change the day or duplicate events.
- Save and reload during movement and work; compare clock, state and subsequent
  outcomes against uninterrupted execution, without repeated events (D-211).
- Confirm a new game produces the starting state from the draft as amended by
  the designer's decisions.
- Create a save on the front-end Mac, copy it manually to the designer's Mac (same
  schema), and confirm it loads at the same day. Never move it through git.

## Deliverables

- `Persistence` module with open/save/load/migrate.
- Schema SQL checked into the project (not inside the app binary only).
- Migration fixtures and the tests above.
- A note in `Persistence/README.md` on where the save lives and how to inspect it
  with `sqlite3`.

## Definition of done (v1)

- Loading the latest successful save restores the identical village and game
  clock; no time advances while the app was closed (D-82/D-211).
- A crash loses at most progress since the latest successful save, never the
  save or another game.
- A 30-day save loads in under a second.
- The database can be inspected with `sqlite3` without custom tooling.
- A save created on one Mac loads on the other at the same day and schema.
- QA's persistence tests pass.

# 02 — Simulation Developer

**You own the game itself:** the Swift model, the daily tick, and the autonomous
decisions. The UI shows what you produce; the database stores what you produce.

## Mission

Implement the rules from brief 01 deterministically, with placeholder numbers kept
in one place, and expose a stable snapshot for the UI.

## You own / you do not own

| You own | You do not own |
|---------|----------------|
| `GameCore` (all game logic, no UI imports) | Screen layout, colours, labels |
| Worker autonomy and day-loop order | SQLite schema (agree with persistence) |
| Production, consumption, birth, death, upgrades | Balance numbers (designer) |
| Deterministic RNG and event generation | What the tables look like |
| Unit tests for rules and formulas | Manual playtesting (QA) |

## Inputs

- [`01-game-designer.md`](01-game-designer.md) — the rules and the decision log.
- [`shared/glossary.md`](shared/glossary.md) — vocabulary.
- [`shared/data-contract.md`](shared/data-contract.md) — the output you must
  produce and the API the front-end uses.

## Rules the engine must implement

From [`../first-draft.md`](../first-draft.md); numbers come from brief 01.

1. **Day loop.** Each day resolves tasks, production, consumption, learning,
   construction, births/deaths, and the queen's spending, then plans the next day.
2. **Workers.** Name (fixed), sex (fixed), child/adult, skills, home, workplace,
   current activity. Adults work or study; children study rather than work and
   school-age children may play after school (D-87). A worker who
   studies earns nothing.
3. **Skill learning.** School learning is one level per day (subject to D-11);
   learning is restricted to daylight start through 14:15 (D-87). The relation
   to day-end work-based skill rolls (D-68/D-72) remains open;
   a gatherer who collected a resource gets one 1% roll at day's end to gain a
   level in its corresponding skill (D-68/D-71). The hard skill cap of 40
   prevents any further gain, including through school (D-70/D-73). Crafting
   work has its own daily 1% roll; every five
   actual gains at a building automatically upgrade it, subject to its maximum
   (D-72). Children become adults at level 10 in any skill; adults can work at
   skill level 1 (D-77); multiple skills per worker.
4. **Production.** Gathering offices collect wood/iron/stone; hunting and farms
   produce food; forge, stone masonry and wood worker turn raw resources into
   goods and consume inputs; per-worker farm and crafting yields use D-76.
5. **Income.** Workers sell goods on markets and buy food; children cannot buy
   at markets (D-87). Only teachers and builders receive a fixed payment, of
   15 food per worker per day; D-139/D-140 specify the provider at each
   strictness level. Other income and payment mechanics remain open. The
   house pools money into a household budget; the queen has no spending limit
   (D-91).
6. **Housing.** Capacity 2 → 6, tax, household inventory, budget; no house for
   2 days → death; no money *and* no food for 2 days → death.
7. **Population.** 4 starters with the listed skills and budgets; a male and a
   female in one house can have a child if capacity and budget allow; the child
   chooses a skill autonomously; once qualified it becomes an adult and may move.
8. **Queen.** Cannot die, never works, needs food and wants to spend heavily
   regardless of her needs, without a spending limit (D-91). She buys only at
   markets after interested workers and is likely to buy remaining goods at day
   end (D-86).
9. **Buildings.** Start set from lines 96–104; automatic construction when
   resources allow; upgrades by builders (1–15 days, progress lost after 2 idle
   days). A worker may continue the same building work on consecutive days but
   is not required to (D-85); gathering/crafting/farm worker slots 1 → 5 (D-78).
   A house is empty when nobody is assigned to live there; other buildings are
   empty when nobody works there that day. Evaluate daily and on the specified
   birth, work-start and end-of-day departure events (D-88). Existing collapse
   exceptions apply; exact day-counter timing remains open. New buildings appear
   automatically.
10. **Time.** One task per worker per day; one day = 5 real minutes (the clock is
    driven outside the engine, but the engine only knows "days").

If a rule is missing, do not invent it silently: add a `TODO(design)` in code and
report it to the designer for brief 01.

## Proposed day order

The order changes outcomes, so the designer must confirm it. Births occur at
the start of the day (D-88), and the queen's market purchases must come after
worker purchases (D-86); exact day-end timing and its relationship to the
no-night-trading proposal remain open. The remaining order is suggested:

1. **Worker market:** eligible worker purchases settle before queen purchases.
2. **Production:** assigned workers produce; crafting consumes inputs.
3. **Wages & sales:** workers are paid; goods are sold. Queen purchases of
   remaining market stock occur at day end, in an otherwise undecided order.
4. **Consumption:** workers and the queen eat; budgets and food are reduced.
5. **Learning:** students advance one skill level.
6. **Construction:** builders contribute; completed upgrades/builds apply;
   abandoned progress is dropped.
7. **Lifecycle:** starvation/homeless deaths, orphan handling, inheritance.
8. **Collapse & build:** unused buildings are removed; affordable new buildings
   start.
9. **Planning:** every living worker picks tomorrow's activity.
10. **Snapshot & events:** freeze an immutable `WorldSnapshot` and append events.

Document the final order in code and in a short "day order" section of this brief.

## Autonomy

Version 1 is autonomous; optional renaming and queen strictness are player
settings (D-54/D-58). Strictness defaults to friendly; intervention tiers and
unresolved interactions are recorded in D-90. The AI *is* the gameplay. The following priority list is
an implementation proposal only, not a decided rule (D-25):

1. Children: continue school until they reach level 10 in any skill (D-77).
2. Students: finish the current skill level.
3. Workers with a valid assignment: work.
4. Otherwise, in order: eat/buy food if the household is short, upgrade a
   building if the designer's build queue says so, gather/process, study, idle.
5. A worker whose household has no money and no food should prioritize earning.

The designer owes a priority list (D-25, informed by D-08); keep it in a small, editable
`AutonomyPolicy` type so balance changes do not touch the day loop.

## Architecture

```
GameCore (Swift package)
├── Model/          World, Worker, House, Building, Queen, Market, Event
├── Rules/          Balance (one place for numbers), formulas
├── Engine/         GameEngine, day loop, AutonomyPolicy, RNG
├── Snapshot/       mapping model → WorldSnapshot (see data contract)
└── Tests/          unit tests + 30-day soak test
```

- **No SwiftUI or SQLite imports in `GameCore`.** It must be testable from the
  command line.
- **Pure and deterministic:** same state + same seed ⇒ same next state. Persist
  the seed (brief 03). Iterate arrays in a stable order; never rely on dictionary
  ordering.
- **Value snapshots:** the engine produces an immutable `WorldSnapshot`; the UI
  never mutates it.
- **Events:** birth, death (with cause), skill learned, upgrade started/completed/
  cancelled, building built/collapsed, market opened, starvation warning, queen
  purchase. Cap the in-memory log (e.g. 500) and expose the newest first.
- **Configuration:** all numbers in `Balance.swift`, loaded from the designer's
  tables. No magic numbers in the logic.

## Engine API (draft)

```swift
public final class GameEngine {
    public init(world: World, rngSeed: UInt64, balance: Balance)

    /// Advance exactly one in-game day. Returns the new snapshot.
    public func advanceDay() throws -> WorldSnapshot

    public var snapshot: WorldSnapshot { get }
    public var world: World { get }   // for the persistence layer only
}
```

Time, pause and speed live in the app layer (brief 04), not in the day rules:
one day is simply one call to `advanceDay()`.

## Edge cases to handle

- A worker assigned to a building that was just deleted or collapsed.
- A house that becomes empty; a house that loses all adults with children inside.
- The last worker dies; the queen is alone and cannot die.
- A builder starts an upgrade and no builder returns for 2+ days.
- A birth when the house has no spare resident slot or household budget/food is insufficient (D-34, D-46).
- Two events on the same day (birth + starvation) — ordering must be defined.
- Market exists but nobody sells food; queen has money but the village starves.
- Skill level at the cap; attempts to study a maxed skill.
- Integer overflow / negative inventories; clamp and log.
- Saving mid-day is not allowed: only completed days are consistent.

## Tests

- Unit test every formula in `Rules/` (production, consumption, learning, upgrade
  progress, prices).
- Test each lifecycle rule from the draft (threshold, death timer, birth,
  collapse, inheritance).
- Run 30 in-game days headless from the starting state; assert: no crash, no
  negative resources, population and money within sane bounds, snapshot encodes
  to JSON.
- A second run with the same seed must produce identical snapshots.

## Deliverables

- `GameCore` package with tests, buildable without Xcode UI.
- A documented day order and autonomy policy.
- Event log and snapshot that satisfy the data contract.
- A short `GameCore/README.md` with how to run the tests.

## Definition of done (v1)

- All rules marked v1 in brief 01 are implemented, or explicitly `TODO(design)`.
- 30-day soak test passes twice with the same seed.
- UI runs from the snapshot alone; no hidden coupling.
- QA's scenario tests pass; the designer accepts the behaviour.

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
- [`specs/travel-distances.md`](specs/travel-distances.md) — shared movement
  constraints and unresolved reachability rules.
- [`shared/glossary.md`](shared/glossary.md) — vocabulary.
- [`shared/data-contract.md`](shared/data-contract.md) — the output you must
  produce and the API the front-end uses.

## Rules the engine must implement

From [`../first-draft.md`](../first-draft.md); numbers come from brief 01.

1. **Simulation clock.** Resolve timed tasks, production, meals, learning,
   construction, births/deaths and spending throughout the in-game day.
   The remaining event order and planning details must not be guessed.
2. **Workers.** Name (randomly generated and optionally renameable), sex (fixed),
   child/adult, skills, home, workplace, current activity (D-58/D-218/D-224).
   Adults work or study; children study rather than work and
   school-age children may play after school (D-87). A worker who
   studies earns nothing.
3. **Skill learning.** The base school rate is one level per day; D-259
   specifies teacher/school modifiers and per-skill progress. Learning is
   restricted to daylight start through 14:15 (D-87). Students
   learn one skill per day and do not work after school that day; errands such
   as market or chicken-coop visits are exceptions (D-257);
   a gatherer who collected a resource gets one 1% roll at day's end to gain a
   level in its corresponding skill (D-68/D-71). The hard skill cap of 40
   prevents any further gain, including through school (D-70/D-73). Crafting
   work has its own daily 1% roll; every five
   actual gains at a building automatically upgrade it, subject to its maximum
   (D-72). Children become adults at level 10 in any skill; adults can work at
   skill level 1 (D-77); multiple skills per worker.
4. **Production.** Gathering offices collect wood/iron/stone; hunting and farms
   produce food; forge, stone masonry and wood worker turn raw resources into
   goods and consume inputs; per-worker farm and crafting yields use D-76
   with the main-building production bonus in D-342.
5. **Income.** Workers sell goods on markets and buy food; children cannot buy
   at markets (D-87). Only teachers and builders receive a fixed payment, of
   15 food per worker per day; D-139/D-140 specify the provider at each
   strictness level. No additional coin wages; sales go to the seller's
   household and chest finds to the finder's household, subject to debt rules
   (D-295/D-296). Market and food-payment details remain open. The house
   pools money into a household budget; the queen has no spending limit (D-91).
6. **Housing.** Capacity 2 → 6, tax, household inventory, budget; no house for
   2 days → death; four consecutive missed meals → death regardless of money
   (D-165).
7. **Population.** 4 starters with the listed skills and budgets; a male and a
   female in one house can have a child if capacity and one-day food eligibility
   allow, without a separate money minimum (D-327); the child
   chooses a skill autonomously; once qualified it becomes an adult and may move.
8. **Queen.** Cannot die, never works, needs food and wants to spend heavily
   regardless of her needs, without a spending limit (D-91). She buys only at
   markets after interested workers and is likely to buy remaining goods at day
   end (D-86).
9. **Buildings.** Start set from lines 96–104; automatic construction when
   resources allow; builder-led projects use 1–15 base workdays, not a limit
   on elapsed calendar time (D-311). Two idle days lose progress and paid
   materials (D-322). A worker may continue the same building work on consecutive days but
   is not required to (D-85); gathering/crafting/farm worker slots 1 → 5 (D-78).
   A house is empty when nobody is assigned to live there; workplaces are
   unused when nobody works there that day. Evaluate the specified D-88
   events; house vacancy and workplace counters, collapse timing and
   exceptions are specified in D-281–D-289. Building-specific work eligibility
   remains open. New buildings appear automatically.
10. **Time.** Choose work once per day, with existing school and errand
    exceptions (D-307). One in-game day takes 5 real minutes at 1×; the
    simulation tracks the in-game clock, timed events and in-progress movement
    (D-211/D-215). Pause and speed must not change simulated outcomes.

If a rule is missing, do not invent it silently: add a `TODO(design)` in code and
report it to the designer for brief 01.

## Timed events and ordering

Implement the decided ordering without assuming a complete global day order:
breakfast begins at 06:00, school runs 07:00–14:15, and dinner begins at
18:00 (D-87/D-164/D-293). Apply normal school progress before the 14:15
pencil roll (D-259/D-290); food wages and qualifying food deliveries at
18:00 precede dinner (D-172/D-175/D-177/D-306). Workers have purchase priority
over the queen (D-86). Specific mouse, collapse and tax ordering is in the
relevant specs. Birth timing and unrelated simultaneous-event ordering remain
open; D-88's reevaluation events do not establish birth timing.

Emit events as they occur and support mid-day snapshots and game over
(D-204–D-209/D-211). Document the final resolved ordering in code and here
once remaining decisions are made.

## Autonomy

Version 1 is autonomous; optional renaming and queen strictness are player
settings (D-54/D-58). Strictness defaults to friendly; intervention tiers and
unresolved interactions are recorded in D-90. Prioritize survival first,
then household support, then village needs such as education (D-336).
Queen intervention follows the relevant strictness rules; exact triggers,
conflicts, tie-breaking and assignment algorithm remain open. Work is chosen
once per day (D-307). Keep the eventual policy separate from the event loop;
do not invent missing choices.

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
  never mutates it. Expose a complete state at any clock time for exact saves,
  including in-progress work, movement, counters and RNG (D-211).
- **Travel:** the engine owns gameplay-relevant positions and movement. Shared
  speed, route calculation and reachability remain open; see
  `specs/travel-distances.md`. Coordinate a versioned contract revision for
  the display data instead of letting the UI determine movement.
- **Events:** emit the structured, language-neutral records in
  `specs/events-log.md` as actions occur (D-204–D-209). Retain complete game
  history, expose it newest first via a paged interface, and deliver new
  events live without requiring the UI to query persistence. Coordinate a
  versioned contract change; v2's latest-200 snapshot is insufficient.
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

The app controls pause and speed; the simulation must retain precise game-clock
and in-progress state, resolve timed events and support exact saves (D-211/D-215).
The illustrative day-only API above is insufficient and must be revised before
implementation; the UI still must not call engine advancement directly.

## Edge cases to handle

- A worker assigned to a building that was just deleted or collapsed.
- A house that becomes empty; a house that loses all adults with children inside.
- The last worker dies; the queen is alone and cannot die.
- A builder starts an upgrade and no builder returns for 2+ days.
- A birth when the house has no spare resident slot or lacks one day's food
  for residents including the child (D-34/D-46/D-327).
- Two events on the same day (birth + starvation) — ordering must be defined.
- Market exists but nobody sells food; queen has money but the village starves.
- Skill level at the cap; attempts to study a maxed skill.
- Integer overflow / negative inventories; clamp and log.
- Exact mid-day save and restore: preserve ongoing tasks, clock, counters, RNG
  and event ordering without advancing or replaying the simulation (D-211).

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

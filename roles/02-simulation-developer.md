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
  constraints and reachability rules (D-392).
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
   Adults work or study, with the after-school exceptions below; children study rather than work and
   school-age children may play after school (D-87). A worker who
   studies earns nothing.
3. **Skill learning.** The base school rate is one level per day; D-259
   specifies teacher/school modifiers and per-skill progress. Learning is
   restricted to daylight start through 14:15 (D-87). Students
   learn one skill per day; eligible adults may work in a restaurant or gather
   needed resources after school (D-724/D-792). Errands such as market or
   chicken-coop visits are also possible (D-257);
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
   with the main-building production bonus in D-342 and the farm base in D-776.
5. **Income.** Workers sell goods on markets and buy food; children cannot buy
   at markets (D-87). Only teachers and builders receive a fixed payment, of
   15 food per worker per day; D-139/D-140 specify the provider at each
   strictness level. No additional coin wages; sales go to the seller's
   household and chest finds to the finder's household, subject to debt rules
   (D-295/D-296). The house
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
   exceptions are specified in D-281–D-289. Building-specific work eligibility follows D-283/D-398. New buildings appear automatically.
10. **Time.** Choose work once per day, with the school, restaurant, gathering
    and errand exceptions (D-307/D-724/D-792). One in-game day takes 15 real minutes at 1× (D-774); the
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
relevant specs. Birth timing and simultaneous-event order follow D-397/D-389.

Emit events as they occur and support mid-day snapshots and game over
(D-204–D-209/D-211). Document the final resolved ordering in code and here
once remaining decisions are made.

## Autonomy

Version 1 is autonomous; optional renaming and queen strictness are player
settings (D-54/D-58). Strictness defaults to friendly; intervention tiers and
interactions are recorded in D-90/D-389/D-398. Prioritize survival first,
then household support, then village needs such as education (D-336).
Queen intervention follows the relevant strictness rules; triggers, conflicts and tie-breaking follow D-387/D-398. Work is chosen
once per day (D-307). Keep the eventual policy separate from the event loop;
do not invent missing choices.

## Architecture

Fair souvenir pricing (D-885–D-891) is saved alongside the fair wallet.
`GameEngine.fairSouvenirPrices` reads the three prices and
`setFairSouvenirPrice(_:for:)` validates and changes one immediately. The
initial price loads from `game-config.yml`; old saves without prices receive
that initial value without resetting the wallet. Snapshot v83 projects the
prices; the UI is connected, but LAN commands are not.
The fair calendar also creates persistent per-edition attraction and food-stall
count storage. Snapshot v86 projects counts and local Walk ride starts are
connected. Internal resident-arrival and souvenir-purchase
settlement records household payments, mood expiry, child escort and next-day
bonus eligibility. Solo household visits travel through the north gate before
or after dinner, settle admission and independently select souvenirs; LAN startup
waits until active groups return. Two replacement attendants serve free portions,
earn per-portion wages, and receive the queen's shortfall; actual portions before
or at dinner satisfy that obligation once. Snapshot v89 projects their stalls,
staffing and counts, including known zero sales. A solo Walk visitor can request
a portion at a counter; the transaction is persisted before confirmation.
Under D-920 solo resident groups can approach, wait for and start a timed ride;
starts are counted per rider and saved with the group journey. Snapshot v90
projects the active ride for the map. A resident ride cannot start during Walk,
and Walk cannot start a ride occupied by residents.
Under D-921 an available resident with restaurant experience can work a solo
fair stall after dinner without interrupting restaurant plans or child safety.
The resident travels, enters free and receives wages through their household;
the replacement works before arrival and after departure. Snapshot v91
distinguishes the resident from the separately paid replacement.
Restaurant-worker assignment and resident rides remain open. Snapshot v88 projects the
latest eligible carried souvenir; child
school learning and ordinary gathering, crafting, farming, construction and
teaching use the recorded next-day bonuses. Divine gathering, farming,
construction and crafting accumulate the work bonus per worked minute and
preserve fractional credit across saves and day boundaries. Extra wooden
products consume available nails; the bonus cannot produce them without nails.

```
GameCore (Swift package)
├── Simulation/     World, engine, day loop, RNG, snapshots, shared tools
├── Population/     Residents, households, animals and immigration
├── Buildings/      Construction, names, progress, capacity and starter layout
├── Economy/        Markets, settlements, queen and household finance
├── Work/           Autonomous selection, resident instructions and work rules
├── Farms/          Farm production, items and settlement
├── Visitors/       Visitor actions, gathering, crafting and orders
└── Tests/          Matching domain folders, including the 30-day soak test
```

- Keep tests under `Tests/GameCoreTests/<domain>/` matching their production
  area under `Sources/GameCore/<domain>/`. These are organizational folders
  inside the existing SwiftPM targets, not separate modules or packages.
- **No SwiftUI or SQLite imports in `GameCore`.** It must be testable from the
  command line.
- **Pure and deterministic:** same state + same seed ⇒ same next state. Persist
  the seed (brief 03). Iterate arrays in a stable order; never rely on dictionary
  ordering.
- **Value snapshots:** the engine produces an immutable `WorldSnapshot`; the UI
  never mutates it. Expose a complete state at any clock time for exact saves,
  including in-progress work, movement, counters and RNG (D-211).
- **Travel:** the engine owns gameplay-relevant positions and movement. Speed,
  routes and reachability are decided in D-392 (`specs/travel-distances.md`);
  display data is in the current contract (`GridPoint`, routes and progress).
- **Events:** emit the structured, language-neutral records in
  `specs/events-log.md` as actions occur (D-204–D-209). Retain complete game
  history, expose it newest first via a paged interface, and deliver new
  events live without requiring the UI to query persistence. Coordinate a
  current contract; the historical v2 latest-200 snapshot was insufficient.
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

- `GameCore` package with tests, buildable with the Command Line Tools.
- A documented day order and autonomy policy.
- Event log and snapshot that satisfy the data contract.
- A short `GameCore/README.md` with how to run the tests.

## Definition of done (v1)

- All rules marked v1 in brief 01 are implemented, or explicitly `TODO(design)`.
- 30-day soak test passes twice with the same seed.
- UI runs from the snapshot alone; no hidden coupling.
- QA's scenario tests pass; the designer accepts the behaviour.

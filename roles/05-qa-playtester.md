# 05 — QA / Playtester

**You are the player's lawyer.** You check that the game actually does what the
draft says, that it survives quitting, and that a month of simulation does not
collapse into nonsense.

## Mission

Turn the written rules into repeatable tests, run them on real saves, and report
bugs that another role can fix without guessing.

## You own / you do not own

| You own | You do not own |
|---------|----------------|
| Test scenarios and their expected results | Fixing code |
| Bug reports with reproduction steps | Deciding game rules |
| Long-run / soak testing | Balance changes |
| Save-file and restart checks | UI layout decisions |
| The "is it watchable?" judgement | Releasing the version (designer does) |

## Sources of truth

- [`../first-draft.md`](../first-draft.md) for rules.
- [`01-game-designer.md`](01-game-designer.md) for decisions and numbers. If a
  test's expectation is still `❓`, mark it **blocked**, not failed.
- [`shared/glossary.md`](shared/glossary.md) for vocabulary.

## How to test

1. **Fresh start** — delete or rename the save file, launch, verify day 1.
2. **Continued save** — quit, relaunch, compare every table.
3. **Fast time** — use the 60× speed control to reach day 10/30 quickly, but
   re-check critical events at 1×.
4. **Inspect the save** — `sqlite3 game.sqlite` for IDs, counts, negative values;
   never edit a save you intend to report on (copy it first).
5. **Two runs** — every scenario must pass on a fresh save *and* on a continued
   save, because load/save bugs hide on day 1.
6. **Two Macs** — run the cross-Mac check (T-23) near release: build on both, and
   move one save manually (with the app closed). Saves are per machine and never
   travel through git; note the source Mac in the report.

## Core test scenarios

Statuses: ⬜ not run · ✅ pass · ❌ fail · ⚠️ blocked by a design decision.

| ID | Scenario | Expected result | Status |
|----|----------|-----------------|--------|
| T-01 | Fresh start | Day 1; 4 adults (2 male, 2 female); 2 houses; main building; 4 gatherer/hunting offices; all level 1; every adult has a home and a workplace | ⬜ |
| T-02 | Starting skills and money | Gathering starters at level 10, all starters building 5; each has the starting budget from the decision log | ⬜ |
| T-03 | One task per day | A worker performs exactly one activity per day; changing activity happens only at a day boundary | ⬜ |
| T-04 | Learning | Student earns nothing; learning rate awaits D-11. A child becomes an adult at level 10 in any skill; adults can work at level 1 (D-77) | ⚠️ |
| T-05 | Skill display | Every worker's skills are visible and match the save | ⬜ |
| T-06 | Birth | Only a male + female in one house, only with a spare resident slot and enough household budget/food to support the child (D-34, D-39, D-46); sex is random and never changes; child can only study; mother cannot work the birth day | ⬜ |
| T-07 | Child becomes adult | A child becomes an adult upon reaching level 10 in any skill, including building efficiency; level 9 does not suffice. An adult can work at level 1 (D-77) | ⬜ |
| T-08 | Starvation | Household with 0 money and no food for 2 days loses a worker; left warning in events | ⬜ |
| T-09 | Homelessness | Worker without a house for 2 days dies | ⬜ |
| T-10 | Upgrade progress | Two idle days lose progress; a completed upgrade raises level and slots. Builder's one-day-in-a-row rule remains open (D-12) | ⚠️ |
| T-11 | Worker slots | Gathering/crafting buildings and farms: 1–5 → 1, 6–10 → 2, 11–15 → 3, 16–19 → 4, level 20 → 5; test every boundary and never exceed capacity (D-78) | ⬜ |
| T-12 | Collapse | Unused building collapses after 2 days (market yes; school never; main never; house only when no workers live in it for 2 days, D-31/D-36); workers/inventory handled sanely | ⬜ |
| T-13 | Queen | Never dies, never works, eats 20 food/day, starts with 100 food, spends within main-building budget only, is the currency source (D-43, D-44) | ⬜ |
| T-14 | First market | Market appears once resources allow; trading happens only after it exists | ⬜ |
| T-15 | Money | No negative budgets or wallets; queen spending and worker income balance as designed; no runaway inflation over 30 days | ⬜ |
| T-16 | Persistence | Quit/relaunch restores the last completed day without duplicate events; no offline time is the current assumption, pending D-23 | ⬜ |
| T-17 | Mid-day crash | Kill the app during a day; on relaunch the last completed day is intact | ⬜ |
| T-18 | Time | One day = 5 real minutes at 1×; pause stops progress; speed changes do not change outcomes | ⬜ |
| T-19 | UI columns | Workers, houses, buildings and main building show every column required by lines 125–150 | ⬜ |
| T-20 | Readability | A new viewer can answer "who is doing what?" and "is anyone starving?" without help | ⬜ |
| T-21 | Soak 30 days | No crash, no negative resources, population/economy plausible, UI responsive at 1× and 60× | ⬜ |
| T-22 | Last worker dies | Defined game-over/recovery behaviour from D-18 is what actually happens | ⬜ |
| T-23 | Cross-Mac | The app builds and starts on both Macs (macOS 14+); a save copied manually between them loads at the same day; no save or build output is in git | ⬜ |
| T-24 | Coop capacity and animals | At most 15 animals per coop including chicks and rooster; at most one rooster; map distinguishes hen, chick and rooster, with each chick near its own mother even after renaming (D-55) | ⬜ |
| T-25 | Egg production | Test seeded 33% per hen/day; no eggs from rooster; show laid-today count and uncollected stock per coop (D-55) | ⬜ |
| T-26 | Egg collection | Eligible villagers choose autonomously; no manual pickup, payment, queen pickup or overdraw; each egg adds 5 food to collector's house (D-55). Exact eligibility/timing is blocked by `chickens.md` | ⚠️ |
| T-27 | Broodiness | After 2 days without collection hens stop laying for 7 days; timing, empty stock and re-entry cases are blocked by `chickens.md` (D-55) | ⚠️ |
| T-28 | Animal UI and night | House cats header matches its cells; new cat has a random editable name; coop table has no detail block; night light is visible in actual house windows (D-48/D-55/D-56) | ⬜ |
| T-29 | Chicken persistence | Save/reload preserves coop and animal identities, mother relation, egg stock and counters, and seeded continuation (D-55) | ⬜ |
| T-30 | Generated names | Every generated name is random; creation never requires a rename. Optional renames appear consistently across views and survive reload; identical seeds reproduce generated names (D-58) | ⬜ |
| T-31 | House and coop tables | House columns match the requested order; residents/cats are vertical; sort level descending. Coop columns match `specs/chickens.md`, names/counts are vertical, and remaining capacity includes rooster, hens and chicks. Incubating count stays unknown until D-57 is resolved | ⬜ |
| T-32 | Foraging and map people | At 15 animals, each full coop shows five groups of three near houses; chicks stay near their mothers and animals are inside at night. No anonymous people appear on the map (D-55/D-59) | ⬜ |
| T-33 | Mice and cats | Seeded daily draw uses 2%; uncaught mice persist and accumulate, including with no cats; a nearby nearest cat pounces and removes only the caught mouse. Test day/night, pause, speed and save/reload (D-60); detection distance and tie-breaking remain open | ⬜ |
| T-34 | Mockup animal controls | Add and remove cats, hens, chicks and the optional rooster; no rooster can be added when one exists or the coop is full. Removing a mother leaves her chicks without a mother and never reassigns them; adding a chick requires a hen. Verify capacity and map update without recreating removed animals | ⬜ |
| T-35 | Mockup buttons and tab links | Clickable tab-panel fields appear and work as keyboard-accessible buttons; selected tab is reflected in the URL and restored by reload, direct link and back/forward. Reload does not persist mock data edits | ⬜ |
| T-36 | Gatherable map objects | Start with four per kind; show two collected per working gatherer and one replenished next day, while unused kinds gain seeded random 0–4. At 0 or 1 available, select another activity instead of partial gathering. Test multiple days, pause/speed, competing workers, household/strictness effects and zoom. Competition and activity choice are blocked by D-63; 20 units per two objects applies to D-40 gatherers | ⚠️ |
| T-37 | Mockup coop removal | Cancel leaves the coop, animals and eggs intact; confirm removes them from the table and map without changing other coops. Removing the last coop hides it on the map; adding one restores it | ⬜ |
| T-38 | Name length | Generated and edited names across all entity types contain at most 20 grapheme clusters (D-64). Accept 20, reject 21 with feedback and preserve the original; count composed characters as one | ⬜ |
| T-39 | Map extent and discovery | Zoom out to reveal surrounding terrain and generated resources beyond the village; pan and zoom without changing resource state. Resources outside sight remain present and cannot be gathered until discovered by walking (D-65). Discovery scenarios are blocked by D-66 | ⚠️ |
| T-40 | Gathering skill and sight | Higher relevant skill gives greater sight distance and therefore greater opportunity to find resources while exploring (D-67); exact thresholds and probabilities are blocked by D-66 | ⚠️ |
| T-41 | Gathering skill growth | At day end, perform one seeded 1% roll for the corresponding skill per gatherer who actually collected a resource; success adds one level, failure adds none, and no collection means no roll (D-68/D-71). At level 40 a success has no effect. Verify deterministic save/reload (D-70/D-73) | ⬜ |
| T-42 | Resource object cap | Each kind is capped at 50 world objects, including undiscovered objects. Verify replenishment at 49 and 50, truncated random growth, independent caps per kind, space freed by collection, and unlimited stored resource units (D-47/D-69) | ⬜ |
| T-43 | Crafting skill and building growth | Each crafting worker gets one seeded 1% skill roll after a worked day; failed rolls and capped skills do not count. Five actual gains across workers at one building upgrade it once without extra time/resources and reset its counter; other buildings are independent. Verify level maximum, simultaneous gains and counter/RNG save/reload. Work without input, builder attribution, ongoing upgrades and counter behavior at a building cap await D-72 details | ⚠️ |
| T-44 | Skill maximum | For all 11 skills and each learning route, allow level 39 to reach 40 but never exceed 40. A successful roll at 40 changes nothing and does not count towards a crafting building upgrade (D-70/D-72/D-73) | ⬜ |
| T-45 | Hunting yield | Each collected wild animal gives exactly 20 food to the hunter's household; two animals give 40, independently of farm production (D-74) | ⬜ |
| T-46 | Farm yield and broodiness | Per farmer: skill 1/building 1 → 10 food; skill 40/building 20 → 120. Verify the D-76 exponential formula and per-worker rounding at all 40×20 combinations and sum different workers. Chicken farms do not become broody under the standalone coop rule (D-55/D-75); farm care remains open | ⚠️ |
| T-47 | Crafting yield | Per worker, 10 input produces 10 at skill/building 1 and 50 at skill 40/building 20. Check all 40×20 combinations against D-76, round each worker before summing and produce nothing without enough input. Input competition remains open | ⚠️ |

## Balance probes (design feedback, not pass/fail)

Watch and report, with day numbers:

- Does anyone ever reach level 10 in a skill before dying of hunger?
- Is the first market built before or after the first death?
- Does the queen's spending visibly move the economy?
- Does population grow, stall, or collapse by day 30/90?
- Are houses filling up or standing empty?
- Is the 5-minute day too slow to watch? (Report; the designer decides.)

## Bug report template

```
Title:        Short, specific ("Birth occurs in a full house")
Day:          12
Fresh/continued save, speed:
Steps:        1. … 2. … 3. …
Expected:     What the draft/decision log says, with section or decision ID
Actual:       What happened
Evidence:     Screenshot, event log lines, sqlite3 query output
Save:         Copy of the sqlite file, if reproducible
Severity:     blocker / major / minor / cosmetic
Owner guess:  sim / persistence / front-end / design
```

## Definition of done (v1)

- Every `v1` rule in brief 01 maps to at least one test.
- Fresh and continued runs pass all non-blocked tests.
- The 30-day soak passes at least twice, including one run where the app is
  quit/relaunched at least three times.
- Open bugs are triaged by severity, with a copy of the save attached.
- The designer has accepted the run and the UI checklist.
- T-23 passes: both Macs build and see the same village from a copied save.

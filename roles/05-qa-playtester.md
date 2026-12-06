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
| T-01 | Fresh start | Day 1; 4 adults (2 male, 2 female); 2 houses, each with one male and one female starter (D-141); distribute the starters and professions randomly subject to that constraint (D-145), reproducibly for the same seed. Main building, school and 4 gatherer/hunting offices are level 1; no market or farm (draft) | ⬜ |
| T-02 | Starting skills and money | Wood, iron, stone gathering and hunting starters have their respective skill at level 10; all four have building 5. Each receives the same starting amount, pooled into the household budget (D-146); the amount remains open (D-06) | ⚠️ |
| T-03 | Daily activities | A chosen work/study task lasts a day; market buying costs no time (D-33), and eligible children may play after school (D-87). Exact clock/task transitions remain open | ⚠️ |
| T-04 | Learning | Student earns nothing; learning rate awaits D-11. A child becomes an adult at level 10 in any skill; adults can work at level 1 (D-77) | ⚠️ |
| T-05 | Skill display | Every worker's skills are visible and match the save | ⬜ |
| T-06 | Birth | Normal birth prerequisites include a male and female, spare resident slot and sufficient household money/food; sex is random and fixed, the child studies rather than works and may play when eligible (D-87), and the mother cannot work on the birth day. Extreme strictness permits the queen to force a child even when the woman is the only adult; its interaction with the prerequisites remains open (D-34/D-39/D-90) | ⚠️ |
| T-07 | Child becomes adult | A child becomes an adult upon reaching level 10 in any skill, including building efficiency; level 9 does not suffice. An adult can work at level 1 (D-77) | ⬜ |
| T-08 | Starvation | Household with 0 money and no food for 2 days loses a worker; left warning in events | ⬜ |
| T-09 | Homelessness | Worker without a house for 2 days dies | ⬜ |
| T-10 | Upgrade progress | A builder may work on the same construction or upgrade on consecutive days but need not do so (D-85); two idle days lose upgrade progress. A completed upgrade raises level and slots; contribution and duration remain open (D-12) | ⚠️ |
| T-11 | Worker slots | Gathering/crafting buildings and farms: 1–5 → 1, 6–10 → 2, 11–15 → 3, 16–19 → 4, level 20 → 5; test every boundary and never exceed capacity (D-78) | ⬜ |
| T-12 | Collapse | Unused building collapses after 2 days (market yes; school never; main never; house only when no workers live in it for 2 days, D-31/D-36); workers/inventory handled sanely | ⬜ |
| T-13 | Queen | Never dies, never works, eats 20 food/day, starts with 100 food, has unlimited money and no spending limit, and injects currency alongside chest finds (D-43/D-44/D-84/D-91) | ⬜ |
| T-14 | First market | Market appears once resources allow; trading happens only after it exists | ⬜ |
| T-15 | Money | No negative budgets or wallets; queen spending and worker income balance as designed; no runaway inflation over 30 days | ⬜ |
| T-16 | Persistence | Normally quit/relaunch restores the last completed day without duplicate events; no game time passes while closed (D-82). Game-over restoration is covered by T-22 | ⬜ |
| T-17 | Mid-day crash | Kill the app during a normal day; on relaunch the last completed day is intact. Game-over restoration is covered by T-22 | ⬜ |
| T-18 | Time | One day = 5 real minutes at 1×; pause stops progress; speed changes do not change outcomes | ⬜ |
| T-19 | UI columns | Workers, houses, buildings and main building show every column required by lines 125–150 | ⬜ |
| T-20 | Readability | A new viewer can answer "who is doing what?" and "is anyone starving?" without help | ⬜ |
| T-21 | Soak 30 days | No crash, no negative resources, population/economy plausible, UI responsive at 1× and 60× | ⬜ |
| T-22 | Last villager dies | Show game over immediately when no adults or children remain alive, while the queen remains alive (D-148/D-151). Do not end merely because the last adult dies if a child is alive. Offer a new game or viewing the village (D-149). Starting over requires confirmation and a local backup (D-150); after a mid-day game over, reopening restores game over and the post-death village (D-152). Simultaneous-event ordering and backup retention/restoration remain open | ⚠️ |
| T-23 | Cross-Mac | The app builds and starts on both Macs (macOS 14+); a save copied manually between them loads at the same day; no save or build output is in git | ⬜ |
| T-24 | Coop capacity and animals | At most 15 animals per coop including chicks and rooster; at most one rooster; map distinguishes hen, chick and rooster, with each chick near its own mother even after renaming (D-55) | ⬜ |
| T-25 | Egg production | Test seeded 33% per hen/day; no eggs from rooster; show laid-today count and uncollected stock per coop (D-55) | ⬜ |
| T-26 | Egg collection | Workers collect autonomously at the end of their working day; no manual pickup, payment, queen pickup or overdraw; each egg adds 5 food to collector's house (D-55/D-83). Eligibility and ordering details are open | ⚠️ |
| T-27 | Broodiness and hatching | An individual egg uncollected for two days is incubated for seven days, even at capacity. An overflow hatch kills a hen or rooster and yields 20 food for two days; test expiry and standalone-coop scope (D-83). Ordering, hen selection and no-adult cases remain open | ⚠️ |
| T-28 | Animal UI and night | House cats header matches its cells; new cat has a random editable name; coop table has no detail block; night light is visible in actual house windows (D-48/D-55/D-56) | ⬜ |
| T-29 | Chicken persistence | Save/reload preserves coop and animal identities, mother relation, egg stock and counters, and seeded continuation (D-55) | ⬜ |
| T-30 | Generated names | Every generated name is random; creation never requires a rename. Optional renames appear consistently across views and survive reload; identical seeds reproduce generated names (D-58) | ⬜ |
| T-31 | House and coop tables | House columns match the requested order; residents/cats are vertical; sort level descending. Coop columns match `specs/chickens.md`, names/counts are vertical, and remaining capacity includes rooster, hens and chicks. Incubating count stays unknown until D-57 is resolved | ⬜ |
| T-32 | Foraging and map people | At 15 animals, coop animals may forage in groups of three near houses; chicks stay near their mothers and animals are inside at night. No anonymous people appear on the map (D-55/D-59) | ⬜ |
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
| T-48 | Crafted goods | Check each item's skill threshold, listed price, market and tool effects; nails, bricks and farm materials follow D-79. Item quantities and interactions with existing upgrade rules remain open | ⚠️ |
| T-49 | Furniture and family | Five added furniture items per house resident trigger a house level and reset the counter. Verify increased child desire/risk and D-81 family-transfer intentions; thresholds, capacity, adoption and material interactions remain open | ⚠️ |
| T-50 | Communication and queen | Check desire for household support, earnings, craft and workplace growth; demand/input communication varies with strictness. Very strict queen never forces a woman with two children to have another (D-81); priority and override details remain open | ⚠️ |
| T-51 | Gathering chest | Seeded gathering chest chance is 0.5%, reward is 1,000 coins; verify deterministic continuation when timing, roll frequency and recipient are decided (D-84) | ⚠️ |
| T-52 | Queen market priority | With scarce stock, interested workers buy before the queen; no market means no queen purchases, and empty or fully sold stock cannot be bought. Confirm no spending cap and likely purchase of leftover goods once probability, selection and day-end timing are decided (D-86/D-91) | ⚠️ |
| T-53 | School and playground | School runs from daylight start until 14:15. Check learning only in that window, no learning through play, school-age-only playground use after school, and no market purchases by children (D-87). School-age eligibility, daylight time and work-based skill-gain timing remain open | ⚠️ |
| T-54 | Building empty status | A house is empty only with zero assigned residents, including when residents are away; an assigned child makes a child-only house nonempty and prevents collapse from vacancy (D-144). Other buildings are empty on days when nobody works there. Re-evaluate daily and at child birth, work start and end-of-day departure; leaving after working does not erase that day's work (D-88). Check school/main-building collapse exceptions. Counter boundaries remain open | ⚠️ |
| T-55 | Craft inputs and capped pencil gain | Wood, iron and stone crafts use their respective raw materials; verify the household has the required input. Children cannot buy pencils at markets; a pencil skill gain cannot exceed level 40 (draft/D-73/D-76/D-87). Extra inputs and pencil use remain open | ⚠️ |
| T-56 | Wildlife and hunting | Wild animals are not dangerous to people and yield 20 food regardless of type; workers cannot hunt chickens, cats, mice or farm animals. Fish have no gameplay effects. Coop overflow food and farm production remain available (D-74/D-83/D-89) | ⬜ |
| T-57 | Mice and household food | Each mouse close enough to a house consumes 5 household food per night; cats can still catch mice (D-60/D-89). Test multiple mice, no negative food, catching and save/reload once proximity, insufficient food and event ordering are defined | ⚠️ |
| T-58 | Queen strictness scale | A new game defaults to friendly autonomous decisions; verify the relative intervention types at each specified level (D-90). Thresholds, intervention mechanics and birth-rule interactions are unresolved; proposed additions are not expected behavior | ⚠️ |
| T-59 | Queen two-child policy | At more strict, prevent adding a child to a house already containing two. At very and extremely strict, intervene only when there are more than two children; evaluate daily, on strictness changes and when a child joins (D-100–D-102). Test D-92 outcomes and charges at 0, 999, 1,000 and above 1,000 coins; choose by D-94–D-99, with destination spare slot and fewer than two children but no adult/food/money requirement (D-103). Verify seeded reproducibility; event ordering and child-safety interactions remain open | ⚠️ |
| T-60 | School and adulthood priorities | A child may have multiple skills at level 9 without adulthood; reaching 10 in one skill makes them adult (D-77). Friendly learning may favor breadth; extreme strictness most likely favors one skill to 10 for earlier departure and production (D-93). Verify school window and retain open learning-rate and assignment details | ⚠️ |
| T-61 | Child-only transfer destination | After a queen-directed transfer to a house without an adult, the two-day no-adult timer starts on entry (D-103/D-104/D-112). D-45's one-day parentless timer can also apply and starts on entry (D-105/D-111); an unrelated adult moving in can adopt if the receiving household pays 100 coins to the queen after the move and has one day's food for all residents. One adult and one child require 15 food (D-39/D-43/D-106–D-110/D-115). A completed adoption at the one-day deadline or adult move at the two-day deadline is processed first for that deadline (D-113/D-114); the one-day rule still applies | ⚠️ |
| T-62 | Adoption fee availability | After the adult moves in, a receiving household with fewer than 100 coins cannot complete adoption; one with 100 can pay the full fee if the other conditions hold (D-115/D-116). Verify the child remains subject to the parentless timer until adoption completes | ⚠️ |
| T-63 | Food allowance on moves | An adult may take two days' food; if partial food is available, combine it with money for the shortfall, pricing available offer quantities cheapest first and any remainder at the most recent known price, using the lowest of equally recent prices. If sufficient food and money are unavailable, or food is short and no price has ever been known, the adult cannot move; other household money stays behind. Deduct and add the allowance when the move completes (D-117–D-127). Purchase and consumption timing remain open | ⚠️ |
| T-64 | Adoption after move allowance | Check the receiving house's adoption fee and food conditions after the incoming adult's move and allowance transfer, counting transferred food and money in the appropriate balances. Money is not food (D-128); a household that can afford the fee may buy missing food and complete adoption if all conditions are met in time (D-129) | ⚠️ |
| T-65 | Unreserved adoption fee | The receiving household may spend money needed for the fee; if its balance then falls below 100 coins, adoption cannot complete until the full fee is available again (D-116/D-130) | ⚠️ |
| T-66 | Unreserved move allowance | Money transferred for a moving adult's food shortfall enters the new household budget without a food-only reservation and may be spent on anything (D-127/D-131) | ⬜ |
| T-67 | Homeless adult move | The two-day allowance requirement applies to moves from an existing house, not an adult moving into a house without an old home (D-132) | ⬜ |
| T-68 | Food left behind after move | An adult cannot take food if it leaves less than one day's food for the old household's remaining residents. Protect this reserve and allow money to cover the adult's shortfall even if the old household cannot later buy food; if the reserve is already insufficient, prevent the move even if no food is taken. If no residents remain, the reserve is zero (D-133–D-137) | ⬜ |
| T-69 | Tax and market fee recipients | Housing taxes go to the queen; if market fees are introduced, they go to her too. Normal sale income remains with the seller (D-33/D-138). Tax amounts and collection, and whether market fees exist, remain open | ⚠️ |
| T-70 | Teacher and builder food payment | Each teacher and builder receives a fixed 15 food per day; no other profession receives a fixed payment. Initially and at every level from friendly through very strict the queen provides it; at extremely strict she demands it from other households, prioritizing the most food even if their own needs are not met (D-139/D-140). Ties, insufficient food, multiple recipients and transfer timing remain open | ⚠️ |
| T-71 | Mockup building popups | Rename each house, the main building, a farm and a coop using the labelled top-left field; verify the map and tables update, and reject blank or over-20-grapheme names. Map name clicks are not required. Open the school playground directly from the map, including by keyboard. Check compact, scrollable popups on a short screen | ⬜ |
| T-72 | Mockup queen controls and location | Change strictness from each slider and verify the other slider and demo logbook match. Across the demo day and the market's "Koningin nu" button, check that the map, location list, market and throne-room figure agree; a hidden or closed market cannot contain her. No explanatory text covers the center of the throne room | ⬜ |
| T-73 | House capacity by level | Verify resident capacity for every house level: 1–2 → 2, 3–4 → 3, 5–6 → 4, 7–9 → 5, and 10 → 6. At each increase, one extra slot becomes available; level 10 is the maximum (D-142) | ⬜ |
| T-74 | First teacher | An appointed teacher with no teaching skill can teach at a base rate; higher teaching skill increases that rate (D-143). Exact rates, school-level effect and teacher selection remain open | ⚠️ |
| T-75 | Child-only house vacancy | A house with an assigned child and no adult is not vacant and cannot collapse from vacancy solely for having no adult (D-144). Apply the separate parentless and no-adult child-safety deadlines; vacancy counter timing remains open | ⚠️ |
| T-76 | Seller market fee | A seller pays no market fee to the queen when selling goods in v1 (D-147). Other possible market fees remain undecided | ⬜ |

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

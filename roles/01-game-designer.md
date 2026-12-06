# 01 — Game Designer / Product Owner

**You are the person who decides what the game *is*.** The other roles implement
your rules; they should never have to guess them.

## Mission

Keep one written, numbered, testable set of rules and balance numbers for version
1, decide every open question, and accept or reject the result.

## Spec map (regels losgetrokken per game-element)

`roles/01-game-designer.md` blijft de **canonieke bron** voor beslissingen (D-xx).
De uitgewerkte regels zijn per element losgetrokken naar `roles/specs/`:

| Element | Spec | Belangrijkste D-xx / open punten |
|---|---|---|
| Gedeelde eigenschappen | `specs/shared-entities.md` | D-53 namen/IDs |
| Dag/nacht/schema | `specs/day-night-schedule.md` | D-48 |
| Opslaan/tijd/controls | `specs/save-time-controls.md` | D-21, D-23, D-48 |
| Wereld/kaart | `specs/world-map-layout.md` | D-62, D-65, kaartgedrag |
| Koningin | `specs/queen.md` | D-05, D-06, D-44, D-54 |
| Gebouwen/werkplekken | `specs/buildings.md` | D-07, D-31, D-36 |
| Huizen | `specs/houses.md` | D-14, D-36, D-37, D-45, D-46, D-47 |
| Bouw/upgrades | `specs/construction-upgrades.md` | D-07, D-12, D-25, D-30, D-72 |
| Skills | `specs/skills.md` | D-10, D-11, D-35, D-68, D-70–D-73 |
| Beroepen/jobs | `specs/professions.md` | D-10, D-25, D-41, D-54 |
| Taaktoewijzing/AI | `specs/jobs-assignment-ai.md` | D-19, D-25, D-54, D-63 |
| Bevolking/levensloop | `specs/population-lifecycle.md` | D-15, D-16, D-17, D-37, D-45 |
| Behoeften/voedsel/gezondheid | `specs/needs-food-health.md` | D-09, D-39, D-42, D-43 |
| Economie/geld | `specs/economy-money.md` | D-01, D-02, D-05, D-06, D-44 |
| Grondstoffen/items | `specs/resources-items.md` | D-03, D-14, D-47 |
| Verzamelen en ontdekken | `specs/gathering-discovery.md` | D-62, D-63, D-65–D-71 |
| Productie-snelheden | `specs/production-rates.md` | D-08, D-40, D-41, D-74–D-76 |
| Balanswaarden | `specs/balance.md` | D-07, D-08, D-10 |
| Boerderijen | `specs/farms.md` | D-52, D-75, D-76, D-78 |
| Kippenhokken, kippen en eieren | `specs/chickens.md` | D-49, D-55 |
| Katten en muizen | `specs/cats-and-mice.md` | D-56, D-60, D-61 |
| Dieren/wildlife | `specs/animals-wildlife.md` | wilde dieren en vissen |
| Markt | `specs/market.md` | D-04, D-33, D-51 |
| School/speeltuin | `specs/school-playground.md` | D-10, D-11, D-19, D-31, D-50 |
| Gebeurtenissen/log | `specs/events-log.md` | eventselectie open |

**Werkwijze:** bevestig/wijzig regel hier eerst (D-xx of `TODO(design)`), werk daarna de element-spec bij, en pas daarna `roles/shared/data-contract.md` (met schemaVersion bump) als data nodig is.

## You own / you do not own

| You own | You do not own |
|---------|----------------|
| Game rules and priorities | Swift code or Xcode setup |
| All balance numbers (costs, rates, prices, capacities) | Database schema |
| The decision log in this document | Screen layout and colours |
| Acceptance of a version | Writing tests (QA does, from your rules) |
| What is in / out of version 1 | Estimating implementation effort |

You do not have to write code. You do have to write numbers.

## Rule summary from the draft

Everything below comes from [`../first-draft.md`](../first-draft.md). Read it for
the exact wording. This is the one-page version.

- **Buildings:** main building (queen, overall efficiency boost), forge, stone
  masonry, wood worker, worker houses, school, farms (plants and animals), wood /
  iron / stone gatherer offices, hunting offices, markets.
- **Skills (11):** wood working, iron working, stone working, building efficiency
  (crafting); wood / iron / stone gathering (gathering); hunting, farming (food);
  trading, teaching (support).
- **School:** present at game start (never collapses from disuse). Teaching
  requires a teacher role (any worker can teach; speed depends on teacher teaching
  skill and school level). One day per skill level; workers can learn several
  skills; a child becomes an adult upon reaching level 10 in any skill; adults
  can work at level 1 (D-77); students earn nothing.
- **Resources:** wood, iron, stone, animals and plants (the latter two become
  food). Money is the internal currency. Crafting consumes wood / iron / stone;
  building consumes all three.
- **Money:** workers earn at their workplace, get a bonus when their skill matches,
  buy food at markets, sell what they make. A house pools money into one household
  budget; anyone in the house may spend it. No money and no food for 2 days →
  death.
- **Housing:** level 1 holds 2 residents, max 6 resident slots at max house
  level (D-46). Every worker pays a small tax to live there. No house for 2 days
  → death. A child can be born only when the house has a spare resident slot and
  the household has enough currency/food to support it (D-34, D-39); a level-1
  2-person couple must upgrade first. A child can never live without at least 1
  adult in the home (D-37); an orphan dies after 1 day unless adopted by a house
  with a spare slot that pays 100 currency to the queen and has enough food (D-45).
- **Start:** 4 adults (2 male, 2 female) with gathering/hunting level 10 and
  building level 5, each with a starting budget; 2 houses (each starts with 30
  food); 1 main building; 1 school; 1 office per gathering type; 1 hunting office;
  scattered animals and plants. Everything level 1. No designated first teacher
  (D-38).
- **Population:** a male and a female sharing a house may produce a child if
  there is room and budget. Children only study; once they reach level 10 in at
  least one skill they become adults and may move house (D-77).
- **Queen:** alone in the main building, cannot die, unlimited money but spends
  only what the main building level allows, shops for luxuries and food, never
  works. She is the source of currency entering the world (buys what she likes,
  loves luxury) but prefers people not starve (D-44). Eats 20 food/day; main
  building starts with 100 food (D-43).
- **Progression:** gathering and crafting buildings max level 20; houses max
  level 10 with max 6 resident slots at top level (D-46); main building unlimited.
  Upgrades need a builder; 1–15 days; the draft's one-day-in-a-row wording is
  ambiguous (discrepancy 6 / D-12); 2
  idle days lose progress; workplace capacity increases from 1 to 5 for
  gathering/crafting buildings and farms (D-78). Main building
  never collapses. School never collapses from disuse. Market collapses when unused
  for 2 days. A house collapses only when no workers live in it, after 2 days with
  no one living in it (D-31, D-36). New buildings are built when resources allow.
- **Trading:** requires a built market. Selling costs a full day; buying costs no
  time. Seller's trading skill level affects income. Cannot sell what you do not
  have (D-33).
- **Time:** 1 in-game day = 5 real minutes; every task lasts a full day.
- **UI:** the draft calls for four tables — workers, houses, other buildings,
  main building — with the columns listed in lines 125–150. Later requests add a
  map and other views; see the front-end brief.
- **Technical:** SQLite file for continuation across launches; the simulation is
  autonomous. Later decisions allow optional renaming and queen strictness
  (D-54/D-58).

## Discrepancies already found

Flagged here so they get decided once, not patched in code:

1. ~~Child work threshold: line 34 says level 10 (5 building); line 84 says "the
   highest skill level determines" — no fixed number.~~ **Resolved (D-77):**
   level 10 in any skill marks adulthood; adults may work at skill level 1.
2. "Farming" is a skill (line 27), a resource that does *not* come from land
   (line 47), and a building activity (line 11).
3. Learning costs a flat 1 day per level (line 32), but the school's efficiency
   depends on building + teaching level (line 10). Which one wins?
4. ~~"2 worker buildings" (line 75) almost certainly means 2 houses (line 9).~~
   **Resolved (D-28):** means 2 houses.
5. ~~"Unused for 2 days → collapse" (line 106) vs. houses with residents, the main
   building, and markets — do they collapse?~~ **Resolved (D-31, D-36):** school
   never collapses from disuse; markets collapse after 2 unused days; main building
   never collapses; a house collapses only when no workers live in it, after 2 days
   with no one living in it.
6. "A worker does not need to work on a building … more than 1 day in a row"
   (line 113): may not, or is not required to? Progress is lost after 2 idle days
   (line 114), so the rotation matters.
7. Workplace worker slots are decided for gathering/crafting buildings and
   farms (D-78); capacities of other workplaces remain open. Houses: 2 residents
   at level 1, 6 at level 10 — what about levels 2–9?
8. Draft lines 46–47 list "money" under "resources not coming from land"; money is
   **currency**, not a collectible resource (confirmed D-29). Draft lines 90/150
   previously said "how huch/many money" — clarified to amount of money/coins in
   the draft and glossary.

## Design backlog — decide these

`blocking` = the simulation cannot be finished without it. `v1` = needed before
release. Recommended answers are suggestions only.

### Economy

- **D-01 `blocking` — Where does money enter the economy?** The queen is the source
  of currency entering the world: she buys anything she likes (loves luxury) and
  also prefers people not starve because they cannot buy food (D-44). Still open:
  exact buy/sell loop, wages, and who pays workers for non-market work.
- **D-02 `blocking` — Where does money leave?** Do taxes or market fees leave
  circulation? Decide who receives tax (queen? house? nothing?) and whether any
  money is destroyed.
- **D-03 `blocking` — What do forges, stone masons and wood workers produce?**
  Raw resource → finished item? Which items, with which names and values? Are
  they sold to the queen or consumed by building?
- **D-04 `v1` — Market rules.** Who builds the first market (line 61 says "the one
  having enough resources to share"), who works there, who sets prices, and how
  does the trading skill change the margin?
- **D-05 `v1` — Queen shopping list.** What counts as "luxury", how much does she
  buy per day, and how does main-building level raise the cap? Her spending is
  currently the economy's engine.
- **D-06 `v1` — Starting money.** How much budget does each of the 4 starters get?
  Is it equal? Does the queen start with a stock of goods?

### Production and balance

- **D-07 `blocking` — Per-level tables.** Worker slots for other building types,
  house capacity, upgrade work-days and resource costs remain open. Slots for
  gathering/crafting buildings and farms are decided in D-78.
- **D-08 `blocking` — Production rates.** Gatherers get 20 resources/day per
  worker (D-40); farm and crafting output formulas per worker are decided in
  D-76, including crafting's 10 input units. Still open: exact crafting
  input/output types (D-03), plant yields and other production modifiers.
- **D-09 `blocking` — Food.** Adult food consumption is 10 food units/day (D-39).
  Child consumes 5 food units/day (D-43). Queen consumes 20 food units/day and
  main building starts with 100 food (D-43). Every house starts with 30 food
  (D-42). Wild animals yield 20 food each (D-74); plant yields and food storage
  details remain open.
- **D-10 `v1` — Skill effects.** What does each level of each skill change?
  Linear or diminishing? What do the trading and teaching levels actually alter?
  Every skill has a hard maximum of level 40 (D-73); a successful roll at the
  cap has no effect (D-70). Resource-to-skill mapping is decided in D-71.
- **D-11 `v1` — Learning formula.** Flat 1 day per level, or faster with a better
  school/teacher? *Recommendation:* base 1 day, reduced by school level and
  teacher skill, with a minimum of, say, half a day.
- **D-12 `v1` — Builder work.** How many work-days does each upgrade need, and how
  much does a builder's building level contribute per day? Confirm the "one day
  in a row" rule.
- **D-13 `v1` — Resource nodes.** Finite map objects and their daily
  replenishment are decided in D-62; growth/population scaling, timing and
  competing workers remain open (D-63).
- **D-14 `v1` — Storage.** Storage capacity for currency and resources is infinite
  (D-47). Still open: where gathered resources live (worker's house, line 139, or
  workplace?) and whether there is a warehouse.

### Population

- **D-15 `v1` — Birth rules.** Chance per day? Fixed interval? Cost per child?
  Maximum children per couple? Confirmed
  constraints: needs a spare house capacity slot and enough household currency
  and food to support the child (draft, D-34); mother cannot work the day she
  gives birth (draft) and the household must have enough food/currency to cover
  that day (D-39). A full house cannot
  have a child until it has a spare resident slot (D-34); exact timing and costs
  remain open.
- **D-16 `v1` — Starting pairs.** How are the 4 starters assigned to the two
  houses: fixed or random? *Recommendation:* fixed, 1 male + 1 female per
  starting house.
- **D-17 `v1` — Death and inheritance.** Who inherits personal money and the house
  budget? A child can never live without at least 1 adult in the home (D-37). If a
  child remains in a house without parents, it dies after 1 day; another house can
  adopt the orphan by paying 100 currency to the queen and having enough food to
  support the child (D-45). Still open: inheritance of money/budget, and whether
  death is permanent in the worker table/history.
- **D-18 `v1` — End of game.** Can all workers die? What does the player see then
  — game over, restart, or an empty village that can recover? What is the goal or
  win condition, if any?
- **D-19 `v1` — Teacher bootstrap.** No starter has teaching skill and there is
  no designated first teacher (D-38). If the game decides it is beneficial for the
  community to have a teacher, a worker is appointed or volunteers. Still open:
  the exact appointment/volunteer/priority rule (also see D-25).
- **D-20 `v1` — Housing edge cases.** Collapse rule clarified: main building never
  collapses; a house collapses only when no workers live in it, after 2 days with
  no one living in it (D-36). A child can never live without at least 1 adult in
  the home (D-37). House capacity is finite (max 6 resident slots at max level,
  D-46; per-level table still open D-07). Still open: tax cost/recipient, and
  whether children count against tax.

### Product scope

_Specs: `specs/world-map-layout.md`, `specs/buildings.md`, `specs/construction-upgrades.md`, `specs/events-log.md`, `specs/save-time-controls.md`, `specs/jobs-assignment-ai.md`._

- **D-21 `v1` — Player agency.** Pause, speed, optional renaming and queen
  strictness are requested (D-54/D-58; see front-end brief). Restart and which
  other mockup editing controls belong in the finished game remain open.
- **D-22 `v1` — Population cap.** Is there a maximum number of workers (for
  performance)? *Recommendation:* soft cap 200, log a warning.
- **D-23 `v1` — Offline time.** When the app is closed for 3 hours, does the
  village advance? *Recommendation:* no; resume at the last completed day.
  Persistence and QA currently assume that recommendation; it is not yet a
  confirmed design decision.
- **D-24 `v1` — Naming.** D-58 settles that generated names are random and
  renaming is optional; D-64 limits all names to 20 user-perceived characters.
  Which entities receive names, name pools and duplicate name policy remain open.
- **D-25 `v1` — Autonomy priorities.** In what order does an adult choose between
  working, studying, building/upgrading, trading, and buying food? What makes a
  worker change jobs? *Recommendation:* survival first, then finish current
  studies, then the village's biggest shortage, then idle.

### Open onderwerpen per specificatie

De backlog hierboven blijft leidend voor D-01–D-25. Latere besluiten en hun
detailvragen staan in de beslislog en de onderstaande specs. Voorstellen zijn
geen besluiten; deels beantwoorde vragen blijven open.

| Onderwerp | Nog te bepalen | Spec |
|---|---|---|
| Economie en balans | lonen, prijzen, kosten, outputs en formules (D-01–D-12) | [`balance.md`](specs/balance.md), [`economy-money.md`](specs/economy-money.md) |
| Bevolking en huizen | plaatsing, geboortekans, volwassenheid, erfenis en wisselwerking tussen geen ouders en geen volwassene (D-15–D-17, D-37/D-45) | [`population-lifecycle.md`](specs/population-lifecycle.md) |
| Tijd en speler | offline voortgang, restart en overige acties (D-21/D-23) | [`save-time-controls.md`](specs/save-time-controls.md) |
| Werk en school | prioriteiten, docent, leersnelheid en wisselen van werk (D-11/D-19/D-25/D-54) | [`jobs-assignment-ai.md`](specs/jobs-assignment-ai.md) |
| Crafting en gebouwgroei | wanneer werk meetelt, bouwvaardigheid, gelijktijdige upgrades en teller bij een maximaal gebouw (D-72) | [`skills.md`](specs/skills.md), [`construction-upgrades.md`](specs/construction-upgrades.md) |
| Verzamelen en ontdekken | voorraad, zichtformule, kennisdeling, concurrentie en alternatieven (D-63/D-66) | [`gathering-discovery.md`](specs/gathering-discovery.md) |
| Kippen en eieren | verzamelen en broedsheid, groepen, levensloop en relatie tot boerderij (D-57) | [`chickens.md`](specs/chickens.md) |
| Katten en muizen | detectieafstand, locatie, concurrentie en eventuele gevolgen (D-61) | [`cats-and-mice.md`](specs/cats-and-mice.md) |
| Boerderijen, kaart en log | verzorging en productie, plaatsing en zichtbare gebeurtenissen | [`farms.md`](specs/farms.md), [`world-map-layout.md`](specs/world-map-layout.md), [`events-log.md`](specs/events-log.md) |
| Namen | welke entiteiten namen krijgen, namenlijsten en dubbele namen (D-24) | [`shared-entities.md`](specs/shared-entities.md) |

## Decision log

Record answers here, newest first. All other roles treat this as final.

| ID | Date | Decision | Replaces |
|----|------|----------|----------|
| D-78 | 2026-12-06 | Gathering buildings, crafting buildings and farms have a maximum building level of 20 and worker capacity by building level: 1–5 → 1, 6–10 → 2, 11–15 → 3, 16–19 → 4, 20 → 5. This is separate from house resident capacity. Other building types' capacity remains open. | D-07 partial; draft worker-slot rule |
| D-77 | 2026-12-06 | A child becomes an adult upon reaching skill level 10 in at least one skill, including building efficiency. Only children have this adulthood threshold; adults may work in any profession with skill level 1. This supersedes the former level-10 work requirement and level-5 building exception. | D-30; discrepancy 1 |
| D-76 | 2026-12-06 | Farm and crafting production are calculated separately per worker, then combined. For skill `s` in 1–40 and building level `b` in 1–20, set `p = ((s - 1)/39 + (b - 1)/19)/2`. Each farmer produces `round(10 × 12^p)` food per day; each crafting worker consumes 10 input units and produces `round(10 × 5^p)` output units if that input is available. Round to the nearest whole unit. Both factors weigh equally; farm output runs 10–120 and crafting output 10–50 per worker. Farm care and competition for inputs remain open. | D-75 farm yield; D-41 crafting output |
| D-75 | 2026-12-06 | Originally, a farm worked by one farmer produced 30 food per day at farming skill level 10 and 100 at level 40, using linear interpolation. This yield formula was superseded by D-76. A chicken farm is not subject to the standalone chicken coop's D-55 broodiness rule; farm care and the remaining relationship between farms and coops remain open. | D-08/D-52/D-57 partial |
| D-74 | 2026-12-06 | Each hunted wild animal yields a fixed 20 food points for the hunter's household, not a changing fraction of farm production. Under D-62, two collected animals therefore yield 40 food. Plant yields remain open. | D-08/D-09/D-63 partial |
| D-73 | 2026-12-06 | Every skill has a hard maximum level of 40, regardless of category or how the skill is learned. No skill increase can exceed level 40; a successful roll at the maximum has no effect (D-70). | D-10/D-70 partial |
| D-72 | 2026-12-06 | At the end of a day spent working in a crafting-category profession, the worker has one 1% chance to gain one level in the relevant skill. Each actual skill-level gain from these rolls counts toward a shared counter for the building where the work was done. After five such gains, the building automatically gains one level, without extra construction time or resources, and the counter resets to zero. A capped skill does not gain a level or count (D-70); existing building level maxima still apply. Building-efficiency attribution, the meaning of a worked day without inputs, concurrent construction and counter behavior at a building cap remain open in `specs/skills.md`. | D-10/D-12 partial |
| D-71 | 2026-12-06 | Resource-to-skill mapping: trees yield wood and use wood gathering; stones use stone gathering; iron uses iron gathering; all wild animals are currently edible and use hunting; all plants except trees are currently edible and use farming. Exact food yields were open; wild-animal yield was later decided in D-74. Skill categories remain as listed in D-35: hunting and farming are food skills. | D-63/D-68 partial |
| D-70 | 2026-12-06 | A skill maximum is a hard cap. A successful level-up roll at that cap has no effect. The numerical maximum was decided later in D-73. | D-10/D-68 partial |
| D-69 | 2026-12-06 | Each gatherable object kind has a hard maximum of 50 objects in the world, including objects not yet discovered. Daily replenishment adds only what fits under that kind's cap; collection can free space for later replenishment. The map-object cap does not limit resource units in storage (D-47). | D-62 cap superseded |
| D-68 | 2026-12-06 | At the end of a day on which a gatherer actually collected a specific resource, make one 1% level-up roll for that worker's skill linked to that resource. A successful roll increases that skill by one level; no collection means no roll. This is separate from school learning. | D-10 partial |
| D-67 | 2026-12-06 | A gatherer's relevant skill level determines sight distance: a higher level lets the gatherer see farther and therefore increases the chance of finding resources while exploring. Resources still must be discovered before collection (D-65); the formula and discovery mechanics remain open (D-66). | D-66 partial |
| D-66 | 2026-12-06 (open) | ❓ Define the sight-distance/skill formula, exploration and discovery timing, whether discoveries persist or are shared, and how unknown resources affect task selection. The HTML mockup treats its sample resources as known and does not simulate discovery. | D-65/D-67 details |
| D-65 | 2026-12-06 | The area outside the village is unbounded; place gatherable resources outside the village as much as possible and use the extra visible space when zooming out. A resource outside a gatherer's sight remains in the world and cannot be gathered until discovered while walking. Zooming the map does not reveal it to workers. The exact visibility, discovery and knowledge-sharing rules remain open (D-66). | D-13/D-62 partial |
| D-64 | 2026-12-06 | All names, generated or edited, are at most 20 user-perceived characters (grapheme clusters). Renaming remains optional (D-58). | D-24 partial |
| D-63 | 2026-12-06 (open) | ❓ Decide whether and how village population affects resource availability beyond the starting four, exact regeneration timing, competing workers, plant yield, and how workers select an alternative task using household needs and queen strictness. Wild-animal yield was decided later in D-74. The mockup shows an unspecified alternative rather than inventing this policy. | D-13, D-25, D-54 details |
| D-62 | 2026-12-06 | At game start there are four gatherable map objects of each kind. An assigned hunter/gatherer collects two visible animals/trees/stones/iron/plant objects per day; two objects together correspond to the existing 20-unit gatherer base rate (D-40). If fewer than two are available at the start of the day, the worker chooses a different profession or learns instead, guided by household needs and queen strictness. Each kind collected that day gains one new object; each kind not collected gains a random 0–4 objects. New objects can be collected the next day. The original decision had no 50-object cap; D-69 supersedes that part. Zoom out as the map becomes busier with resources and houses. | D-13 partial |
| D-61 | 2026-12-06 (open) | ❓ Define cat detection distance, roaming and competing-catch/tie behavior, mouse spawn locations, and any infestation effects beyond accumulating mice (D-60). | D-60 details |
| D-60 | 2026-12-06 | Once per in-game day there is a 2% chance of a mouse appearing. Mice remain until caught and can accumulate into an infestation if no cats catch them. Cats roam; when a cat comes close to a mouse, the nearest cat catches it by pouncing, and the caught mouse disappears. | D-49/D-53 mouse behavior |
| D-59 | 2026-12-06 | When a coop has 15 animals in total (hens, chicks and rooster), they may forage in groups of three at random places near the houses. All three kinds count toward groups; chicks stay near their own mothers (D-55), and the animals go inside at night (D-49). | D-49 partial |
| D-58 | 2026-12-06 | Every name generated in the game is random. The player may optionally change a name; changing it is never required to create or continue. Generated and edited names persist until changed, and must be consistent across views. Name pools, duplicate policy and exactly which entities are named remain open (D-24). | D-24 and D-53 partial; generalizes D-56 |
| D-57 | 2026-12-06 (open) | ❓ Resolve the chicken/egg timing, collection eligibility and priorities, coop/farm relationship, group composition and lifecycle questions in `specs/chickens.md` before implementing those details. | D-25, D-49, D-52 partial |
| D-56 | 2026-12-06 | A newly added cat gets a random default name; the player can change it. | D-53 partial |
| D-55 | 2026-12-06 | A coop holds at most 15 animals in total, including hens, chicks and at most one rooster. A rooster does not lay eggs. Each hen has a 33% chance per day to lay an egg. Villagers may autonomously collect available eggs for free; each collected egg gives 5 food points to the collector's house. The queen never collects eggs. If no eggs are collected for 2 days, all hens become broody and lay no eggs for 7 days. Chicks stay close to their mother; the map distinguishes hens, chicks and roosters. The coop table shows the rooster's name, eggs laid today and uncollected eggs, without a manual collection action or separate detail block. Timing, availability and collection decisions remain open in `specs/chickens.md`. | D-49 egg production partial |
| D-54 | 2026-12-05 (confirmed) | Queen strictness is a player setting controlling autonomy. Friendly: workers choose jobs/tasks themselves. Middle: queen sometimes assigns but tolerates own choices. Strict: queen decides who works where and what everyone does. (Exact effect on assignment/AI is still open; needs simulation rule.) | D-05, D-18 |
| D-53 | 2026-12-05 (proposed) | Player can rename the village, houses, workers, and optionally animals. Renames are cosmetic and must stay consistent across map and tables. | D-24 |
| D-52 | 2026-12-05 (proposed) | Farms can exist multiple times. A farm has a chosen type: cows, chickens, pigs, goats, sheep (livestock) or grain, potatoes, corn (crops). Farm type determines what is produced/shown. If animals/crops are not cared for for 2 days, they die/fail. (Who can care, care action timing, production rates, and starting farm state are open.) | D-08, D-13 |
| D-51 | 2026-12-05 (proposed) | Market trading visuals/rules: a buyer is a paid villager who may stop by the market after work. A buyer only buys when there is a seller offering something. No market buying/selling at night. Buying increases the bought resource in the buyer's household storage and decreases money by price (exact price/timing rules still open; see D-04/D-33). | D-04, D-33 |
| D-50 | 2026-12-05 (proposed) | School ends at 14:15. After school ends, children can play in the playground. (Whether this affects learning rate/schedule is open.) | D-11 |
| D-49 | 2026-12-05 (proposed) | Chickens live in a chicken coop. Chickens are group animals and must live in a group of at least 3. Chickens go inside the coop at night. Egg rules are partially decided in D-55; chicken ownership and coop building rules remain open. | — |
| D-48 | 2026-12-05 (proposed) | Village time is shown to the player as an in-world clock. One in-game day takes 5 real minutes, while villagers experience a full day clock. Sun rises at 07:00 and sets at 19:00. Villagers go to work/school after sunrise; just before sunset they go home. At night everyone is inside their house with lights on. (Exact minute-by-minute schedule still open.) | UI/sim schedule |
| D-47 | 2026-12-05 | Storage capacity for currency and resources is infinite (no storage cap). | D-14 partial |
| D-46 | 2026-12-05 | House resident capacity is finite: maximum 6 resident slots at maximum house level. Storage is infinite, not resident capacity (D-47). Per-level capacity table remains open (D-07). | Supersedes mistaken infinite-capacity note |
| D-45 | 2026-12-05 | If a child remains in a house without parents, it dies after 1 day. A house with a spare resident slot can adopt an orphan child so it does not die, but only by paying 100 currency to the queen and having enough food to support the child. | D-17 partial |
| D-44 | 2026-12-05 | The queen is the source of currency entering the world: she buys anything she likes (loves luxury). She also prefers people not starve because they cannot buy food. | D-01/D-05 direction |
| D-43 | 2026-12-05 | A child consumes 5 food units/day. The queen consumes 20 food units/day. The queen's main building starts with 100 food. | D-09 partial |
| D-42 | 2026-12-05 | Every house starts with 30 food at game start. | — |
| D-41 | 2026-12-05 | A crafting-category profession originally consumed 10 input resources per day to produce 40 output resources if available. D-76 retains 10 input per worker and the input requirement, but supersedes the fixed output with a skill/building-level formula. Specific input/output mappings per profession remain open (D-03, D-08). | — |
| D-40 | 2026-12-05 | Every gatherer category worker gathers 20 resources per day (base rule). Exact resource type per office/skill and skill/building-level modifiers remain open (D-08). | — |
| D-39 | 2026-12-05 | Every adult consumes 10 food units per day. Child food consumption remains open (D-09). Households can self-supply food by gathering/hunting/harvesting; otherwise they buy from a market. If a food-providing worker (e.g. a pregnant woman) cannot work for a day, the household must have enough food or currency to buy food. | — |
| D-38 | 2026-12-05 | There is no designated first teacher at game start. If the game decides it is beneficial for the community to have a teacher, a worker is appointed (or a worker may volunteer). Appointment/volunteer priority rules remain open (D-25). | D-19 direction |
| D-37 | 2026-12-05 | A child can never live without at least 1 adult in the home. Orphan re-housing/death consequences remain to be fully specified (D-17). | — |
| D-36 | 2026-12-05 | The main building never collapses. A house collapses only when no workers live in it, after 2 days with no one living in it. | Draft line 106 / discrepancy 5 |
| D-35 | 2026-12-05 | Trading and teaching belong to the **support** skill category. UI skill order: crafting (wood, iron, stone, building), gathering (wood, iron, stone), food (hunting, farming), support (trading, teaching). | — |
| D-34 | 2026-12-05 | A child can be born only when the house has a spare resident slot (capacity above current residents) and the household has enough currency/food to support the child. A level-1 house (capacity 2, 1 male + 1 female) cannot have a baby; the house must be upgraded so it has at least 3 capacity slots. Pregnancy means the mother cannot work that day (D-39). Exact capacity-per-level table remains open (D-07). | — |
| D-33 | 2026-12-05 | Trading requires a built market. Selling costs the seller a full day; buying costs no time. The seller's trading skill level determines income from selling an amount. A worker cannot sell what they do not have. Price/margin numbers remain open (D-04). | — |
| D-32 | 2026-12-05 | A school cannot teach without someone in a teacher role. Any worker can be the teacher; teaching speed depends on the teacher's teaching skill level and the school level. Teacher bootstrap (no starter has teaching skill) remains open (D-19). | — |
| D-31 | 2026-12-05 | A school exists at game start (level 1) and is never destroyed for being unused. A market is destroyed if unused for 2 days. Collapse rules for houses with residents and the main building remain open (discrepancy 5). | Draft line 106 (school/market exception) |
| D-30 | 2026-12-05 | Originally, the building-efficiency work threshold was 5 (other skills 10); D-77 supersedes these work thresholds. Lower building skill means building/upgrading takes more resources and time; higher building skill reduces that. Exact time/resource formulas remain open (D-07, D-12). | — |
| D-29 | 2026-12-05 | Money is currency (integer coins), not a collectible land resource. Draft wording "how many/huch money" (lines 90/150) means amount of money/coins; first-draft.md was updated to match. | Draft lines 46-47, 90, 149-150 (wording clarified) |
| D-28 | 2026-12-05 | "2 worker buildings" in draft line 75 means 2 houses (residential). | Draft line 75 |
| D-27 | 2026-12-05 | Both Macs are targets. Minimum deployment target is **macOS 14**. The front-end Mac currently has no Xcode; installing it is her first milestone. | — |
| D-26 | 2026-12-05 | Development happens on two Macs with a **private** git remote; the draft's "do not commit / one MacBook" constraint is replaced. Nothing is published publicly. Saves and databases are never committed. | Draft line 1 |

D-26 and D-27 are settled; do not reopen them without the designer. They are
listed here because they override the original draft, which stays unedited as a
historical record.

## Balance tables to fill

The working tables live in [`specs/balance.md`](specs/balance.md). Record
decisions here first, then update the tables and affected specs.

## Deliverables

- This brief with the decision log filled and all `❓` for v1 resolved.
- Balance tables with actual numbers.
- Acceptance: review QA's test results and mark the version accepted.

## Definition of done (v1)

- Every rule the simulation implements has a written, numbered decision.
- No `blocking` item is still open.
- The first market, first birth, first death, and first upgrade are all explained
  to the player somewhere in the UI (you decide where; the front-end implements).
- You have watched a 30-day run and agree the balance feels like the intended game.

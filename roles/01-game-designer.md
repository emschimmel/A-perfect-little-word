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
| Koningin | `specs/queen.md` | D-05, D-06, D-44, D-54, D-90–D-93 |
| Gebouwen/werkplekken | `specs/buildings.md` | D-07, D-31, D-36, D-88 |
| Huizen | `specs/houses.md` | D-14, D-36, D-37, D-45, D-46, D-47 |
| Bouw/upgrades | `specs/construction-upgrades.md` | D-07, D-12, D-25, D-30, D-72 |
| Skills | `specs/skills.md` | D-10, D-11, D-35, D-68, D-70–D-73 |
| Beroepen/jobs | `specs/professions.md` | D-10, D-25, D-41, D-54 |
| Taaktoewijzing/AI | `specs/jobs-assignment-ai.md` | D-19, D-25, D-54, D-63 |
| Bevolking/levensloop | `specs/population-lifecycle.md` | D-15, D-16, D-17, D-37, D-45 |
| Behoeften/voedsel/gezondheid | `specs/needs-food-health.md` | D-09, D-39, D-42, D-43 |
| Economie/geld | `specs/economy-money.md` | D-01, D-02, D-05, D-06, D-44 |
| Grondstoffen/items | `specs/resources-items.md` | D-03, D-14, D-47 |
| Craftproducten en gereedschap | `specs/crafted-goods.md` | D-79, D-80, D-81 |
| Verzamelen en ontdekken | `specs/gathering-discovery.md` | D-62, D-63, D-65–D-71 |
| Productie-snelheden | `specs/production-rates.md` | D-08, D-40, D-41, D-74–D-76 |
| Balanswaarden | `specs/balance.md` | D-07, D-08, D-10 |
| Boerderijen | `specs/farms.md` | D-52, D-75, D-76, D-78 |
| Kippenhokken, kippen en eieren | `specs/chickens.md` | D-49, D-55 |
| Katten en muizen | `specs/cats-and-mice.md` | D-56, D-60, D-61 |
| Dieren/wildlife | `specs/animals-wildlife.md` | D-71, D-74, D-89 |
| Markt | `specs/market.md` | D-04, D-33, D-51 |
| School/speeltuin | `specs/school-playground.md` | D-10, D-11, D-19, D-31, D-50, D-87 |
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
  food). Money is the internal currency. Wood, iron and stone crafts consume
  their respective raw materials; upgrades require bricks instead of raw stone
  (D-79), with exact material interactions still open.
- **Money:** workers earn at their workplace, get a bonus when their skill matches,
  buy food at markets, sell what they make. A house pools money into one household
  budget; children cannot buy at markets (D-87). No money and no food for
  2 days → death.
- **Housing:** level 1 holds 2 residents, max 6 resident slots at max house
  level (D-46). Every worker pays a small tax to live there. No house for 2 days
  → death. A child can be born only when the house has a spare resident slot and
  the household has enough currency/food to support it (D-34, D-39); a level-1
  2-person couple must upgrade first. D-37 normally requires an adult in the
  child's home; D-104–D-106 specify an exception after a queen-directed transfer.
  The separate one-day parentless rule still applies (D-45/D-105); see
  `specs/population-lifecycle.md` for adoption conditions and deadlines.
- **Start:** 4 adults (2 male, 2 female) with gathering/hunting level 10 and
  building level 5, each with a starting budget; 2 houses, each with one male
  and one female starter (D-141) and 30
  food); 1 main building; 1 school; 1 office per gathering type; 1 hunting office;
  scattered animals and plants. Everything level 1. No designated first teacher
  (D-38).
- **Population:** a male and a female sharing a house may produce a child if
  there is room and budget. Children study rather than work and may play after
  school (D-87); once they reach level 10 in at
  least one skill they become adults and may move house (D-77).
- **Queen:** alone in the main building, cannot die, has unlimited money and no
  spending limit or shopping list, and wants to spend heavily regardless of her
  needs (D-91). She never works and loves luxury. She injects currency through
  purchases, buying only at markets, after
  workers have had priority, and is likely to buy remaining stock at the end of
  the day (D-86); chests are another source (D-84). Eats 20 food/day; main
  building starts with 100 food (D-43). Her strictness defaults to friendly,
  with progressively greater influence as specified in D-90.
- **Progression:** gathering and crafting buildings max level 20; houses max
  level 10 with max 6 resident slots at top level (D-46); main building unlimited.
  Builder upgrades take 1–15 days; a worker is not required to work on the same
  construction or upgrade on consecutive days, but may do so (D-85); 2
  idle days lose progress; workplace capacity increases from 1 to 5 for
  gathering/crafting buildings and farms (D-78). Main building
  never collapses. School never collapses from disuse. Market collapses when unused
  for 2 days. A house collapses only when no workers live in it, after 2 days with
  no one living in it (D-31, D-36). A house is empty when no people are assigned
  to live there; another building is empty when nobody works there that day
  (D-88). New buildings are built when resources allow.
- **Trading:** requires a built market. Selling costs a full day; buying costs no
  time. Seller's trading skill level affects income. Cannot sell what you do not
  have (D-33).
- **Time:** 1 in-game day = 5 real minutes at 1×. The draft's chosen work/study
  task lasts a day; market buying takes no time (D-33), and school-age children
  may play after school (D-87). Exact clock/task ordering remains open.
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
2. ~~"Farming" is a skill, a resource and a building activity.~~ **Clarified
   (D-35/D-71/D-76):** farming is a food-category skill and activity; farm
   production and edible plants provide food, not a separate farming resource.
3. Learning costs a flat 1 day per level (line 32), but the school's efficiency
   depends on building + teaching level (line 10). Which one wins?
4. ~~"2 worker buildings" (line 75) almost certainly means 2 houses (line 9).~~
   **Resolved (D-28):** means 2 houses.
5. ~~"Unused for 2 days → collapse" (line 106) vs. houses with residents, the main
   building, and markets — do they collapse?~~ **Resolved (D-31, D-36):** school
   never collapses from disuse; markets collapse after 2 unused days; main building
   never collapses; a house collapses only when no workers live in it, after 2 days
   with no one living in it.
6. ~~"A worker does not need to work on a building … more than 1 day in a row":
   may not, or is not required to?~~ **Resolved (D-85):** consecutive work is
   permitted but not required. Progress is lost after 2 idle days.
7. Workplace worker slots are decided for gathering/crafting buildings and
   farms (D-78); capacities of other workplaces remain open. House capacity by
   level is decided in D-142.
8. Draft lines 46–47 list "money" under "resources not coming from land"; money is
   **currency**, not a collectible resource (confirmed D-29). Draft lines 90/150
   previously said "how huch/many money" — clarified to amount of money/coins in
   the draft and glossary.

## Design backlog — decide these

`blocking` = the simulation cannot be finished without it. `v1` = needed before
release. Recommended answers are suggestions only.

### Economy

- **D-01 `blocking` — Where does money enter the economy?** The queen is a source
  of currency entering the world: she buys anything she likes (loves luxury) and
  also prefers people not starve because they cannot buy food (D-44). Chests
  provide another source (D-84). Only teachers and builders receive a fixed
  payment of 15 food per day; the queen provides it initially and in friendly
  mode and every intermediate strictness level, while in extremely strict mode
  she demands it from households, giving priority to those with the most food
  even at the expense of their own needs (D-139/D-140). The exact buy/sell loop, other income and details of this food
  payment remain open.
- **D-02 `blocking` — Money leaving households.** The queen receives housing
  tax and any market fees, if market fees are introduced (D-138). Sellers pay
  no market fee when selling in v1 (D-147). Other market fees, tax amounts and
  collection rules, and whether money is destroyed elsewhere remain open.
- **D-03 `blocking` — Crafting goods.** Wood, iron and stone crafts use their
  respective raw materials (draft); named products, prices and skill thresholds
  are recorded in D-79. Additional inputs, quantities, random items, tool effects
  and upgrade interactions remain open in `specs/crafted-goods.md`.
- **D-04 `v1` — Market rules.** Who builds the first market (line 61 says "the one
  having enough resources to share"), who works there, who sets prices, and how
  does the trading skill change the margin? Workers have purchasing priority
  over the queen (D-86); trade timing remains open.
- **D-05 `v1` — Queen purchases.** D-91 removes the shopping list and spending
  limit: her buying is not constrained by her needs. She buys only from markets,
  after workers, and is likely to buy unsold stock at day end (D-86); the
  probability, item selection, quantity and exact timing remain open. The
  definition of luxury for other rules is also open.
- **D-06 `v1` — Starting money.** All four starters get the same amount
  (D-146); the amount remains open. Does the queen start with a stock of goods
  beyond her 100 food?

### Production and balance

- **D-07 `blocking` — Per-level tables.** Worker slots for other building types,
  upgrade work-days and resource costs remain open. Slots for gathering/crafting
  buildings and farms are decided in D-78; house capacity is decided in D-142.
- **D-08 `blocking` — Production rates.** Gatherers get 20 resources/day per
  worker (D-40); farm and crafting output formulas per worker are decided in
  D-76, including crafting's 10 input units. Basic craft materials and named
  products are known; additional inputs, plant yields and other production
  modifiers remain open.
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
  teacher skill, with a minimum of, say, half a day. Learning is limited to
  the school-day window (D-87); how this interacts with work-based skill gains
  recorded at day end (D-68/D-72) remains open.
- **D-12 `v1` — Builder work.** How many work-days does each upgrade need, and how
  much does a builder's building level contribute per day? Consecutive work is
  permitted but not required (D-85).
- **D-13 `v1` — Resource nodes.** Finite map objects and their daily
  replenishment are decided in D-62; growth/population scaling, timing and
  competing workers remain open (D-63).
- **D-14 `v1` — Storage.** Storage capacity for currency and resources is infinite
  (D-47). The draft places gathered resources in the worker's house and checks
  crafting input in the household inventory. Workplace inventories, transfers,
  exceptions and whether there is a warehouse remain open.

### Population

- **D-15 `v1` — Birth rules.** Chance per day? Fixed interval? Cost per child?
  Maximum children per couple? Confirmed
  constraints: needs a spare house capacity slot and enough household currency
  and food to support the child (draft, D-34); mother cannot work the day she
  gives birth (draft) and the household must have enough food/currency to cover
  that day (D-39). A full house cannot
  have a child until it has a spare resident slot (D-34); exact timing and costs
  remain open.
- **D-16 `v1` — Starting pairs.** Each starting house has one male and one
  female adult (D-141); the starting professions are distributed randomly
  subject to that constraint (D-145).
- **D-17 `v1` — Death and inheritance.** Who inherits personal money and the house
  budget? D-37 normally requires an adult in the child's home; D-104–D-106
  specify a queen-directed transfer exception and preserve the separate
  one-day parentless rule. Adoption costs 100 coins paid to the queen and has
  food requirements (D-45/D-109/D-110). Still open: inheritance of money/budget,
  whether death is permanent in the worker table/history, and other interactions
  between child safety and adoption.
- **D-18 `v1` — End of game.** When no villagers (adults or children) remain
  alive, show a game-over screen; the queen remains alive (D-148). The player
  can start a new game or view the village (D-149). Starting a new game requires
  confirmation and a local backup of the old game (D-150). Game over appears
  immediately when the last villager dies (D-151); reopening the game restores
  game over and the village as it was after that death (D-152). Event ordering,
  backup retention/restoration and any win condition remain open.
- **D-19 `v1` — Teacher bootstrap.** No starter has teaching skill and there is
  no designated first teacher (D-38). If the game decides it is beneficial for the
  community to have a teacher, a worker is appointed or volunteers. A teacher
  with no teaching skill can teach at a base rate; higher teaching skill increases
  the rate (D-143). The formula and appointment/volunteer priorities remain open
  (D-11/D-25).
- **D-20 `v1` — Housing edge cases.** Collapse rule clarified: main building never
  collapses; a house collapses only when no workers live in it, after 2 days with
  no one living in it (D-36). A house with an assigned child cannot collapse
  from vacancy even when no adult lives there (D-144). House capacity is finite
  (D-46/D-142). Still open: tax cost and collection, and
  whether children count against tax.

### Product scope

_Specs: `specs/world-map-layout.md`, `specs/buildings.md`, `specs/construction-upgrades.md`, `specs/events-log.md`, `specs/save-time-controls.md`, `specs/jobs-assignment-ai.md`._

- **D-21 `v1` — Player agency.** Pause, speed, optional renaming and queen
  strictness are requested (D-54/D-58; see front-end brief). Starting a new game
  is available on game over (D-149); other restart entry points and which mockup
  editing controls belong in the finished game remain open.
- **D-22 `v1` — Population cap.** Is there a maximum number of workers (for
  performance)? *Recommendation:* soft cap 200, log a warning.
- **D-23 — Offline time.** No game time passes while the game is not running
  (D-82); normally resume from the last completed saved day. Game over is an
  exception: restore the state immediately after the final death (D-152).
- **D-24 `v1` — Naming.** D-58 settles that generated names are random and
  renaming is optional; D-64 limits all names to 20 user-perceived characters.
  The draft names workers and houses; village/animal naming and renaming are
  also recorded in D-53/D-55/D-56. Coverage of other entity types, name pools
  and duplicate name policy remain open.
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
| Tijd en speler | restart en overige acties (D-21); geen offline voortgang (D-82) | [`save-time-controls.md`](specs/save-time-controls.md) |
| Werk en school | prioriteiten, docent, leersnelheid en wisselen van werk (D-11/D-19/D-25/D-54) | [`jobs-assignment-ai.md`](specs/jobs-assignment-ai.md) |
| Crafting en gebouwgroei | wanneer werk meetelt, bouwvaardigheid, gelijktijdige upgrades en teller bij een maximaal gebouw (D-72) | [`skills.md`](specs/skills.md), [`construction-upgrades.md`](specs/construction-upgrades.md) |
| Gebouwgebruik | precieze dagtelling, resets en interactie tussen leegstand en uitzonderingen (D-88) | [`buildings.md`](specs/buildings.md) |
| Verzamelen en ontdekken | voorraad, zichtformule, kennisdeling, concurrentie en alternatieven (D-63/D-66) | [`gathering-discovery.md`](specs/gathering-discovery.md) |
| Kippen en eieren | verzamelen en broedsheid, groepen, levensloop en relatie tot boerderij (D-57) | [`chickens.md`](specs/chickens.md) |
| Katten en muizen | detectieafstand, locaties, concurrentie en voedselverlies bij huizen (D-61/D-89) | [`cats-and-mice.md`](specs/cats-and-mice.md) |
| Boerderijen, kaart en log | verzorging en productie, plaatsing en zichtbare gebeurtenissen | [`farms.md`](specs/farms.md), [`world-map-layout.md`](specs/world-map-layout.md), [`events-log.md`](specs/events-log.md) |
| Namen | welke entiteiten namen krijgen, namenlijsten en dubbele namen (D-24) | [`shared-entities.md`](specs/shared-entities.md) |

## Decision log

Record answers here, newest first. All other roles treat this as final.

| ID | Date | Decision | Replaces |
|----|------|----------|----------|
| D-152 | 2026-12-06 | If game over occurs mid-day, closing and reopening the game restores the game-over screen and the village state after the last villager's death. This is an exception to resuming from the last completed day. Simultaneous-event ordering remains open. | D-23/D-151 game-over persistence |
| D-151 | 2026-12-06 | Game over appears immediately when the last living villager dies, rather than waiting until day end. D-152 decides persistence; ordering against simultaneous events remains open. | D-148 game-over timing |
| D-150 | 2026-12-06 | Before starting a new game from game over, ask the player to confirm and preserve the old game as a local backup. Backup retention, restoration and restart from other entry points remain open. | D-149 restart save handling |
| D-149 | 2026-12-06 | The game-over screen lets the player start a new game or view the village. D-150 specifies confirmation and backup; whether restarting is available elsewhere remains open. | D-18/D-21 game-over choices |
| D-148 | 2026-12-06 | If all villagers die and only the queen remains, the game ends and shows a game-over screen. Adults and children both count as villagers; the queen cannot die. D-149–D-152 specify choices, timing and persistence; any win condition remains open. | D-18 game-over outcome |
| D-147 | 2026-12-06 | In v1, sellers pay no market fee to the queen when selling goods at a market. Other possible market fees remain undecided. | D-02 seller market fee |
| D-146 | 2026-12-06 | Each of the four starting adults receives the same amount of starting money. The amount is undecided; household money is shared as usual. | D-06 equal starting money |
| D-145 | 2026-12-06 | Distribute the four starters and their professions randomly between the two houses, while keeping one male and one female adult in each house (D-141). | D-16 starter assignment |
| D-144 | 2026-12-06 | A house with a child assigned to live there is not vacant and cannot collapse from vacancy solely because no adult lives there. The separate rules for children without a parent or adult still apply; vacancy counter timing and resets remain open. | D-36/D-88 child-only collapse |
| D-143 | 2026-12-06 | An appointed teacher can teach without any teaching skill, at a base rate; higher teaching skill makes teaching faster. The base rate, formula, school-level effect and teacher selection remain open. | D-19 bootstrap partial |
| D-142 | 2026-12-06 | House resident capacity is 2 at levels 1–2, 3 at 3–4, 4 at 5–6, 5 at 7–9, and 6 at level 10. Each increase adds one resident slot. | D-07 house capacity; D-46 detail |
| D-141 | 2026-12-06 | At game start, each of the two houses contains one male and one female adult from the four starters. D-145 specifies random assignment of starters and professions. | D-16 partial |
| D-140 | 2026-12-06 | For D-139's intermediate strictness levels, the queen provides the 15-food payment herself at less easy, medium, more strict, strict and very strict, as she does at friendly. Only at extremely strict does she demand it from other households. Shortages, ties and timing remain open. | D-139 intermediate modes |
| D-139 | 2026-12-06 | Only teachers and builders receive a fixed payment: 15 food per worker per day. Initially and in friendly queen mode, the queen provides this food. In extremely strict mode, she demands that other households provide it, prioritizing the household with the most food even if that leaves it without enough for its own needs. This is food, not coins, and does not by itself determine other workers' sale income. D-140 decides intermediate levels; food shortages, ties, multiple recipients, payment timing and the queen's food source remain open. | D-01 compensation partial |
| D-138 | 2026-12-06 | The queen receives housing taxes and any market fees. This specifies the recipient, not whether market fees exist or their amount. The ordinary sale price is not itself a market fee; workers can earn income by selling (D-33). Other money sinks, collection rules and the recipient of the separate D-92 charge remain open. | D-02 recipient partial |
| D-137 | 2026-12-06 | A moving adult may take money for their food shortfall even if the old household is left unable to buy additional food later; only the one-day food reserve for remaining residents must be protected. | D-133–D-135 money after move |
| D-136 | 2026-12-06 | If the moving adult is the old house's only resident, the one-day reserve for remaining residents is zero. | D-133–D-135 no remaining residents |
| D-135 | 2026-12-06 | An adult cannot move out if the old household has less than one day's food for the residents who will remain, even if the adult takes none of that food and has money for their own allowance. D-136 sets that reserve to zero when nobody remains. | D-133/D-134 reserve prerequisite |
| D-134 | 2026-12-06 | The old household's one-day food reserve for remaining residents is protected from the moving adult's allowance. Money can still cover the adult's food shortfall when that reserve remains protected; D-135 requires the reserve to exist before the move. | D-133 reserve and D-119 interaction |
| D-133 | 2026-12-06 | An adult moving from an existing house may not take food if doing so leaves the old household with less than one day's food for its remaining residents. D-134 clarifies the allowance and money interaction. | D-118 old-household food protection |
| D-132 | 2026-12-06 | The two-day food allowance requirement for an adult move applies only when moving from an existing house. It does not prevent an adult without an old house from moving into a house. | D-118 scope |
| D-131 | 2026-12-06 | Money transferred with a moving adult to cover their food shortfall is not reserved after it enters the new household budget; the household may spend it on anything. | D-127 food allowance reservation |
| D-130 | 2026-12-06 | The receiving household does not reserve the 100-coin adoption fee. It may spend that money on food or other purchases and risk being unable to complete adoption. The full fee is still required when adoption completes (D-116). | D-129 adoption fee reservation |
| D-129 | 2026-12-06 | If the receiving house has enough money for the adoption fee but not enough food after the adult moves in, it may buy food and complete adoption if all conditions are met in time for the child's deadline. Market availability and trading rules still apply; D-130 says the fee is not reserved. | D-128 adoption food purchase |
| D-128 | 2026-12-06 | When an adult moves into a house to adopt a child, assess the receiving household's adoption fee and food conditions after the move and allowance transfer complete, including the transferred food and money. Money for a food shortfall is not yet food; D-129 permits purchasing food before the deadline. | D-107–D-110/D-127 adoption ordering |
| D-127 | 2026-12-06 | At the moment an adult's move completes, deduct the two-day food allowance, including any money for the shortfall, from the old household and add it to the new household. D-128 specifies that adoption eligibility is assessed afterwards; timing of subsequent purchase and consumption remains open. | D-118–D-126 transfer timing |
| D-126 | 2026-12-06 | When different food prices are equally recent, use the lowest of them for a moving adult's food-shortfall price fallback. | D-122/D-125 equally recent prices |
| D-125 | 2026-12-06 | If current food offers together do not cover the moving adult's food shortfall, price the remaining quantity at the most recent known food price. D-126 resolves equally recent different prices using the lowest. | D-124 insufficient-total-stock case |
| D-124 | 2026-12-06 | When pricing a moving adult's food shortfall and the cheapest offer lacks enough stock, price available quantities across offers starting with the cheapest. D-125 prices any remaining quantity at the most recent known food price. | D-121 insufficient-offer stock |
| D-123 | 2026-12-06 | If the moving adult lacks enough food for the two-day allowance and no food price has ever been known, the adult cannot move until enough food or a known price is available. | D-122 no-known-price case |
| D-122 | 2026-12-06 | If there is no current market offer for food, use the most recent known food price to calculate the moving adult's food allowance. D-123 covers the case where no price has ever been known. | D-120 no-offer fallback |
| D-121 | 2026-12-06 | If several markets have different current food prices, calculate the moving adult's food allowance starting with the cheapest available market offer. D-124 specifies pricing across offers when its stock is insufficient; D-122 supplies a no-offer fallback. | D-120 market selection |
| D-120 | 2026-12-06 | Calculate the money needed for a moving adult's food shortfall using the current market price of food. D-121 selects the cheapest available offer among markets; D-122 uses the last known price if none exists. D-127 specifies transfer timing. | D-119 food-shortfall cost |
| D-119 | 2026-12-06 | If the old household has some but not enough food for the moving adult's two-day allowance, the adult may take the available food plus enough money to buy the shortfall. D-120 uses the current market price for the cost; D-127 specifies transfer timing. | D-118 partial-food handling |
| D-118 | 2026-12-06 | When an adult moves, they may take food to last two days. If the old household lacks that amount, they can take money needed for food; if sufficient food and money are unavailable, they cannot move. D-119 allows combining partial food with money for the shortfall. This is a food-related exception to D-117. D-120–D-127 specify pricing and transfer timing; D-132–D-137 specify scope and old-household protection. | D-117 food-related exception |
| D-117 | 2026-12-06 | When an adult moves from one house to another, the old household's money remains there, except for the food-related move allowance decided in D-118. Other resource transfers remain open. | D-115 household money on moves |
| D-116 | 2026-12-06 | An adult moving into a house cannot complete the adoption unless the receiving household can pay the full 100-coin fee. The one-day parentless-child rule can still apply until adoption completes. D-117–D-118 specify the old-household money and food-allowance exception. | D-115 fee availability |
| D-115 | 2026-12-06 | When an adult moves into a house to adopt a child, the receiving household pays the 100-coin adoption fee after the adult moves in. D-116 requires the full fee; D-117–D-118 specify the food-related exception to money remaining in the old household. | D-107 adoption fee payer |
| D-114 | 2026-12-06 | If an adult moves into the house exactly at the two-day no-adult deadline after a queen-directed transfer, process the completed move first: the child survives that deadline. The separate one-day parentless rule still applies. | D-112 deadline ordering |
| D-113 | 2026-12-06 | If adoption completes exactly at the one-day parentless deadline after a queen-directed transfer, process the completed adoption first: the child survives that deadline. Ordering for other simultaneous events remains open. | D-111 deadline ordering partial |
| D-112 | 2026-12-06 | After a queen-directed transfer to a house without an adult, D-104's two-day timer starts when the child enters the new house. D-114 resolves a simultaneous completed adult move. | D-104 timing partial |
| D-111 | 2026-12-06 | After a queen-directed transfer, the one-day timer for a child without a parent starts at the moment the child enters the new house. D-113 resolves simultaneous completed adoption; other event ordering remains open. | D-45/D-105 timing partial |
| D-110 | 2026-12-06 | When an adopting adult moves into the house, include that adult in D-109's one-day food requirement as well as the child and existing residents. | D-109 incoming adult |
| D-109 | 2026-12-06 | To meet the food condition for adoption, a house needs enough food for all its residents, including the adopted child, for one day, using their daily food requirements. D-110 includes an incoming adopting adult. Exact evaluation and consumption ordering remain open. | D-45/D-108 adoption food threshold |
| D-108 | 2026-12-06 | For an unrelated adult moving in to adopt after a queen-directed transfer, D-45's requirement that the house have enough food to support the child also applies. D-109 defines the threshold; D-128/D-129 specify assessment after the move and allow a timely food purchase. Ordering relative to consumption remains open. | D-106/D-107 adoption food |
| D-107 | 2026-12-06 | An unrelated adult moving into the child's house to act as a parent after a queen-directed transfer must pay the existing 100-coin adoption fee. D-108 also applies D-45's food condition; other adoption details remain open. | D-106 fee |
| D-106 | 2026-12-06 | After a queen-directed transfer, an unrelated adult moving into the child's house can act as a parent and prevent death under D-45's one-day parentless-child rule. D-107 requires the existing adoption fee; food and other adoption details remain open. | D-45/D-105 partial |
| D-105 | 2026-12-06 | D-45's one-day rule for a child without parents can still apply after a queen-directed transfer; D-104's two-day wait for an adult does not replace it. D-106 permits an unrelated adult moving in to act as a parent. Exact ordering and boundary timing remain open. | D-104/D-45 interaction partial |
| D-104 | 2026-12-06 | If the queen moves a child to a house without an adult, the child can wait two in-game days for an adult to move in before dying. D-105 preserves D-45's independently applicable one-day parentless-child rule. Exact day-boundary timing and what happens if an adult subsequently leaves remain open. | D-37 queen-directed transfer partial |
| D-103 | 2026-12-06 | For a D-92 queen-directed child transfer, a receiving house must have a spare resident slot and fewer than two children. The queen does not require an adult, food or money there; an adult who wants to save the child may decide to move into that house. D-104–D-116 and D-128–D-130 specify the timers and some adoption interactions; other adoption cases remain open. | D-37/D-45 transfer interaction partial |
| D-102 | 2026-12-06 | Evaluate D-100/D-101's more-than-two-children trigger daily and immediately when strictness changes or a child joins a house. Event ordering and interaction with the no-addition and forced-birth rules remain open. | D-100/D-101 evaluation timing |
| D-101 | 2026-12-06 | At extremely strict, the D-92 intervention is also triggered only when a house has more than two children. D-102 specifies evaluation events; interaction with the no-addition and forced-birth rules remains open. | D-92 extreme-strict trigger |
| D-100 | 2026-12-06 | At very strict, the D-92 relocation process begins only when a house has more than two children. D-101 applies the same trigger at extreme strictness; D-102 specifies evaluation events. Interaction with the no-addition rule remains open. | D-92 very-strict trigger |
| D-99 | 2026-12-06 | For D-92 intervention, if multiple children tie for the lowest sum of skill levels, select randomly among the tied children. | D-94 tie-break |
| D-98 | 2026-12-06 | For D-92 child relocation, when eligible houses tie on food, money and resident count, choose randomly among the tied houses. | D-97 tie-break |
| D-97 | 2026-12-06 | For D-92 child relocation, if eligible houses tie on both food and money, choose the one with the fewest residents. D-98 resolves a tie on all three randomly. | D-96 tie-break partial |
| D-96 | 2026-12-06 | For D-92 child relocation, if eligible houses have the same amount of food, choose the one with the most money. D-97 uses resident count when both tie. | D-95 tie-break partial |
| D-95 | 2026-12-06 | For D-92 child relocation, prioritize the eligible house with the most food: money can buy food, but a child without food risks dying and losing the investment in them. D-96–D-98 resolve ties; D-103 specifies receiving-house eligibility. | D-93 household comparison partial |
| D-94 | 2026-12-06 | For D-92 intervention, the child who has learned the least is the child with the lowest sum of all their skill levels. D-99 resolves ties randomly. | D-93 selection metric |
| D-93 | 2026-12-06 | For D-92 intervention, select the child who has learned the least. For a transfer, prefer a house with a spare room and the most money or food, to avoid household bankruptcy; D-94–D-99 resolve selection and ties, and D-103 specifies receiving-house eligibility. To accelerate adulthood, a child must reach level 10 in a skill at school; learning several skills to level 9 first can suit the child under friendly rule. Under extremely strict rule the queen aims to expand the village quickly with many houses, so a child will most likely focus on one skill to level 10, leave home and produce. This is a tendency, not a guarantee or a new learning-rate formula. | D-92 selection and learning partial |
| D-92 | 2026-12-06 | At more strict, the two-child rule means no additional children may be added to a house that already has two children. At very strict, the queen places children in another house with a spare room; if none is available, she does everything needed to help a child become an adult as soon as possible so they can leave. At extremely strict, if she cannot move the child to another house, she kills the child and charges their former household 1,000 coins, or all the household's available money if less. D-93 specifies selection criteria and the education objective; exact triggers and timing, eligibility, the payment recipient, and interaction with D-45 adoption and D-90's forced births remain open. | D-81/D-90 two-child rule partial |
| D-91 | 2026-12-06 | The queen has unlimited money, no spending limit and no shopping list. She wants to spend a lot regardless of her needs. This replaces the draft's main-building-level spending cap and D-86's reference to a limit. Her market-only, worker-first and likely-unsold-goods rules remain (D-86); exact purchase selection, probability, quantity and timing are open. | D-05/D-86 partial; draft queen spending cap |
| D-90 | 2026-12-06 | Queen strictness defaults to friendly, with autonomous worker decisions. At less-easy strictness she can override jobs and adult learning; at medium, building decisions and women's desire for children; at more strict, a no-more-than-two-children rule and basic-goods purchase decisions; at strict, children's learning choices; at very strict, luxury purchase decisions; at extremely strict, she can override a woman's wishes and force a child even when she is the only adult in the house. See `specs/queen.md` for the relative scale and proposed extensions. Exact thresholds, cumulative behavior, decision mechanics and the interaction of extreme strictness with the two-child rule (D-81), partner, capacity, food and child-safety rules (D-34/D-37) remain open. | D-54/D-81 partial |
| D-89 | 2026-12-06 | Animals are not dangerous to people in the current game. Each hunted wild animal provides the same 20 food regardless of type (D-74). Chickens, cats, mice and farm animals cannot be hunted by workers; their display is for entertainment, while chickens still provide backup food, cats catch mice, and each mouse close enough to a house consumes 5 food from that household every night. Fish are purely decorative. Mouse-to-house distance, multiple-house selection, insufficient food and event timing remain open. The non-hunting rule does not remove D-83's food from a coop animal dying after an overflow hatch. | D-61/D-71/D-74 partial |
| D-88 | 2026-12-06 | A house is empty when zero people are assigned to live there. Any other building is empty on a day when zero people work there. Evaluate this daily and on the stated events: a child is born at the start of the day, or someone starts working at a building or leaves it to go home at the end of the day. The main building and school retain their exceptions (D-31/D-36); D-144 clarifies child-only houses. Exact day-counter boundaries/resets remain open. | D-31/D-36 partial |
| D-87 | 2026-12-06 | School runs from the start of daylight until 14:15. People learn only within this window; playing in the playground does not teach skills. After school, the playground keeps school-age children occupied; only school-age children use it. Children cannot buy anything at the market. The definition of school age and the interaction with work-based skill gains recorded at day end (D-68/D-72) remain open. The current 07:00 sunrise is a proposed visual schedule (D-48), not a newly confirmed engine time. | D-11/D-48/D-50 partial |
| D-86 | 2026-12-06 | The greedy, luxury-focused queen injects money through purchases only at markets. Workers who want to buy have priority; the queen buys last. At the end of the day she is likely to buy unsold goods. D-91 supersedes the original spending-limit condition. Probability, selection and quantity of purchases, trade timing relative to the no-night-trading rule, and settlement details remain open. | D-01/D-04/D-05/D-44 partial |
| D-85 | 2026-12-06 | A worker building or upgrading a building is not required to work on it for more than one day in a row; the worker may continue on consecutive days. Two idle days still cause upgrade progress to be lost. | D-12 partial; discrepancy 6 |
| D-84 | 2026-12-06 | During gathering there is a 0.5% chance of a chest appearing; the worker finds 1,000 coins in it. Frequency of the roll, timing, ownership and interaction with discovery remain open. This introduces a currency source in addition to the queen (D-44). | D-01/D-44 partial |
| D-83 | 2026-12-06 | A hen may lay an egg throughout the day; a worker may collect available eggs only at the end of their working day, particularly if their household is short of food. If an individual egg is not collected for two days, a hen becomes broody and incubates it for seven days, regardless of coop capacity. If hatching would exceed capacity, a hen or rooster dies; 20 food remains at the coop for collection for two days, then disappears. This replaces D-55's simultaneous all-hens broodiness trigger; the remaining egg rules still apply. Details and no-adult-at-capacity cases remain open in `specs/chickens.md`; chicken farms remain exempt from the broodiness rule (D-75). | D-55/D-57 partial |
| D-82 | 2026-12-06 | No in-game time passes while the game is not running. | D-23 |
| D-81 | 2026-12-06 | Workers have desires to meet household needs, earn money, pursue their craft and improve their workplace; female workers desire children. Crafters anticipate demand and communicate about needed inputs and gathering. Less strict queen modes encourage communication; stricter modes involve more queen assignment. In very strict mode the queen never forces a woman with two children to have another. Newly adult children want their own home without leaving another child to die; they may prefer an opposite-gender partner, learn building and seek a home or workplace, with communication and queen direction. A house with space strongly desires to take in a child left without adults. A woman with strong desire and a full home may give a child to a house with a spare room despite inadequate food/money unless the very strict queen disallows it. Orphan adoption fees/conditions (D-45), family transfers, strictness thresholds, priorities and exact decision algorithms remain open where not specified. | D-15/D-17/D-25/D-54 partial |
| D-80 | 2026-12-06 | When residents add at least five furniture items per person living in a house, the house gains one level and the counter resets; five items per resident are then needed again. The woman becomes more willing to have another child and accepts greater food/money risk; capacity remains a constraint. Timing, ownership, changes in household size, household maximum level, resource requirements and risk policy remain open. | D-15/D-20 partial |
| D-79 | 2026-12-06 | Wood, iron and stone crafts, product skill thresholds, stated prices, tool effects, nails, bricks and farm requirements are recorded in `specs/crafted-goods.md`. Purchased tools improve work efficiency by one level for ten days; a pencil gives a teacher or student a 1% chance of an extra skill level, with its interaction with the general tool effect open. Tools sell through markets and workers communicate about needs and supply. Exact item quantities, tool semantics, thresholds for farm transitions and interactions with existing upgrade rules remain open. | D-03/D-04/D-07/D-10 partial |
| D-78 | 2026-12-06 | Gathering buildings, crafting buildings and farms have a maximum building level of 20 and worker capacity by building level: 1–5 → 1, 6–10 → 2, 11–15 → 3, 16–19 → 4, 20 → 5. This is separate from house resident capacity. Other building types' capacity remains open. | D-07 partial; draft worker-slot rule |
| D-77 | 2026-12-06 | A child becomes an adult upon reaching skill level 10 in at least one skill, including building efficiency. Only children have this adulthood threshold; adults may work in any profession with skill level 1. This supersedes the former level-10 work requirement and level-5 building exception. | D-30; discrepancy 1 |
| D-76 | 2026-12-06 | Farm and crafting production are calculated separately per worker, then combined. For skill `s` in 1–40 and building level `b` in 1–20, set `p = ((s - 1)/39 + (b - 1)/19)/2`. Each farmer produces `round(10 × 12^p)` food per day; each crafting worker consumes 10 input units and produces `round(10 × 5^p)` output units if that input is available. Round to the nearest whole unit. Both factors weigh equally; farm output runs 10–120 and crafting output 10–50 per worker. Farm care and competition for inputs remain open. | D-75 farm yield; D-41 crafting output |
| D-75 | 2026-12-06 | Originally, a farm worked by one farmer produced 30 food per day at farming skill level 10 and 100 at level 40, using linear interpolation. This yield formula was superseded by D-76. A chicken farm is not subject to the standalone chicken coop's broodiness rule (now D-83); farm care and the remaining relationship between farms and coops remain open. | D-08/D-52/D-57 partial |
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
| D-61 | 2026-12-06 (open) | ❓ Define cat detection distance, roaming and competing-catch/tie behavior, mouse spawn locations, and mouse-to-house proximity and food-loss edge cases. D-89 establishes nighttime food loss; any further infestation effects remain open. | D-60 details |
| D-60 | 2026-12-06 | Once per in-game day there is a 2% chance of a mouse appearing. Mice remain until caught and can accumulate into an infestation if no cats catch them. Cats roam; when a cat comes close to a mouse, the nearest cat catches it by pouncing, and the caught mouse disappears. | D-49/D-53 mouse behavior |
| D-59 | 2026-12-06 | When a coop has 15 animals in total (hens, chicks and rooster), they may forage in groups of three at random places near the houses. All three kinds count toward groups; chicks stay near their own mothers (D-55), and the animals go inside at night (D-49). | D-49 partial |
| D-58 | 2026-12-06 | Every name generated in the game is random. The player may optionally change a name; changing it is never required to create or continue. Generated and edited names persist until changed, and must be consistent across views. Name pools, duplicate policy and exactly which entities are named remain open (D-24). | D-24 and D-53 partial; generalizes D-56 |
| D-57 | 2026-12-06 (open) | ❓ Resolve the chicken/egg timing, collection eligibility and priorities, coop/farm relationship, group composition and lifecycle questions in `specs/chickens.md` before implementing those details. | D-25, D-49, D-52 partial |
| D-56 | 2026-12-06 | A newly added cat gets a random default name; the player can change it. | D-53 partial |
| D-55 | 2026-12-06 | A coop holds at most 15 animals in total, including hens, chicks and at most one rooster. A rooster does not lay eggs. Each hen has a 33% chance per day to lay an egg. Villagers may autonomously collect available eggs for free; each collected egg gives 5 food points to the collector's house. The queen never collects eggs. The original all-hens broodiness trigger was replaced by D-83. Chicks stay close to their mother; the map distinguishes hens, chicks and roosters. The coop table shows the rooster's name, eggs laid today and uncollected eggs, without a manual collection action or separate detail block. Remaining questions are in `specs/chickens.md`. | D-49 egg production partial |
| D-54 | 2026-12-05 (confirmed) | Queen strictness is a player setting controlling autonomy. Friendly: workers choose jobs/tasks themselves. The original middle/strict descriptions are refined by D-90's relative scale; exact thresholds and decision mechanics remain open. | D-05, D-18 |
| D-53 | 2026-12-05 (proposed) | Player can rename the village, houses, workers, and optionally animals. Renames are cosmetic and must stay consistent across map and tables. | D-24 |
| D-52 | 2026-12-05 (proposed) | Farms can exist multiple times. A farm has a chosen type: cows, chickens, pigs, goats, sheep (livestock) or grain, potatoes, corn (crops). Farm type determines what is produced/shown. If animals/crops are not cared for for 2 days, they die/fail. The draft starts with no farm; D-76 later decided the base farm yield. Who can care, care timing, type modifiers and farm construction remain open. | D-08, D-13 |
| D-51 | 2026-12-05 (proposed) | Market trading visuals/rules: a buyer is a paid villager who may stop by the market after work. A buyer only buys when there is a seller offering something. No market buying/selling at night. Buying increases the bought resource in the buyer's household storage and decreases money by price (exact price/timing rules still open; see D-04/D-33). | D-04, D-33 |
| D-50 | 2026-12-05 (proposed) | School ends at 14:15. After school ends, children can play in the playground. D-87 confirms the schedule, playground eligibility and that playing does not teach. | D-11 |
| D-49 | 2026-12-05 (proposed) | Chickens live in a chicken coop. Chickens are group animals and must live in a group of at least 3. Chickens go inside the coop at night. Egg rules are partially decided in D-55; chicken ownership and coop building rules remain open. | — |
| D-48 | 2026-12-05 (proposed) | Village time is shown to the player as an in-world clock. One in-game day takes 5 real minutes, while villagers experience a full day clock. Sun rises at 07:00 and sets at 19:00. Villagers go to work/school after sunrise; just before sunset they go home. At night everyone is inside their house with lights on. (Exact minute-by-minute schedule still open.) | UI/sim schedule |
| D-47 | 2026-12-05 | Storage capacity for currency and resources is infinite (no storage cap). | D-14 partial |
| D-46 | 2026-12-05 | House resident capacity is finite: maximum 6 resident slots at maximum house level. Storage is infinite, not resident capacity (D-47). D-142 specifies capacity by level. | Supersedes mistaken infinite-capacity note |
| D-45 | 2026-12-05 | If a child remains in a house without parents, it dies after 1 day. A house with a spare resident slot can adopt an orphan child so it does not die, but only by paying 100 currency to the queen and having enough food to support the child. | D-17 partial |
| D-44 | 2026-12-05 | The queen was originally the source of currency entering the world: she buys anything she likes (loves luxury) and prefers people not starve. D-84 adds gathering chests as another source. | D-01/D-05 direction |
| D-43 | 2026-12-05 | A child consumes 5 food units/day. The queen consumes 20 food units/day. The queen's main building starts with 100 food. | D-09 partial |
| D-42 | 2026-12-05 | Every house starts with 30 food at game start. | — |
| D-41 | 2026-12-05 | A crafting-category profession originally consumed 10 input resources per day to produce 40 output resources if available. D-76 retains 10 input per worker and the input requirement, but supersedes the fixed output with a skill/building-level formula. Wood/iron/stone crafts use their respective raw materials; D-79 names products and some additional requirements. Quantities and further input/output details remain open (D-03, D-08). | — |
| D-40 | 2026-12-05 | Every gatherer category worker gathers 20 resources per day (base rule). D-71 later settled resource-to-skill mapping; skill/building-level modifiers remain open (D-08). | — |
| D-39 | 2026-12-05 | Every adult consumes 10 food units per day. D-43 later settled child food consumption. Households can self-supply food by gathering/hunting/harvesting; otherwise they buy from a market. If a food-providing worker (e.g. a pregnant woman) cannot work for a day, the household must have enough food or currency to buy food. | — |
| D-38 | 2026-12-05 | There is no designated first teacher at game start. If the game decides it is beneficial for the community to have a teacher, a worker is appointed (or a worker may volunteer). Appointment/volunteer priority rules remain open (D-25). | D-19 direction |
| D-37 | 2026-12-05 | A child normally needs at least 1 adult in the home. D-104–D-106 later specify an exception after a queen-directed transfer; other orphan re-housing and death interactions remain open (D-17). | — |
| D-36 | 2026-12-05 | The main building never collapses. A house collapses only when no workers live in it, after 2 days with no one living in it. | Draft line 106 / discrepancy 5 |
| D-35 | 2026-12-05 | Trading and teaching belong to the **support** skill category. UI skill order: crafting (wood, iron, stone, building), gathering (wood, iron, stone), food (hunting, farming), support (trading, teaching). | — |
| D-34 | 2026-12-05 | A child can be born only when the house has a spare resident slot (capacity above current residents) and the household has enough currency/food to support the child. A level-1 house (capacity 2, 1 male + 1 female) cannot have a baby; the house must be upgraded so it has at least 3 capacity slots. Pregnancy means the mother cannot work that day (D-39). D-142 specifies capacity by level. | — |
| D-33 | 2026-12-05 | Trading requires a built market. Selling costs the seller a full day; buying costs no time. The seller's trading skill level determines income from selling an amount. A worker cannot sell what they do not have. Price/margin numbers remain open (D-04). | — |
| D-32 | 2026-12-05 | A school cannot teach without someone in a teacher role. Any worker can be the teacher; teaching speed depends on the teacher's teaching skill level and the school level. D-143 permits teaching without teaching skill; teacher selection and rates remain open (D-19). | — |
| D-31 | 2026-12-05 | A school exists at game start (level 1) and is never destroyed for being unused. A market is destroyed if unused for 2 days. Collapse rules for houses with residents and the main building remain open (discrepancy 5). | Draft line 106 (school/market exception) |
| D-30 | 2026-12-05 | Originally, the building-efficiency work threshold was 5 (other skills 10); D-77 supersedes these work thresholds. Lower building skill means building/upgrading takes more resources and time; higher building skill reduces that. Exact time/resource formulas remain open (D-07, D-12). | — |
| D-29 | 2026-12-05 | Money is currency (integer coins), not a collectible land resource. References to money in the draft mean an amount of money/coins; the historical draft is not to be edited. | Draft lines 46-47, 90, 149-150 (wording clarified) |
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

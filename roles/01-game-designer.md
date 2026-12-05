# 01 — Game Designer / Product Owner

**You are the person who decides what the game *is*.** The other roles implement
your rules; they should never have to guess them.

## Mission

Keep one written, numbered, testable set of rules and balance numbers for version
1, decide every open question, and accept or reject the result.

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
  trading; teaching.
- **School:** one day per skill level; workers can learn several skills; level 10
  required to work in a skill (5 for building); students earn nothing.
- **Resources:** wood, iron, stone, animals and plants (the latter two become
  food). Money is the internal currency. Crafting consumes wood / iron / stone;
  building consumes all three.
- **Money:** workers earn at their workplace, get a bonus when their skill matches,
  buy food at markets, sell what they make. A house pools money into one household
  budget; anyone in the house may spend it. No money and no food for 2 days →
  death.
- **Housing:** level 1 holds 2 people, upgrades add rooms up to 6. Every worker
  pays a small tax to live there. No house for 2 days → death.
- **Start:** 4 adults (2 male, 2 female) with gathering/hunting level 10 and
  building level 5, each with a starting budget; 2 houses; 1 main building; 1
  office per gathering type; scattered animals and plants. Everything level 1.
- **Population:** a male and a female sharing a house may produce a child if
  there is room and budget. Children only study; once they reach the work
  threshold they become adults and may move house.
- **Queen:** alone in the main building, cannot die, unlimited money but spends
  only what the main building level allows, shops for luxuries and food, never
  works.
- **Progression:** gathering and crafting buildings max level 20, houses max 10,
  main building unlimited. Upgrades need a builder; 1–15 days; a builder works at
  most one day in a row; 2 idle days lose progress; level 1 allows 1 worker, later
  up to 6. Unused buildings collapse after 2 days. New buildings are built when
  resources allow.
- **Time:** 1 in-game day = 5 real minutes; every task lasts a full day.
- **UI:** four tables — workers, houses, other buildings, main building — with the
  columns listed in lines 125–150.
- **Technical:** SQLite file for continuation across launches; version 1 is fully
  autonomous, no player interference.

## Discrepancies already found

Flagged here so they get decided once, not patched in code:

1. Child work threshold: line 34 says level 10 (5 building); line 84 says "the
   highest skill level determines" — no fixed number.
2. "Farming" is a skill (line 27), a resource that does *not* come from land
   (line 47), and a building activity (line 11).
3. Learning costs a flat 1 day per level (line 32), but the school's efficiency
   depends on building + teaching level (line 10). Which one wins?
4. "2 worker buildings" (line 75) almost certainly means 2 houses (line 9).
5. "Unused for 2 days → collapse" (line 106) vs. houses with residents, the main
   building, and markets — do they collapse?
6. "A worker does not need to work on a building … more than 1 day in a row"
   (line 113): may not, or is not required to? Progress is lost after 2 idle days
   (line 114), so the rotation matters.
7. Level 1 = 1 worker, "after leveling up" = 6 (line 116). Is it 6 at level 2?
   Houses: 2 at level 1, 6 at level 10 — what about levels 2–9?

## Design backlog — decide these

`blocking` = the simulation cannot be finished without it. `v1` = needed before
release. Recommended answers are suggestions only.

### Economy

- **D-01 `blocking` — Where does money enter the economy?** Wages must be paid by
  someone. The only clearly unlimited source is the queen. *Recommendation:*
  buildings have no money; the queen is the only buyer at first; workers earn by
  selling goods/food to her, and by being paid a wage from a building treasury
  that is refilled by market sales. Define the exact loop.
- **D-02 `blocking` — Where does money leave?** Taxes and market fees must
  disappear from circulation, otherwise prices inflate forever. Decide who
  receives tax (queen? house? nothing?) and whether it is destroyed.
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

- **D-07 `blocking` — Per-level tables.** Worker slots, upgrade work-days, and
  resource cost for every building at every level (1–20, houses 1–10). Without
  these, building and upgrading cannot be implemented.
- **D-08 `blocking` — Production rates.** Units gathered per worker per day by
  skill level; units processed by a forge/mason/wood worker per day; output per
  farm and hunting office. How much do skill level and building level contribute?
- **D-09 `blocking` — Food.** How much food does one worker eat per day? Does a
  child eat less? How much food does the queen need? What do animals/plants yield,
  and where is food stored?
- **D-10 `v1` — Skill effects.** What does each level of each skill change?
  Linear or diminishing? What is the maximum skill level? What do the trading and
  teaching levels actually alter?
- **D-11 `v1` — Learning formula.** Flat 1 day per level, or faster with a better
  school/teacher? *Recommendation:* base 1 day, reduced by school level and
  teacher skill, with a minimum of, say, half a day.
- **D-12 `v1` — Builder work.** How many work-days does each upgrade need, and how
  much does a builder's building level contribute per day? Confirm the "one day
  in a row" rule.
- **D-13 `v1` — Resource nodes.** Are map nodes infinite or depleted? If depleted,
  do they regrow, and how fast? (No map UI in v1, so this can be abstract.)
- **D-14 `v1` — Storage.** Where do gathered resources live: the worker's house
  (line 139) or the workplace? Is there a warehouse? Are there capacity limits?

### Population

- **D-15 `v1` — Birth rules.** Chance per day? Fixed interval? Cost per child?
  Maximum children per couple? What happens when the house is full?
- **D-16 `v1` — Starting pairs.** The 4 starters must form at least one
  male/female pair in a house, or the population dies out. Is the assignment
  fixed or random? *Recommendation:* fixed, 1 male + 1 female per starting house.
- **D-17 `v1` — Death and inheritance.** Who inherits personal money and the house
  budget? Are children orphaned and re-housed, or do they die too? Is death
  permanent for the worker table (removed or shown as history)?
- **D-18 `v1` — End of game.** Can all workers die? What does the player see then
  — game over, restart, or an empty village that can recover? What is the goal or
  win condition, if any?
- **D-19 `v1` — Teacher bootstrap.** No starter has teaching skill; the school
  needs a teacher. How is the first teacher created? *Recommendation:* one
  starter has teaching 1, or teaching can be self-studied at a penalty.
- **D-20 `v1` — Housing edge cases.** Does a house with residents count as "used"
  for the collapse rule? What does tax cost, and who collects it? Do children
  count against capacity and tax?

### Product scope

- **D-21 `v1` — Player agency.** Version 1 is autonomous. Can the player pause or
  change speed? Should there be a restart button? State what the player may do.
- **D-22 `v1` — Population cap.** Is there a maximum number of workers (for
  performance)? *Recommendation:* soft cap 200, log a warning.
- **D-23 `v1` — Offline time.** When the app is closed for 3 hours, does the
  village advance? *Recommendation:* no; resume at the last completed day.
- **D-24 `v1` — Naming.** Who gets names: workers and houses (draft), only them,
  or also offices and markets? Name pools and duplicates?
- **D-25 `v1` — Autonomy priorities.** In what order does an adult choose between
  working, studying, building/upgrading, trading, and buying food? What makes a
  worker change jobs? *Recommendation:* survival first, then finish current
  studies, then the village's biggest shortage, then idle.

## Decision log

Record answers here, newest first. All other roles treat this as final.

| ID | Date | Decision | Replaces |
|----|------|----------|----------|
| D-26 | 2026-12-05 | Development happens on two Macs with a **private** git remote; the draft's "do not commit / one MacBook" constraint is replaced. Nothing is published publicly. Saves and databases are never committed. | Draft line 1 |
| D-27 | 2026-12-05 | Both Macs are targets. Minimum deployment target is **macOS 14**. The front-end Mac currently has no Xcode; installing it is her first milestone. | — |

D-26 and D-27 are settled; do not reopen them without the designer. They are
listed here because they override the original draft, which stays unedited as a
historical record.

## Balance tables to fill

Copy these into the decision log or a separate `balance.md` when filled. Use plain
numbers; the simulation reads them from one place.

**Buildings** (one row per building type per level; abbreviate levels if the
formula is uniform, but state the formula):

| Building | Level | Worker slots | Upgrade work-days | Wood | Iron | Stone | Notes |
|----------|-------|--------------|-------------------|------|------|-------|-------|
| office (all) | 1 | 1 | ❓ | ❓ | ❓ | ❓ | |
| office (all) | 2 | ❓ | ❓ | ❓ | ❓ | ❓ | |
| house | 1 | 2 residents | ❓ | ❓ | ❓ | ❓ | |
| house | 10 | 6 residents | — | — | — | — | max |
| main | 1 | 1 (queen) | ❓ | ❓ | ❓ | ❓ | no max |
| school | 1 | ❓ | ❓ | ❓ | ❓ | ❓ | |

**Skills:**

| Skill | Category | Work threshold | Effect per level | Max level |
|-------|----------|----------------|------------------|-----------|
| wood gathering | gathering | 10 | ❓ | ❓ |
| … | … | … | … | … |

**Daily economy:**

| Item | Value |
|------|-------|
| Food eaten per adult per day | ❓ |
| Food eaten per child per day | ❓ |
| Wage per worker per day | ❓ |
| Match-bonus (skill matches job) | ❓ |
| House tax per person per day | ❓ |
| Starting budget per adult | ❓ |
| Queen daily budget at main level 1 / 2 / 3 … | ❓ |
| Price of food / wood / iron / stone / luxury item | ❓ |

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

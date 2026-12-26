# Shared Glossary

Use these words in code, UI labels, tests and role documents. When a term is
missing, add it here first, then use it everywhere.

## Time

| Term | Meaning |
|------|---------|
| **Day** | One in-game day, numbered from 1. Always written "Day 12". |
| **Simulation minute** | The engine's unit for timed transitions and movement; an in-game day has 1,440 minutes (D-211/D-215). |
| **In-game day duration** | 15 real minutes at 1× speed (D-774). Pause stops the simulation clock. |
| **Speed** | Simulation-clock multiplier (1×, 2×, 5×, 60×). It changes how fast days pass, never what happens in a day. |

## People

| Term | Meaning |
|------|---------|
| **Worker** | A person in the village. If context allows either, say "adult worker". |
| **Adult** | A person allowed to work. A child becomes an adult at level 10 in any skill; only adults may work (D-77/D-343). |
| **Child** | A person who studies rather than works and lives in a house. A child may learn multiple skills; their age is their highest skill level. At skill level 10 they become an adult (D-343). School-age children may play after school (D-87). Counts against house capacity. |
| **Queen** | The unkillable, non-working resident of the main building. Spends money. |
| **Visitor** | The separately controlled person in walk-around mode; not an existing resident (D-524). |
| **Household** | All residents of one house, sharing the **household budget**. |
| **Household budget** | Money pooled by a house. Children cannot buy at markets (D-87). |
| **Tax** | One coin per assigned adult at 00:00 from the house budget to the queen; children owe none. Unpaid tax is house debt (D-226–D-238). |

## Places

| Term | Meaning |
|------|---------|
| **House** | A residential building (not a workplace). Has a randomly generated, optionally editable name, level, capacity, budget and inventory (D-58). |
| **Workplace** | Any building where workers are assigned. Never call a house a "worker building". |
| **Gathering office** | Wood, iron or stone gatherer office. |
| **Crafting building** | Forge, stone masonry, wood worker. Turns raw resources into goods. |
| **School** | Where workers learn skills; needs a teacher present to teach. Present at game start and never collapses from being unused. |
| **Market** | Where workers/queen buy and sell; must be built before trading can start. After the first is built, the last market never collapses from disuse; additional markets collapse after 2 unused days (D-432). |
| **Train station** | Permanent, indestructible station in each village; uses house-style architecture and has a regular bus-route stop (D-820/D-821). |
| **Castle** | The queen's home, previously called the main building; its level gives a village-wide farm and craft production bonus (D-342). The queen has no spending limit (D-91). Existing identifiers and saved names are unchanged (D-516). |

## Rules and data

| Term | Meaning |
|------|---------|
| **Skill** | One of 12 resident abilities: wood/iron/stone working, building efficiency, wood/iron/stone gathering, hunting, farming, trading, teaching and cooking. D-733 adds cooking to the original 11 (D-350). "Farming" is a skill learned at school, not a resource (D-344). |
| **Skill level** | Integer level for one skill; hard maximum 40 (D-73). Written `Wood 10`. |
| **Adulthood threshold** | Level 10 in any one skill makes a child an adult; adults can work with skill level 1 (D-77/D-343). |
| **Activity** | What a worker does during one day: gathering, crafting, building, studying, teaching, trading, hunting, farming (working at a farm), eating, idle. |
| **Farm** | A building where farmers work to produce food. Not a resource (D-344). |
| **Inventory** | Stored resources and items; ownership and storage locations follow `specs/resources-items.md`. Capacity for currency/resources is infinite (D-47). |
| **Resource** | wood, iron, stone, food, luxury goods. **Money** is separate. Farming is not a resource. |
| **Food subtype** | A descriptive storage/presentation category such as milk or eggs. Subtypes are not separate gameplay resources; gameplay uses the aggregate food amount (D-685). |
| **Money / coins** | Integer currency. Write `1,240 coins`. Never "many money". |
| **Wage** | The food payment for eligible teachers and builders; market sales are not wages (D-139/D-140/D-295). |
| **Price** | Money asked for an item at a market. |
| **Work-day** | One worker contributing one day to construction or upgrading. |
| **Progress** | Accumulated work-days toward an upgrade; lost after 2 idle days. |

## Engineering

| Term | Meaning |
|------|---------|
| **Engine / GameCore** | The Swift package with all rules. Contains no UI and no database code. |
| **World** | The complete mutable state of the village inside the engine. |
| **Snapshot** | An immutable value (`WorldSnapshot`) copied out of the engine for the UI. Never mutated by the UI. |
| **Event** | A dated line in the log: birth, death, upgrade completed, etc. |
| **Seed / RNG seed** | Number that makes randomness reproducible; stored in the save. |
| **Deterministic** | Same state + same seed ⇒ same next state. Required for tests and reloads. |
| **Save** | A local, independently selectable game state in Application Support. Autosaves occur at completed-day boundaries; switching or normal quit saves the exact state and game over saves immediately (D-152/D-211). |
| **Mock snapshot** | Hand-written fake data used by the front-end before the engine exists. |
| **Multiplayer session** | An opt-in local-network connection between players with separately saved villages; synchronization and authority rules are defined in `specs/multiplayer.md` before implementation. |
| **Soak test** | Long autonomous run (e.g. 30 days) checking stability. |

## Conventions

- Dates: `Day <n>`; never a real calendar date in game text.
- Skill categories: crafting (wood, iron, stone working), gathering (wood, iron,
  stone gathering), food (hunting, farming), support (building efficiency,
  trading, teaching) (D-350). Cooking was added separately in D-733; no
  category assignment is specified there.
- Money and resource amounts are integers; never show negative values.
- Percentages only in the UI, never stored in the database.
- Code identifiers in English; UI labels may be short ("Build", "Wood") but must
  match this glossary's nouns.

# Restaurants

Status: restaurant proposal recorded as D-724/D-725 (restaurants), with
accepted defaults and open details below. Cooking is separately decided by
D-733/D-735/D-736. See the build plan for implementation and verification.

## Proposed rules (user input)

- New eating location in addition to existing household eating locations (dining room/garden): restaurant.
- New school skill: Cooking (`Koken`).
- D-733 adds Cooking to the school skills; D-735 also permits automatic
  selection when a child does not yet know it.
- Cooking is learned like other skills (children can learn it). Same max level as other skills (40). Reaching Cooking level 10 is the work/build threshold.
- D-736: one randomly selected adult present at home earns 1 Cooking XP per
  prepared evening meal. A meal prepared later for a returning resident earns
  another 1 XP. Simultaneous returning household members share a meal; no adult
  present means no Cooking XP, without changing existing food consumption.
- When someone reaches Cooking skill level 10, a restaurant can be built and someone with Cooking skill level 10 can work in a restaurant.
- A restaurant is open from 16:00 to 22:00.
- If someone works in a restaurant, they do not need to eat that evening (they eat for free). This is not a missed meal. The worker does not need to eat with their household that evening (household eats without them). It costs the worker no food and no money (secretly eats leftovers).
- Someone who worked or learned in school during the day can therefore work in a restaurant after school.
- When there is a restaurant, a household as a whole can decide to go to a restaurant to eat that evening. In that case the meal costs them no food, only money.
- Choice rules (user): useful when they have enough money; if they have no food at home but do have enough money, going out to eat can be a choice; or when they have a party (later feature). Available place in a restaurant is also important. Household coordination happens at breakfast (same moment as other household coordination such as who works where). If there is too little food, the household aligns at breakfast how to get food that day. If restaurant choice is unclear/too much hassle (e.g. multiple restaurants), they cook at home.
- Price/payment: 50 coins per person in the household. The money is split equally among the restaurant employees.
- Food/stock: 200 food per household to welcome. Food comes from the stocks of the villagers who work there. Working villagers take enough food from home to the restaurant; leftovers are taken back home. If workers bring too little food stock, the restaurant cannot open that day (household should coordinate at breakfast). Food subcategory composition comes later when restaurant themes and recipes are defined.
- Capacity:
  - Level 1: space for 1 household to eat (1 table, one full household per table).
  - Per 5 levels: +1 table (space for one more full household).
  - After level 10: restaurant also has a terrace so there is more space for eating households.
  - Space layout: first a downstairs indoor room, then a terrace; if still not enough space, add floors reachable by stairs.
- Every restaurant has a kitchen room (same as castle kitchen, also with NPC cooks).
- The figure with the required skill level works in the kitchen / handles tables one by one etc. The skilled worker is the villager worker; NPC cooks remain simple/dumb castle-kitchen-style cooks.
- The full eating interaction for a household lasts 1 hour; after that they go home.

## Capacity calculation (accepted proposal)

Restaurant follows normal workplace max level 20. "+1 table per 5 levels" interpreted as: level 1 base + one extra at levels 5,10,15,20.
- Level 1: 1 table
- Level 5: 2 tables
- Level 10: 3 tables
- Level 15: 4 tables
- Level 20: 5 tables (maximum)

Max 5 household-tables at max level. Space layout per user: first downstairs indoor room, then terrace (after level 10), then extra floors reachable by stairs if still not enough space. Each room fits 2 tables (each table seats a full household). Mapping for 5 tables: downstairs 2, terrace 2, one extra floor 1.

## Accepted defaults (user accepted assistant suggestions)

- Max level: 20 (same as other workplaces).
- Capacity breakpoints: 1/5/10/15/20 as above.
- Build data/workplaces: follow existing workplace rules/patterns (cost/time/footprint/upgrade/worker-slot growth) as already defined for workplaces.
- "Enough money" threshold: at least 50 coins × number of persons in the household.
- NPC cooks: 3 decorative NPC cooks, same presentation style as castle kitchen (`StaffRole.chef`), no name/identity gameplay.
- Free worker meal covers the evening meal (18:00) and counts as eaten (no missed meal).

## Open points to decide before implementation

- Household choice rule details: tie-breaking when multiple restaurants exist and distance/travel limit; where existing order rules apply, follow them.
- When all restaurants/full: no place, household has bad luck (falls back to normal options).
- Restaurant cannot open that day when workers brought too little food stock (breakfast coordination is intended behavior/detail).
- Save/contract impact (`World`/snapshot/schemaVersion), events/logging, and tests.

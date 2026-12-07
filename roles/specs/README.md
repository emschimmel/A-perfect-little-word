# Gameplay specs (proposal)

Purpose: make gameplay manageable by splitting rules into small, element-specific specs with shared properties.

## Status labels
- `Proposed` = written down, needs designer confirmation (D-xx)
- `Confirmed` = decided in `roles/01-game-designer.md`
- `Implemented` = engine/UI/persistence matches spec

## Canonical sources
- Rules/decisions: `../01-game-designer.md` (decision log is authoritative)
- UI data shape: `../shared/data-contract.md`
- Vocabulary: `../shared/glossary.md`
- This folder: element specs that reference D-xx decisions; no silent new rules.

## Spec index
- `shared-entities.md` — confirmed shared properties, IDs and naming
- `day-night-schedule.md` — village clock, sun up/down, day/night behavior
- `save-time-controls.md` — clock, pause/speed, multiple saves and recovery
- `world-map-layout.md` — map layout/visibility/zoom-pan behavior
- `travel-distances.md` — shared movement, distances, reachability and open travel rules
- `queen.md` — queen role, shopping and strictness/autonomy
- `buildings.md` — confirmed core building use, vacancy and collapse; construction dependencies remain open
- `houses.md` — housing, household rules, collapse/adoption constraints
- `construction-upgrades.md` — build/upgrade costs, duration, levels
- `skills.md` — confirmed core skill effects, growth and learning; cross-system dependencies remain open
- `professions.md` — jobs/assignments and queen influence
- `jobs-assignment-ai.md` — autonomous assignment and queen strictness
- `population-lifecycle.md` — birth, aging, death, adoption
- `needs-food-health.md` — food needs, starvation, no-house rules
- `economy-money.md` — currency flow, wages, taxes, prices
- `resources-items.md` — resources/items and storage categories
- `crafted-goods.md` — crafted product catalog, tools and material requirements
- `gathering-discovery.md` — resource objects, collection, discovery and growth
- `production-rates.md` — production/crafting/farm rates
- `balance.md` — confirmed values and open balance tables
- `farms.md` — confirmed core farm types, care, production and failure; shared dependencies remain open
- `chickens.md` — coops, hens, roosters, chicks and egg rules
- `cats-and-mice.md` — decided cat and mouse behavior and shared travel dependencies
- `animals-wildlife.md` — wild animals and fish; links to animal-specific specs
- `market.md` — buying/selling visibility and rules
- `school-playground.md` — school hours, playground after school
- `events-log.md` — decided event catalog, localization, settings and notifications
- `castle-court.md` — proposed castle map scene, interior rooms/navigation, bridge timing and jester tracker; D-343/D-344/D-346/D-347 confirmed, remaining Q-C03–Q-C09 open
- `building-customization.md` — proposed door-popup color picker and five house skins; open decisions Q-BC01–Q-BC08
- `seasons.md` — proposed seasonal visuals, weather, umbrella gear and winter/spring activities; season length/start confirmed (D-345), remaining Q-S02–Q-S11 open

## Rule for new gameplay details
1. Add/confirm rule in `../01-game-designer.md` (D-xx, or `TODO(design)` if unknown).
2. Update the element spec here.
3. If UI/sim needs data, add required fields to `../shared/data-contract.md` (bump version) and mock data.

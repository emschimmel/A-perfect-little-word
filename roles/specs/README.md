# Gameplay specs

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
- `day-night-schedule.md` — village clock, sun up/down, day/night behavior. Decided (D-397/D-398)
- `save-time-controls.md` — clock, pause/speed, multiple saves and recovery
- `world-map-layout.md` — map layout/visibility/zoom-pan behavior; decided (D-381)
- `risk-level.md` — risk levels (general and per house), weights per queen
  strictness, extremely strict queen economics. Decided (D-417–D-425).
- `map-3d.md` — 3D village map and camera. Decided (D-401)
- `travel-distances.md` — shared movement, distances and reachability. Decided (D-392)
- `walk-around.md` — visitor movement, interiors, actions, conversations,
- `local-ai-chat.md` — simple local-only AI chat setup/fallback for Walk Around.
  resident instructions and market purchases. Decided (D-524–D-614)
- `scavenger-hunt.md` — optional daily Walk-mode scavenger hunt (5 daytime
  quests, rewards, hidden search items). Decided (D-625–D-628); not built.
- `queen.md` — queen role, shopping and strictness/autonomy. Decided (D-397/D-398)
- `person-mood.md` — proposed three-state person mood indicator; display request
  recorded, simulation rules remain `TODO(design)`
- `buildings.md` — confirmed core building use, vacancy and collapse; Decided (D-398)
- `houses.md` — housing, household rules, collapse/adoption constraints; decided (D-385)
- `construction-upgrades.md` — build/upgrade costs, duration, levels. Decided (D-386)
- `skills.md` — confirmed core skill effects, growth and learning. Decided
  (D-396)
- `professions.md` — jobs/assignments and queen influence. Decided (D-396)
- `jobs-assignment-ai.md` — autonomous assignment and queen strictness. Decided (D-387)
- `population-lifecycle.md` — birth, aging, death, adoption. Decided (D-389)
- `needs-food-health.md` — food needs, starvation, no-house rules. Decided (D-397/D-398)
- `economy-money.md` — currency flow, wages, taxes, prices. Decided (D-391)
- `resources-items.md` — resources/items and storage categories; decided (D-380/D-685)
- `crafted-goods.md` — crafted product catalog, tools and material requirements. Decided (D-396)
- `gathering-discovery.md` — resource objects, collection, discovery and growth. Decided (D-393)
- `production-rates.md` — production/crafting/farm rates. Decided (D-396)
- `balance.md` — confirmed values and open balance tables. Decided (D-396)
- `farms.md` — confirmed core farm types, care, production and failure; Decided (D-398)
- `chickens.md` — coops, hens, roosters, chicks and egg rules. Decided (D-395)
- `cats-and-mice.md` — decided cat and mouse behavior and shared travel dependencies
- `animals-wildlife.md` — wild animals and fish; links to animal-specific specs. Decided (D-397/D-398)
- `meadows.md` — meadows and horse interaction (D-720, meadows); riding
  accepted for implementation (D-723, horse riding).
- `bus-stops.md` — bus service and visitor boarding rules (D-721/D-722,
  bus); clarified by D-725–D-746 and feast transition D-747.
- `restaurants.md` — restaurant rules (D-724/D-725/D-749–D-752) and Cooking
  skill (D-733/D-735/D-736).
- `feast.md` — end-of-season feast rules (D-726/D-747–D-748/D-753–D-756).
- `kermis.md` — partly decided annual spring fair with a Walk-mode roller coaster,
  carousel, food stalls, visible souvenirs and a weekly-newspaper advertisement;
  operational design decisions remain open.
- `hotel.md` — permanent hotel building and Walk-mode overnight stay
  (D-765–D-770); running-app acceptance remains open.
- `multiplayer.md` — local-network discovery and metadata-only connection
  pattern (D-818/D-819), permanent house-style train station and regular bus
  stop (D-820/D-821), and two-village host-left rail layout (D-826);
  synchronization, authority, rail travel and shared-sleep decisions remain
  open.
- `lan-web-frontend.md` — local-network web frontend alongside the macOS app
  (D-908/D-909). Separate-play browser access on LAN; exclusive game lock,
  server-side saves, and 3D web map required; implementation details open.
- `market.md` — buying/selling visibility and rules. Decided (D-388)
- `school-playground.md` — school hours, playground after school. Decided (D-394/D-481)
- `events-log.md` — decided event catalog, localization, settings and notifications
- `weekly-newspaper.md` — weekly Walk-mode newspaper and voluntary emergency
  gifts (D-800–D-812); not implemented.
- `castle-court.md` — decided castle map scene, interior rooms/navigation, bridge timing and jester (D-343–D-347, D-367–D-375); Q-C03–Q-C09 closed
- `building-customization.md` — decided (D-365, D-376): wall/roof colour, map layout and five house skins in the door popup; Q-BC01–Q-BC08 closed
- `seasons.md` — seasonal visuals, weather, umbrella gear and winter/spring activities; decided (D-345, D-390/D-402)

## Rule for new gameplay details
1. Add/confirm rule in `../01-game-designer.md` (D-xx, or `TODO(design)` if unknown).
2. Update the element spec here.
3. If UI/sim needs data, add required fields to `../shared/data-contract.md` (bump version) and mock data.

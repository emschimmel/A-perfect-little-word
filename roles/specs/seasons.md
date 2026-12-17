# Seasons

Status: `Decided` (D-345, D-390). Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## Requirement map

| ID | Requirement | Technical form | Layer |
|----|-------------|----------------|-------|
| S-01 | Summer is sunny; the game starts on Summer Day 1 | `Season.summer`, `Weather.sunny`, green tree palette; `SeasonResolver.startingSeason`/`startingDay` (D-345) | Presentation + calendar |
| S-02 | Summer has optional swimmers in the pond | `SeasonView.hasPondSwimmers` supplied by engine/mock; no player toggle in v1 | Presentation |
| S-03 | Autumn trees are yellow/brown/red, with fallen leaves | `TreePalette.autumn`, `SeasonView.hasFallenLeaves` | Presentation |
| S-04 | Autumn has a chance of rain or storm | `SeasonWeatherChances` supplied by engine; `Weather.rain`/`.storm`; values | Weather state |
| S-05 | In rain/storm NPCs outdoors use an umbrella | Fixed visual gear, not a purchased or consumed item (D-390) | Presentation |
| S-06 | Winter has snow on the ground | `SeasonView.hasSnowCover` | Presentation |
| S-07 | Winter pond is frozen | `SeasonView.isPondFrozen` | Presentation |
| S-08 | Winter trees are bare | `TreePalette.bare` | Presentation |
| S-09 | Kids sled on snow hills | Cosmetic; no simulated participants (D-390) | Presentation |
| S-10 | Skating on the frozen pond | Cosmetic; no simulated participants (D-390) | Presentation |
| S-11 | Snowball fights | Cosmetic; no simulated participants (D-390) | Presentation |
| S-12 | Chance of slipping/falling in winter | `SeasonView.slipChance`; 75% at -10 to 0% at 0 (D-390) | Gameplay |
| S-13 | Spring has no snow | `Season.spring` profile sets `hasSnowCover = false` | Presentation |
| S-14 | Spring has bird nests in trees | `SeasonView.hasBirdNests` | Presentation |
| S-15 | Spring has rain, with umbrellas | Same resolver as S-04/S-05 for `Season.spring` | Weather state |
| S-16 | Spring has more baby animals | Visual only, no reproduction boost (D-390) | Presentation |

## Season cycle

Order: `summer → autumn → winter → spring → summer`. Each season lasts 20
in-game days; the game starts on Summer Day 1 (D-345). `SeasonResolver` exposes
`daysPerSeason = 20`, `startingSeason = .summer` and `startingDay = 1`. Season
length interacts with D-215's 24-hour day and the day/night clock; no new clock is
introduced.

| Day range | Season |
|-----------|--------|
| 1–20 | Summer |
| 21–40 | Autumn |
| 41–60 | Winter |
| 61–80 | Spring |
| 81–100 | Summer (next cycle) |

| Season | Tree palette | Snow | Pond | Rain/storm | nests |
|--------|--------------|------|------|------------|-------|
| Summer | green | no | open, optional swimmers | no | no |
| Autumn | yellow/brown/red | no | open | allowed | no |
| Winter | bare | yes | frozen | no | no |
| Spring | green | no | open | allowed | yes |

All fields are engine-provided display values; the view does not derive them
from the day number.

## Weather

Weather and temperature change at 03:00, 09:00, 15:00 and 21:00 (D-390).
Good weather occurs in every season; autumn and spring also have rain and
storm, winter can have snow and summer can have heatwaves. Rain is 20% and
storm 5% per change in autumn/spring (D-390); snow and heatwave are each 20%
in their respective season (D-402). Weather is seeded.

Rain and storm show umbrellas on NPCs outdoors, including at night. Umbrellas
are visual gear, not items that are bought, assigned or consumed (D-390).

## Activities

| Activity | Season | Participant source | State owner |
|----------|--------|--------------------|-------------|
| Swimming | Summer | `hasPondSwimmers` boolean, no named swimmers | Presentation |
| Sledding | Winter | Cosmetic only | Presentation |
| Skating | Winter | Cosmetic only | Presentation |
| Snowball fight | Winter | Cosmetic only | Presentation |

Per D-390 all these activities are cosmetic; views must not create simulated
participants or affect their positions, schedules or events.

## Seasonal surprises

The user requests visual-only details initially. The map and its outdoor Walk
view add spring wildflowers around trees and drifting autumn leaves. Moving
residents leave short-lived visual footprints near snowy roads; rain and storms
create temporary puddles on roads. A child crossing a puddle can briefly appear
to stop and splash before visually catching up to the unchanged simulation
position. When snow covers the ground, nearby outdoor children can visibly
throw snowballs towards one another; this is only an animation, with no
simulated play, hits or route changes. Traces fade after approximately five real
seconds while the scene runs and pause with it. Snow cover already remains
throughout winter under D-390, including after snowfall ends; no accumulation
or melting simulation has been added. Traces are transient, not saved, and
disappear when their scene is destroyed. Flowers and leaves are not gatherable.
These details do not change simulation state, stock, events or movement.
Running-app appearance and interaction checks remain open.

## Data types

The current data types are in
[`WorldSnapshot.swift`](../../GameCore/Sources/GameCore/WorldSnapshot.swift)
and weather calculations are in
[`WorldCalendar.swift`](../../GameCore/Sources/GameCore/WorldCalendar.swift).
No SwiftUI or SQLite types cross the boundary; the UI does not calculate rules.

## Contract delta — applied in v5 (D-399)

See `roles/shared/data-contract.md` v5 and `WorldSnapshot.swift`. The sketch below is the original proposal; it adds:

```swift
public var season: SeasonView
```

The current shape and version are in the data contract. Implementation and
verification status are tracked in the build plan.

## Closed questions (D-390)

| ID | Decision |
|----|----------|
| ✅ Q-S01 | D-345: 20 in-game days per season; the game starts on Summer Day 1. |
| ✅ Q-S02 | Rain/storm is rolled per weather change (every 6 in-game hours, seeded): autumn and spring 20% rain, 5% storm; none in summer or winter. |
| ✅ Q-S03 | Storm has no effect beyond visuals. |
| ✅ Q-S04 | Swimmers are a fixed visual detail with no game rule and no player toggle. |
| ✅ Q-S05 | Umbrellas are fixed visual gear, not an item. |
| ✅ Q-S06/S07 | Sledding, skating and snowball fights are cosmetic; no simulated participants. |
| ✅ Q-S08 | Winter slip chance 75% at -10 degrees and below, 0% at 0 and above, linear in between, per outdoor worker per weather change; no injury or lost work; a person in transit arrives a few minutes later, with an event logged. People leave slightly earlier in winter (D-410). |
| ✅ Q-S09 | Spring baby animals are visual only. |
| ✅ Q-S10 | Pond state has no effect on fish (D-89) or movement. |
| ✅ Q-S11 | Umbrellas show only outdoors, also at night; seasons change at 00:00 of day 21, 41, 61 and 81. |

## Weather types and temperature (D-390)

- Types: good weather (every season), rain and storm (autumn, spring), snow
  (winter only), heatwave (summer only).
- Temperature is seeded per weather change, in whole degrees: winter 2 to -5
  (snow -5 to -10), autumn 2 to 16, summer 16 to 25 (heatwave 25 to 35),
  spring 2 to 16.
- Weather and temperature change every 6 in-game hours; the first change of
  the day is at 03:00.
- The night is always 10 degrees colder than the day, on top of the season
  value, so it can fall below the season minimum.
- The heatwave tans villagers slightly (visual only). The mockup shows the
  temperature next to the clock; the real UI reads it from the snapshot.
- Season, weather, temperature and slip events are in the current contract
  (introduced in v5, D-399).

## Acceptance scenarios

| ID | Scenario | Expected result |
|----|----------|-----------------|
| T-S01 | Each season loaded from mock data | Day 1 is summer; days 1–20, 21–40, 41–60 and 61–80 select summer, autumn, winter and spring; palette, ground, pond and tree visuals match the table |
| T-S02 | Rain/storm in autumn or spring | All visible NPCs show an umbrella; no item is consumed |
| T-S03 | Summer without swimmers and with swimmers | Both states render from `hasPondSwimmers` only |
| T-S04 | Winter | Snow ground, bare trees, frozen pond; activity badges only from snapshot |
| T-S05 | Deterministic weather | Same seed and weather-change time give the same weather |
| T-S06 | Spring | No snow, bird nests visible, rain uses umbrellas |
| T-S07 | Save/reload | Season, weather and supplied chances return unchanged |
| T-S08 | Contract boundary | Current snapshot and mock compile; no new `BuildingType` or `ResourceKind` case |

## Verification

| Check | Result |
|-------|--------|
| `swiftc -typecheck`, macOS 14 target, new model + SwiftUI files | ✅ no errors |
| Pure assertions (cycle, weather determinism, profiles) | ✅ pass |
| Original prototype test | Historical evidence only; current package test status is in the build plan |
| Running window / visual check | Not established by the original prototype; see the build plan |

## Snow and heatwave chance (D-402)

Per weather change: 20% snow in winter and 20% heatwave in summer; otherwise good weather.

## Sources

- Designer requirements, 2026-12-07.
- [`day-night-schedule.md`](day-night-schedule.md): D-215 day clock; D-345 fixes season length at 20 days.
- [`world-map-layout.md`](world-map-layout.md): pond, fish and map visuals.
- [`animals-wildlife.md`](animals-wildlife.md): fish are decorative (D-89); pond state interaction is open.
- [`../04-front-end-developer.md`](../04-front-end-developer.md): UI reads snapshots and computes no rules.

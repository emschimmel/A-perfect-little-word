# v1 build plan

## Progress

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs | 10% | 97% | 🔶 Decisions through D-481 recorded; E1 shortage thresholds and capacity ties remain open. |
| 0, 1, 5 Prerequisites, packages and app build script | 5% | 100% | ✅ In place. |
| 2, 3 Rules and engine | 35% | 94% | 🔶 M1 implementation and automated checks passed; its real-window verification remains blocked. E1 remains open; E2 is complete. |
| 4 Persistence | 15% | 85% | 🔶 Automated quit, switching, backup and recovery tests pass; real-crash and running-app checks remain open. |
| 6 Front-end | 25% | 88% | 🔶 Map, interiors, navigation and F1 playground integration are implemented; real-window visual checks remain open. |
| 7 Integration, QA and balance | 10% | 55% | 🔶 Package suites and 30/100-day soaks passed; scenario coverage, real-window checks and playtesting remain open. |
| **Total** | **100%** | **about 88%** | 🔶 **Not complete** |

These are rough effort estimates reassessed on 2026-12-10, not measured
coverage or a delivery forecast. The weighted total is 87.85%, rounded to 88%.
The lower estimate than before reflects open decisions and unverified manual
work previously counted too optimistically, not loss of completed work.

Closing phase: do not introduce new features. Complete the agreed behavior and
verification below; an interrupted jester performance gives no mood boost.

## Open work in dependency order

Dependencies are listed explicitly; tasks without a dependency can be started
independently. Prioritize **markets and queen** before unrelated engine work.
Each task closes only when its implementation and relevant regression tests
are complete.

| ID | Open task and completion criteria | Depends on |
|----|-----------------------------------|------------|
| E1 | **In progress.** Morning production choices now record capacity-blocked preferences rather than a skill proxy; daily records and streaks survive reload, and the actual morning/day-end path has a two-day reload regression. Farm estimates count required items through the next slot; forge shortage includes nail needs. Farm types share food, farming skill and capacity (D-303/D-338). Product shortages still use current partial signals, not yesterday's product-specific stock and sales; generic `goods` does not identify furniture or decorations and the market does not sell them. The D-387/D-451 shortage threshold and D-452 equal-time tie remain open designer questions. Verify other assignment branches and integrated T-172 before closing. | — |
| E3 | Review remaining non-market `TODO(design)` placeholders against the decision log: animal route weight and chicken timing/group movement; adult moves and household expansion; work/study, seller selection and food-related choices; housing priority and economic-value proxies. Remove stale markers, implement already-decided behavior, and ask only about genuinely blocking choices. Preserve the fixed risk balance (D-462). | — |
| E4 | Complete any decided behavior uncovered by E3, including chicken foraging edge cases and remaining occupancy/detail data. Add relevant deterministic, boundary and save/reload tests. | E3 |
| F1 | **Implementation complete; real-window visual verification outstanding.** Castle rooms, beds and occupancy are in place. Attending children now play after school and leave for dinner under D-481; snapshots expose their presence. Existing scene/navigation checks passed 31 App tests and the related GameCore run passed 44 tests. A usable app window could not be obtained, so real-window visual checks are not claimed. | — |
| P1 | Automated tests cover exact quit and switching, failed quit, completed-day and game-over backups, and simulated crash artifacts. Verify normal quit/switch in a running app and recovery after a real crash using a separate test game. Preserve existing user data. No legacy-save migration is required for the previously unused app. | — |
| QA | Run current GameCore, Persistence and App package checks; execute applicable QA scenarios and fresh/reloaded 30-day soaks, check no impossible or negative states, and playtest the agreed balance. Record failures and unchecked scenarios; fix and rerun affected checks. | M1, E1, E2, E4, F1, P1 |

E1 morning-choice integration follow-up:

Production candidate selection, priority scoring, seeded ties, fallback,
forecast isolation and persisted daily records are implemented. The separate
early teacher, student, seller and builder assignment paths still need review
against the same preferred-choice semantics. The shortage signal remains
partial, so E1 is not complete. Missing workplace types no longer count as
full under D-449; the separate demand path for the first workplace of a type
still needs implementation. The targeted WorkplaceCapacity, Construction and
Tools run passed 68 tests, but does not replace integrated T-172.

Latest integrated runs: GameCore 364 tests after the queen-visit correction,
App 97 tests after the quit regression, and Persistence 22 tests passed.
The latest targeted M1 run passed 145 tests. The GameCore run included 30-day
and longer seeded soaks. The isolated test app launched earlier with a separate
save root and preferences, but bridge, jester,
treasury and visiting-queen displays have not been visually verified.

The map presentation now uses smaller, rounded buildings, brighter ground,
road-stone details and more expressive residents without changing grid positions.
`MapSceneTests` passed; the appearance still needs a real-window visual check.
The map has zoom, pan and rotation controls and a low camera angle usable while
following; it is not a full street view. Animal figures now have more distinct
features. The App suite passed 97 tests and the GameCore suite passed 364 tests
after the queen-visit changes; Persistence passed 22 tests.

Animal-rule review fixed orphan-hen selection and added regressions for route
weight, group selection and movement fallback (23 targeted tests passed).
The obsolete animal route-weight design marker was removed: D-474 already
decides the existing 50% value.
Orphan behavior with a full hen group or no hen remains a designer question;
E3 is not complete.

Castle interiors now include staff beds and sleeping poses for the queen and
jester; their room presence follows the snapshot. Ten targeted tests passed.
The snapshot does not identify a visiting worker's castle room, so the UI does
not invent one. F1's real-window visual checks remain outstanding.

The queen-visit audit found that occupied farms were excluded despite D-454
covering workplaces. Farm visits and their destination display were corrected;
the targeted queen, market and wage run passed 141 tests and the workplace
and navigation run passed 13 tests; the full App and GameCore suites passed
after the correction. An isolated mock app process was started
with its own bundle identifier and save root, but no usable window was observed;
macOS denied accessibility access to the inspection process. The real-window
M1 checks therefore remain unverified. A separate rendered `NSWindow` test
does verify map rendering and castle selection; bridge animation, jester,
treasury and queen-follow checks are otherwise scene/state checks, not visual
confirmation of the app.

P1: an isolated controller/delegate test now covers exact quit state and refusal
to terminate after a save failure. Existing tests cover switching, backup
rotation, corruption and simulated crash artifacts; neither actual app quit
nor process-crash recovery has been verified in a running app.

T-120 and T-171 have automated scenario coverage. Additional T-120 regressions
verify that late wage payment creates no tax or debt when the original house
has collapsed or there was no assigned house, including save/reload.
The market and non-market visit suites passed 78 targeted tests, including
additional seeded visit and once-per-day checks. T-170, T-173–T-175 retain
specific remaining coverage or UI checks recorded in the QA brief.

Market reservation work: closing and failed/overdue departures release stock
through the clock; death uses the existing death settlement. The market
regressions cover goods, proceeds, tax debt, closing and save/reload. The typed
stock comment was obsolete; the D-462 risk balance stays fixed. Material and
tool reserves, purchase ordering, builder-level fallback and reserve pricing
remain implementation choices recorded in the designer brief, not new rules.
The late-interruption regression now runs: a returning seller continues after
18:00 and across midnight, with unsettled proceeds retained through the next
morning and save/reload. Tests also cover death and a midnight move without
transferring the original household's goods. The normal morning selection and
winter-slip timing do not currently produce the injected late outbound case.

# v1 build plan

## Progress

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs | 10% | 100% | ✅ Decisions through D-480 recorded; review remaining design placeholders against them. |
| 0, 1, 5 Prerequisites, packages and app build script | 5% | 100% | ✅ In place. |
| 2, 3 Rules and engine | 35% | 98% | 🔶 M1, workplace capacity and tool-priority changes are not yet fully integrated and verified. |
| 4 Persistence | 15% | 92% | 🔶 Real-crash and running-app recovery checks remain open. |
| 6 Front-end | 25% | 95% | 🔶 Map presentation and controls are being revised; integration and real-window checks remain. |
| 7 Integration, QA and balance | 10% | 45% | 🔶 Full verification and playtesting remain open. |
| **Total** | **100%** | **about 91%** | 🔶 **Not complete** |

Percentages are the previous rough effort estimates from 2026-12-08, not
measured completion or an updated assessment of the current worktree. Reassess
them after the market and queen audit.

Closing phase: do not introduce new features. Complete the agreed behavior and
verification below; an interrupted jester performance gives no mood boost.

## Open work in dependency order

Dependencies are listed explicitly; tasks without a dependency can be started
independently. Prioritize **markets and queen** before unrelated engine work.
Each task closes only when its implementation and relevant regression tests
are complete.

| ID | Open task and completion criteria | Depends on |
|----|-----------------------------------|------------|
| M1 | **In progress; finish and verify within M1.** Reservation release, interrupted returns, late wage funding, jester decision effects and provisional tax forecasts have targeted regression coverage. The provisional assignment no longer advances saved RNG; the actual exemption draw still does. Known wage shortages are checked before the final choice and the D-391 morning claim protects available food, subject to D-305 meal priorities. Targeted M1 selections passed 224 and 24 tests; integration and full-suite verification remain. Complete the market-placeholder and queen-visit audit. Run T-120 and T-170/T-171/T-173–T-175 and real-window bridge, jester, treasury and queen-navigation checks on the development Mac; fix failures before closing. | — |
| E1 | **In progress.** Morning production choices now record capacity-blocked preferences rather than a skill proxy; daily records and streaks survive reload, and the actual morning/day-end path has a two-day reload regression. Farm estimates count required items through the next slot; forge shortage includes nail needs. Farm types share food, farming skill and capacity (D-303/D-338). Product shortages still use current partial signals, not yesterday's product-specific stock and sales; generic `goods` does not identify furniture or decorations and the market does not sell them. The D-387/D-451 shortage threshold and D-452 equal-time tie remain open designer questions. Verify other assignment branches and integrated T-172 before closing. | — |
| E2 | **Complete.** Iron-crafting product selection happens after morning job assignments and uses job-aware demand ranking. All 16 `ToolsTests`, including competing crafters, the formerly failing priority case and save/reload checks, passed; the integrated GameCore suite also passed (D-427 Q17). | — |
| E3 | Review remaining non-market `TODO(design)` placeholders against the decision log: animal route weight and chicken timing/group movement; adult moves and household expansion; work/study, seller selection and food-related choices; housing priority and economic-value proxies. Remove stale markers, implement already-decided behavior, and ask only about genuinely blocking choices. Preserve the fixed risk balance (D-462). | — |
| E4 | Complete any decided behavior uncovered by E3, including chicken foraging edge cases and remaining occupancy/detail data. Add relevant deterministic, boundary and save/reload tests. | E3 |
| F1 | Complete remaining castle room/bed placement, occupancy and playground occupant integration; check house and school interiors, walking, popup transitions and following in a real window. Fix discrepancies. | — |
| P1 | Verify exact saves on normal quit and game switching, completed-day and game-over backups, and recovery after a real crash using a separate test game. Preserve existing user data. No legacy-save migration is required for the previously unused app. | — |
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

Latest integrated runs after the latest queen-visit changes: GameCore 364 tests,
App 96 tests and Persistence 21 tests passed. The GameCore run included 30-day
and longer seeded soaks. The isolated test app launched earlier with a separate
save root and preferences, but bridge, jester,
treasury and visiting-queen displays have not been visually verified.

The map presentation now uses smaller, rounded buildings, brighter ground,
road-stone details and more expressive residents without changing grid positions.
`MapSceneTests` passed; the appearance still needs a real-window visual check.
The map has zoom, pan and rotation controls and a low camera angle usable while
following; it is not a full street view. Animal figures now have more distinct
features. The App suite passed 96 tests and the GameCore suite passed 364 tests
after the latest queen-visit changes; Persistence passed 21 tests before them.

Animal-rule review fixed orphan-hen selection and added regressions for route
weight, group selection and movement fallback (23 targeted tests passed).
Orphan behavior with a full hen group or no hen remains a designer question;
E3 is not complete.

Castle interiors now include staff beds and sleeping poses for the queen and
jester; their room presence follows the snapshot. Ten targeted tests passed.
The snapshot does not identify a visiting worker's castle room, so the UI does
not invent one. F1 still needs the remaining integration and visual checks.

The queen-visit audit found that occupied farms were excluded despite D-454
covering workplaces. Farm visits and their destination display were corrected;
the targeted queen, market and wage run passed 141 tests and the workplace
and navigation run passed 13 tests; the full App and GameCore suites passed
after the correction. An isolated mock app process was started
with its own bundle identifier and save root, but no usable window was observed;
macOS denied accessibility access to the inspection process. The real-window
M1 checks therefore remain unverified.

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
M1 remains open for its other criteria.

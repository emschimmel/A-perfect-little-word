# v1 build plan

## Progress

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs | 10% | 97% | 🔶 Decisions through D-488 recorded; other implementation choices remain open. |
| 0, 1, 5 Prerequisites, packages and app build script | 5% | 100% | ✅ In place. |
| 2, 3 Rules and engine | 35% | 94% | 🔶 M1 implementation and automated checks passed; its real-window verification remains blocked. E1 remains open; E2 is complete. |
| 4 Persistence | 15% | 85% | 🔶 Automated quit, switching, backup and recovery tests pass; real-crash and running-app checks remain open. |
| 6 Front-end | 25% | 88% | 🔶 Map, interiors, navigation and F1 playground integration are implemented; real-window visual checks remain open. |
| 7 Integration, QA and balance | 10% | 55% | 🔶 The latest 100-day risk result meets the revised D-488 limit; real-window checks and playtesting remain open. |
| **Total** | **100%** | **about 88%** | 🔶 **Not complete** |

These are rough effort estimates reassessed on 2026-12-10, not measured
coverage or a delivery forecast. The weighted total is 87.85%, rounded to 88%.
The lower estimate than before reflects open decisions and unverified manual
work previously counted too optimistically, not loss of completed work.

Closing phase: do not introduce new features. Complete the agreed behavior and
verification below; an interrupted jester performance gives no mood boost.
Current pass: finish E1's existing construction/assignment verification,
resolve already-decided E3/E4 work, and attempt the outstanding isolated
running-app checks. Keep unresolved design and unavailable visual checks open.

Latest popup feedback: building popups show their type and interior together,
with resident locations and structured details; the castle overview uses the
available queen and staff data. The map has an open market, a distinctive coop
and additional workplace decoration. The six map layouts can be selected and
saved, with themed house and workplace details. Decorative street lamps and
small gardens appear beside roads; lamps glow at night and greenery reflects
the season. Houses now have an independent skin selector and saved skin state;
castle inventory beyond queen food and individual staff identities/visitor
rooms are not exposed by the snapshot. The menus are labeled, themed exterior
details and school subject signs have been added, chickens can appear inside
the coop at night, and mouse-drag vertical direction has been corrected.
Visual checks of these changes remain open. This update does not close F1 or
alter the progress estimates.

## Open work in dependency order

Dependencies are listed explicitly; tasks without a dependency can be started
independently. Prioritize **markets and queen** before unrelated engine work.
Each task closes only when its implementation and relevant regression tests
are complete.

| ID | Open task and completion criteria | Depends on |
|----|-----------------------------------|------------|
| E1 | **In progress.** Morning production choices record capacity-blocked preferences; daily records and streaks survive reload. Product shortages follow D-482–D-486; D-487 enables the first workplace of a missing type. Completed extra capacity clears its demand streak; unreachable places no longer count as available fallback. Early teacher, student, seller and builder paths now also evaluate blocked production preferences. The existing T-172 test covers the teacher route, day progression and reload; complete integrated verification remains open. | — |
| E3 | Review remaining non-market `TODO(design)` placeholders against the decision log: adult moves and household expansion; work/study, seller selection and food-related choices; housing priority and economic-value proxies. D-474–D-479 are implemented. Cats now select reachable destinations within their roaming area and are placed at the former entrance after a collapse (D-199); existing targeted animal checks passed. The full-group/no-hen orphan choice remains open. Preserve the fixed risk balance (D-462). | — |
| E4 | Complete any remaining decided behavior uncovered by E3, including occupancy/detail data; run applicable existing checks. Do not add new scenarios in this closing phase. | E3 |
| F1 | **Implementation complete; real-window visual verification outstanding.** Castle rooms, beds and occupancy are in place. Attending children play after school and leave for dinner under D-481. An isolated app window displayed the map on day 1; castle rooms and playground were not visually verified because accessibility queries could not complete. | — |
| P1 | Automated tests cover exact quit and switching, failed quit, completed-day and game-over backups, and simulated crash artifacts. An isolated app reopened a save, created and switched between two separate games, and recovered the last saved paused world after a real process kill: clock, RNG, pause and saved world JSON matched, with SQLite integrity OK. One subsequent normal quit did not immediately terminate; exact in-memory state at normal quit and the cause of the delayed quit remain open. Preserve existing user data. | — |
| QA | Run current GameCore, Persistence and App package checks; execute applicable QA scenarios and fresh/reloaded 30-day soaks, check no impossible or negative states, and playtest the agreed balance. Record failures and unchecked scenarios; fix and rerun affected checks. | M1, E1, E2, E4, F1, P1 |

Latest 100-day checks: at friendly maximum risk, seeds 1, 12, 42
and 1337 produced 23 starvation deaths in total, below the revised maximum of 24
(D-488); the existing `riskSoaks` check passed.
At risk zero seed 1 reached game over on day
35; D-430 permits a village to die out. After correcting the existing T-165
day-101 assertion to allow game over, the deterministic save/reload check
passed for all four seeds. The fixed risk balance remains unchanged.

E1 morning-choice integration follow-up:

Production candidate selection, priority scoring, seeded ties, fallback,
forecast isolation and persisted daily records are implemented. Early teacher,
student, seller and builder assignments now evaluate production candidates
without retaining random draws made solely for that evaluation. The existing
T-172 test covers a teacher's blocked preference, day progression and reload;
it does not establish all assignment paths or the entire construction flow.
Missing workplace types no
longer count as full under D-449; D-487 supplies a separate shortage-triggered
construction path covered by existing checks. A fully integrated T-172 remains
unverified. A targeted capacity, construction and contract run passed 62 tests
after the latest assignment changes.
After D-482–D-486 integration, 228 targeted GameCore tests, 22 Persistence
tests and a 30-day soak for four seeds passed. The full GameCore suite then
passed 368 tests, before the brooded-egg stock correction. These checks do not
establish integrated T-172. After that correction and D-487, 153 existing
workplace, construction, tool, market and animal tests passed, as did the
existing 30-day soaks for seeds 1, 12, 42 and 1337.

Latest integrated runs: GameCore 368 tests, App 97 tests and Persistence 22
tests passed after the recent engine, popup and appearance changes. The
GameCore run included 30-day and longer seeded soaks.
The latest targeted M1 run passed 145 tests. The isolated test app launched earlier with a separate
save root and preferences, but bridge, jester,
treasury and visiting-queen displays have not been visually verified.
An independent isolated run subsequently displayed the map window on day 1;
accessibility error `-25204` (cannot complete) prevented reliable navigation. App 97 and
Persistence 22 existing tests passed in an isolated copy. A repeated quit attempt
showed the main thread waiting in `SCNView.setScene` while the renderer waited on
the motion lock. After the lock inversion was fixed, the isolated app clock
advanced from 03:21 to 08:33 and the process exited normally on request; the
test database passed integrity check. A later isolated run reopened the game,
created a second game and switched back; after a real process kill it reopened
the latest saved paused world with identical clock, RNG, pause and world JSON.
This does not establish that unsaved in-memory state survived, or test recovery
from backup. A later normal quit did not immediately terminate; a process
sample showed the AppKit runloop rather than the earlier lock inversion, with
no observed save alert. Before switching away, game A displayed day 2, 23:53
and its saved clock matched; exact in-memory equality was not captured.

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
rotation, corruption and simulated crash artifacts. Isolated running-app
switching and recovery of the last saved world after a real process kill were
also observed; exact in-memory normal-quit persistence remains unverified.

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

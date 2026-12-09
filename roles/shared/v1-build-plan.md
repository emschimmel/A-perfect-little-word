# v1 build plan

## Progress

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs | 10% | 100% | ✅ Decisions through D-480 recorded; review remaining design placeholders against them. |
| 0, 1, 5 Prerequisites, packages and app build script | 5% | 100% | ✅ In place. |
| 2, 3 Rules and engine | 35% | 98% | 🔶 Market and queen gaps, jester mood effect and other engine tasks below remain open. |
| 4 Persistence | 15% | 92% | 🔶 Real-crash and running-app recovery checks remain open. |
| 6 Front-end | 25% | 95% | 🔶 Remaining integration and real-window checks below. |
| 7 Integration, QA and balance | 10% | 45% | 🔶 Full verification and playtesting remain open. |
| **Total** | **100%** | **about 91%** | 🔶 **Not complete** |

Percentages are the previous rough effort estimates from 2026-12-08, not
measured completion or an updated assessment of the current worktree. Reassess
them after the market and queen audit.

## Open work in dependency order

Dependencies are listed explicitly; tasks without a dependency can be started
independently. Prioritize **markets and queen** before unrelated engine work.
Each task closes only when its implementation and relevant regression tests
are complete.

| ID | Open task and completion criteria | Depends on |
|----|-----------------------------------|------------|
| M1 | **In progress; close the implementation and verification here, not in follow-up tasks.** Audit all decided market and queen behavior and resolve gaps: dynamic stall priority and capacity; worker-first trading and seller/buyer ordering; reservations on interruption or death and household tax debt; seller settlement and changing close times; queen market itinerary and deadlines; non-market visits and UI/navigation/bridge integration; jester mood effect and applicable queen decisions, wages and interventions. Review market design placeholders against decisions. Test conservation, boundaries, competing participants, multiple markets and deterministic save/reload. Run T-170, T-171, T-173–T-175 and castle court checks, including a real-window check of bridge, jester and treasury; fix discrepancies before closing. | — |
| E1 | Implement workplace capacity decisions: sustained shortage and unfilled demand, actual occupancy, lowest-level priority, and compare time to extra places from upgrading versus building (D-427 Q6/Q7, D-449–D-452). Cover constraints, two-day boundaries and save/reload (T-172). | — |
| E2 | Implement tool-demand priority: work tool first, then household need, then worker ID (D-427 Q17). Test competing requests and deterministic allocation. | — |
| E3 | Review remaining non-market `TODO(design)` placeholders against the decision log: animal route weight and chicken timing/group movement; adult moves and household expansion; work/study, seller selection and food-related choices; housing priority and economic-value proxies. Remove stale markers, implement already-decided behavior, and ask only about genuinely blocking choices. Preserve the fixed risk balance (D-462). | — |
| E4 | Complete any decided behavior uncovered by E3, including chicken foraging edge cases and remaining occupancy/detail data. Add relevant deterministic, boundary and save/reload tests. | E3 |
| F1 | Complete remaining castle room/bed placement, occupancy and playground occupant integration; check house and school interiors, walking, popup transitions and following in a real window. Fix discrepancies. | — |
| P1 | Verify exact saves on normal quit and game switching, completed-day and game-over backups, and recovery after a real crash using a separate test game. Preserve existing user data. No legacy-save migration is required for the previously unused app. | — |
| QA | Run current GameCore, Persistence and App package checks; execute applicable QA scenarios and fresh/reloaded 30-day soaks, check no impossible or negative states, and playtest the agreed balance. Record failures and unchecked scenarios; fix and rerun affected checks. | M1, E1, E2, E4, F1, P1 |

Latest recorded checks: the full GameCore suite (255 tests), App suite
(82 tests) and Persistence suite (21 tests) passed. Stalls are assigned on
physical arrival and released on departure; unpaid wages can produce a
next-day profession prohibition, with later payment and saved-state coverage.
M1 still needs the pre-choice shortage check, remaining market ordering and
closing boundaries, jester decision points and end-to-end queen verification.
E3 and E4 remain open. Bridge, jester, treasury and visiting-queen displays
have not been visually verified in a running window on the development Mac.

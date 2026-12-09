# v1 build plan

## Progress

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs | 10% | 100% | ✅ Decisions through D-480 recorded; review remaining design placeholders against them. |
| 0, 1, 5 Prerequisites, packages and app build script | 5% | 100% | ✅ In place. |
| 2, 3 Rules and engine | 35% | 98% | 🔶 M1, workplace capacity and tool-priority changes are not yet fully integrated and verified. |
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
| M1 | **In progress; finish and verify within M1.** First complete immediate reservation release on interruption and check market arrival ordering, closing, settlement and conservation. Then finish and verify jester effects for actual queen decisions and resolve the pre-choice wage-shortage behavior against D-307/D-308/D-391/D-480 without treating the tax forecast as a final job choice. Audit remaining market placeholders and queen visit/market priority against the decisions. Finally run competing-participant, boundary, multiple-market and save/reload checks, T-120 and T-170/T-171/T-173–T-175, and the real-window bridge, jester, treasury and queen-navigation checks on the development Mac; fix failures before closing. | — |
| E1 | **In progress.** Capacity-demand logic and a persisted demand-streak field are present. Verify they are integrated end-to-end: two-day shortage and unfilled demand, actual occupancy, lowest-level priority, construction constraints, faster extra places and save/reload (D-427 Q6/Q7, D-449–D-452; T-172). | — |
| E2 | **In progress.** Demand ranking exists, but crafting selects a product before all jobs are assigned. Integrate the final job-aware selection and fix `ToolsTests.craftspersonPrioritizesAnotherWorkersActualWorkTool` (expected gun, got shovel); verify competing requests and deterministic save/reload (D-427 Q17). | — |
| E3 | Review remaining non-market `TODO(design)` placeholders against the decision log: animal route weight and chicken timing/group movement; adult moves and household expansion; work/study, seller selection and food-related choices; housing priority and economic-value proxies. Remove stale markers, implement already-decided behavior, and ask only about genuinely blocking choices. Preserve the fixed risk balance (D-462). | — |
| E4 | Complete any decided behavior uncovered by E3, including chicken foraging edge cases and remaining occupancy/detail data. Add relevant deterministic, boundary and save/reload tests. | E3 |
| F1 | Complete remaining castle room/bed placement, occupancy and playground occupant integration; check house and school interiors, walking, popup transitions and following in a real window. Fix discrepancies. | — |
| P1 | Verify exact saves on normal quit and game switching, completed-day and game-over backups, and recovery after a real crash using a separate test game. Preserve existing user data. No legacy-save migration is required for the previously unused app. | — |
| QA | Run current GameCore, Persistence and App package checks; execute applicable QA scenarios and fresh/reloaded 30-day soaks, check no impossible or negative states, and playtest the agreed balance. Record failures and unchecked scenarios; fix and rerun affected checks. | M1, E1, E2, E4, F1, P1 |

Latest full GameCore run: 291 tests, one failure in the E2 tool-priority test.
Changes made afterwards have not been verified by a full rerun. Earlier full
App (82 tests) and Persistence (21 tests) runs passed, before the latest
integration changes. Bridge, jester, treasury and visiting-queen displays have
not been visually verified in a running window on the development Mac.

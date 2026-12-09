# v1 build plan

## Progress

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs | 10% | 100% | ✅ Decisions through D-468 recorded; review remaining design placeholders against them. |
| 0, 1, 5 Prerequisites, packages and app build script | 5% | 100% | ✅ In place. |
| 2, 3 Rules and engine | 35% | 98% | 🔶 Market and queen gaps, jester mood effect and other engine tasks below remain open. |
| 4 Persistence | 15% | 92% | 🔶 Real-crash and running-app recovery checks remain open. |
| 6 Front-end | 25% | 95% | 🔶 Remaining integration and real-window checks below. |
| 7 Integration, QA and balance | 10% | 45% | 🔶 Full verification and playtesting remain open. |
| **Total** | **100%** | **about 91%** | 🔶 **Not complete** |

Percentages are the previous rough effort estimates from 2026-12-08, not
measured completion or an updated assessment of the current worktree. Reassess
them after the market and queen audit. The worktree includes uncommitted changes.

## Open work in dependency order

Dependencies are listed explicitly; tasks without a dependency can be started
independently. Prioritize **markets and queen** before unrelated engine work.
Each task closes only when its implementation and relevant regression tests
are complete.

| ID | Open task and completion criteria | Depends on |
|----|-----------------------------------|------------|
| M1 | Audit decided market and queen behavior against engine, UI, persistence and QA. Identify missing behavior and test coverage; review market `TODO(design)` comments against existing decisions before asking about anything genuinely unresolved. | — |
| M2 | Close market gaps found in M1: construction and capacity, stall priority and seller presence, worker-first trading, prices and household reservations, delivery and settlement, multiple markets, sold-out departures and recalculated closing (D-432–D-434/D-465–D-467). Test stock and money conservation, timing, competing participants and save/reload. | M1 |
| Q1 | Complete queen market itinerary and deadline edge cases found in M1: initial and subsequent market selection, changed closing times, actual shopping and delivery on return. Cover meal deadlines, interruptions, deterministic continuation and save/reload. | M1 |
| Q2 | Implement the queen's non-market visits: 09:00 decision, 50% chance, eligible occupied destinations, one attempt per day, 30–60-minute stay, empty-on-arrival return, market priority and meal deadlines (D-454–D-461/D-463). Persist visit and journey state. Integrate bridge crossings for these visits. | Q1 |
| Q3 | Connect the actual non-market destination and journey to snapshot, map, building interiors and queen navigation. If additional contract fields are necessary, agree and version the contract, update mock data and feasibility documentation. Test travel, arrival, return, following and save/reload. | Q2 |
| C1 | Apply the jester's 5% chance of one-category-milder strictness to each applicable queen decision without changing the saved setting. Cover full attendance, interruptions, mood expiry at the next performance, lowest strictness, seeded decisions and save/reload (D-371/D-446–D-448). | — |
| C2 | Complete remaining queen job overrides, material needs and strictness thresholds, food wages and child-intervention acceleration selection. Review each decision point for the jester effect; add tests for affected choices and wages. | C1 |
| V1 | Verify existing bridge opening, closing, reversal, retrigger, pause, speed and queen market crossings in both directions in the map and exterior; verify the 60-minute timer starts fully open. Verify the jester's location, animations and sleeping, and the treasury's coin heap, 20 loose coins, chest arrangement, actual count and 15-chest display cap in a running window. Fix any discrepancies. | — |
| MQ | Run end-to-end market and queen QA, including T-170, T-171, T-173, T-174, T-175 and the castle court checks. Cover save/reload, multi-market trips, sold-out sellers, purchases and delivery, meal deadlines, non-market bridge crossings and navigation. Fix failures and record results in the QA brief. | M2, Q3, C2, V1 |
| E1 | Implement workplace capacity decisions: sustained shortage and unfilled demand, actual occupancy, lowest-level priority, and compare time to extra places from upgrading versus building (D-427 Q6/Q7, D-449–D-452). Cover constraints, two-day boundaries and save/reload (T-172). | — |
| E2 | Implement tool-demand priority: work tool first, then household need, then worker ID (D-427 Q17). Test competing requests and deterministic allocation. | — |
| E3 | Review remaining non-market `TODO(design)` placeholders against the decision log: animal route weight and chicken timing/group movement; adult moves and household expansion; work/study, seller selection and food-related choices; housing priority and economic-value proxies. Remove stale markers, implement already-decided behavior, and ask only about genuinely blocking choices. Preserve the fixed risk balance (D-462). | — |
| E4 | Complete any decided behavior uncovered by E3, including chicken foraging edge cases and remaining occupancy/detail data. Add relevant deterministic, boundary and save/reload tests. | E3 |
| F1 | Complete remaining castle room/bed placement, occupancy and playground occupant integration; check house and school interiors, walking, popup transitions and following in a real window. Fix discrepancies. | — |
| P1 | Verify exact saves on normal quit and game switching, completed-day and game-over backups, and recovery after a real crash using a separate test game. Preserve existing user data. No legacy-save migration is required for the previously unused app. | — |
| QA | Run current GameCore, Persistence and App package checks; execute applicable QA scenarios and fresh/reloaded 30-day soaks, check no impossible or negative states, and playtest the agreed balance. Record failures and unchecked scenarios; fix and rerun affected checks. | MQ, E1, E2, E4, F1, P1 |
| MAC | Once the rest is finished, build and run on the second Mac and verify a manually copied test save (T-23). | QA |

Latest recorded checks: after bridge changes, 52 targeted GameCore tests,
78 App tests and 21 Persistence tests passed; after treasury changes, 12
targeted GameCore tests and 19 targeted App tests passed. These were separate
runs, not a full GameCore rerun after the latest changes. Current bridge,
jester and treasury changes have not been visually verified in a running window
or on the second Mac.

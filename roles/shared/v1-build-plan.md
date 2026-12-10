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
| M1 | **In progress; finish and verify within M1.** Reservation release, interrupted returns, late wage funding, jester decision effects and provisional tax forecasts have targeted regression coverage. Verify the D-391 morning wage plan without treating D-480's tax forecast as a final work choice; complete the market-placeholder and queen-visit audit. Run the full integrated suite, T-120 and T-170/T-171/T-173–T-175, and real-window bridge, jester, treasury and queen-navigation checks on the development Mac; fix failures before closing. | — |
| E1 | **In progress.** The day-end streak, construction selection and JSON reload are exercised; 72 E1/construction/work-day/housing/building-progress tests pass. Farm estimates count each required fence and grinding stone through the next slot, using the existing market lead and projected production; forge shortage includes D-298 nail needs. Farm types share food, farming skill and capacity (D-303/D-338), not separate product demand. Remaining implementation: record actual blocked morning choices and supply yesterday's product-specific stock/sales for furniture and decorations; the current skill proxy and generic `goods` inventory cannot establish these. Equal-time building versus upgrading is undecided; the existing deterministic preference for upgrading is retained pending a decision. Verify the integrated path and T-172 before closing (D-427 Q6/Q7, D-449–D-452). | — |
| E2 | **In progress.** Iron-crafting product selection now happens after the morning job assignments and uses job-aware demand ranking. All 15 `ToolsTests`, including the formerly failing priority case and save/reload checks, passed; verify the integrated full suite and competing crafters before closing (D-427 Q17). | — |
| E3 | Review remaining non-market `TODO(design)` placeholders against the decision log: animal route weight and chicken timing/group movement; adult moves and household expansion; work/study, seller selection and food-related choices; housing priority and economic-value proxies. Remove stale markers, implement already-decided behavior, and ask only about genuinely blocking choices. Preserve the fixed risk balance (D-462). | — |
| E4 | Complete any decided behavior uncovered by E3, including chicken foraging edge cases and remaining occupancy/detail data. Add relevant deterministic, boundary and save/reload tests. | E3 |
| F1 | Complete remaining castle room/bed placement, occupancy and playground occupant integration; check house and school interiors, walking, popup transitions and following in a real window. Fix discrepancies. | — |
| P1 | Verify exact saves on normal quit and game switching, completed-day and game-over backups, and recovery after a real crash using a separate test game. Preserve existing user data. No legacy-save migration is required for the previously unused app. | — |
| QA | Run current GameCore, Persistence and App package checks; execute applicable QA scenarios and fresh/reloaded 30-day soaks, check no impossible or negative states, and playtest the agreed balance. Record failures and unchecked scenarios; fix and rerun affected checks. | M1, E1, E2, E4, F1, P1 |

E1 morning-choice integration proposal, not yet applied to `WorkDay.swift`:

1. In `assignJobs`, retain candidates excluded **only** by filled places after
   checking the same skills, objects, inputs, outbound/return travel and timing
   as available candidates. Do not treat a child, unreachable job, missing
   inputs or a merely assigned nonworking place as actual demand.
2. Score the available and blocked candidates with the same survival, housing,
   household and queen priorities. Resolve a preferred candidate using the
   existing seeded tie handling; only record a blocked candidate when capacity
   is the reason the preferred work cannot be chosen. Then select the available
   fallback without a second queen-mood decision.
3. Store the day and worker/group identities in optional `World` state; reset
   only on actual morning assignment, not `forecast: true`. At day end combine
   these records with product shortage and D-450 actual occupancy; retain the
   two-day streak across save/reload.
4. Regressions: worker taking a lower-scored fallback, higher-scored survival
   work, tied seeded choices, failed inputs/travel, forecast isolation,
   assignment without work, uninterrupted and reloaded two-day streaks.

Latest integrated runs: GameCore 330 tests, App 82 tests and Persistence 21 tests
passed. The GameCore run included 30-day and longer seeded soaks. The isolated
test app launched with a separate save root and preferences, but bridge, jester,
treasury and visiting-queen displays have not been visually verified.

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

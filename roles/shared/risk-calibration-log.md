# Risk calibration log

> **Invalid for balance conclusions (2026-12-11):** These historical
> calibrations and food-survival conclusions were made while required farm
> functionality was incomplete. They are retained as a record of what was
> run, not as evidence that the intended game is balanced or that its risk
> acceptance criteria were met. Reassess the results, balance changes and
> acceptance limits only after the farm rules are implemented and verified.

**Status: stopped, D-424; D-425 adopts iteration 8's housing-priority relaxation.** D-462 confirms the existing risk-level balance for v1; playtesting verifies it and changes require a new designer decision. First-market and masonry prerequisites remain permitted (D-423).

**Current hypothesis:** Housing upgrades and competition between food and materials limit births; new houses require a safe adult move to create a usable birth slot. The earlier retained configuration averaged 3.5 births and 2.5 starvation deaths; see the later verification below.

**D-487 verification (2026-12-10):** The existing maximum-risk, friendly-queen
100-day run produced births/starvation deaths of 10/7, 9/8, 6/5 and 3/4 for
seeds 1, 12, 42 and 1337. The average of 6 starvation deaths exceeded the former acceptance range
of 0–5. D-488 raises the maximum to 6 on average (24 in total); the recorded
result is exactly at that limit. This run followed the E1 shortage changes,
the brooded-egg stock correction and D-487; it does not isolate a cause. The
fixed risk balance and the D-424 calibration target remain unchanged.

Each cell is births/starvation deaths, in seed order 1 / 12 / 42 / 1337. Risk 0 is friendly unless stated otherwise. New houses receive maximum household risk at the start of the next simulation day. The current D-424 target is an average of 4 births and 3 starvation deaths at maximum risk/friendly over 100 days; earlier rows were calibrated against the former 10/5 target. `—` means not recorded, not zero.

| Iteration | Change and reason | Risk 0 | Maximum / friendly | Maximum / extremely strict | Friendly average births / deaths |
|---|---|---|---|---|---|
| 0 (backfill) | Before D-421: risk effects with housing-project comparison; establish baseline. | 1/0, 1/0, 1/0, 1/0 | 1/0, 0/0, 1/0, 3/0 | 0/0, 1/0, 0/1, 0/2 | 1.25 / 0 |
| 1 (backfill) | D-421: maximum housing materials outrank food and seller choices; test absolute priority. | 1/0, 1/0, 1/0, 1/0 | 0/2, 0/2, 0/2, 0/2 | 0/0, 1/0, 0/1, 0/2 | 0 / 2 |
| 2 (backfill) | Avoid building vacant houses that cannot be used; buy housing materials first; birth effect 0.20, build-food tolerance 0.10, job-food tolerance 0.08, to preserve founders. | 1/0, 1/0, 1/0, 1/0* | 1/0, 3/2, 7/2, 0/2 | — | 2.75 / 1.5 |
| 3 (backfill) | Restore build-food tolerance 0.17 and job-food tolerance 0.15; birth effect 0.20, to allow more risk after expansion. | 1/0, 1/0, 1/0, 1/0 | 1/0, 5/2, 8/6, 0/2 | 0/2, 5/1, 0/1, 0/2 | 3.5 / 2.5 |
| 4 | Reserve queen materials from unrelated workplaces while housing is needed, allowing market and masonry prerequisites; test stricter D-421 resource priority. | 1/0, 1/0, 1/0, 1/0 | 2/3, 0/2, 1/0, 0/2 | 0/2, 5/1, 0/1, 0/2 | 0.75 / 1.75 |
| 5 | Reduce early-upgrade effect from 0.50 to 0.21, keeping one advance slot at maximum risk; pause existing nonhousing projects rather than cancel them. | 1/0, 1/0, 1/0, 1/0 | 2/3, 0/2, 1/0, 0/2 | 0/2, 5/1, 0/1, 0/2 | 0.75 / 1.75 |
| 6 | Repeat iteration 5: proposed workplace-gating edit failed before execution, so no parameter or engine setting changed. | 1/0, 1/0, 1/0, 1/0 | 2/3, 0/2, 1/0, 0/2 | 0/2, 5/1, 0/1, 0/2 | 0.75 / 1.75 |
| 7 | Offer surplus stone ahead of other goods at maximum housing priority, to fund and supply housing. | 1/0, 1/0, 1/0, 1/0 | 0/2, 0/2, 0/2, 0/2 | 0/2, 5/1, 0/1, 0/2 | 0 / 2 |
| 8 | Revert stone-first offers; allow nonhousing projects when no new house can yield an actionable slot, while reserving inputs when one can. | 1/0, 1/0, 1/0, 1/0 | 1/0, 5/2, 8/6, 0/2 | 0/2, 5/1, 0/1, 0/2 | 3.5 / 2.5 |
| 9 | Restore reservation against unrelated workplaces at maximum housing demand, retaining only market and masonry prerequisites; choose rule fidelity over iteration 8's better aggregate. | 1/0, 1/0, 1/0, 1/0 | 2/3, 0/2, 1/0, 0/2 | 0/2, 5/1, 0/1, 0/2 | 0.75 / 1.75 |
| 10 | No balance parameter changed; reserve names belonging to paused and active projects, then rerun the full suite to verify the retained configuration. | 1/0, 1/0, 1/0, 1/0 | 2/3, 0/2, 1/0, 0/2 | 0/2, 5/1, 0/1, 0/2 | 0.75 / 1.75 |
| 11 | D-422: linearly scale food-money reserve to zero; D-421: block all nonhousing construction, including the first market. | 1/0, 1/0, 1/0, 1/0 | 0/2, 0/2, 0/2, 0/2 | 0/2, 0/2, 0/1, 0/2 | 0 / 2 |
| 12 | D-423 permits starting and completing the first market and masonry; keep all other construction blocked under housing demand. | 1/0, 1/0, 1/0, 1/0 | 2/3, 0/2, 1/0, 0/2 | 0/2, 0/2, 0/1, 0/2 | 0.75 / 1.75 |
| 13 | Prioritize offering surplus stone for the masonry prerequisite; tested before the stop request. | 1/0, 1/0, 1/0, 1/0 | 0/2, 0/2, 0/2, 0/2 | 0/2, 0/2, 0/1, 0/2 | 0 / 2 |
| Final (D-424) | Stopped calibration, reverted iteration 13's stone-first offers and verified the D-423 prerequisites with the complete suite; no balance tuning. | 1/0, 1/0, 1/0, 1/0 | 2/3, 0/2, 1/0, 0/2 | 0/2, 0/2, 0/1, 0/2 | 0.75 / 1.75 |

| Final (D-425) | Adopt iteration 8’s usable-slot relaxation with D-423 prerequisites; no balance tuning. | 1/0, 1/0, 1/0, 1/0 | 1/0, 5/2, 8/6, 0/2 | 0/2, 0/2, 0/1, 0/2 | 3.5 / 2.5 (target 4 / 3) |

*Risk-zero figures for iteration 2 are the adjacent full baseline; that iteration did not separately rerun the baseline. Earlier strict-queen results are omitted when not recorded. Iterations 0–3 are reconstructed from the preceding test output; all later iterations are appended when measured.

**D-429/D-430 note (2026-12-08):** after the 4-day starter food (D-429) the 100-day soaks at risk 0 gave births/deaths of seed 1: 0/1, seed 12: 0/2, seed 42: 1/0, seed 1337: 2/0; at maximum risk: 0/2, 0/2, 0/0, 1/0. Starvation of a house without a food source is accepted (D-430): `hundredDaySoak` no longer asserts zero deaths and requires births in at least 2 seeds; invariants stay asserted. The D-424 `riskSoaks` ranges are unchanged and still pass. Revisit after playtest.

**D-431 note (2026-12-08):** diagnosis of the day 31–34 starvation (seeds 1, 12): a market existed (built day 2); households did try to buy. Seed 12: the starving house spent its budget on upgrade materials, leaving nothing for food. Seed 1: the starving house had 1500–2000 coins, but the only food producer kept its 2-day reserve (D-408), so the market had almost no food, and food-capable adults of the fed house taught, studied or sold materials instead of producing food. Changes: materials are bought only after the coins for the missing 2-day food reserve are kept back (food before materials); when a household cannot feed itself and no household offers food, food-capable adults no longer teach, study bricks or sell materials (they produce food). 100-day results (births/deaths at day): risk 0 — seed 1: 0/2 (day 78), seed 12: 1/0, seed 42: 2/0, seed 1337: 2/1 (day 92); risk 6 — seed 1: 2/1 (day 73), seed 12: 1/0, seed 42: 2/1 (day 86), seed 1337: 1/0. First deaths moved from day 31–34 to day 73–92. Remaining cause (seed 1): the market collapses after 2 unused days (~day 33), the queen holds only 7 wood (less than the build cost) and gets wood only through market trades, so the market is never rebuilt (TODO(design) D-386); the fed house holds 800+ food that cannot be sold. D-430 expectations stay.

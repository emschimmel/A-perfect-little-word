# Risk calibration log

**Status: stopped, D-424; D-425 adopts iteration 8's housing-priority relaxation.** No further calibration until playtesting; first-market and masonry prerequisites remain permitted (D-423).

**Current hypothesis:** Housing upgrades and competition between food and materials limit births; new houses require a safe adult move to create a usable birth slot. The retained configuration averages 3.5 births and 2.5 starvation deaths, within the D-424 acceptance ranges.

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

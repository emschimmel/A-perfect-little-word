# Risk level (D-417)

**Correction pending implementation (D-941):** Village, household and queen
percentages must form a 100% distribution per house and change together with the
settings. The calculation and gameplay effect still need a design decision.
The existing calculation and its presentation below do not yet implement this
correction and must not be treated as the intended final behaviour.

Status: `Recalibration requested` (D-773). The prior acceptance targets
(D-424/D-462/D-488) are superseded; existing simulation formulas remain in
effect until changed and verified against the new benchmarks.

## Settings
| Setting | Where | Steps | Default |
|---------|-------|-------|---------|
| General risk level | slider at the top of the Workers tab | 7 (0–6) | 0 |
| Household risk level | per house, Houses tab | 7 (0–6) | 0 |
| Queen strictness | existing setting (D-398) | 7 (friendly … extremely strict) | friendly |

Level 0 applies the 20% base pregnancy chance when eligible, with no extra
risk effect (D-777).
For matching settings and a friendly queen, the conditional pregnancy chance
rises linearly from 20% at risk 0 to 60% at risk 3 and 100% at risk 6
(D-782). This is a chance only after the existing eligibility checks.

## Effective risk
`effective = general × g + household × h + queen × q`, the queen's value is 0:
she cannot die or have children, so she has no risk value. Her share only dilutes
the result.

| Strictness step | Queen q | Household h | General g |
|-----------------|--------:|------------:|----------:|
| 0 friendly | 17 % | 50 % | 33 % |
| 1 less easy | 27.5 % | 44.17 % | 28.33 % |
| 2 medium | 38 % | 38.33 % | 23.67 % |
| 3 more strict | 48.5 % | 32.5 % | 19 % |
| 4 strict | 59 % | 26.67 % | 14.33 % |
| 5 very strict | 69.5 % | 20.83 % | 9.67 % |
| 6 extremely strict | 80 % | 15 % | 5 % |

Linear interpolation between the two given endpoints; each row sums to 100 %.

## Effect (the higher the effective risk)
- Residents want and have more children.
- Residents tolerate too little food (starvation becomes possible).
- Buildings are built with lower skill to reach quotas.

## Behaviour (D-418)
- Higher risk: parents check food and money less; at maximum not at all.
- Full house: place children in houses with room as fast as possible; a child who
  becomes an adult moves out as fast as possible.
- A child's anticipated arrival should accelerate expansion; when the village
  has an immediate food shortage, a farm takes priority, otherwise the home
  does (D-784). The definition of child desire is under balance investigation.
- No room anywhere: the first action that can be completed wins, upgrade or an
  extra house, whichever frees space sooner.
- Capacity is never exceeded (D-34/D-142).
- Housing priority grows with risk (D-421/D-425). When a new house can
  create a usable slot, reserve inputs for housing; otherwise non-housing
  construction is allowed. The first market and masonry are always permitted
  as housing prerequisites (D-423).
- At higher risk, households put upgrade-material spending before food, with
  a decreasing food-money reserve; at maximum no reserve remains (D-422).

## Extremely strict queen (D-419)
- Judges people only by future economic potential (skills, invested skill levels).
- Rescues an extreme-risk household only if its economic value is high enough;
  otherwise lets it die to protect the lower-risk households' economic value.
- Wants as many children as possible, but curbs a birth when it would push a
  child with much invested skill into a house without adults.

## Calibration targets (D-773)
Each of five independently simulated new villages must pass at each level, with
friendly queen, immigration off and every household set to the general risk.

| Risk | Births by deadline | No deaths through | New buildings | Child grown up and moved into a newly built home by |
|---|---|---|---|---|
| Low | 1 by day 30 | day 80 | 2 by day 60 | day 60 |
| Medium | 2 by day 50 | day 50 | — | day 50 |
| High | 2 by day 30 | day 20 | — | day 40 |

Another resident may build the home. By day 20, a newly built farm must have
been actually worked on at least three different days (D-775); the days need
not be consecutive, and the same farmer need not work each day. Mixed risk
settings remain supported outside these tests.

Additionally, each low-risk run must have at most one resident death through
day 60 (D-799). This does not relax the stricter no-deaths-through-day-80
benchmark in D-773.

## Decisions and follow-up
- **Lowest build skill:** an adult can build from building-efficiency level 1
  (D-77/D-343). Higher risk does not permit level 0.
- **Builder margin:** the retained margin is one skill level per effective risk
  step (D-427 Q10). The current implementation applies it to its nonlinear
  risk effect, rather than directly to the slider setting.
- **Birth and food effects:** the existing risk-effect formula and values
  have not yet been recalibrated for D-773.

## Snapshot formula (D-937)
The current strictness selects the D-417 integer weights for general, household, and queen risk; `riskFormula` exposes those values and the integer scale so clients do not reconstruct the formula. Queen risk remains zero.

## Contract
Risk levels (general and per house) must be in the snapshot and the save: contract
v8.

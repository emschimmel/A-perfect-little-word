# Risk level (D-417)

Status: `Decided`. The risk-level balance was agreed during development and is
fixed for v1 (D-462). Playtesting verifies the behavior; any change requires a
new designer decision.

**Calibration validity:** Previous food-survival calibration was performed
with incomplete farm functionality. Its results do not validate this balance
or the acceptance limits; reassess them after the farm rules are implemented
and verified. Existing recorded decisions remain in effect until changed by
the designer.

## Settings
| Setting | Where | Steps | Default |
|---------|-------|-------|---------|
| General risk level | slider at the top of the Workers tab | 7 (0–6) | 0 |
| Household risk level | per house, Houses tab | 7 (0–6) | 0 |
| Queen strictness | existing setting (D-398) | 7 (friendly … extremely strict) | friendly |

Level 0 is the current behaviour (the base minimum birth rate, no extra risk).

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

## Calibration target
Maximum general and household risk with the friendliest queen: about
**4 new children and about 3 deaths from too little food in 100 days** (D-424, lowered from 10 / 5).
Strict queens reduce the effective risk through the weights above.
The maximum-risk, friendly-queen acceptance check uses seeds 1, 12, 42 and
1337 and allows at most 24 starvation deaths in total (average 6) under
D-488. This changes the acceptance limit, not the calibration target or the
simulation's risk balance.

## Decisions and follow-up
- **Lowest build skill:** an adult can build from building-efficiency level 1
  (D-77/D-343). Higher risk does not permit level 0.
- **Builder margin:** the retained margin is one skill level per effective risk
  step (D-427 Q10). The current implementation applies it to its nonlinear
  risk effect, rather than directly to the slider setting.
- **Birth and food effects:** the existing risk-effect formula and values are
  the agreed v1 balance (D-462). They are not an open design question.

## Contract
Risk levels (general and per house) must be in the snapshot and the save: contract
v8.

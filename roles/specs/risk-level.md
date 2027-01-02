# Risk level (D-417)

**Partially implemented (D-941/D-944):** Village, household and queen influence
form a 100% distribution per house. The engine projects this distribution to
the snapshot and clients display it. Ordinary scored work choices draw and
retain a leading interest until their options or priorities change; a village
lead favours needed village work and farms, while a queen lead respects her
existing powers. Other decisions still use the old D-417 calculation, and
village-wide plans and housing integration remain incomplete. The first-farm
material-gatherer selection weights eligible workers by relevant skill.
D-946's outgrown-work reaction adjusts household influence and contributes a
soft preference for other work. D-782 and the behaviours below remain in force.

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
(D-782). This is a chance only after the existing eligibility checks. The
later mood modifier does not reduce these matching-risk chances (D-944).

## Influence distribution (D-944)

For an affected newly adult resident, D-954 adds a configurable personal mood
share (default 33% of the total); village and household shares give up this
amount proportionally, with any shortfall taken from the queen. An actionable
independence plan draws and saves its leading interest from the adjusted
distribution; earlier saved plans retain their existing personal decision.
The adjustment does not change the house-level snapshot. The remaining
interest-specific housing behaviour and other coherent plans remain incomplete.

The slider positions are settings, not a risk value to display as 0–6. The
three percentages are shares of influence, not three separate risk probabilities
or reserved maxima. They sum to 100% for every house.
Risk is not the same as pregnancy probability: it also affects food reserves,
construction and other decisions. The queen's influence is not inherently a
reduction in risk or births. In particular, an extremely strict queen seeks
the greatest economic value and can favour more residents (D-419). Her chosen
focus affects decisions when queen interest leads, as decided in D-958–D-962;
its implementation remains incomplete. The teacher priority for children
under `moreResidents` applies regardless of the leading interest (D-978).

The strictness table gives the baseline shares when both risk sliders are at 0:

| Strictness step | Queen q | Household h | General g |
|-----------------|--------:|------------:|----------:|
| 0 friendly | 17 % | 50 % | 33 % |
| 1 less easy | 27.5 % | 44.17 % | 28.33 % |
| 2 medium | 38 % | 38.33 % | 23.67 % |
| 3 more strict | 48.5 % | 32.5 % | 19 % |
| 4 strict | 59 % | 26.67 % | 14.33 % |
| 5 very strict | 69.5 % | 20.83 % | 9.67 % |
| 6 extremely strict | 80 % | 15 % | 5 % |

For each house, let `d` be the village slider and `h` its household slider, each
from 0 to 6. Let `Q0`, `H0` and `G0` be that strictness row's queen, household
and general baseline percentages. The queen's share is
`Q = Q0 + (d + h) / 2` percentage points; the two other shares together are
`100 − Q`. This does not change the queen's strictness setting.

### Slider extremes

| Village slider | Household slider | Village share | Household share | Queen share |
|---|---|---|---|---|
| 0 | 0 | `G0` | `H0` | `Q0` |
| 6 | 0 | `(100 − Q0 − 3) × 70/80` | `(100 − Q0 − 3) × 10/80` | `Q0 + 3` |
| 0 | 6 | `(100 − Q0 − 3) × 5/80` | `(100 − Q0 − 3) × 75/80` | `Q0 + 3` |
| 6 | 6 | `(100 − Q0 − 6) × G0/(G0 + H0)` | `(100 − Q0 − 6) × H0/(G0 + H0)` | `Q0 + 6` |

The one-sided extremes scale the friendly examples relative to the share
remaining after the queen; the both-maximum case retains that strictness
baseline's village-to-household ratio. For a friendly queen the extremes are:

| Village slider | Household slider | Village | Household | Queen |
|---|---|---:|---:|---:|
| 0 | 0 | 33% | 50% | 17% |
| 6 | 0 | 70% | 10% | 20% |
| 0 | 6 | 5% | 75% | 20% |
| 6 | 6 | approximately 31% | approximately 46% | 23% |

Interpolate the village and household shares linearly between these four
extremes in both slider dimensions. Equivalently, for village corner values
`G00`, `G60`, `G06`, `G66`, with `x = d/6` and `y = h/6`:

`G = (1−x)(1−y)G00 + x(1−y)G60 + (1−x)yG06 + xyG66`

`H = 100 − Q − G`. Preserve the exact distribution for calculations; displayed
percentages and the bar must represent the same distribution.

### Conditional household influence

When an applicable circumstance such as mood calls for 2 percentage points
more household influence, transfer `min(2, G)` percentage points from the
village to the household. Queen influence does not change; the village share
cannot become negative. A worker's unhappiness at being required to do work
they have outgrown contributes to the household's preference for different
work (D-945/D-946); work is outgrown at relevant skill level 20. Existing
mood and work rules remain applicable.

### Interests and coherent plans (D-945)

- At the start of a coherent plan, draw the leading interest using its village,
  household and queen shares. The percentages describe this draw, not pregnancy
  probabilities. Reconsider the plan and draw again with the current shares if
  a relevant decision or circumstance changes. Existing rules for work in
  progress and construction cancellation still apply.
- For a village-wide plan involving several households, use a combined
  distribution in which relevant professional skills weigh proportionally:
  a worker at level 20 weighs twice one at level 10. Relevant skill also
  proportionally increases the chance that an eligible person is selected to
  perform the work, without removing existing eligibility or priorities.
- The village interest favours broadly educated and versatile workers,
  higher-level workplaces and farms, and efficient production. Its primary
  aim is not simply to maximize births.
- If household interest leads at low household risk, a child may have a
  random personal study preference. Higher household risk gradually strengthens
  the preference to focus education on one skill, accelerating adulthood and
  moving out to free a household slot. Village-led education favours multiple
  skills for children and adults; queen-led education also favours breadth
  when her focus is `learnMore` (D-947).
- D-948 specifies a child subject maximum under household interest: 6 at
  household risk 0, 5 at 1, decreasing by one per level to 1; risk 6 enforces
  one subject. At risk 0 and 1 the child has more say and may choose fewer.
  Under village interest risk 0 permits 1–6 subjects, preferably near one;
  at risk 0 and 1 the child chooses according to mood (D-950). Risk 1 also
  permits at most six subjects (D-951). Each higher village-risk level adds
  one desired subject (D-949).
  Once the applicable maximum is full, no new subject may be learned.
  Worse mood leads to the strongest subject; better mood makes a weaker subject
  more likely. Household limits, maximum-risk focus and angry-mood focus are
  implemented, as are village limits. When the child has personal choice,
  neutral or angry mood selects the strongest available subject and happy mood
  the weakest, with seeded tie-breaking (D-952). Outside personal choice,
  neutral children draw uniformly among permitted subjects; happy and angry
  children choose the weakest and strongest respectively (D-953). Queen
  powers and the maximum-risk household focus remain in force.
- More restaurants than food-producing enterprises is never in the village
  interest (D-947). This is an interest-specific preference, not a global
  cap imposed on household or queen decisions. A standalone coop is not an
  enterprise for this comparison, although its free available food remains
  relevant under the existing coop rules.
- When the queen wants more residents and a household has no space, consider
  how soon a move, advancing a nearly adult child, or expanding the house can
  free a slot. If a move requires another house, that house may need to be
  provided first. Once a slot is free, the existing pregnancy probability and
  applicable conditions still apply; forcing the wish does not guarantee
  pregnancy. Queen powers and child safety remain unchanged.
- A worker who must do work they have outgrown becomes unhappier and prefers
  different work. Household interest and mood can increase household influence
  via the bounded D-944 transfer; the preference is not a guarantee of
  switching jobs.

### Historical engine calculation

The current engine still uses D-417's old `general × g + household × h` with a
zero queen risk value. Its global weights depend only on strictness. This is
implementation status, not the D-944 distribution or a new gameplay rule.
Do not treat that zero as the queen's preference on individual decisions: her
economic objective can favour population growth.

## Decided behaviour (D-418)

The following describes higher risk behaviour. D-945 specifies how influence
shares select the interest leading a coherent plan:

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

## Current snapshot (D-937/D-944/D-946)
Contract v98 exposes the D-944 distribution per house in `riskInfluence`, including
the temporary D-946 mood transfer, and retains the old global D-417 weights in
`riskFormula` for compatibility. The per-house distribution drives ordinary
scored work-plan selection; other decision paths remain incomplete.

## Contract
Risk levels (general and per house) must be in the snapshot and the save: contract
v8.

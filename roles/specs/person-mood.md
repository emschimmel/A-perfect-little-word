# Person mood indicator

Status: `Proposed (partial)`. D-822/D-823 record the v1 direction. GameCore
implements some mood triggers and effects. D-946 implements the outgrown-work
reaction and bounded household influence; ordinary scored work has a retained
interest plan, while other coherent plans remain open.

## Confirmed direction (D-822)

- Living adults, children and the queen have a visible three-state mood:
  `angry` (red), `neutral` (yellow), or `happy` (green).
- Deceased residents have no mood (`nil`); the UI shows no mood indicator.
- The indicator is visible in the UI and is intended to have gameplay effects.
  The App does not calculate or infer mood; it only renders snapshot data.
- Mood updates are dynamic on relevant events, with an in-game hourly `:00`
  fallback tick for duration/decay checks.
- Children do not work, so work-related mood factors do not apply to them.

## Queen mood (D-822)

The existing D-446–D-448 jester mechanic remains separate (option A): a fully
attended jester performance gives the existing 5% milder-decision bonus until
the next performance begins. Visible mood is projected separately.

- The queen can be angry, neutral, or happy.
- Buying is evaluated relatively by **coin value**. `buyRatio = coin value of
  queen purchases / total coin value of buyable offers available to the queen
  at that opportunity`.
- An **opportunity day** is a day where, at the moment the queen was at the
  market, there was still something left for the queen to buy. Days/moments
  without an offer left for the queen do not count.
- Two consecutive opportunity days with `buyRatio == 0` lower the queen mood by
  1 step (happy→neutral, neutral→angry) (2026-12-26 clarification).
- Multiple markets on the same day count as one opportunity day; the no-purchase
  streak is settled after the final market visit, with day-end fallback. A save
  already partway through an older market day retains the previous handling for
  the rest of that day.
- Any purchase on an opportunity day makes the queen one step happier
  immediately (capped at happy), regardless of amount/ratio (2026-12-26
  clarification). A higher buy ratio gives a longer positive effect
  (2026-12-26, designer confirmed):
  - **1–33%**: +1 step, 6 in-game hours.
  - **34–66%**: +1 step, 12 in-game hours.
  - **67–100%**: +1 step, 24 in-game hours.
  - `buyRatio == 0` on an opportunity day: no purchase boost; counts toward the
    two-consecutive-opportunity-day negative rule.
  - A new purchase boost refreshes duration (no infinite stacking).
- **Feast purchases:** feast = happy/simple. Feast purchases give a simple mood
  boost and do not use market opportunity ratio/streak rules (2026-12-26
  clarification).
- Small positive events give a temporary positive boost (6 in-game hours):
  child born, new house added, child becomes independent (skill level 10). Only
  the **first** move-out/independence counts as this queen-happy event
  (2026-12-26 clarification). The boost occurs on the actual first move, not
  when the child becomes an adult. Older saves retain their earlier adulthood
  boost rather than receiving another one for the same resident.
- The jester gives a positive mood boost but not automatically fully happy on
  its own. It may lift **angry→neutral**, but may **not** lift **neutral→happy**
  by itself (2026-12-26, designer confirmed). Fully happy comes from real
  positive events (buying/birth/new house/independent child). A jester boost may
  refresh an existing positive timer without stacking above happy.

- When an event changes mood by +1 step immediately, the mood step changes
  immediately and only the relevant timer is refreshed/replaced by that event's
  rule (no hidden extra stacking) (2026-12-26 clarification). A positive step
  from angry is neutral for the boost's duration, not immediately happy.
- **Gameplay effect (D-822, confirmed direction):** queen mood affects
  strictness/decisions. Angry makes decisions one step stricter; happy makes
  decisions one step milder, relative to the chosen strictness setting.
  This is separate from the existing D-446 jester 5% milder-decision bonus.

`TODO(design)`: exact mapping of mood+strictness to decision outcomes and
interaction with D-446/D-90/D-398.

## Resident mood (D-823 direction)

Applies to living adults and children. Deceased have no mood.

### Common triggers (adults + children)
- **Hunger/food:** negative when a meal is missed or household food is below 1
  day of required food (proposed threshold: `< adults*10 + children*5` for the
  day; calibrate). A missed-meal penalty uses the saved missed-meal count and
  ends when the resident eats again; an ordinary meal is not itself a happy
  event. Current food-stock mood is derived from the existing risk-scaled
  household reserve and therefore recovers when the stock does; an older
  saved temporary penalty still expires normally.
- **Feast day:** positive boost for the whole feast day for celebrating
  residents (whole-day boost is sufficient; 2026-12-26 clarification).
- **Fair visit (D-915):** a visiting resident's positive mood lasts until 22:00
  the next day; if they bought a souvenir, until 22:00 on the second day after
  the visit. Solo resident visits and purchases are connected.
- **Child born in household:** positive boost for the whole household for 24
  in-game hours (proposed).
- **Jester near residents:** positive boost only when the jester is already
  near residents (currently feast moments), aligned with the existing feast
  `jesterMakesResidentsExtraCheerful` projection.
- **Eating out at restaurant (D-828):** when a household's restaurant meal is
  actually served/eaten (not reservation), all living residents in that dining
  household get a positive boost lasting 24 in-game hours. Newly completed
  meals register it immediately; a completed booking from an older save keeps
  the former deferred handling for its recorded diners. This should increase
  preference to eat out again when affordable/available and increase desire to
  build more restaurants. Restaurant-build desire is a **soft priority bonus**
  that rises as more people in the village are not happy (2026-12-26
  clarification). Tentative mapping by share of living residents (2026-12-26):
  0–19% not happy = no bonus; 20–39% = +1 priority; 40–59% = +2; 60%+ = +3.
  “Not happy” = angry or neutral. `TODO(design/balance)`: calibrate tiers and
  hook into build planning.

### Adult-only triggers
- **Waiting for a child (D-955):** every adult woman in a household meeting
  D-848 wants a child, even if she already has children or no suitable partner.
  An extension can create a slot only if the current occupied and reserved
  slots are below the maximum house capacity.
  Her wait and associated mood reset when the household no longer qualifies
  or pregnancy starts. Every 10 waiting days her mood drops one step, up to
  angry. The same personal influence motivates finding a suitable partner
  and, when needed, making room through house expansion. At household risk 6
  the influence is 2% on days 0–10, 10% on
  days 11–20, 20% on days 21–30 and 33% from day 31. At risk 0 it is 0%
  for the first 30 days and 5% thereafter. Interpolate linearly between
  risks 0 and 6 for each interval. This is decision influence, not an
  alteration to the existing pregnancy probability: the child-wish mood
  must not lower it, while unrelated mood effects still apply. If D-954
  also applies, the wish to leave the parental home takes precedence.
  **Partially implemented:** tracking, mood, and initial plans exist. A
  household upgrade plan is reconsidered when its funds, materials, project
  state or eligible builders change. An eligible builder from another
  household can carry out the upgrade. End-to-end planning and verification
  remain open.
- **Newly adult living with parents (D-954/D-957):** the resident is angry until
  they live with someone of the opposite sex in a house without parents,
  whether their own parents or someone else's, or
  move into a new house built for them, including one built by someone else.
  A newly adult resident never wants to live in a house with an existing
  male–female couple (D-963); the wish to leave takes precedence over the
  wish to have a child. Adoptive-parent identity is not required for this
  housing wish.
  The provisional personal mood share is
  configured as `mood.newAdultMoodInfluence` (0–1, default `0.33`); take it
  proportionally from village and household influence and any shortfall from
  the queen. **Partially implemented:** the configuration, mood, and initial
  move planning exist. A personal construction plan records the intended
  resident and survives saving; moving into that completed house clears the
  mood, but moving into an unrelated newer house does not. An actionable
  independence plan draws its leading interest from the proportionally
  adjusted distribution. Move planning
  reconsiders destinations when the required moving food becomes available or
  the remaining household can safely be left. Reliable couple
  identification, the complete influence model, and verification remain open.
- **Work already outgrown (D-945/D-946):** when a worker performs work with
  relevant skill level 20 or higher, their mood worsens and they prefer different
  work. This contributes to the household's interest in an alternative and
  can increase household influence under the bounded D-944 transfer. Selection
  for work remains possible and existing eligibility and priorities apply.
- **Queen-imposed command:** any queen-imposed command gives a negative mood hit
  on assignment. Recovery is automatic after **6 in-game hours** (2026-12-26,
  designer confirmed). The engine applies it once on an accepted local or
  remote instruction; executing a previously queued bus instruction does not
  restart the duration.
- **Low skill for work:** negative while doing work the worker is poorly
  skilled for (underqualified; motivates learning/training, not profession
  switching). Threshold (2026-12-26, tentative/balance): relevant skill <
  building level. The work-condition reaction is recorded separately from
  other temporary penalties and expires when work is no longer recorded.
- **Low building level:** negative while working in/for a building whose level
  is too low for the worker (upgrade pressure; motivates upgrade, not
  switching). Threshold (2026-12-26, tentative/balance): building level is 3+
  levels lower than worker's relevant skill. This can apply whenever the
  building is below the worker's level (including near-max / not maxed
  buildings); no hard "maxed = excluded" rule.
- **High skill + household overstock:** when a worker is very good at a
  resource-producing skill but the household already has too much of that
  resource, continuing that work is less satisfying. This is one trigger
  that may steer job choice toward switching professions, but a worker may
  accept temporary lower mood while learning another needed job that can become
  happier as skill improves. A max-level building alone is not a switch
  trigger; the separate outgrown-work case is described above (D-945).
  Overstock means the worker's household already has more than its risk-level
  reserve/target stock for that relevant produced resource (2026-12-26,
  designer confirmed). Evaluated per worker household and per relevant resource.
  Reserve/target follows D-789 risk-scaled household-need principle (2 days at
  low risk down to 1 day at high effective risk, linear; same principle for
  non-food resources). Job choice: **soft preference** to switch when a
  reasonable alternative exists, plus mood penalty while continuing overstock
  work; **no hard block** (2026-12-26, designer confirmed).
  GameCore currently evaluates this preference and penalty for food; non-food
  reserve quantities are not yet defined. Survival and other existing
  priorities take precedence, and strict queen commands ignore mood.

### User-interaction / newspaper boosts (D-824, all living mood-capable characters)
- **Walk mode spoken to:** positive boost when the user speaks to the character.
- **Phone call or attempt:** positive boost when the user calls or attempts to
  call the character. Any attempt counts, including no answer, busy, or
  refused (2026-12-26 clarification).
- **Received item/object from user:** positive boost when the character receives
  an item/object from the user.
- **Newspaper ad transfer:** positive boost when the character receives something
  via a newspaper advertisement, and also when they give something away via a
  newspaper advertisement.

Proposed default: +1 mood step, capped at `happy`, 6 in-game hours, no infinite
stacking. `TODO(design)`: exact duration/stacking and which Walk/phone actions
qualify.

### Household chest/fridge interaction (D-825/D-827, household members)
Applies to living residents of a household on a user Walk-mode interaction with
that household's chest/fridge.

- **Someone already/still home at interaction time:** all residents currently
  present in the house at the moment of the interaction react immediately (come
  over angry when the taken amount endangers the household, or come over
  happy/grateful when something is added). This differs from the school-bell
  reaction where only the teacher reacts.
- **Resident not home at interaction time:** the mood reaction applies when they
  come home (D-825/D-827). Pending reactions are saved per resident and their
  existing durations start on arrival.
- **Something added:** positive gratitude boost; more added = happier/stronger
  or longer effect (capped at happy).
- **Amount taken out endangers household:** negative mood reaction; more danger
  = angrier/stronger effect (capped at angry).
- **Amount taken out but within safe surplus:** no mood effect.

Food danger uses the existing household need rule: 1–2 days of food is fixed in
those rules/risk settings. Non-food danger is per risk level: dangerous when the
takeout leaves less than what the household thinks it still needs under that
risk level (same principle as food). Exact per-resource reserve values remain
`TODO(design)` unless already defined by existing risk rules.

Duration/scale (2026-12-26, tentative/balance): addition gives 6h up to max
24h depending on quantity; dangerous takeout gives 6h (or longer for food
shortage) capped. `TODO(design/balance)`: calibrate after playtesting; exact
per-resource reserve values where not already defined by risk rules.

### Effects (direction)
- **Production:** applies to all production work (gathering, crafting, farming,
  hunting, etc.). Happy gives **+10%** bonus, angry gives **-10%** malus;
  neutral is normal (2026-12-26, designer confirmed). `TODO(design/balance)`:
  calibrate after playtesting. Ordinary and divine farms accumulate the
  applicable mood effect as work proceeds, including across saves; divine
  gathering and crafting also accrue it per worked minute.
- **Learning/study:** applies to all learning. Happy children/adults learn
  faster; angry learn slower. Modifiers (2026-12-26, tentative/balance): happy
  **+10%**, angry **-10%**, neutral normal. A happy teacher gives **+5%**
  learning bonus, plus **+10%** extra when the teacher has relevant lesson skill
  >= 10. Bonus applies per pupil based on the **active teacher at that lesson
  moment** (definitive). If multiple teachers teach, split the lesson effect
  across them (2026-12-26 clarification). New lesson records retain the
  teacher's and pupil's mood-weighted minutes; older records retain their
  previous settlement-time calculation. `TODO(design/balance)`: calibrate
  after playtesting.
- **Queen strict mode:** the queen ignores mood when giving commands in strict
  mode; the resident still experiences the mood effect.
- **Birth chance:** a potential mother is an adult, non-pregnant woman in the
  household. If she is not happy for more than 24 consecutive in-game hours,
  the household birth chance is lower (not a hard block). “Not happy” means
  **angry or neutral** (2026-12-26 clarification). Modifier: **x0.75**
  (multiplicative with existing D-398 birth-chance factors), applied while the
  condition is active (2026-12-26, designer confirmed), except for the
  matching-risk, friendly-queen chances preserved by D-944. `TODO(design)`: exact
  24-hour consecutive tracking implementation.

## Data and presentation

Contract v76 provides an optional `MoodView` on `WorkerView` and `QueenView`.
The three enum values are presentation categories, not a formula. Missing values
remain unknown, including in older snapshots. The mock snapshot uses sample
values only to exercise the UI mapping.

The Workers tab shows the queen as a separate row and places the localized,
accessible colored icon after each available name. Existing `queenGoodMood`
data continues to mean only that the queen's temporary good-mood/jester bonus
state is active (D-446–D-448); visible mood mapping must follow D-822/this spec
once implemented.

Current implementation status: GameCore projects resident and queen moods.
D-946's work reaction and household influence are implemented; the preference
is used in scored autonomous work choices, but not yet all work paths. A leading
interest is retained for ordinary scored work; other coherent plans remain open.

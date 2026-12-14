# Skills

Status: `Decided` (core v1 skill rules; D-396 closes tools and ordering).

## Rules
- A child may learn multiple skills. The child's age is their highest skill
  level. As soon as any skill reaches level 10, the child becomes an adult.
  Only adults may work; an adult can work in a profession at skill level 1
  (D-77/D-343). The former "level 5 for building" threshold does not apply.
- At the end of a day in which a gatherer actually collected a specific
  resource, roll once for that worker's corresponding skill: 1% chance of
  gaining one level. No resource collected means no roll (D-68). This is
  separate from studying at school.
- A farmer, market seller or teacher who actually worked in that role gets one
  seeded 1% roll at day's end for farming, trading or teaching respectively
  (D-270). There is at most one work-based roll per worker and skill per day,
  even if both plant gathering and farm work qualify for farming; these rolls
  do not count toward the D-72 building-upgrade counter. The separate
  14:15 pencil roll and the level-40 cap still apply. Role-work eligibility:
  the role must actually have been worked that day (D-396). If interrupted
  work qualifies the same skill at multiple workplaces, a successful gain is
  attributed to the last workplace where that skill was worked. When multiple
  different skills qualify, consume that worker's seeded rolls in the order
  each skill was first worked that day; process workers in stable ID order
  (D-594).
- A seller who works at a market with goods offered qualifies for the trading
  skill roll even without any sale; merely buying does not qualify (D-280).
- With no students to teach, a teacher chooses another activity and receives
  no teaching-work roll or teacher's food wage that day (D-277).
- Every skill has a hard maximum of level 40 regardless of how it is learned;
  no increase can exceed it. A successful level-up roll at level 40 has no
  effect (D-70/D-73). Tools and pencil gains cannot raise an actual skill or
  an effective skill level above 40 (D-252).
- At the end of a day spent working in a wood/iron/stone working or
  building-efficiency profession, the worker has one 1% chance to gain a level
  in the relevant skill (D-72; category mapping updated by D-350).
  Count actual skill levels gained from these rolls across all workers at the
  same building. On the fifth gain, that building automatically gains one level
  without extra construction time or resources, and its counter resets to zero.
  A successful roll at a capped skill is not a level gain and does not count.
  Existing building maxima still apply. Process worker rolls in stable
  worker-ID order; count all actual gains, including multiple gains in one
  day, and trigger an upgrade on each fifth gain. Once the building reaches
  its maximum, discard any counter remainder and stop counting; workers can
  still gain skill levels (D-250).
- Without the necessary inputs, a craftsperson cannot perform that craft that
  day and must choose another activity, such as study or gathering; no D-72
  roll is made for crafting that was not performed (D-260). The other
  activity's own eligibility and skill-gain rules apply.
- If an automatic upgrade occurs during an upgrade by builders, it completes
  that upgrade and clears its accumulated progress. Simultaneous completion
  of the same upgrade produces only one building level (D-251).
- A builder's actual building-efficiency gain from the D-72 roll counts
  toward the shared counter of the building worked on, whether building or
  upgrading it (D-261). On the fifth gain during initial construction, finish
  the building at level 1 and reset the counter, rather than upgrading it to
  level 2 (D-262). A builder works on one building per day (D-263).
- Adults can learn in school instead of working (draft). A household studies
  only when it has enough food (D-414); the current engine checks one day's
  needs for every resident at the morning choice. An adult whose household wants an
  upgrade learns stone-working through level 6 for bricks (D-412/D-79); when
  several adults want to learn brickmaking, choose randomly using the saved
  seed (D-413).
- A child accelerates adulthood by reaching level 10 in a skill at school.
  Friendly learning can involve several skills at level 9; extreme strictness
  most likely directs focus to one skill reaching level 10 (D-93).
- Learning is limited to the school window, from daylight until 14:15;
  playground activity does not teach skills (D-87). Students learn one skill
  per day and do not work after school on that day; errands such as market
  visits or visiting the chicken coop are exceptions (D-257).
- At the lowest school and teacher levels the base learning rate is one level
  in the chosen skill per school day, subject to the skill cap (D-258).
  For a full day, at 14:15 add `40 + t + 2 × (b − 1)` progress units, where
  `t` is the assigned teacher's actual teaching skill (0–40) and `b` is school
  level (at least 1);
  convert each 40 units into a skill level. Keep the remainder per student and
  skill across days and skill changes; discard it at level 40. Apply normal
  learning before the pencil roll; if the pencil reaches level 40, discard
  the remainder as well (D-259/D-290). Students stay for the full school
  day (D-269); teachers also stay the full school day (D-275). For multiple
  teachers use the student's assigned teacher (D-276); assignment: D-394.
- Higher gathering or hunting skill increases discovery sight, but not yield
  per collected object (D-67/D-271). Sight radius is
  `1 + (effectiveSkill − 1) / 13` standard house-widths (D-273). Workplace
  levels add slots rather than yield per worker (D-302).
- Farming and wood/iron/stone crafting output use the per-worker skill and
  building formulas in [production-rates.md](production-rates.md), using
  applicable effective work skill and the main-building production bonus
  (D-76/D-304/D-342). The bonus does not alter skill levels.
- Trading skill changes the seller's price using the D-267 formula; see
  [market.md](market.md). Other effects and prices: none in v1 (D-396).
- There is no separate skill-based wage bonus in v1; fixed food wages and
  sale-price effects retain their existing rules (D-272).
- There is no additional hidden skill-to-profession match bonus beyond the
  specified skill effects and formulas (D-274).
- Building efficiency changes builder-led work and material requirements as
  specified in D-268; base project costs and work use D-310/D-311.
- Purchased ordinary tools provide one temporary effective level in the
  relevant skill for work efficiency for 10 days, without changing actual
  skill or exceeding effective level 40 (D-79/D-265); the pencil gives no
  general efficiency boost (D-264) and also lasts 10 in-game days (D-278). A teacher or
  student using a pencil has one 1% chance of an extra skill level per day
  they teach or attend a lesson (D-253). On success, the teacher gains teaching
  skill and the student gains the skill taught (D-255). Roll after school at
  14:15 (D-256); students learn one skill that day (D-257).
- A tool's ten calendar days begin with its first-use day; the effect expires
  at 00:00 starting day eleven, even if it is unused on intervening days
  (D-279). Purchasing or transferring it does not itself start the timer.
  An expired tool disappears; multiple tools of the same kind do not give
  one person multiple simultaneous bonuses (D-301).
- The person holding the pencil receives its chance. The teacher takes a
  pencil first and distributes others to students they choose; if already at
  maximum level, the teacher gives students priority and takes one last.
  Apply the same distribution principle to other workplace tools (D-254);
  allocation: D-396.
- The 11 listed skills are wood/iron/stone working (crafting); wood/iron/stone
  gathering (gathering); hunting and farming (food); teaching, trading and
  building efficiency (support) (D-350, replaces D-35 categories). v1 adds no
  other skills (D-266).

## UI rules
- Worker table shows skills; when there are more skills than shown, `+N meer` is clickable and expands to show the rest.
- The mockup school lists each pupil's room, floor and current level with an
  arrow to the next level. The "vandaag +1 geoefend" badge after 14:15 is a demo
  presentation only; real learning uses the D-259 progress formula.

## Closed dependencies (D-396)
- Work eligibility, interrupted assignments and construction timing:
  D-386/D-387. Tools and the pencil-roll ordering: D-396. School assignment
  and travel: D-392/D-394. Discovery: D-393.

## Needed data-contract fields
- full skill list per worker (already in contract as `skills`)
- optional UI can keep collapsed/expanded state client-side
- The per-building gain counter and RNG state are simulation/persistence state;
  decide separately whether the UI needs them before changing the contract.

See [gathering-discovery.md](gathering-discovery.md) for collection and discovery.

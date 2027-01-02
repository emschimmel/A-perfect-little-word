# Skills

Status: `Decided` (D-778 supersedes D-632 XP rates and thresholds; D-396 closes tools and ordering).

## Rules
- A child may learn multiple skills. The child's age is their highest skill
  level. As soon as any skill reaches level 10, the child becomes an adult.
  Only adults may work; an adult can work in a profession at skill level 1
  (D-77/D-343). The former "level 5 for building" threshold does not apply.
- All 12 resident skills, including Cooking (D-733), use accumulating XP. The visitor uses the same
  progression for exactly their six gathering/crafting skills (D-629/D-778).
  Skills cap at 40. Level L→L+1 requires `90 + 10 × L` XP. One baseline school
  day earns 90 XP: it completes level 0→1 and makes 90% progress at level 1.
  Carry overflow across level-ups (D-778).
- Award XP for actual resident work: a full workday earns 45 XP and partial
  work earns XP in proportion to actual work time, not output quantity (D-778).
  Teaching uses the school-day duration. The visitor retains item-based XP
  awards on the new scale. Separately, cooking at home: one randomly selected adult present earns 9 XP per
    prepared evening meal, including a later meal for a returning resident
    (D-736); no adult present means no Cooking XP.
  Only work actually performed earns activity XP; buying does not earn trading
  XP. If a teacher has no students, they do not teach and receive no teaching
  XP or teacher food wage (D-277). These XP awards replace the ordinary 1%
  work skill rolls in D-68/D-72/D-270 (D-632).
- Each actual builder/crafter skill level gained through XP still counts
  toward the shared D-72 counter for the building where that work was done.
  Count each actual level gained, including multiple gains in a day; the fifth
  gain upgrades the building once and resets the counter. Existing building
  maxima and D-250–D-263 handling continue to apply (D-632).
- Every skill has a hard maximum of level 40 regardless of how it is learned.
  Tools cannot raise an actual or effective skill above 40 (D-70/D-73/D-252).
- Without the necessary inputs, a craftsperson cannot perform that craft that
  day and must choose another activity, such as study or gathering; no crafting
  XP is awarded for crafting that was not performed (D-260/D-632). The other
  activity's own eligibility and skill-gain rules apply.
- If an automatic upgrade occurs during an upgrade by builders, it completes
  that upgrade and clears its accumulated progress. Simultaneous completion
  of the same upgrade produces only one building level (D-251).
- A builder's actual building-efficiency level gain counts
  toward the shared counter of the building worked on, whether building or
  upgrading it (D-261). On the fifth gain during initial construction, finish
  the building at level 1 and reset the counter, rather than upgrading it to
  level 2 (D-262). A builder works on one building per day (D-263).
- Adults can learn in school instead of working (draft). Adult study requires
  enough household food (D-414); children go to school regardless of that food
  requirement (D-972). Adult study requires two days of
  household food at low risk, decreasing linearly to one day at high effective
  risk (D-789). An adult whose household wants an
  upgrade learns stone-working through level 6 for bricks (D-412/D-79); when
  several adults want to learn brickmaking, choose randomly using the saved
  seed (D-413).
- Cooking can compete equally with other suitable adult studies when the
  household can afford a restaurant meal and spare the learner; compare skill
  levels and resolve ties with the saved seed (D-795).
- A child accelerates adulthood by reaching level 10 in a skill at school.
  Friendly learning can involve several skills at level 9; extreme strictness
  most likely directs focus to one skill reaching level 10 (D-93).
- Learning is limited to the school window, from daylight until 14:15;
  playground activity does not teach skills (D-87). Students learn one skill
  per day. Eligible adults may work in a restaurant or gather needed resources
  after school (D-724/D-792). Children cannot work.
- Students earn `90 × (40 + t + 2 × (b − 1)) / 40` XP for a full actual lesson
  day, where `t` is the assigned teacher's actual teaching skill (0–40) and
  `b` is school level (at least 1). For a valid partial lesson, award this
  amount in proportion to actual lesson time. This replaces D-259's 40-unit
  progress and conversion; use the assigned teacher for each student (D-276),
  with assignment per D-394. Students stay for the full school day (D-269);
  teachers also stay the full school day (D-275). Apply normal lesson XP
  before the 14:15 pencil roll.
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
  general efficiency boost (D-264) and also lasts 10 in-game days (D-278). A
  teacher or student using a pencil retains one 1% chance at 14:15 on a day
  they actually teach or attend a lesson (D-253/D-608). On success, award XP
  equal to `90 + 10 × current skill level` to the target skill: teaching for the
  teacher, or the skill studied that day for the student. Apply normal lesson
  XP first. The award follows normal overflow and level-40-cap rules; it does
  not directly increment the skill level (D-632). Students still learn one
  skill per day (D-257).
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
- The original 11 skills are wood/iron/stone working (crafting); wood/iron/stone
  gathering (gathering); hunting and farming (food); teaching, trading and
  building efficiency (support) (D-350, replaces D-35 categories). D-733 adds
  Cooking as a twelfth resident skill and school subject, superseding D-266's
  eleven-skill limit; D-735 permits choosing it at level zero.

## UI rules
- Worker table shows skills; when there are more skills than shown, `+N meer` is clickable and expands to show the rest.
- The Workers tab shows a compact per-skill XP progress bar. The visitor's six
  skill levels are read-only in Player settings with an XP-to-next-level bar
  and readable skill level (D-629/D-632).
- The mockup school lists each pupil's room, floor and current level with an
  arrow to the next level. Any school progress badge in the mockup is
  presentation only; real learning uses the D-632 XP formula.

## Closed dependencies (D-396)
- Work eligibility, interrupted assignments and construction timing:
  D-386/D-387. Tools and the pencil-roll ordering: D-396. School assignment
  and travel: D-392/D-394. Discovery: D-393.

## Needed data-contract fields
- resident per-skill accumulated XP/progress alongside each skill level; the
  contract's `WorkerView.skills` currently exposes levels only. Visitor XP and
  the six visitor levels are already represented by `visitorSkills` (v38).
- optional UI can keep collapsed/expanded state client-side
- The per-building gain counter and RNG state are simulation/persistence state;
  decide separately whether the UI needs them before changing the contract.

See [gathering-discovery.md](gathering-discovery.md) for collection and discovery.

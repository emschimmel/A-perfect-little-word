# School and playground

Status: schedule and playground rules confirmed (D-87).

## Rules
- School starts at the start of daylight and ends at **14:15** (D-87).
- Students stay for the full 07:00–14:15 school day and do not leave early;
  school closes in time for them to get home for the 18:00 meal. Another
  school can be built when the village becomes too large (D-269); placement,
  construction trigger and travel calculations remain open.
- Teacher slots follow D-312: one at levels 1–5, two at 6–10, three at
  11–15, four at 16–19 and five at 20 or higher. Each working teacher can
  teach at most ten assigned students simultaneously. Assignment remains open.
- Teachers also stay for the full 07:00–14:15 school day; teaching is their
  main activity for that day (D-275). Teacher selection and exceptional
  events remain open.
- A teacher without students to teach that day chooses another activity; they
  receive no teacher food wage or teaching-work skill roll for the day
  (D-277).
- People learn only during that window. Playing in the playground does not
  teach skills (D-87).
- A student learns one skill per day and cannot work after school on that
  day; errands such as market visits or visiting the chicken coop are
  exceptions (D-257). Children still cannot buy at markets (D-87).
- At the lowest school and teacher levels, the base rate is one level in the
  chosen skill per school day (D-258). For a full day, D-259 specifies
  teacher/school progression at 14:15, before the pencil roll; use the teacher
  assigned to that student (D-276). Assignment and exceptional events remain
  open. See [skills.md](skills.md).
- After school ends, school-age children can play in the playground to keep
  busy; only school-age children use it (D-87).
- Children cannot buy anything at the market (D-87).
- A teacher can teach without any teaching skill, at a base rate; higher
  teaching skill makes teaching faster (D-143/D-259).
- When the community needs its first teacher, a suitable worker volunteers;
  otherwise the queen appoints someone (D-333). Suitability, candidate
  selection and the trigger remain open.
- A child's path to accelerated adulthood is reaching level 10 in a skill at
  school. Friendly children may prefer learning several skills to level 9;
  under extremely strict rule the queen favors reaching level 10 in one skill
  quickly so the child can leave home and produce (D-93). The actual school
  rate for a full school day is specified in D-259.
- The teacher is free after 14:15 and may walk around the village or go to the market.
- Playground is near the school on the map.

## Mockup interior (presentation only)
- The HTML mockup opens the school from its map door. It uses four floors with
  three rooms each: the 11 skills plus a non-skill "Stille leeshoek" to fill the
  top floor. This is a mockup layout, not a decision about classroom count.
- Every classroom has a name, a blackboard, a window, a lamp and accessories for
  its skill. One teacher moves between the rooms that have pupils; with no
  pupils the teacher does activities in a room. Clicking a room selects it and
  jumps to its floor; floor tabs, stairs and the up/down arrow keys also work.
- The ground floor has the closing door and a door to the playground. The
  playground has a swing, see-saw and slide plus a door back to the ground floor.
- The bell by the ground-floor door animates from 07:00–07:05 and 14:10–14:15.
  These windows are presentation choices; daylight starts at 07:00 (D-184).
- After 14:15 the mockup puts the child pupil on the playground and sends her
  home at 16:30, outside its lesson window. The demo's adult learner goes home
  instead, because only school-age children use the playground (D-87). The bottom
  list names the teacher and each pupil with room, floor and current level with
  an arrow to the next level; after school it shows the playground and a
  **demo** badge for the skill practiced that day. Actual learning follows
  D-259; the badge must not become the engine's rule.

## Related decisions still open
- Breakfast ends at home at 06:30, leaving time to reach school by 07:00
  (D-293). Travel calculations, placement and handling of an unreachable
  school remain open; see [travel-distances.md](travel-distances.md).
- School-age eligibility is not yet defined; do not assume all children or an
  age threshold. A child's age is their highest skill level, and adulthood is
  determined by reaching skill level 10 (D-77/D-343).
- Teacher assignments and treatment of exceptional events or activity
  changes (D-257/D-269).
- First-teacher suitability, selection among candidates and trigger (D-19/D-25/D-333).

## Needed data-contract fields
- school schedule/state (optional)
- child activity state for play/learn
- per pupil: current room/skill, activity (lesson, playground, home) and current
  level, so the list can show room, floor and level → next
- teacher activity and current room (optional presentation)
- classroom floors/names are mockup layout for now; do not add them to the
  contract until the designer decides how many classrooms a school has

The schedule can be derived from the snapshot clock, but the room/activity
fields above are not in `shared/data-contract.md` yet.

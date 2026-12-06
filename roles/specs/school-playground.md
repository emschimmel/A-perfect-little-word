# School and playground

Status: schedule and playground rules confirmed (D-87).

## Rules
- School starts at the start of daylight and ends at **14:15** (D-87).
- People learn only during that window. Playing in the playground does not
  teach skills (D-87).
- After school ends, school-age children can play in the playground to keep
  busy; only school-age children use it (D-87).
- Children cannot buy anything at the market (D-87).
- A teacher can teach without any teaching skill, at a base rate; higher
  teaching skill makes teaching faster (D-143). The rates remain open (D-11).
- A child's path to accelerated adulthood is reaching level 10 in a skill at
  school. Friendly children may prefer learning several skills to level 9;
  under extremely strict rule the queen favors reaching level 10 in one skill
  quickly so the child can leave home and produce (D-93). The actual school
  learning rate remains open (D-11).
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
  These windows are presentation choices; 07:00 daylight remains proposed (D-48).
- After 14:15 the mockup puts the child pupil on the playground and sends her
  home at 16:30, outside its lesson window. The demo's adult learner goes home
  instead, because only school-age children use the playground (D-87). The bottom
  list names the teacher and each pupil with room, floor and current level with
  an arrow to the next level; after school it shows the playground and a
  **demo** badge for the skill practiced that day. The amount learned and the
  day-end interaction remain open (D-11/D-87); the badge must not become the
  engine's rule.

## Related decisions still open
- School-age eligibility is not yet defined; do not assume all children or an
  age threshold. Adulthood is determined by skills (D-77).
- The clock time for the start of daylight is not yet confirmed for the engine;
  07:00 is a proposed visual schedule (D-48).
- How the learning window interacts with the day-end work skill rolls in
  D-68/D-72, and the school learning formula (D-11).
- How the first teacher is selected or volunteers (D-19/D-25).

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

# School and playground

Status: `Decided` (D-778 updates D-632's XP progression and rates;
other rules: D-87, D-394).

## Rules
- School starts at the start of daylight and ends at **14:15** (D-87).
- Students stay for the full 07:00–14:15 school day and do not leave early;
  school closes in time for them to get home for the 18:00 meal. Another
  school can be built when the village becomes too large (D-269); an extra school is built per D-394 and placed per D-381; travel: D-392.
- A household with a child or teacher needing an earlier school departure eats
  breakfast together earlier, no earlier than 05:30 (D-719). If the school is
  still unreachable, residents seek an appropriate additional building.
  Implementation remains open.
- Teacher slots follow D-312: one at levels 1–5, two at 6–10, three at
  11–15, four at 16–19 and five at 20 or higher. Each working teacher can
  teach at most ten assigned students simultaneously. Assignment: D-394.
- Teachers normally stay for the full 07:00–14:15 school day; teaching is their
  main activity for that day (D-275). Teacher selection: D-387/D-394. The
  visitor-triggered bell exception is described below (D-537/D-544).
- A teacher without students to teach that day chooses another activity; they
  receive no teacher food wage or teaching XP for the day (D-277/D-632).
- A teacher earns 45 XP for a full day actually teaching and proportionally
  for valid partial teaching work (D-778).
- People learn only during that window. Playing in the playground does not
  teach skills (D-87). Adults study only when their household has enough food;
  otherwise they gather or produce food (D-414). Children go to school even
  when the household has too little food for study (D-972). If no other
  suitable teacher is available, a food-producing adult can teach waiting
  children instead. With the queen's `moreResidents` focus and children
  present, a suitable teacher has priority even over urgent food work (D-978).
- School journeys are planned to arrive on time, including earlier breakfast
  and bus travel where needed. On loading an older save after school starts,
  children still at home wait for the next school day rather than leaving
  late (D-972).
- A student learns one skill per day. Eligible adults may work in a restaurant
  or gather needed resources after school (D-724/D-792). Errands remain
  possible; children cannot work or buy at markets (D-77/D-87).
- Cooking is a school subject (D-733); automatic child study choices can include
  an unknown Cooking skill at level zero (D-735).
- An adult from a household that can afford a restaurant meal and spare the
  adult can consider Cooking equally with other suitable subjects; compare
  skill levels and use the saved seed for ties (D-795). Existing food and
  school requirements apply.
- Students earn `90 × (40 + t + 2 × (b − 1)) / 40` XP for a full actual lesson
  day, where `t` is the assigned teacher's actual teaching level (0–40) and
  `b` is school level (at least 1). Award XP proportionally for valid partial
  lessons. This replaces D-259's former 40-unit conversion. Apply lesson XP at
  14:15 before the pencil roll and use each student's assigned teacher (D-276);
  assignment: D-394. See [skills.md](skills.md).
- After school, children who attended play in the playground and leave in time
  to reach home for the 18:00 evening meal using existing travel rules. Adults
  do not use the playground (D-87/D-481).
- Children cannot buy anything at the market (D-87).
- A teacher can teach without any teaching skill, at a base rate; higher
  teaching skill increases student lesson XP through the formula above
  (D-143/D-632).
- When the community needs its first teacher, a suitable worker volunteers;
  otherwise the queen appoints someone (D-333). Suitability, selection and trigger: D-387.
- A child's path to accelerated adulthood is reaching level 10 in a skill at
  school. Friendly children may prefer learning several skills to level 9;
  under extremely strict rule the queen favors reaching level 10 in one skill
  quickly so the child can leave home and produce (D-93). Skill XP advances
  levels using the shared threshold and overflow rules in D-632.
- D-947 adds plan-dependent interests: higher household risk strengthens the
  household's preference to focus a child's learning to free a slot sooner,
  while the village and a queen with
  the `learnMore` focus prefer breadth for children and adults when their
  respective interest leads. Breadth is partially implemented for children and
  adults, including adults without an earlier specific study demand. Remaining
  plan interactions and end-to-end verification are open.
- D-948 sets the child subject limits and mood direction: household risk 0
  allows up to 6 subjects, risk 1 up to 5, decreasing by one per level to 1;
  risk 6 enforces one. At risk 0–1 a child has more say and may choose fewer.
  Under village interest risk 0 permits 1–6 subjects, preferably near one;
  at risk 0 and 1 the child chooses according to mood (D-950). Risk 1 also
  permits at most six subjects (D-951). Each higher village-risk level adds
  one desired subject (D-949).
  A full applicable subject maximum prevents adding another. Worse mood makes
  the child choose their strongest subject; better mood makes a weaker subject
  more likely. Household limits, maximum-risk focus and angry-mood focus are
  implemented, as are village limits. When the child has personal choice,
  neutral or angry mood selects the strongest available subject and happy mood
  the weakest, with seeded tie-breaking (D-952). Outside personal choice,
  neutral children draw uniformly among permitted subjects; happy and angry
  children choose the weakest and strongest respectively (D-953). Queen
  powers and the maximum-risk household focus remain in force.
- A child with no non-Cooking skill can consider the other school subjects at
  level zero too; Cooking is not the only initial study option (D-735).
- The teacher is free after 14:15 and may walk around the village or go to the market.
- Playground is near the school on the map.

## Visitor and school bell (D-537/D-540/D-544)

In walk mode clicking the school bell plays a short animation. When it ends,
if a teacher is inside at that moment, the actual teacher leaves, shows an
angry animation for two seconds, returns inside and resumes the interrupted
lesson or other task. Game time continues during the sequence (D-575). If no
teacher is inside when the bell interaction finishes, do not invent a teacher
or change resident state (D-537/D-540/D-544). The visitor-triggered bell must
use the actual teacher and preserve the interrupted task. Focused App tests
cover targeting, timing, cancellation and scene refreshes; running-window
verification remains open in the build plan.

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
  D-632; the badge must not become the engine's rule.

## Closed questions (D-394)
- Ordinary breakfast ends at 06:30 (D-293); households needing an earlier
  school departure follow D-719.
- Every child (no skill at level 10) is school-age; adults learn only under
  the normal adult learning rules.
- Each morning students are assigned in ID order, children first, then adults
  who chose to learn, to teachers with a free place (max 10 per teacher). A
  student without a place chooses another task or stays home.
- An extra school is built automatically (D-386) when there are more students
  than teacher places across all schools and the queen can pay; placed per
  D-381.
- Normally after the morning choice there are no activity changes during the
  school day; deaths and moves happen before it (D-389), so a missing teacher
  simply has no students that day. D-537/D-544 add the visitor's bell
  interruption and require resumption, subject to the open details above.
- First-teacher selection: D-387.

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

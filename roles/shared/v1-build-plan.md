# v1 build plan

## Progress

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs | 10% | 97% | 🔶 Decisions through D-498 recorded; other implementation choices remain open. |
| 0, 1, 5 Prerequisites, packages and app build script | 5% | 100% | ✅ In place. |
| 2, 3 Rules and engine | 35% | 94% | 🔶 M1 implementation and automated checks passed; its real-window verification remains blocked. E1 remains open; E2 is complete. |
| 4 Persistence | 15% | 85% | 🔶 Automated quit, switching, backup and recovery tests pass; real-crash and running-app checks remain open. |
| 6 Front-end | 25% | — | 🔶 Many listed fixes are implemented; substantial work and running-window verification remain. See item statuses below. |
| 7 Integration, QA and balance | 10% | — | 🔴 Previous food-survival and risk calibration conclusions are invalid: farm functionality was incomplete. Reassess after farms are implemented and verified. |
| **Total** | **100%** | **not recalculated** | 🔶 **Not complete** |

## Task tracking

For every area of work, maintain specific tasks under the relevant category and
put a status icon at the start of each item. Update the item when its status
changes, including immediately after completing work. Distinguish implementation
from checks still required: ✅ implemented (any outstanding verification is
stated), 🟡 partially implemented or verification outstanding, ⬜ open, and
⚠️ blocked (state why). Do not mark visual acceptance without checking it.

## Save games
Preserve existing saved games and backups; use a separate save root for review.
Older saves still need compatible loading when the saved state changes. Start a
new review app for human inspection without overwriting existing bundles.

- 🟡 The updated app was built, signed and launched for human inspection at
  `build/inspect-2026-12-11/A Perfect Little World.app`. User inspection and
  outstanding items throughout this list remain.

## Engine and contract tasks

- ⚠️ D-522 pregnancy implementation is incomplete: partial v25 snapshot and
  model changes do not yet implement pregnancy, reserved housing, birth or
  work restrictions. The UI now handles `BirthBlocker.allWomenPregnant` so
  the app can compile, but this does not implement pregnancy. Complete and
  test the engine, contract, mock and UI together before relying on or
  shipping this state; use only isolated saves for visual inspection.
- 🟡 The historical GameCore run included 100-day soaks, but those results do
  not validate food survival or balance because farm functionality was
  incomplete. Re-run the checks against the completed farm implementation.
- ⬜ Verify cat and coop actions through the running app and save/reload.
- 🟡 Queen work-choice regression checks currently fail: the expected
  gathering/crafting choice is replaced by a teacher assignment in their
  fixtures. Investigate separately; the cause has not been established.

## Front-end Bugs and progress

### Review boundary — 11 December 2026

The model fully started hallucinating and ignoring all requirements. There is a long list of bugs that it does not seem to want to resolve.

The initial front-end progress estimate was 2%; the percentage has not been
recalculated since the fixes below. There are a lot of bugs:

Status: ✅ implemented, but real-window verification is still needed; 🟡 partly
addressed or not yet verified against the full request; ⬜ open. These markers
do not imply that the visual result has been accepted.

The front end is being revised further. Real-window verification is still
needed. Older bundles do not include all current changes.
Do as many items as possible in one go in parallel. After a full iteration of multiple bugs the human will verify the output. Don't waste the humans time with a lot of small changes, but do as many as possible in one go. The human will verify the output and then you can continue with the next batch of changes.

### Voorselectie voor de jonge front-end developer

**8 voorgestelde vragen**, één voor één; antwoorden worden hieronder bijgehouden.
Dit zijn kleine visuele programmeeropdrachten, geen vragen die alleen met
“ja” of “nee” beantwoord hoeven te worden. Laat haar eerst het huidige
resultaat bekijken: als het al goed is, hoeft er niets te worden veranderd.
Een volwassene helpt waar gewenst met de code, het starten van de app en het
controleren van de wijziging. Alleen de vormgeving aanpassen; geen spelregels,
opgeslagen spellen, echte aantallen of locaties verzinnen. Daarna in de app
bekijken en de bestaande punten hieronder pas na goedkeuring bijwerken.

**Niet aan haar toewijzen als zelfstandige opdracht:** kippen die overlappen,
groepsleiders en broeden; handmatige poppetjesbesturing; echte locaties en
acties van bewoners; tuinen die niet passen; weg- en waterbotsingen; economie,
boerderijbouw, honger, opslag, migraties en de dataovereenkomst. Deze vergen
simulatie- of technische veranderingen of nog een besluit. Visuele inspectie
en acceptatie blijven aparte stappen; de acht vragen zijn een voorselectie,
geen acht gegarandeerde fouten.

### Integratie en verificatie

Huidige inspectie-app: `build/bewoners-review.SAhsAjsd/A Perfect Little World.app`,
met een eigen `saves`-map. De wijzigingen moeten nog punt voor punt in het
spel worden bekeken.

De nieuwere decoratie-inspectie staat in `build/decoratie-review.syNNJfDE/`
met een aparte opslagmap en bevat de hieronder beschreven toevoegingen.
De inspectie voor de school, boerderijhekken, kasteelkaart en dierkleuren staat
in `build/school-kasteel-review.5uv0DRnT/`, met een nieuw apart spel; een
startdorp heeft nog geen boerderij.

- ⬜ Verify current UI changes in a running window and check save/reload through
  the app; do not overwrite existing app bundles or saves.

General overview:
- 🟡 Functional checks of editing, actions, navigation and save/reload remain
  distinct from the completed tab and top-bar mismatch review.

The map:
- 🟡 The coop roof is restored, including for appearances without a roof
  colour. Both slopes have snow when snow cover is present; visual inspection
  remains.
- 🟡 Winter trees and plants have more detail without changing gatherable
  positions; visual inspection remains.
- 🟡 Cat coats now use stable non-grey colours and mice are grey. Existing cats
  may look different after this palette change; check variety and save/reload.
- 🟡 the puppets look like crap, make them more realistic arms, legs, a face with a smile, hair that is not a block. I want to see them interacting with the environment, so they need arms. (Map figures have arms, legs, faces and hair; environmental interaction remains open.)
- 🟡 Map presentation: bird offsets now remain in world space while birds
  turn, and v21 identifies real groups; coop windows show birds actually inside; decorative fish swim/jump
  and pause with the game; gardens and playgrounds avoid resource cells.
  Running-window verification remains.
- ⬜ plants or rocks still appear on roads. Removed raised decorative road
  stones and pulled themed house shrubs inside the house cell; the user reports
  the broader issue persists and it must be checked in the running app. Real
  gatherable positions are not altered.
- ⬜ Walk around: the visitor replaces D-517's player-controlled resident
  (D-524). Movement, interactions and task eligibility remain unimplemented;
  see Walk mode below.
- 🟡 D-515: a household chooses indoor or garden dinner randomly in suitable
  weather. The v22 snapshot identifies residents who received a meal and are
  actually home; the house view and available map gardens place them at the
  selected table. Verify both locations and weather changes in the running app.
  If there is no free garden cell, the garden meal remains visible in the house
  popup but not on the map.
- 

popups:
- 🟡 Completed-building and collapse events now record the historical building
  type; completed buildings have a go-to button while they still exist. Older
  events without a recorded type show the current type if available, otherwise
  unknown. Verify the event log and navigation in the running app.

Main building:
- ⚠️ Manual drawbridge open/close control is still missing. The requested
  safety condition is blocked by the current model: no bridge crossing or
  occupancy is identified, including for older saves. Resolve occupancy and
  unknown-state handling before implementing it.
- 🟡 The castle popup no longer has separate inside/outside or top reset
  controls. Its camera instructions and reset appear at the bottom right of
  the scene, like house, school, market and workplace interiors; check them
  and room navigation in the running app.
- 🟡 Balcony: the user wants the downstairs stairs at the side of the balcony
  and the village view looks displaced instead of forming one whole with the
  balcony. Facade, towers, railings, windows, banners and a simplified
  snapshot-based vista exist; moving villagers remain open.
- 🟡 Kitchen: added cooking pots and hanging utensils alongside the existing
  furnishings. The three illustrative cooks move their arms with utensils based
  on game time; check whether the kitchen is furnished enough in the app.
- 🟡 Illustrative guards now carry swords and are distributed between the
  queen's room and other posts; servants walk in illustrative room placements.
  The existing staff counts remain unchanged. Inspect activity, pause and
  speed; these figures do not perform simulation tasks.
- 🟡 The user finds the figures insufficiently detailed. Castle and workplace
  figures gained hair, faces, hands or footwear where missing; review these and
  the other figure styles in the running app.
- 🟡 Staff room: twelve illustrative bedrooms now have walls and doors around
  a central hallway; inspect the layout in the running app.
- 🟡 Throne room: added a decorative audience, plants, banners and a carpet.
  The audience is explicitly labelled as decorative, not simulated villagers;
  check whether the result is sufficiently glamorous in the app. The queen
  sits and the audience appears only when the snapshot says she is sitting on
  the throne; the live engine does not yet report that activity. Inspect both
  states in the running app.
- 🟡 Additional kitchen, bedroom, staff-room and throne-room furnishings and
  figure details were added. Compare all rooms with the mock in the window.

Houses:
- 🟡 Show each household's current childbearing considerations beneath its
  details, including available space, food, queen constraints and conditional
  chance. This is a projection, not the last decision; check both languages
  and changing conditions in the running app.
- ⚠️ D-522: show pregnancy beside the mother's name. The one-day timing and
  reservation interactions are decided, but implementation is incomplete:
  births are still immediate and no complete reservation or pregnancy work
  restriction exists. Do not display an invented pregnancy in the meantime.
- 🟡 the bedrooms need to be decorated in the style of the person sleeping there. There also need to be labels for whos room it is. (Name labels no longer start with “Example”; actual room and bed assignments are not in the snapshot, so a separate note explains the illustrative layout.)
- 🟡 Child rooms use the snapshot's skill-based age: below 5 shows a crib and baby toys; from 5 shows a bed, desk and older-child toys. Colours and posters follow the child's sex. Room assignments remain illustrative; check both ages and sexes in the running app.
- 🟡 the behaviour of persons inside the house is well documented with a lot of examples, as shown in the mock. USE IT (Occupants and sleep poses use snapshot activity; room placement is explicitly illustrative. Other documented interactions and visual verification remain.)
- 🟡 Home activity: the user reports residents remain in the dining room.
  At the user's request, idle residents actually at home are shown in
  illustrative beds from 19:00 until 07:00; other home activities and visual
  verification remain open. No simulation sleep rule is introduced.

School:
- 🟡 The duplicate classroom-name bar above the school scene was removed.
  Mockup-style cards show people actually inside or on the playground and
  their snapshot activities; choosing a person selects their illustrative
  floor and marks their figure. Cards are stacked full-width like the HTML
  mockup. Playing children hop and wave. Check teaching, studying, playground
  animation, pause and empty states in the running app. A separate mock-data
  inspection is open at `build/school-aanwezig-review.t0Ti5RPG/`. The prior
  Wobbleton mock incorrectly placed its teacher and pupil at home even though
  they were listed at school; it now places them at school during lessons.
- 🟡 Worker navigation now applies the follow target when the map is first
  created, including when navigating from another tab. Check workers at home,
  at school, in a workplace and travelling in the running app.
- 🟡 Gatherers can return very early: D-427 specifies zero minutes per
  gathered object, and the engine sends them home after two objects. Confirm
  whether this is the reported behaviour in the player's game before changing
  that decision.

chicken coop:
- ⬜ Investigate the report that eggs accumulate in all coops except the
  first (21 in the second and at least 7 in others), with no observed
  collection or brooding. Reproduce in Pannenkoekstad using a copy of the
  save; check each coop's birds, capacity, egg ownership, visit scheduling,
  routes and actual collection and incubation events before changing rules.
  Focused fixtures show collection and brooding can occur in an extra coop;
  they do not reproduce or explain the reported game. A safe copy of
  Pannenkoekstad on day 68 shows 1, 14, 5, 5 and 0 eggs in its five coops,
  and collection events in every coop (78, 43, 43, 63 and 67 respectively).
  The four extra coops each contain 15 animals, so the former D-395 rule prevented new brooding;
  they have no recorded brooding events. They filled on day 54 before the
  next daily brooding check. The second coop peaked at 23 eggs on day 61;
  its 14 eggs on day 68 equal 57 laid minus 43 collected. Collection attempts
  and their skipped reasons cannot be reconstructed from event history, and
  the save was not continued. D-521 permits natural brooding and hatching
  above 15; focused engine tests cover full and overfull coops, manual
  additions and synthetic save/reload. Verify in the running game; collection
  remains subject to existing visit rules, so egg accumulation is still possible.
- 🟡 Chicken groups visually follow the snapshot leader using a temporary
  movement trail with separation. Check moving groups, turns, density and
  flickering in the running app; a trail is available only after movement,
  and separation in dense groups is not guaranteed. Laying-hen priority
  depends on the still-unimplemented D-509 visit.
- 🟡 Chickens actually inside can now peck at illustrative troughs or make
  small hops with wing flaps; inspect movement, pause and speed in the app.
  Successful jumps onto objects remain open. Show them
  eating inside before sleep and eating and drinking together after waking,
  before going outside, for half an in-game hour each. Feeding and drinking are
  presentation-only (D-510); the intervals and transitions remain open.
- 🟡 The user confirms an egg is visible in a nest box; no collector was seen.
  Recessed coop food and water troughs are ready for inspection.
  `build/coop-final-review.mQJFO2DY/` has a
  separate paused daytime game with a real uncollected egg and outdoor birds.
  Resume to inspect movement; egg collection may change the live stock.
- 🟡 Broody hens and their chicks now stay inside throughout incubation,
  including after loading an older save. Nest rendering still needs a running
  window check. D-509 laying visits, daytime group following and visible egg
  collection remain unimplemented.
- 🟡 Popup egg counts and animal list now omit irrelevant worker fields and
  show each identifiable bird's inside/outside location; inspect the popup and
  its day/night scenes before acceptance. Building and egg tables are stacked
  on the left, with animal names on the right. Inspection app and isolated save root:
  `build/coop-review.7OekLpWk/`.
- 🟡 where are the chickens during the day? they are supposed to roam around in groups. there are enough requirements for it defined (The map uses the engine's foraging animal positions; visibility and grouping need real-window verification.)

Farms:
- 🟡 Animal-farm pasture fencing now surrounds the field and the shed stalls
  have closed fronts. Illustrative livestock are kept inside the map fence;
  check all animal types, day/night, and barn navigation in the running app.
- 🟡 Farm popup animals and the farmer figure have more distinctive detail;
  actual workers use snapshot presence and illustrative animals are labelled.
  Visual inspection remains.
- ⬜ Investigate delayed first farm (after day 30) and first child-enabling
  house upgrade at maximum household risk (day 53); reproduce, identify
  prerequisites and report any balance decision needed. The current seed-42
  default-settings regression builds a farm within 30 days; this does not
  establish what happened in the reported game or at maximum risk. In a safe
  day-8 copy of Pickle Vale, the queen has 13 wood, 20 iron and no stone;
  a level-1 farm costs 10 wood, 5 iron and 5 stone at the residents' building
  skill. The missing queen-owned stone blocks payment at that moment, but does
  not explain earlier construction choices.
- ⬜ Investigate report that parents do not have another child after their
  first leaves. Birth eligibility checks current residents, food, available
  space, queen strictness and a daily random roll, not previous children;
  inspect the affected game's actual household before attributing the cause.
  A focused seeded fixture confirms a second birth is possible after the first
  child moves to another house; it does not explain an individual save. In the
  day-8 Pickle Vale copy, both houses are full and no births are recorded, so
  it does not reproduce the reported child moving out.
- ⬜ Investigate report: two households at maximum household risk behave
  differently, with the low-budget home upgrading while the home with
  thousands of coins does not. Compare materials, residents, builder
  eligibility, project contention and the risk settings in the actual game;
  in the day-68 copy the level-2 house has 8,696 coins but no iron, while
  its level-3 upgrade needs 15 iron. This explains the current blocker, not
  necessarily earlier choices. Neither resident has iron-gathering skill;
  another resident does, but the available history does not establish why he
  did not gather it on earlier days. The day-68 market offered no iron, and
  the last recorded iron transaction was on day 50.
- ⬜ Investigate Pannenkoekstad's third house: its locally born adult gathers
  wood but reportedly neither sells it despite apparent market space nor
  gathers food, leaving no money for food. Inspect her skills and work choices,
  actual household stock, food supply, market availability and reachable
  routes in a copy of the saved game. On day 68 Ada sold 16 wood, bought
  nine food and had 605 coins and 20 food at 18:06; this does not explain
  the earlier report.

Walk mode:
  D-524: the player controls a separate visitor whose details are changed in
  settings; this replaces D-517's choice of an existing villager. Other
  D-517 interactions must be reconciled with the decisions below before use.
  D-525/D-534: conversations use a local AI model when feasible and fall
  back to local example phrases otherwise; no runtime network.
  D-526: visitor settings include name, appearance and sex.
  D-527/D-528: if a requested task is impossible, the resident finds an
  alternative and the player is told why and what the alternative is.
  D-529: select that alternative using the existing autonomous task choice.
  D-530/D-531: an impossible order still interrupts the current activity;
  orders take effect when the conversation closes and game time resumes.
  D-532: conversations resume time when closed, even if it was paused before.
  D-533: conversations end after five exchanges or earlier via Bye.
  🟡 In progress: an outdoor first-person camera, visitor settings, controls
  and a resident conversation screen with example phrases are connected.
  Collision, movement and the conversation clock still need window checks.
  An initial first-person castle interior and room navigation are being
  integrated; entry checks the open bridge and proximity, but physical bridge
  crossing and running-window checks remain open. Other
  interiors, instructions, purchases, inventory and animal/playground
  interactions are not connected. Local model integration and resource checks
  remain under development. Engine-only commerce groundwork can purchase actual
  market stock into a saved visitor inventory and give items to residents at
  home; giving elsewhere and UI integration remain open. This is not yet a
  complete walk mode.
  I need a new feature.
  Next to the streetview button on the map I want an option called "Walk around".
  When you click on it, the game speed will always be 1x, no higher options will be available. There will be a puppet on the center of the map that shows the map in first person view perspective.
  The puppet needs to be controlled with the arrow keys to walk. So I also want to have control buttons on the bottom left side of the map so that the puppet can move and turn these buttons will be above the zoom slider.
  When the button was clicked the button will change in "Back to the map". During the "walk around" mode, the current streetview and turn map and reset buttons are gone. the box with the controls will be a neat aligned box a lot smaller than the normal mode.
  Since other puppets are also supposed to walk around doing there things, we need to be able to click on them. when we do there will be a random conversation, during this conversation the time will be on pauze until the conversation automatically ends roughly after 5 times back and forth or when pressing the "bye" button in the chat (maybe we can use a chatbot for it to give random interactions). The user can give the puppets instructions during this conversation, like go home, or work as a ... etc. When given these kind of instructions, the other puppet will drop what he is doing and do that action. he will loose the income of the day because that. If he must work somewhere else, that income will be his income instead. If he had sold something on the market, he will still have those items and money in his inventory till the next time he comes home. This behaviour may trigger that he misses dinner. He is excused for the day and will simply eat as soon as he comes home.
  When the user clicks on a building, they will go inside the building also in first person view mode and also will be able to use stairs and doors to go to different rooms. Also in here, they can click on puppets and have a random conversation.
  When they click on the market to interact with it, they can also interact with the stands by clicking on it. When they do they will be able to buy things with an unlimited amount of money. If they buy things, those will be in there inventory (for this they have a backpack icon on the right bottom corner of there view that only appears if they have items).
  When they have items in there backpack they can deside to click on another puppet anywhere on the map, now instead of having a random conversation, they also get the option to give an item to them. If they use that option, a popup will appear so they can select the item they will give to them.
  When the puppet clicks on an animal, the game will pauze and a little animation will be shown (2 seoncds). If it is a mouse or wildlife, they will run away. If it is a cat, the cat does a playfull interaction. If it is a chicken, the chicken will flap his wings, or any other fun interaction.
  When the puppet decides to interact with a playground object, the game will pauze and a little animation will be shown (2 seoncds) of the puppet interacting with the object they clicked on.

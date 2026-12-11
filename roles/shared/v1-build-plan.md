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
Before starting do add any extra feature, remove all excisting saved games. No data migrations needed at all before the entire list has passed all the tests performed by the user.
Also after all these changes are completed, start the game with the latest version for a human inspection if things are actually fixed. So beter have an item completely fixed or the progress is considered lost.

- ✅ The previous game was closed normally and its saves moved out of the
  active save directory, without deleting them, before further changes.
- 🟡 The updated app was built, signed and launched for human inspection at
  `build/inspect-2026-12-11/A Perfect Little World.app`. User inspection and
  outstanding items throughout this list remain.

## Engine and contract tasks

- ✅ Expose actual gatherable positions through snapshot v17 without changing
  discovery rules (D-492); focused contract tests passed.
- ✅ Add free cats with engine-owned eligibility, unique names, events and
  immediate catches (D-494); eight focused engine tests passed.
- 🟡 The historical GameCore run included 100-day soaks, but those results do
  not validate food survival or balance because farm functionality was
  incomplete. Re-run the checks against the completed farm implementation.
- ✅ Add free coop-animal actions, orphan grouping and the unreachable-location
  fallback (D-495–D-498); 17 focused tests passed. Running-app verification
  remains open.
- ⬜ Verify cat and coop actions through the running app and save/reload.
- 🟡 Queen work-choice regression checks currently fail: the expected
  gathering/crafting choice is replaced by a teacher assignment in their
  fixtures. Investigate separately; the cause has not been established.

## Front-end Bugs and progress

The model fully started hallucinating and ignoring all requirements. There is a long list of bugs that it does not seem to want to resolve.

The initial front-end progress estimate was 2%; the percentage has not been
recalculated since the fixes below. There are a lot of bugs:

Status: ✅ implemented, but real-window verification is still needed; 🟡 partly
addressed or not yet verified against the full request; ⬜ open. These markers
do not imply that the visual result has been accepted.

The front end is being revised further. Real-window verification is still
needed. Older bundles do not include all current changes.
Do as many items as possible in one go in parallel. After a full iteration of multiple bugs the human will verify the output. Don't waste the humans time with a lot of small changes, but do as many as possible in one go. The human will verify the output and then you can continue with the next batch of changes.

Integration and verification:
- 🟡 Latest popup background inspection app:
  `build/popup-white.zmvYPGJH/A Perfect Little World.app`, with isolated saves
  under `build/popup-white.zmvYPGJH/demo-saves`. Visual acceptance remains.
- 🟡 Starter market inspection app:
  `build/header-market.Px15TCQR/A Perfect Little World.app`, with isolated
  saves at `build/header-market.Px15TCQR/demo-saves`. Start a new game;
  human visual and interaction inspection remains.
- 🟡 Latest inspection app runs at
  `build/frontend-ready.eMXzXWwS/A Perfect Little World.app`, with its own
  `build/frontend-ready.eMXzXWwS/demo-saves` root. Start a new game; other
  outstanding visual and interaction checks remain.
- 🟡 Latest demo, including D-501, runs from
  `build/frontend-d501.mu7c4h7W/A Perfect Little World.app` with its own empty
  `build/frontend-d501.mu7c4h7W/demo-saves` root. Start a new game; visual
  and interaction inspection remains. Older games were not modified.
- 🟡 The 11 December popup/coop presentation update builds and
  runs from `build/frontend-inspect.HLjP5Ixp/A Perfect Little World.app`, with
  its own empty `build/frontend-inspect.HLjP5Ixp/demo-saves` root. Start a new
  game. Human visual and interaction inspection remains; older saves and
  bundles were not modified.
- 🟡 Demo batch: castle, school/workplaces, map, market and table fixes have
  been implemented in parallel and the integrated release build succeeds.
  The new isolated demo is running at
  `build/frontend-final.sb46ne45/A Perfect Little World.app` with saves under
  `build/frontend-final.sb46ne45/demo-saves`. Start a new game there; visual
  and interaction acceptance remain outstanding. Earlier demos and saves were
  not modified.
- 🟡 Updated demo running at `build/frontend-batch.U4CTJbeg/A Perfect Little World.app`
  with a separate `build/frontend-batch.U4CTJbeg/demo-saves` root. It includes
  chicken renaming and castle decoration; start
  a new game. Previous demo games were not modified. Visual acceptance remains.
- 🟡 Latest live demo launched from `build/frontend-demo.ZzHYcV5L/A Perfect Little World.app`
  with its own `build/frontend-demo.ZzHYcV5L/demo-saves` root. Start a new game
  from the selection screen; this includes the latest cat and coop controls.
  Running-window acceptance remains open.
- ✅ The 29 focused cat and coop engine tests pass, including deterministic
  continuation and encoded-world round trips. SQLite and running-window
  interaction checks for the new controls remain open.
- 🟡 Demo build launched from `build/table-layout.pZBUyWg2/A Perfect Little World.app`
  with an isolated `build/table-layout.pZBUyWg2/demo-saves` root. Start a new
  game in its game-selection screen to exercise real interactions; it does not
  use the existing saves. Visual and interaction acceptance remain open.
- ✅ The integrated SwiftPM app builds in release mode with the current cat and
  coop controls. A separately signed bundle is available at
  `build/frontend-current/A Perfect Little World.app`; existing bundles were
  left untouched.
- 🟡 The current release executable starts with `--mock` and remains running
  without opening a real save; window contents, interactions and visual
  comparison are not yet verified.
- ✅ Eight focused manual-cat tests and 17 focused coop tests passed.
- ⬜ Verify current UI changes in a running window and check save/reload through
  the app; do not overwrite existing app bundles or saves.

General overview:
- 🟡 Inspect outstanding tabs at minimum and wide window sizes, including long names,
  editing, actions and navigation. Visual acceptance remains open.
  Inspection app: `build/responsive-tabs.paEPfsr8/A Perfect Little World.app`;
  isolated saves: `build/responsive-tabs.paEPfsr8/demo-saves`.
- 🟡 New hens and roosters receive sex-appropriate generated names (D-505).
  Existing saved and player-chosen names are not silently changed.
- ✅ under the main part of the screen I don't want to know where the Jester is. He is part of the main building.

The map:
- 🟡 why are the puppets larger than the buildings. please scale it beter and zoom a bit more in by default. (Map figures were reduced and the default zoom adjusted; visual proportions still need checking.)
- 🟡 also when there is someone at the market, it is a monster who invaded it. (Market figures were rescaled; visual checking remains.)
- ✅ even worse, when you click on a monster, a crap designed popup comes up. remove that.
- 🟡 why is there no wildlife (The map now renders real wild-animal objects from the v17 snapshot; visual checking remains.)
- 🟡 why are there no stone or iron resources? (The map now renders their actual v17 snapshot positions; visual checking remains.)
- 🟡 the puppets look like crap, make them more realistic arms, legs, a face with a smile, hair that is not a block. I want to see them interacting with the environment, so they need arms. (Map figures have arms, legs, faces and hair; environmental interaction remains open.)
- 🟡 Map presentation: birds sharing an engine cell have separate visual
  offsets; coop windows show birds actually inside; decorative fish swim/jump
  and pause with the game; gardens and playgrounds avoid resource cells.
  Running-window verification remains.
- 🟡 Check live seasonal and weather behaviour; map rendering still needs verification.
- 🟡 there is a lot of effort put into seasonal interaction requirements, also in the mock. Use it. (Autumn leaves, spring nests, winter skating tracks and a cosmetic winter vignette were added. Actual participant interactions remain unavailable; visual and pause behaviour still need checking.)
- ✅ map controlls, do not display the up, down, left, right buttons instead use the keyboard input for those
- ✅ we don't need the slider + the zoom in and out buttons, use 1 of those options, not both
- ✅ I need to be able to rotate the map in the low angle mode (please call it street view) without the horizontal rotation options, this feature is useless. The current options to do horizontal rotation will be able to put the map up side down.
- 🟡 plants that grow on roads is not acceptable: decorative shrubs and
  flowers are now centred in their unoccupied cell, rather than offset onto
  the road edge. Existing gatherable positions are not altered.
  Running-window verification remains.
- 🟡 Bug: the initial market is gone. D-502 now requires a working market at
  the start of new games. Implemented using seeded road-frontage placement;
  running-window inspection remains.
- ⬜ streetlights should produce light at night, but they don't. there needs to be an area of the map around the streetlight that is illuminated. 
- ⬜ houses where children live, should have a small visible garden with playground equipement available. also if a child is playing in it, I want to see this on the map.
- ⬜ houses where no children live in should still show a small garden on the map, but with a bbq and a place to sit, no playground.
- ⬜ since it seems impossible to have the coop beter visible on the map, I would like to show a little outside area for the chickens on the side of the street and have the building of it further from the road due to that.
- ⬜ school building: can we make the school roof flat and with a school bell outside the building? that will make it more clear that this is a school
- 

popups:
- 🟡 All in-window popup and confirmation backgrounds changed from grey
  material to opaque white, with a light foreground scheme for readability.
  Running-window inspection remains; accepted notification colours are unchanged.
- 🟡 Replace close buttons with a red X across entity, castle, queen, settings,
  game selection and standalone interior popups. Implemented; inspect and
  verify the close action and Escape, including mandatory game selection.
- 🟡 Keep popup boxes at their current sizes and overlay the map without resizing it. Running-window verification remains.
- 🟡 Clicking the backdrop closes the in-window popup; initial game selection remains mandatory. Verify backdrop, Escape and scrolling in a running window.
- 🟡 New-game, game-management and chicken-removal confirmations use an in-window overlay. Verify confirmation actions, cancellation and backdrop clicks in a running window.

Main building:
- 🟡 rooms are boring, more decorations needed. please also add a label to each room so we know what room it is. Similar style as the school (Room labels and more dining-room decoration exist; further comparison remains.)
- 🟡 the dungeon: our prisoners can just walk out of the jail the way it is illustrated. I don't believe this kind of jail. also how about walls and decorations. (Two enclosed, locked barred cells, masonry, ceiling and decoration were added; visual checking remains.)
- 🟡 balcony. a balcony is viewed from the outside of the building. There are pretty well document requirements used for the mock. How about using them. (Facade, towers, railings, windows, banners and a simplified snapshot-based village vista were added; moving villagers and visual checking remain.)
- 🟡 the dining room is missing too. The requirements are pretty well documented, please use them. (A dining room with set table, seating, paintings, fruit and chandelier exists; visual checking remains.)
- 🟡 Additional kitchen, bedroom, staff-room and throne-room furnishings and
  figure details were added. Compare all rooms with the mock in the window.

Houses:
- ✅ the name field is longer than the name field for the main building this makes the the top with the input fields messy, please make it neater
- 🟡 there are no walls between the rooms. in the requirement it says that there needs to be one main bedroom with a 2 person bed and that the rest of the rooms are one person bedrooms (Walls and beds were added; real-window checking remains.)
- 🟡 the bedrooms need to be decorated in the style of the person sleeping there. There also need to be labels for whos room it is. (in the same style as the room labels in the school) (Labels are illustrative: actual room and bed assignments are not in the snapshot.)
- 🟡 decorations of the childs rooms are clearly specified in the requirements covered by the mock. USE IT (Child furnishings and toys were added; baby age in days is not available.)
- 🟡 there is a garden, but the graphics are crap! and there are also no things for the kids to play with. this is also really well put into requirements. (Terrace, BBQ, flowers and child play equipment were added; visual checking remains.)
- 🟡 how about doors in the rooms, you can design it to be transparant so you can see inside of the room and have the impression there is a door without it looking this crap. (Transparent doors were added; visual checking remains.)
- 🟡 the behaviour of persons inside the house is well documented with a lot of examples, as shown in the mock. USE IT (Occupants and sleep poses use snapshot activity; room placement is explicitly illustrative. Other documented interactions and visual verification remain.)
- 🟡 Extra garden and house details and more recognizable occupants were added;
  detailed interactions and actual room assignments remain unavailable.
- 🟡 adding and removing cats is not possible right now. it is allowed in the mock with a limit of 5 cats. (Free addition exists under D-494; removal and renaming are implemented under D-500. Focused engine checks passed; running-window and save/reload verification remain.)
-
School:
- 🟡 there is no school bell (A visual bell and a snapshot-time-driven swinging animation were added; sound and running-window verification remain.)
- 🟡 in general, if you offer features to move something or zoom in and out, also offer buttons to reset that. (Map, castle, house, school and workplace controls have reset; check other views.)
- 🟡 how about doors in the rooms, you can design it to be transparant so you can see inside of the room and have the impression there is a door without it looking this crap. (Transparent classroom doors were added; visual checking remains.)
- 🟡 apparently there is a difference between a blue box, multiple level of green box and brown boxes. those are not details that matter, this is crap! Have a look at the mock if needed (Skill-specific accessories were added; visual comparison remains.)
- 🟡 there is no stairs to go down at the third and second floor. Have a look at the mock! (Downstairs navigation exists; placement and appearance still need checking.)
- 🟡 School stairs, entrance bell, classroom furniture and accessories were
  made clearer. Visual comparison and navigation checks remain.
- 🟡 I actually also want to see the playground on the map too. (A map playground was added; placement and appearance need checking.)

gathering offices:
- 🟡 decorations are too vague, use more accessory and less vague decoration ideas are documented in the mock. (Office accessories were added; comparison remains.)
- 🟡 Additional gathering tools and daily output displays were added; compare
  against the mock and check snapshot values in the running app.

Market interior:
- 🟡 Striped peaked stalls, seller aprons and symbolic goods based on actual
  stall items were added. Quantities and sales are unavailable in this view;
  buyer animation and running-window checks remain open.

chicken coop:
- 🟡 User reports the coop is too large and too close to the next building;
  its map model was reduced without moving the simulation building. Outdoor
  bird models are larger for visibility. Visual inspection remains.
- 🟡 User reports no chickens outdoors. D-501 removes the old 15-animal
  foraging threshold, so the five starter birds and birds in new coops can
  forage in daytime. Existing night, family and reachability rules remain.
  35 focused animal and coop tests and all 410 GameCore tests pass;
  running-window inspection remains.
- 🟡 chickens sleep on a roosting stick unless they are broody. (Adults perch and broody hens use nests; chick placement and actual appearance need checking.)
- 🟡 Coop interior adds straw, nests and incubating eggs; chicks are placed
  near identifiable mothers, with a fallback where names are ambiguous.
  Running-window verification remains.
- 🟡 the building does not look like a chicken coop on the map (The map model was changed; visual checking remains.)
- 🟡 decorations are too abstract, make it pretty and there is supposed to be hay on the floor with this crappy level of detail I don't see the difference between a chicken and a stone or the floor. (Straw, nests, feeding equipment and distinct birds were added; visual checking remains.)
- ✅ in the table with the animal names start the sentence if it is a rooster, hen or chick. In general, it can be on the same line, so avoid the silly dropdown.
- 🟡 where are the chickens during the day? they are supposed to roam around in groups. there are enough requirements for it defined (The map uses the engine's foraging animal positions; visibility and grouping need real-window verification.)
- 🟡 the coop is nearly invisible since it is too close to the building next to it. (The model is larger and has an elevated chicken-emblem sign without moving its simulation position; visual checking remains.)
- 🟡 the ability to add and remove hens, the rooster (max 1) and chicks is missing, (hens and chicks to a maximum of 15) add it. it is documented behaviour and working in the mock. (Engine actions and coop-table controls were added for D-495–D-498, with 15 animals total including the rooster. Seventeen focused engine tests passed; running-app verification remains.)

Farms tab:
- 🟡 Farm type selection, specific crop/animal visuals and gradual farm stock
  are implemented under D-506/D-507. D-508 cancellation on collapse is
  implemented; integrated and user inspection remain. Exact-midnight work-start
  ordering remains unverified, and old mid-day saves cannot reconstruct work
  performed before farm work tracking existed.
- 🟡 Farm cards have type-specific icons, an inline wider type menu, a shed
  icon for stock and a care badge aligned above completed days without work.
  Upgrade/construction status remains visible. Both farm map types have sheds. Door signs distinguish
  exits from doors to gardens, playgrounds and pastures. User inspection remains.
  Production uses type-specific illustrative icons; production remains ordinary food.
  The current editable, paused inspection game is isolated under
  `build/farm-review.tw0Btm08/`.
- 🔴 The farm construction regression for seed 42 currently does not build a
  farm within 30 days. A separate seed produced a farm for an isolated editable
  demo; the construction failure remains unresolved.
- 🟡 Verify field, pasture and shed visibility and opening the correct farm
  popup in the running app.

Farms:
- 🔴 Farm construction and hunger: the seed-42 regression currently fails to
  build a farm within 30 days, despite an earlier successful run. Investigate
  the regression. Previous hunger and risk calibrations are faulty as evidence
  for the intended game because farm functionality was incomplete. Reassess
  food supply, starvation, balance changes and acceptance limits after the
  complete farm rules have been implemented and verified.

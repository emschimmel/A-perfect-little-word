# 04 — Front-End Developer

**Welcome to the project.** This is the role you can start today, even before the
simulation is finished.

You build the macOS window: the clock, the tables, and the controls. You do **not**
decide game rules and you do **not** calculate anything. The simulation produces a
snapshot; you display it. If a number is wrong, it is a rule or data problem for
another role — not something to fix in a view.

## What the game is (30 seconds)

A small village runs by itself. Workers gather materials, learn skills, live in
houses with a shared budget, have children, and buy food. A queen in the main
building spends money. One village day takes 15 real minutes at 1× (D-774). Version 1 is a
autonomous simulation with a map, tables and a day counter. Pause/speed, optional
renaming and queen strictness are requested controls (D-54/D-58); the mockup's
additional edit buttons do not by themselves define finished-game actions.

## Your mission

Make the simulation **visible, readable, and pleasant to watch** in SwiftUI.

## You own / you do not own

| You own | You do not own |
|---------|----------------|
| The SwiftUI app, window, navigation, tables | Game rules and formulas |
| Layout, colours, typography, icons | Balance numbers |
| Pause / speed controls (display only) | SQLite queries (never read the DB) |
| Empty states, formatting, sorting, tooltips | Snapshot shape (request fields from sim) |
| Accessibility and dark mode | The engine or the day loop |

## Technology

- **Swift + SwiftUI**, macOS app (macOS 14 or newer), built **without Xcode**
  (D-400): a SwiftPM executable in `App/`, wrapped into
  `A Perfect Little World.app` by `scripts/build-app.sh` and ad-hoc signed.
  Only the Command Line Tools are needed. No SwiftUI Previews: check changes by
  running the app and comparing with `mockups/dorp-kaart-voorbeeld.html`.
- The UI plan has been typechecked with Swift 6.3.3 against macOS 14 APIs on the
  planning Mac, so target **macOS 14 or newer**. Repeat the visual checks on your
  own Mac by running the `.app`. Details:
  [`shared/ui-feasibility.md`](shared/ui-feasibility.md).
- Data comes through [`shared/data-contract.md`](shared/data-contract.md).
- Word list: [`shared/glossary.md`](shared/glossary.md).
- The project is shared through a **private git remote**. Pull before you start,
  keep commits focused, never commit saves or build output, and never make the
  repository public. Setup and daily commands are in the root
  [`README.md`](../README.md).

## Requested table/UI behaviors

### Current reviewed layout — 11 December 2026

The designer considers the reported requirements mismatches in the tabs and
top bar addressed. Preserve the reviewed layout below; do not revert it to an
older mockup or earlier table-column description. This is not acceptance of the
map, map popups, simulation, persistence or balance. The mockup remains a
reference for those areas, not a source of new simulation rules.

- **Top bar and navigation:** show the editable village name and day; use
  full-width navigation tabs. Show season, weather and temperature, the village
  clock, pause and speed controls, and settings. Speed presets are 1×, 2×, 5×,
  20× and 60×, with an integer slider from 1× to 60× (D-503). Notifications
  overlay content without resizing it; keep their accepted appearance.
- **Workers:** top-aligned cards show identity with age and sex indicators,
  editable name, skills with expandable overflow, and home/workplace. The queen
  has her own row. Where snapshot mood is available, show its localized angry
  (red), neutral (yellow), or happy (green) icon after the name; do not infer a
  mood when the snapshot value is unknown.
- **Houses:** cards show the editable name and navigation, residents and
  capacity, stock, cats, level, budget, duration and risk. Keep resident
  navigation, cat controls and the separate daily-output display.
- **Buildings:** show the name, assigned workers, status and navigation on the
  heading line, with building details, workers and production underneath.
  Chicken coops have their own tab.
- **Farms:** show a type icon before the editable name; place the care-today
  status above completed days without work, with navigation at the right.
  Type is an inline, wide dropdown. Show production on one line with the
  type-specific illustrative product icon, and stock with a shed icon.
  Product icons do not create separate resources; farm production is food.
- **Chicken coops:** show the name and navigation on the heading line;
  broodiness status is above the second column, which contains labelled egg
  counts. Show animal counts and names with appropriate icons, mother names for
  chicks, individual removal, and add controls. A broody status replaces idle.
- **Food subtypes (D-685):** keep food as the aggregate label in ordinary tabs.
  Show subtype rows and icons in fridges, market stalls and coop chests, and
  subtype stock alongside the food total on farms. The fridge ends with a bold
  aggregate food row; its backpack controls transfer the selected subtype.
- **Main building and Events:** retain their reviewed presentation, including
  event filtering and navigation. Do not move the jester into the general
  overview. The castle popup shows a role icon before each person or staff group.
- Preserve existing name editing, accessible navigation and localized Dutch and
  English text. Keep layouts usable at narrow and wide sizes.

The following behavioural requirements continue to apply independently of the
reviewed card layouts:

- All names are limited to 20 user-perceived characters (D-64); explain the
  limit and reject longer edits without changing the existing name.
- In the mockup, stack add buttons vertically and keep each animal's remove
  button immediately beside its name, including at narrow widths.
- **Werkers tab**: when skills overflow is shown as `+N meer`, it must be clickable to reveal the remaining skills (and collapsible again).
- **Huizen tab**: sort highest level first. A new cat gets a random editable
  name (D-56). In the mockup each cat has a remove button.
- **Kippenhokken tab**: individual egg incubation is decided (D-83), while its
  timing and stock semantics are decided (D-395); omit the separate
  detail block and manual egg pickup. Players may add or remove individual
  animals for free, selecting an existing mother hen when adding a chick
  (D-495); the engine enforces the animal and rooster limits. Removing the
  coop itself remains a mockup-only control.
- In the HTML mockup, clickable fields in tab panels are visibly buttons; the
  selected tab is reflected in the URL and restored on reload and browser
  navigation. Mock data changes themselves are not saved by this mechanism.

## The v1 window

- D-624: put each building's current name on a sign above its entrance and
  update it when the building is renamed. Implementation and running-window
  acceptance remain open.

One main window. Suggested shell (the layout is yours to refine):

```
┌──────────────────────────────────────────────────────────────┐
│  AI Game — Day 12                    ⏸  ▶  1x  2x  5x  60x  │
│  ████████████████░░░░░░░░  3 min 12 s left in this day       │
├──────────────────────────────────────────────────────────────┤
│  [ Kaart ] [ Workers ] [ Houses ] [ Buildings ] [ Main ] [ Events ] │
├──────────────────────────────────────────────────────────────┤
│                                                              │
│   selected view (map or table content)                       │
│                                                              │
├──────────────────────────────────────────────────────────────┤
│  Saved 14:32 · 46 workers · population stable                │
└──────────────────────────────────────────────────────────────┘
```

## Map / visual view (kept feature)

The **Kaart** view is a real game feature (not a throwaway example). Keep the
visual style friendly, colorful, and readable. The reference mockup is
[`../mockups/dorp-kaart-voorbeeld.html`](../mockups/dorp-kaart-voorbeeld.html).

### Map appearance and behavior (requested)

- Show the village from above: houses, main building, school, workplaces, paths,
  trees/bushes, a pond, and a chicken coop.
- Show only buildings that are actually built. Buildings that are not built yet
  must not appear on the map.
- The map supports pan (click-drag to move the visible area) and zoom (slider).
- When more buildings are added/built, the map should auto-zoom out so the
  village remains visible (while still allowing manual zoom/pan).
- Houses should be drawn compactly (small) so there is room for more town space.
- People, cats, and chickens are visible on the map with distinct looks and name
  labels. Draw bushes behind name labels so they remain visible.
- Animate collecting two map objects per working gatherer/day, display finite
  stocks and next-day replenishment, and zoom out as resources and houses make
  the map busier (D-62). The mockup's alternative activity is unspecified until
  the autonomy rules are decided (D-63).
- Above the map, show a compact resource strip. Left: the queen-strictness
  label with the slider beside it and its explanation underneath. Right: one
  stock chip per resource with the same icons as on the map. The chips fill all
  remaining width, are top-aligned with the strip, and use slightly smaller text
  so the row fits comfortably.
  The mockup's numbers are demo data. Counts of gatherable map objects are not in
  the current data contract: ask the simulation developer for a field, or show
  `resourceTotals` (village stock) instead — both need a designer decision.
- Show the surrounding terrain when zooming out and position generated resources
  outside the village where possible. Worker discovery is independent of camera
  zoom (D-65); relevant skill increases sight distance and finding chances
  (D-67). The mockup treats all sample resources as known until D-66.
- For the real game, draw gameplay-relevant positions and movement from
  simulation state rather than deriving routes, speeds or reachability in the
  view. Travel rules are in
  [`specs/travel-distances.md`](specs/travel-distances.md). Contract v5 adds
  the position and movement fields; request an agreed, versioned
  contract revision and updated mock data before real integration. Cosmetic
  animation must not change simulated positions or event outcomes.
- Animals/people movement: roam naturally, do not loop in the same spot, do not
  walk backward, and do not walk over water. Chickens/kuikens may pause to peck.
- Map figure heights relative to an adult puppet: cats 50%, adult chickens 40%,
  chicks 20% and human children 70%. Apply consistently at markets too.
- Cats and chickens visibly roam. Cats stay near their homes; mice can be
  caught or die after two nights without food (D-178/D-200/D-201).
  Players can add cats up to five per house, rename them and remove them
  (D-494/D-500).
- Pond: show fish swimming and occasionally jumping.
- Wild animals appear at the side of the map (for hunters/gatherers flavor).
- Chicken coop: chickens are group animals (minimum 3 in a group) and go inside
  the coop at night.
- Chicks stay visibly close to their own mother; chicks and roosters are
  recognizable and distinct from hens (D-55).
- During the day, chickens leave the coop and forage in small groups at random
  locations near the houses; hens, chicks and the rooster all count, and chicks
  stay near their mothers (D-59). The mockup does this for every coop, and
  spreads the groups over more locations when a coop holds 15 animals.
- Do not show anonymous people on the map.
- Work is visible on the map during the day (visual feedback):
  - Woodcutter chops trees.
  - Hunter hunts wild animals.
  - Stone/iron gatherers collect stone/iron outside the village.
  - Plant gatherer collects plants outside the village (plants visibly removed).
  - Wood/stone/iron processors work at their worker houses.
  - Farmer works at the farm (when a farm exists).
  - Teachers/students visibly learn at the school.
  - Market: show a stall with a vendor and a buyer walking by when a sale is
    possible. A buyer is a paid villager who may stop by the market after work.
    A buyer only appears when there is a seller offering something. No market
    buying/selling at night. A purchase visually indicates the bought resource
    increases for the buyer's household (actual rule/data via simulation/contract).
- Playground near the school. School runs from the start of daylight until
  **14:15**; afterward only school-age children can play there, without learning
  skills. Children cannot buy at markets (D-87); school-age eligibility is
  not yet defined.

### Village time and day/night

- Show the **in-world village clock time** for villagers (not only the real-world
  15-minute day timer). One in-game day takes 15 real minutes, but villagers experience a full
  day clock.
- Show that clock in the top bar, immediately left of the pause and speed
  buttons. Do not repeat it as a separate time card below the map.
- Sun rises at **07:00** and sets at **19:00** (display/visual rule; confirm with
  designer before engine implementation).
- Just before sunset, villagers go home and chickens go into the coop.
- During the day (sun up), villagers go to work/school.
- At night (sun down): everyone is inside their house with lights on, and the
  map looks dusky/dim. When people are inside, show them sitting in front of the
  window.
- Day/night changes the map lighting (bright day, dusky evening, dim night with
  warm light visible through the house windows).
- The mockup follows its running clock automatically, including pause and speed;
  it has no manual moment selector or explanatory text over the night map.

### House interior (mockup interaction)

- On the 3D map, face each house's front door toward an adjacent road. If an
  older village has no adjacent road for a house, face its nearest road without
  changing the saved layout. Keep the entrance clickable in Walk mode.
- Clicking a house's front door on the map opens an interior overlay for that
  house. The X button, the Escape key and a click on the dimmed backdrop close
  it. Door clicks must not start a map drag and must not trigger the editable
  house label.
- Show one floor at a time, ground floor first. A row of floor tabs and the
  staircase in the drawing both switch floors; the up/down arrow keys also work
  while the overlay is open. Stairs are clickable in both directions.
- Ground floor: kitchen, dining room and living room, plus a garden door.
- Garden view: a seating area with a BBQ; add play equipment (swing, slide,
  sandbox) only when the household has a child. The door back inside returns to
  the ground floor.
- Second floor: one double bedroom, one single bedroom and a bathroom.
- A house with room for more than three residents gets a third floor with up to
  three single-bed bedrooms. In the mockup, a local demo capacity of 4 shows 1
  room, 5 shows 2 and 6 shows all 3. The house is drawn taller on the map only
  while the third floor is shown, with the extra floor directly under the roof
  and sloped top edges.
- Every room has at least one window; rooms have a ceiling lamp that is lit when
  it is dark outside, and bedrooms have curtains. Decor follows the illustrative
  occupant: a child with skill-based age below 5 has a crib and baby toys; from
  age 5 use a single bed, desk and older-child toys. Child-room colours and
  posters follow the child's sex. Adult rooms can show a computer desk. Empty
  bedrooms are shown as guest rooms.
- Residents appear in the room where the demo clock puts them. The list at the
  bottom of the overlay always names every resident with their current activity
  and place, including residents who are away (school, work such as chopping
  wood, the market, the playground).
- Household meals happen in the dining room, or at the garden BBQ; everyone is
  in bed from 22:00 to 05:00. These are presentation choices for the mockup and
  are not new simulation rules.
- The **demo plekken** control and the **baby** toggle are mockup-only: they
  change local preview data so the 2- and 3-floor layouts and the age-based
  bedroom variants can   be seen. This control previews capacities independently of level; actual house
  capacity follows D-142 ([`specs/houses.md`](specs/houses.md)). The interior needs snapshot fields for household budget,
  resources, residents, rooms and activities; the current data contract does not
  define them yet, so request them from the simulation role rather than reading
  the database in the UI.

### Building interiors (mockup interaction)

For popups showing multiple rooms, show a 50%-opacity see-through front wall.
Doors to the rooms belong in that wall, not at the sides; rooms remain visible
and doors remain usable. Allocate approximately 70% of the floor depth to the
rooms and 30% to the hallway, leaving clearance between stairs and room doors.
In house living rooms, place the sofa sideways facing a television.
Water and food belong inside their containers; windows belong in wall openings,
and kitchen sinks are recessed into counters. Include a refrigerator and a
living-room sleeping basket when the house has an assigned cat. Render actual
people and animal locations from the snapshot; do not imply an outdoor cat is
inside merely because it has a home.

For renameable entities, the popup title itself is the inline name editor; do
not show a second name editor underneath. Show the building type immediately
next to the non-editing name on the same row. When the colour and layout/style
controls fit beside it, place them left-aligned between the title and close
button. Otherwise keep the close button on the title row and move the appearance
controls below it. Preserve name validation and cancellation. Dead workers and
other non-editable entities remain non-editable.

The mockup also opens interiors for the chicken coop, both gathering offices,
the three crafting huts, the market, the school, each farm and the main building.
They reuse the house overlay shell: a title and short status line, top
statistics, a demo label, an optional floor-tab row, the drawing, and a bottom
list of the people or animals involved. The X button, the Escape key, a click on
the dimmed backdrop and the door drawn in the interior all close the overlay.
Map door clicks must not start a map drag or trigger a building name.
Keep overlays compact enough for smaller screens: limit their height and allow
their contents to scroll, while keeping the drawing proportional.

- The crafting huts and the market are **not built in the starter village**. A
  mockup-only **"Voorbeeldgebouwen tonen"** checkbox on the map reveals them so
  their interiors can be inspected. They keep `data-built="false"`, do not count
  toward the village and are not saved; the checkbox is not a player build
  control.
- **Chicken coop:** a straw floor with four nest boxes, a roost, a feed trough
  and a water trough. The broody hen sits on a nest with eggs; at night the
  rooster and non-broody hens roost and the chicks sleep on the straw close to
  their mother or each other. By day the other birds are outside, and the bottom
  list gives each bird's activity and location. The top shows eggs laid today,
  uncollected eggs and incubating eggs. Broody/incubation counts are demo values;
  the real rules are D-395.
- **Gathering offices (wood and hunting):** one floor with the trade's tools, a
  desk with paperwork, a wall map, windows and a lamp. The top shows today's
  gathered amount and the building level; the bottom lists who works today and
  what they collect. The office is normally empty; between 12:10 and 12:35 a
  worker may be shown doing paperwork (mockup-only timing). The map currently
  draws only the wood and hunting offices; the iron and stone offices in the
  building table have no map drawing, so they have no door or interior yet. This
  is an existing mockup gap, not a decision that those offices lack interiors.
- **Gathering offices in the app — outstanding visual requirements:** the wood
  office exterior is recognisable to the user, but its interior needs more
  decoration; the exact additions have not been specified. Distinguish the
  iron office exterior from the stone office, and add a glowing furnace,
  mining equipment and hard hats inside, plus some helmets outside. Give the
  stone office a large exterior hammer, mine carts containing stones and
  recognisable interior details. Give the hunting office more weapons, a
  mounted deer head, cage traps and other decorations, plus a decorative
  hanging animal outside; address the tree obstructing the office view.
  Keep decorations illustrative and do not move or hide real gatherable
  objects merely to change the view. The user has accepted the gathering and
  hunting neon signs and found the daily collected amounts clear; preserve
  those. The user approved the updated offices and reported no obstructing
  tree in the inspected hunting-office view.
- **Castle furnishings:** the queen's bedroom needs more plants. The kitchen
  should look furnished for three cooks. The staff quarters need small private
  rooms with a bed, pillow and wardrobe or chest; without room assignments in
  the snapshot, their layout is illustrative. The throne room needs plants, a
  luxurious appearance and a default audience explicitly identified as
  decorative rather than actual simulated villagers. The bedroom and treasury
  should look like tower rooms; stairs to the dungeon and from those tower rooms
  to the throne room should visibly descend. Inspect these in the app.
- **Castle doors:** connect the throne room's left door to the dining hall's
  right door and its right door to the courtyard's left front door. The dining
  hall's left door connects to the kitchen's right door; the kitchen's left
  door connects to the courtyard's right front door. The courtyard's left and
  right rear doors lead to the stable and staff quarters respectively. A
  double gate at the rear connects the courtyard to the drawbridge; the throne
  room has no exterior door. Keep the existing stair locations.
- **Crafting huts:** one daytime workplace per material. Wood shows a bench and
  a chair in progress, stone a kiln and bricks, iron an anvil and tools; all have
  a material pile, finished items, windows and a lamp. The top shows today's
  output and building level. The bottom lists each worker's activity, including
  making a product or fetching material from the market. Products and amounts
  are demo values; the confirmed product catalog and production rules are in
  [`specs/crafted-goods.md`](specs/crafted-goods.md).
- **Market:** the overlay gives an overview of the number of stalls and the
  resources on offer. Each stall names its seller, the amount offered and the
  amount sold; buyers animate from the edge to the relevant stall and leave.
  The queen visits at the end of the market day (D-86); a mockup button can show
  her visit immediately. Outside 07:00–19:00 the stalls stay visible as an
  overview but the overlay is marked closed, with no buyers or queen, because
  there is no night trading (D-51). Market rules are still proposed (D-51) and
  children cannot buy (D-87), so the overlay presents demo stalls only.
- **School:** four floors with three rooms each. The 11 skills each get a
  classroom; the twelfth room is a non-skill "Stille leeshoek" used to fill the
  top floor. That layout is a mockup presentation choice, not a decision about
  how many classrooms a school has. Every classroom shows its name, a
  blackboard, a window, a lamp and skill-specific accessories. The ground floor
  has the closing door and a door to the playground; stairs and the floor tabs
  move between floors, and the up/down arrow keys work while the overlay is
  open. Clicking the playground on the map opens the school directly at the
  playground. Clicking a room selects it and jumps to its floor. One teacher moves
  between the rooms that have pupils, or does room activities when nobody is
  learning. The bell by the ground-floor door animates during 07:00–07:05 and
  14:10–14:15. The bottom list names the teacher and every pupil with room,
  floor and current skill level with an arrow to the next level. The teacher is
  demo data; the pupils reuse the demo residents.
  - The playground has a swing, see-saw and slide, with the school building and
    a door back to the ground floor. Children play there after 14:15; the
    mockup sends them home at 16:30. Play does not teach (D-87). The demo's
    adult learner goes home instead, since only school-age children use the
    playground.
  - After 14:15 the pupil list shows the child on the playground and a **demo**
    badge for the skill practiced that day. Real learning uses D-259 and
    precedes the pencil roll under D-290; other simultaneous events remain
    open. The badge is presentation only and must not become the engine's rule.
- In the app school popup, do not add a duplicate classroom-name bar above the
    scene. Show mockup-style cards for each teacher and pupil actually present
    with their snapshot activity; room placement remains illustrative. Children
    actually playing should move rather than stand still.
- **Farm:** clicking a farm on the map (or its name in the farm table) opens a
  popup instead of the old name/type editor. The header has a name field and a
  type selector side by side on the left, with building level, produced today
  and stored amount on the right. Livestock farms show the pasture by day and
  the barn at night; the barn door opens the barn view by day, and the barn's
  stable door lets a night visitor look out at the empty pasture. Crop farms
  show a field whose crop follows the type. The barn has stalls, feed and water
  troughs, hay bales and a pitchfork; milking buckets appear for cows and goats,
  nests with eggs for chickens. Farmers appear only in the scene that matches
  their current task (pasture, barn or field), change position over the day and
  have a small walking bob. The bottom list names each farmer with their current
  task and place, including market deliveries and purchases, and shows the farm's
  status and days without care. Mockup values are examples; the real type
  selector is a player control under D-506. Actual farm work resets
  the care counter; two unused days lead to failure and collapse (D-341).
  Animal-farm pasture fencing and shed stalls must look enclosed, with
  illustrative livestock visibly inside rather than protruding through rails.
- **Main building:** clicking the main-building door opens the throne room. The
  name field at the top left renames the building in the mockup and updates the
  map label and tab title. The top right shows level, the queen's total earned,
  total spent and food. The queen moves between the throne room, treasury,
  dining room, balcony and market according to the demo clock; the bottom list
  says where she is and what she is doing. A demo logbook ties observations,
  advice, interventions and considerations to the queen-strictness slider
  (D-90). A second, synchronized slider immediately above the logbook changes
  the same setting as the map slider. The queen is drawn in the throne room only
  when her demo location is the throne room; the map, market and location list
  reflect the same demo location. Only the queen lives in the main building. The logbook is
  presentation only: exact thresholds, frequency and consequences follow D-398
  ([`specs/queen.md`](specs/queen.md)), so the mockup entries must not
  become engine rules.
- The interiors need snapshot fields for coop birds/eggs, gathering tasks and
  output, building levels, crafting workers/products/inputs, market stalls and
  offers, school rooms/pupils/teacher activity, farm name/type/level/production/
  stock/care and farmer tasks, and main-building level, queen totals, food,
  strictness, current room/activity and intervention records. None of these are
  in the data contract yet; request a versioned addition from the simulation
  role instead of reading SQLite or inventing values in the view. All schedules
  and demo numbers above are presentation choices for the mockup, not new
  simulation rules.

- **Castle and court (proposed):** [`specs/castle-court.md`](specs/castle-court.md)
  covers the hill, moat, automatic drawbridge, road, eight main-building rooms
  and the jester row in the main-building popup (not the bottom tracker, D-489). Crocodile danger, bridge timing and
  queen-activity navigation are confirmed by D-343/D-344/D-347; the jester
  cadence is confirmed by D-346. Wait for the remaining Q-C03–Q-C09 answers and
  an agreed contract revision before implementing.
- **Building customization (proposed):**
  [`specs/building-customization.md`](specs/building-customization.md) adds a
  door-popup color picker for all map buildings and an icon menu with five
  alternative skins for houses. Proposed only: wait for Q-BC01–Q-BC08 and an
  agreed contract revision before implementing.
- **Seasons (proposed):** [`specs/seasons.md`](specs/seasons.md) adds summer,
  autumn, winter and spring map visuals, rain/storm umbrellas, frozen pond and
  winter/spring activities. Season length and the Summer Day 1 start are
  confirmed by D-345. Wait for the remaining Q-S02–Q-S11 answers and an agreed
  contract revision before implementing.

### Names and customization (UI)

- The player can rename the village.
- Every generated name is random; renaming is optional and is never required
  when an entity is created (D-58). The village, queen, villagers, buildings,
  pets and chickens have editable names (D-218/D-225). Player names may
  duplicate another name and contain spaces, special characters or digits, but
  cannot be empty or whitespace-only; show errors without replacing the old
  name (D-219/D-224).
- For buildings with editable names, put a labelled name field at the top left
  of the building popup, including houses, the main building, farms and coops.
  Clicking the building name on the map is not required for renaming. People,
  animals and the village can still be renamed in place; table controls may
  remain available. Do not use a separate "Namen aanpassen" panel on the map.
- Names shown on the map and in tables must stay consistent.

### Queen control (UI)

- The UI includes a **queen strictness** slider.
- Place the slider in the map's resource strip, on the left, directly beside the
  "<queen name> — strictness" label, with the level explanation on the line below.
  Keep the slider wide enough to stay easy to use if the queen's name gets long.
- Also provide the same synchronized control above the main-building logbook.
- Default to friendly, where workers decide autonomously. The relative
  strictness scale and powers are specified in `specs/queen.md` (D-90);
  numeric slider thresholds and exact behavior remain `TODO(design)`.
- The main-building popup's logbook is a mockup demonstration of how the queen
  might reason at each relative strictness level. It is presentation only and
  must not be read as new rules or thresholds.
- The HTML mockup defaults to its friendly end; its existing slider descriptions
  predate D-90 and do not implement the new scale.

### Farm / farms

- Multiple farms can exist.
- No farm field is shown until a farm is built.
- Each farm can be renamed in the farm popup's name field; click the farm on the
  map or its name in the farm tab to open it.
- The mockup lets the player choose a farm type from:
  - Cows (livestock)
  - Chickens (livestock)
  - Pigs (livestock)
  - Goats (livestock)
  - Sheep (livestock)
  - Grain
  - Potatoes
  - Corn
- The map shows field/pasture visuals matching the selected type.
- The farm popup shows the same type visually: a pasture with animals by day or
  a barn with animals at night for livestock, a growing field for crops. It is
  described under building interiors above.
- The initial type is seeded and random; the player may change it freely
  afterwards (D-506).
- The game needs a **Boerderijen** tab/table showing per farm: name, type,
  produced today, stored amount, days not cared for, and status.
- Actual farm work resets the care counter; after two unused calendar days
  animals/crops fail and the farm collapses under D-341. The UI must show
  the relevant warning/status clearly.

> Scope note: this updates the earlier "table-first, no map" v1 note based on the
> user's request to keep the map. Any rule-impacting behavior (day/night schedule
> effects, farm production/type rules, animal groups) needs designer decisions and
> data-contract fields before the simulation/UI implement it.

Notes:

- The speed buttons are a **convenience** for testing and watching; 60× is
  expected to be dev-only, so QA can run a month quickly.
- The status bar (saved time, population trend) is optional polish.
- The Events tab and settings menu are v1 requirements (D-204–D-209).

## Screens and columns

The draft is explicit about the information. Build these columns; extra helpful
columns are marked *suggested* and need the simulation to provide the field.

### 1. Workers (`WorkerView`)

| Column | Content |
|--------|---------|
| Name | Randomly generated; optional player rename (D-58) |
| Sex | Male / female |
| Child / adult | Badge |
| Doing today | Activity in plain words: "Gathering wood", "Studying iron working", "Building house upgrade" |
| Skills | Compact list, e.g. `Wood 10 · Build 5 · Hunting 10`; full list on hover, and via a `…` button that opens a popover (or in the row inspector) |
| Lives in | House name (or "Homeless") |
| Works in | Building name / type (or "—") |
| *Suggested* | Age, current skill being studied, earned yesterday |

### 2. Houses (`HouseView`)

| Column | Content |
|--------|---------|
| Name | Randomly generated; optional player rename (D-58) |
| Level | Number |
| Capacity | `3 / 6` (residents / resident slots) |
| Household budget | `1,240 coins` |
| Stored resources | `Food 12 · Wood 40 · …` |
| Residents | Names, comma separated |
| *Suggested* | Tax per day, days until starvation |

### 3. Other buildings (`BuildingView`)

| Column | Content |
|--------|---------|
| Type | Forge, Stone masonry, Wood worker, School, Farm (plants), Farm (animals), Wood/Iron/Stone gatherer office, Hunting office, Market |
| Level | Number |
| Workers | `2 / 6` (assigned / capacity) |
| *Suggested* | Name, status (idle / working / upgrading / under construction), upgrade progress bar |

Do **not** list houses or the main building in this table; they have their own
tabs.

### 4. Main building (`QueenView`)

| Column / stat | Content |
|---------------|---------|
| Level | Main building level |
| Money spent | Total the queen has spent |
| Money earned | Total the queen has earned (if any) |
| *Suggested* | Food stock, today's purchases |

The queen has no spending cap (D-91). The existing contract's `dailyBudget`
field is obsolete and needs a separately agreed contract revision.

### 5. Clock, events and settings

- Day number, progress through the current day, pause and speed.
- Events view: full paged history, newest first, with game day/time, translated
  message, type and current severity. Filter independently by type and severity.
- Settings: Dutch/English, per-type notification subscription, and per-type
  severity override/reset, plus New Game and Saved Games. Apply language and
  severity changes immediately; preferences are local to each Mac. New Game
  resets all settings except language (D-213).
- Saved Games lists creation/last-played time and a summary with game-over
  status, living villager count and current in-game day, with resume/view,
  delete confirmation and backup recovery. Freeze game time during selection;
  before switching or quitting, save the exact state and show any error without
  discarding the current game (D-210–D-217).
- Group subscribed right-side notifications by type into expandable stacks
  with individual and whole-stack dismissal (D-518). Show up to three types;
  collapsed stacks disappear after two real seconds, expanded stacks remain
  until closed or collapsed. Follow the queue, no-replay, unsubscribe and
  accessibility rules in `specs/events-log.md`.
- The existing contract is insufficient for full history, live events,
  translation, game management and exact saves. Agree a versioned revision and updated mocks before coding
  against those features; never query SQLite in a view.

## How to get data

1. Read [`shared/data-contract.md`](shared/data-contract.md). It defines
   `WorldSnapshot`, `WorkerView`, `HouseView`, `BuildingView`, `QueenView`,
   `GameEventView`.
2. Code against the contract. While the engine is being built, use a
   `MockGameController` that returns a hand-written snapshot. This lets you
   finish the whole UI before the simulation exists.
3. Never query SQLite, never import the persistence module, and never compute a
   game value (no "capacity = level × 2" in a view). Ask the simulation developer
   to add a field instead.
4. Route simulation actions such as pause, speed, renaming and queen strictness
   through the agreed controller; do not mutate the snapshot. Language, filters,
   notification subscriptions and severity are presentation preferences, not
   simulation rules (D-205–D-207).

## Translation keys

- Name a key for its purpose and UI location, not for the wording it currently
  displays; copy changes must not require a key rename.
- Use dotted namespaces with lower camelCase segments, such as
  `checkout.summary.title`. Keep the full key at or below 25 characters.
- Put shared interface actions in a common namespace. Give different controls,
  statuses or contexts separate keys even when their current text is identical.
- Use placeholders for runtime values and complete localized sentences; do not
  concatenate translated sentence fragments. Use separate complete keys when
  the sentence structure varies by context.
- Update all supported locale catalogs and lookup call sites together. Never
  derive a resource key by normalizing or slugging the displayed copy.

## Verified constraints

The plan works, but these five details have one correct shape. Don't fight them:

1. **A popover needs an anchor view.** A `…` button inside the cell, or a
   row-selection inspector/side pane, both work. A popover floating out of an
   arbitrary table row is not a built-in pattern.
2. **The day-progress clock must not rebuild the snapshot every second.** Keep a
   separate little clock for the progress bar; publish a new snapshot only when
   the day changes, otherwise every table redraws every tick.
3. **Sorting the skills column needs a key.** Either sort by a defined
   presentation value (e.g. highest level, then sum) or make that one column
   unsortable. Sorting is presentation, so either is allowed — just say which.
4. **`buildings` already excludes houses and the main building.** Do not filter
   game data in the view; the contract hands you exactly the rows for the
   "Other buildings" tab.
5. **Keep rows stable.** Every row needs its `id`, and the array must be sorted by
   the current `sortOrder` before it reaches `Table`, or headers will reorder the
   arrows but not the rows.

## Milestones

### M0 — Empty window (half a day)

- [ ] Check `swift --version` (Command Line Tools; no Xcode).
- [ ] Clone the private repo (commands in the root [`README.md`](../README.md)),
      or update your copy with `git pull`.
- [ ] Create the SwiftUI app package `App/` and `scripts/build-app.sh`; the
      `.app` opens on your Mac.
- [ ] Add the shared contract types (or a local copy until the package exists).
- [ ] Show a hard-coded title "AI Game — Day 1".

### M1 — All screens with mock data (2–3 days)

- [ ] A `MockGameController` with ~6 workers, 2 houses, 8 buildings, some events.
- [ ] Workers tab with every required column.
- [ ] Houses tab with every required column.
- [ ] Buildings tab.
- [ ] Main building tab.
- [ ] Tab switching works; the window resizes gracefully.

### M2 — Live data (1–2 days, when the engine is ready)

- [ ] Replace the mock controller with the real one.
- [ ] Tables update automatically after each day; no reload button.
- [ ] Day number, progress and paused state reflect reality.
- [ ] The progress bar has its own clock; tables only rebuild on a new snapshot.
- [ ] No flicker or jumping when rows change; stable row identity.

### M3 — Readability (2–3 days)

- [ ] Sortable columns (name, level, activity, capacity).
- [ ] Monospaced digits for money and levels; thousands separators.
- [ ] Skill display that stays readable with 11 skills (3 + `…`, full detail in a
      popover or the row inspector).
- [ ] Status badges for child/adult, homeless, starving, studying.
- [ ] Empty states: "No market yet", "Nobody lives here", "No events today".
- [ ] Scrolling on a small laptop screen; sensible column widths. Confirm that
      dragging a header divider resizes a column, and lock widths if it does not.

### M4 — Polish (optional, 2–3 days)

- [ ] Event log with icons/colours.
- [ ] Hover tooltips explaining skills and building types.
- [ ] Dark mode and larger text settings.
- [ ] Menu commands: Pause/Resume, speed, maybe Save now.
- [ ] App icon and a sensible default window size.

### M5 — Handoff

- [ ] QA runs the UI checklist against a real save.
- [ ] The designer has watched a full day and can find every required number.
- [ ] No TODO left in views except approved polish.

## Definition of done (v1)

- All four tables from the draft are present with every required column.
- Data is live from the snapshot and survives relaunch (with persistence).
- Day clock, pause and speed work.
- The UI contains no game logic: removing the engine leaves only formatting.
- It runs as the built `.app` on your Mac and on the designer's Mac without warnings you
  introduced.
- A first-time viewer can tell, without explanation, who is doing what and
  whether the village is healthy.

## Learning path (if SwiftUI is new)

- Apple's SwiftUI tutorials: <https://developer.apple.com/tutorials/swiftui>
- *100 Days of SwiftUI* (free): <https://www.hackingwithswift.com/100/swiftui>
- The Swift language guide: <https://docs.swift.org/swift-book/>

Focus on these five things; they cover almost the whole app:

1. `@State` / `@Observable` and how a view updates.
2. `Table` (macOS) or `List` with rows — sorting and scrolling.
3. Layout with `VStack`, `HStack`, `Grid`, and frames.
4. Formatting numbers and dates (`formatted()`), and `Text` styling.
5. Previews: build screens with preview data, no engine needed.

## Design freedom

Yours to decide: spacing, colours, fonts (system is fine), tab order, icon style,
column widths, whether details open in a popover or below the table.

Ask before: adding/removing a required column, changing the data contract,
introducing a new screen, or adding a control that changes the game (not just
speed/pause).

## Who to ask

| Question | Ask |
|----------|-----|
| "What should this number mean?" | Game designer |
| "Can the snapshot include X?" | Simulation developer |
| "Why is this value empty or weird?" | Simulation developer, then QA |
| "Does this screen pass?" | QA |
| "Where does the save live?" | Persistence developer |

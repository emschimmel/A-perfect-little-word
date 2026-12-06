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
building spends money. One village day takes 5 real minutes. Version 1 is a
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

- **Swift + SwiftUI**, macOS app built in Xcode on your Mac (macOS 14 or newer).
- **Install Xcode first** (free, App Store). It is not installed yet on your Mac.
  The planning Mac also has only the Command Line Tools: they prove the code
  compiles, but cannot run the app, show SwiftUI Previews, or manage the app
  bundle. This is the only real prerequisite.
- The UI plan has been typechecked with Swift 6.3.3 against macOS 14 APIs on the
  planning Mac, so target **macOS 14 or newer**. Repeat the visual checks on your
  own Mac once Xcode is installed. Details:
  [`shared/ui-feasibility.md`](shared/ui-feasibility.md).
- Data comes through [`shared/data-contract.md`](shared/data-contract.md).
- Word list: [`shared/glossary.md`](shared/glossary.md).
- The project is shared through a **private git remote**. Pull before you start,
  keep commits focused, never commit saves or build output, and never make the
  repository public. Setup and daily commands are in the root
  [`README.md`](../README.md).

## Requested table/UI behaviors

- In all tables, align cell contents to the top and show lists as bulleted,
  unordered lists. Use a slightly smaller font for table contents and controls
  so columns fit more comfortably.
- All names are limited to 20 user-perceived characters (D-64); explain the
  limit and reject longer edits without changing the existing name.
- In the mockup, stack add buttons vertically and keep each animal's remove
  button immediately beside its name, including at narrow widths.
- **Gebouwen tab**: show how long a building has been empty or how long it has been in use (days). This needs a data-contract field/counter (proposed).
- **Gebouwen and Boerderijen tabs**: place the duration column immediately
  before Status, with Status as the rightmost column.
- **Werkers tab**: when skills overflow is shown as `+N meer`, it must be clickable to reveal the remaining skills (and collapsible again).
- **Huizen tab**: columns are name, level, capacity, inventory, household budget,
  residents, cats and an unlabeled cat-add action column. List names vertically
  and sort highest level first. A new cat gets a random editable name (D-56).
  In the mockup each cat has a remove button.
- **Kippenhokken tab**: columns are name; counts of roosters, hens and chicks;
  eggs laid today, uncollected and incubating; status; rooster, hen and chick names;
  and an unlabeled add-rooster/hen/chick column showing remaining capacity. List values
  and names vertically. Individual egg incubation is decided (D-83), while its
  detailed timing and stock semantics remain open (D-57); omit the separate
  detail block and manual egg pickup. In the mockup each animal has a remove
  button and at most one rooster can be added. The actions column also removes
  the coop and its animals and eggs after confirmation.
- In the HTML mockup, clickable fields in tab panels are visibly buttons; the
  selected tab is reflected in the URL and restored on reload and browser
  navigation. Mock data changes themselves are not saved by this mechanism.

## The v1 window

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
- Animals/people movement: roam naturally, do not loop in the same spot, do not
  walk backward, and do not walk over water. Chickens/kuikens may pause to peck.
- Cats and chickens visibly roam. Mice appear with a 2% chance per in-game day;
  they stay until the nearby nearest cat pounces and catches them (D-60).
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
  5-minute day timer). One in-game day takes 5 real minutes, but villagers experience a full
  day clock.
- Show that clock in the top bar, immediately left of the pause and speed buttons,
  together with a sun/moon icon and a short "sun up / sun down" label. Do not repeat
  it as a separate time card below the map.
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

### Names and customization (UI)

- The player can rename the village.
- Every generated name is random; renaming is optional and is never required
  when an entity is created (D-58). The player can rename houses, people,
  animals and other generated names.
- Renaming is done in-place: click a name on the map, or click a name in tables.
  Do not use a separate "Namen aanpassen" panel on the map.
- Names shown on the map and in tables must stay consistent.

### Queen control (UI)

- The UI includes a **queen strictness** slider.
- Place the slider in the map's resource strip, on the left, directly beside the
  "<queen name> — strictness" label, with the level explanation on the line below.
  Keep the slider wide enough to stay easy to use if the queen's name gets long.
- Default to friendly, where workers decide autonomously. The relative
  strictness scale and powers are specified in `specs/queen.md` (D-90);
  numeric slider thresholds and exact behavior remain `TODO(design)`.
- The HTML mockup defaults to its friendly end; its existing slider descriptions
  predate D-90 and do not implement the new scale.

### Farm / farms

- Multiple farms can exist.
- No farm field is shown until a farm is built.
- Each farm can be renamed (click the name on the map or in the farm tab).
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
- This mockup control does not by itself establish player control in the
  autonomous game; who chooses the farm type remains a design question (D-52).
- The game needs a **Boerderijen** tab/table showing per farm: name, type,
  produced today, stored amount, days not cared for, and status.
- Rule (proposed, confirm with designer): if animals/crops are not cared for for
  2 days, they die/fail. The UI must show this warning/status clearly.

> Scope note: this updates the earlier "table-first, no map" v1 note based on the
> user's request to keep the map. Any rule-impacting behavior (day/night schedule
> effects, farm production/type rules, animal groups) needs designer decisions and
> data-contract fields before the simulation/UI implement it.

Notes:

- The speed buttons are a **convenience** for testing and watching; 60× is
  expected to be dev-only, so QA can run a month quickly.
- The status bar (saved time, population trend) is optional polish.
- The Events tab is recommended (not in the draft) because births, deaths and
  upgrades otherwise happen invisibly. Ask the designer before making it
  prominent.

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

### 5. Clock and events (recommended)

- Day number, progress through the current day, pause and speed.
- Event list, newest first, with day and message. Suggested colours: birth green,
  death red, upgrade blue, market gold, starvation orange.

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
4. UI actions in v1: pause, resume, set speed. That is all. Route them through the
   controller; do not mutate the snapshot.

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

- [ ] Install Xcode and launch it once so it finishes setting up.
- [ ] Clone the private repo (commands in the root [`README.md`](../README.md)),
      or update your copy with `git pull`.
- [ ] Create the macOS SwiftUI app in Xcode; it launches on your Mac.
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
- It runs from Xcode on your Mac and on the designer's Mac without warnings you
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

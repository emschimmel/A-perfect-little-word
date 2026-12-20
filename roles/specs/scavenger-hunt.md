# Speurtocht (scavenger hunt)

Status: `Decided` (D-625–D-645, D-662–D-667, D-672–D-673, D-675). D-665 replaces D-645's five
potential placements with six selected from the daily 30 candidates. D-662–D-667
are partially implemented: generation targets ten quests with at most six
finds, including provisional house-floor locations, and the controls share a
background. Running-app verification remains open. D-643 requires filling
missing search slots with other playable tasks. Six compatible locations from
30 practical candidates, fallback, visibility, actual reach, boundary changes
and end-to-end play are not yet established.

The presentation catalog contains six distinct localized search shapes.
The provisional generator balances its seeded daily candidate pool across
available house floors and outdoors before filling the remaining places; it
does not yet guarantee six compatible placements.

## Purpose

Give the visitor an optional daily scavenger hunt in Walk mode: small daytime
tasks with rewards that encourage exploration and interaction.

## Settings and availability

- The feature can be switched on and off in **General settings**; the toggle
  belongs to the saved game (D-629).
- Default: **off**.
- If enabled after 07:00, quests do not appear immediately; they first appear
  at the next sunrise (D-630).
- The visitor's separate progression covers exactly six skills:
  `woodGathering`, `ironGathering`, `stoneGathering`, `woodWorking`,
  `ironWorking`, and `stoneWorking`. Each starts at level 1, has a level cap of
  40. It uses the same accumulating XP thresholds and overflow as the resident
  skill system; show visitor skill level read-only in Player settings with an
  XP-to-next-level bar and readable skill level (D-629/D-632).
- When enabled, an extra button appears **above the backpack button**, only in
  **Walk mode**. The button has the same width as the backpack/speurtocht
  controls in that area and shows: an icon, the label `Speurtocht` / the
  localized equivalent, and the number of open quests still to find/complete.
- When disabled, the button and panel are hidden and no scavenger-hunt UI is
  shown.

## Panel

- Clicking the Speurtocht button opens a panel above the button.
- The panel stays visible on the right side of the screen, with the same width
  as the Speurtocht/backpack buttons.
- The open panel and the hunt and backpack buttons visually form one box
  (D-662).
- Notifications may overlap this panel.
- The panel has a red close button with an X at the top right.
- The panel is only meaningful during **daylight** (sun up, 07:00–19:00,
  D-184/D-186). When it is dark, the panel shows a message telling the player
  that searching is only possible during daytime.
- During daylight the panel shows **10 quests** (D-662).
- Quests are different each day.
- Unsolved quests do **not** carry over to the next day.
- At night the list becomes empty. When the sun comes up again, there are new
  daily quests/items (D-627).

## Quest types

There are three quest types for now:

1. **Verzamelopdracht (collect action)** — perform a normal available action
   that already exists in the game, such as collecting stone/wood/iron/food.
2. **Doe-opdracht (do action)** — do something that is already possible in the
   game, such as giving an item to a household, clicking a chicken, or giving
   someone an order. For item-giving, if the target person does not have that
   item, the person must make it first (existing game rules apply).
3. **Zoekopdracht (search/find item)** — find an item hidden somewhere on the
   map or in a building. The item is visible and can be clicked to complete the
   quest. Examples: a mushroom or a gnome with a pointed hat.

Examples shown in the panel:

- (stone icon) collect a stone
- (mushroom icon) find a mushroom
- (person icon) call {name of someone in the game who can be called}

## Quest composition

- Normally at least **3 zoekopdrachten** appear among the 10 daily quests,
  and at most **60%** are search quests (D-643/D-662).
  There must be at least **30 distinct, practical candidate hiding places**
  for random selection, on the map, in the village or inside buildings
  (D-644). Each day select 30 candidates and randomly choose six potential
  placements from those; only the locations needed by the quest mix are used
  (D-645/D-665). A shortfall is a defect. If fewer than three search items can
  actually be placed, fill the missing slots with other playable tasks; a
  shortage must not leave the list empty (D-643).
- The other slots are collection or do quests; their type mix is random
  within available tasks (D-627/D-643/D-662).
- Quests are generated per day with saved seeded randomness at the sunrise/day
  boundary (07:00) and only possible/eligible quests are generated (D-627/D-628).
- Generation is at sunrise, not at toggle time. If the saved-game toggle is
  enabled after that day's 07:00 sunrise, wait until the next sunrise to show
  quests (D-630).
- Eligible quest pool (D-628):
  - **Verzamelopdracht — current implemented source catalog:** a real tree
    (wood), iron deposit (iron), stone (stone), or plant (food). Wild animals
    are not visitor-gathering targets. Each completed visitor gather removes
    that source and gives 10 matching units; a source already collected
    by a resident is unavailable (D-538/D-540/D-542). A generated quest
    identifies a resource kind: any available source of that kind completes it.
  - **Doe-opdracht — implemented action families:** contact a reachable living
    resident in person, or call a resident currently permitted by the
    telephone-call context; give that resident one or more items actually in
    the visitor's backpack, or first make an absent decoration using a
    practically accessible matching workbench and either backpack materials or a
    practically accessible gatherable source (D-642); issue a currently available resident work
    instruction or the supported go-home order; ring a school bell when its
    existing interaction conditions are met; click an interactable farm
    animal. Work-instruction kinds are wood, iron, stone, hunting, plants,
    farm, market, builder, teacher, student, craftWood, craftIron, and
    craftStone. Availability remains the existing runtime eligibility check;
    do not generate an unavailable target.
  - **Doe-opdracht — completion mapping (D-637):** each quest names one specific
    successfully completed call, gift, resident instruction, school-bell ring
    or interactable farm-animal interaction. Only currently available
    targets/actions may be generated, except craft-first gifts under D-642.
    Selection or starting an action is not
    completion. Do not add market, storage, seating, carriage or other
    presentation interactions to the quest pool.
  - **Zoekopdracht:** find a hidden scavenger-hunt object placed for that day.

## Search-item rules

- Search items must be large enough to see. Use varied, funny, recognisable
  objects, for example a mushroom, a monkey with sunglasses and a garden
  gnome, rather than dull geometric shapes (D-673). Select the day's objects
  using saved seeded randomness from a collection of 30 different objects
  (D-675). Existing saved item keys remain valid.
- Search items must not be something that already exists elsewhere in the game
  in a confusing way.
- Outdoor search placements use the stable village component reachable from
  the village square with the drawbridge closed; castle-island placements
  remain excluded (D-640). Use accessible interiors across building types,
  including workplaces, gathering offices, school, chicken coops, castle and
  farms, as well as houses, random floors and outdoor locations (D-662/D-672).
  The implementation currently includes only provisional house interiors;
  reachability in all applicable scenes is not yet established.
- At most 50% of find quests may be outside the village. The village boundary
  is the existing wildlife rectangle around roads and building positions
  (D-663); house interiors count as inside. The limit also applies when the
  boundary changes during the day: relocate as many objects as needed to
  valid reachable places inside. If no such place is available, keep the quest
  but make its object temporarily unavailable until relocation is possible
  (D-666/D-667).
- At every Walk viewpoint and direction, at most two search objects may be
  visible simultaneously. Enforce this through placement, not by dynamically
  hiding otherwise visible objects (D-664).
- Search-item positions are chosen per day with saved seeded randomness from
  valid reachable visible placements (not overlapping/confusable with existing
  game objects; large enough to see). Each day's search items are removed when
  the night reset happens (D-628). Every valid placement must be reachable from
  every valid Walk start within the D-640 component.
- Outdoor search items are visible in normal mode too, but cannot be
  collected, clicked, selected, or marked there (D-627). Interior objects are
  not all visible on the outdoor map (D-662).
- To collect/complete a found search item, the player must go to it in **Walk
  mode** and click it.
- When a search item is clicked (collected in Walk mode), the item disappears.

## Completion and rewards

- A successful action records its earned reward once, while the quest remains
  uncrossed and the reward remains outside the backpack during its popup.
- If a quest target/action becomes unavailable during the day, the quest remains
  on the list until the end of the day (D-627).
- Reward by quest type:
  - **Verzamelopdracht:** double the amount of the collected item as an extra
    reward.
  - **Zoekopdracht:** a random valuable in-game item, chosen with **equal
    chance** across the currently eligible subset of the reward pool
    (D-626/D-627/D-635). Crafted items the visitor cannot make at the current
    relevant skill level are excluded; recalculate eligibility when selecting
    the reward. The base pool is all named
    v1 resources and crafted goods that have in-game value (e.g. food, wood,
    stone, iron, bricks and other crafted/luxury items from the v1 catalog;
    D-380), excluding quest-only/hidden search objects (D-628). The quantity
    depends on the reward type and the visitor's relevant skill:
    - for a **workbench-made item**: use the current visitor skill and the
      fixed reference of a level-1 workbench and level-1 castle bonus, whether
      or not those buildings exist and without requiring materials. Calculate
      `floor(batchOutput × 240 / 660)` for exactly 4 in-game hours against the
      660-minute craft batch (D-627/D-628/D-636);
    - for a **gathered resource**: the amount the visitor would get from
      gathering 4 source objects (e.g. chopping 4 trees), taking the visitor's
      relevant gathering skill into account (D-627).
    - Use the visitor's matching skill from the six-skill progression below,
      not resident skill levels (D-629).
  - **Doe-opdracht:** 100 food.
- When a reward is earned, a popup appears in the middle of the screen for
  **2 real seconds** with text in the trend of: `Goed gedaan, je hebt ...` plus
  the reward icon and amount below it (D-627/D-628).
- After the popup disappears, the quest is crossed out in the panel.
- The reward is then added to the backpack immediately.
- Simultaneously earned rewards are presented in earned order, one popup at a
  time. Each quest is crossed out and its own reward added only after that
  popup ends. The queue survives the daily reset and disabling the feature.

## Visitor skill progression

- The visitor has separate progression in exactly six skills:
  `woodGathering`, `ironGathering`, `stoneGathering`, `woodWorking`,
  `ironWorking`, and `stoneWorking`. Residents use XP progression for all 11
  skills; the visitor uses the same progression rules for these six only.
  Each starts at level 1 and has a level cap of 40 (D-629/D-632).
- Each collected item grants 1 XP to its matching gathering skill. Each
  produced crafted item grants XP to its matching crafting skill equal to that
  recipe's minimum required skill level (D-631/D-632).
- Level 0→1 requires 10 XP; thereafter level L→L+1 requires 10×L XP. Carry XP
  beyond a level-up into the next level; level 40 is the maximum
  (D-631/D-632/D-634).
- Show these levels read-only in Player settings with an XP-to-next-level bar
  and readable skill level. The visitor does not use resident skill levels or
  gain progression in the other five skills (D-629).
- A continuous visitor workbench action fixes the relevant crafting-skill level
  at action start. XP level-ups earned during that action affect only a later
  action, not its current production rate (D-633). Find-reward quantity
  calculation still uses the visitor's current skill level and eligibility
  under D-627/D-631/D-632/D-634; the action-start freeze applies only to
  actual continuous crafting.

## Save / load

- The user approved extending and versioning the snapshot contract for house,
  floor and interior position, with backward compatibility for existing saves
  (2026-12-19). Contract v43 carries these fields; a legacy-item decoding probe
  passed, but complete old-save and running-app verification remain open.
- Speurtocht progress/state is included in exact saves: daily quests, completion
  state, rewards granted, and search-item positions/states (D-627).
- On load, restore the same day’s scavenger-hunt state; do not regenerate it.
- Pending rewards and their reserved items are part of the exact save. On
  reopening, resume the queue by showing the first popup for a full two seconds;
  never grant a reward twice or discard it when the day or setting changes.

## Catalog and balance status

- **Collect catalog: closed** by the implemented visitor gather API and
  D-538/D-540/D-542; see the exact source/output list above.
- **Do catalog: closed by D-637.** Bell, completed telephone calls, gifts,
  go-home and specific work instructions, outdoor chickens, and numbered farm
  scene animals have matching completion hooks. Farm-scene numbers identify
  presentation slots within a particular farm, not simulated individual animals.
  Craft-first gifts use the existing visitor recipe catalog (currently the
  three decorations), visitor skill, household stock and practical Walk
  projection. Their text says to make and give the item; the existing
  successful gift settles the quest, not starting or stopping crafting.
  Candidate materials may already be in the backpack or be gathered first.
  Running-app verification remains open.
- **Find reward item IDs: closed** against `VisitorItemKind` and the D-380
  crafted-goods catalog. The base pool contains exactly these 16 IDs, with
  equal chance among the currently skill-eligible subset:
  `food`, `wood`, `iron`, `stone`, `bricks`, `nails`, `shovel`, `pencil`,
  `pickaxe`, `gun`, `fence`, `grindingStone`, `furniture`, `woodDecoration`,
  `ironDecoration`, `stoneDecoration`. The first four are gathered resources;
  the rest are the named v1 crafted goods. Quest-only search objects are not
  rewards (D-628).
- **Reward/progression implementation note:** the fixed 4-in-game-hour
  workbench baseline/reference context and 4-gatherable-source rule are decided
  (D-626–D-628/D-636). Use the
  visitor's separate skill level and the existing product eligibility for the
  selected reward.   Resident and visitor XP rules are decided in D-629/D-631/D-632/D-634;
  implementation must not substitute resident skill values for visitor
  reward calculations or revive the superseded 1% visitor skill-roll proposal.
  D-633 freezes skill level only for an active continuous crafting action.
- **Future balance confirmation:** not an open v1 decision. D-628 fixes the
  reward baseline at 4 in-game hours. Current resident work time is 07:00–18:00
  (660 minutes), not an 8-hour day; therefore do not silently make the decided
  4-hour reward track that value. Reconfirm only if a future balance decision
  changes the workday baseline or explicitly proposes changing the fixed
  4-hour rule.

## Remaining data-contract / app-state work

The per-game setting is represented in v39 and resident/visitor skill progress
in v40. Find, collect and school-bell quests are wired; the remaining do-action
families and live verification remain:

- The per-saved-game toggle is represented in the contract (v39) and available.
- `visitorSkills` and the visitor's starting crafting-skill snapshot are
  represented in v38; six-skill XP/display and the action-start freeze follow
  D-629/D-631/D-633.
- Resident per-skill XP/progress is represented in v40 under D-632/D-634.
- A shared pure outdoor Walk-map/reachability model exists. D-640 narrows Walk
  starts and search placements to the village-square-connected outdoor
  component with the bridge closed. The App/GameCore integration still needs
  matching complete geometry and every valid start within that component.
- The practical projection checks candidate clearance and routes from its
  enumerated starts. It does not prove complete scene geometry or every
  possible start (D-641); visibility and Walk collection need live checks.
- Per-day scavenger-hunt state is persisted in `World`; v41 snapshots expose a
  daylight-only projection with the day, quest completion/reward flags,
  search-item state and generation blockers. Without a usable projection,
  sunrise selects existing non-search actions instead; their physical reach
  has not been verified without the projection. If insufficient actions or an
  invalid allocator prevent generation, a blocked day is still recorded.
- GameCore generates a seeded mix of find, resource-collect, school-bell, call,
  gift, resident-order and animal quests and records pending rewards. The App
  installs a practical projection, renders localized find shapes, and wires
  supported actions, save and feedback. Practical placement, action availability
  and all interactions still require running-app validation.
- v42 exposes the persisted reward queue separately from the daylight list;
  earlier snapshots decode it as empty. Running-app verification remains open.

## Sources

- User request (2026-12-18): speurtocht feature description.
- Related: [walk-around.md](walk-around.md), [day-night-schedule.md](day-night-schedule.md), [save-time-controls.md](save-time-controls.md), [events-log.md](events-log.md).
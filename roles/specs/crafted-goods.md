# Crafted goods and tools

Status: `Decided` (D-79/D-297–D-301, D-396).
Builder-led construction costs are decided (D-310/D-313); inventory,
allocation and market details remain separate dependencies. Implementation
status is tracked in the build plan.

Crafted goods are items people may want, including luxury items. The listed
amount is each item's base price in coins; the seller's trading skill changes
the actual price (D-267). Crafting skill thresholds determine
which products a worker may craft; they do not prevent an adult working at a
lower skill level on eligible products (D-77).

| Craft | Product | Minimum relevant crafting skill | Price | Effect or use |
|---|---|---:|---:|---|
| Wood | Random decorations | 1 | 100 | Decorative only; no gameplay effect |
| Wood | Furniture | 6 | 300 | Can contribute to a house upgrade (D-80) |
| Wood | Fence | 12 | 100 | Needed for farm upgrades above level 12 (D-79) |
| Iron | Random decorations | 1 | 100 | Decorative only; no gameplay effect |
| Iron | Nails | 6 | 200 | Required for wood crafts made by a worker above skill 20 |
| Iron | Shovel | 10 | 300 | Improves farming |
| Iron | Pencil | 10 | 300 | Improves a teacher or student: 1% chance of an extra skill level |
| Iron | Pickaxe | 14 | 300 | Improves stone and iron gathering |
| Iron | Gun | 16 | 300 | Improves hunting |
| Stone | Random decorations | 1 | 100 | Decorative only; no gameplay effect |
| Stone | Bricks | 6 | 300 | Required instead of raw stone when upgrading buildings |
| Stone | Grinding stone | 14 | 500 | Needed for a farm above level 14 |

Purchased tools boost the relevant work efficiency by one level for 10 days
(D-79). The pencil is an exception: it gives only its 1% skill-gain chance,
not the general efficiency boost (D-264), but also lasts ten in-game days
(D-278). Tools are sold via
markets; crafters anticipate demand through communication (D-79/D-81).
Children cannot buy them at a market (D-87). Any actual skill gain remains
subject to the hard level-40 maximum; a tool effect expressed as an effective
skill level cannot exceed 40 either (D-73/D-252). Whether tools modify another
efficiency measure is decided: ordinary tools add one temporary effective
level to the relevant skill for work efficiency without altering the actual
skill (D-265).
The ten calendar days start on first use, with that day counted as day one;
unused days still count, and the effect expires at 00:00 starting day eleven.
Purchase or transfer alone does not start the timer (D-279).
When the effect expires, the worn-out tool disappears and can be replaced;
multiple tools of the same kind do not give one person multiple simultaneous
bonuses (D-301). This does not change the pencil's separate roll.
For a teacher or student using a pencil, roll its 1% chance once per day on
which they teach or attend a lesson (D-253). A successful roll increases the
teacher's teaching skill or the student's one skill being taught that day
(D-255/D-257). Make the roll after school at 14:15 (D-256); ordering: D-396.
The holder gets the pencil chance. When distributing pencils the teacher
takes one first, then gives the others to students they choose; at maximum
level the teacher prioritizes students and takes one last. Apply the same
distribution principle to tools at other workplaces (D-254). Allocation: D-396.

Each whole D-76 output unit is one finished item (D-297). Wood, iron and
stone crafts use 10 units of their respective household raw material per
worker per day; no further ingredients are needed except nails. A worker above
wood-working skill level 20 consumes one nail per wooden item produced. If
there are not enough nails for the planned output, they produce nothing that
day and choose another activity (D-298/D-260). The main-building bonus applies
before per-worker rounding, and nails are counted against the final output
(D-342); input allocation remains separate.

## Walk-mode visitor crafting (D-539–D-541/D-543)

At a workbench in another village, the visitor uses materials from their own
backpack (D-858) and receives the crafted item and associated visitor XP
(D-859). Two players may use the same workbench simultaneously, each using
their own materials (D-860). The visitor's village reserves ingredients during
the ordinary timed craft action; after completion, the workbench village
confirms its current workbench and main-building levels match those saved at
start, then persists one delivery. A rejection restores the reserved
ingredients, and the visitor's village awards the item and XP once (see
`multiplayer.md`).

**Pending D-687:** the visitor selects a product subtype and crafting stops when
that item is complete. Its duration follows the existing production formula
and can vary (D-699); existing skill thresholds still apply (D-700). Raw
material cost for one item follows that formula, rounded up (D-703). Duration
is 660 minutes divided by the fixed-at-start daily output, rounded up to whole
minutes; reserve `ceil(10 × duration / 660)` raw units at the start (D-711).
An interrupted new action consumes its reserved materials and yields no item
(D-705). On load, settle an existing old-style action according to the old
rules (D-704). The following describes the current implementation and older
rules where not superseded; it does not implement D-687.

D-701 permits suitable additional product subcategories. New products without
an existing specified gameplay effect have no additional effect for now
(D-702). Chairs, tables, cupboards and beds retain the existing furniture
effect; planks, fireplaces, countertops, fountains, buckets and bathtubs are
decorative. Existing bricks, nails, tools, fences and grinding stones retain
their established effects (D-709).

The internal subtype catalogue maps these ten products to their established
category and skill threshold. Its deterministic legacy-allocation helper
preserves each known category and quantity without gameplay randomness, but is
not yet connected to production, saved stock or migration. Unknown legacy goods
must remain unknown rather than being assigned an effect-bearing category.
The existing engine has no D-80 furniture counter or household effects yet.

The current workbench selector offers the existing products in the table for
the matching building, with the established skill thresholds. Furniture still
uses the existing aggregate category: the newly requested specific products
and their inventory migration are not implemented. The visitor uses the
existing production formula at the visitor's starting skill, workbench and
castle levels. A new action reserves the D-711 amount and completes one item;
stopping early consumes the reservation without producing an item.
A wood craft above skill 20 also reserves one nail; older single-item saves
retain their original reservation.
A pre-D-711 saved action is instead settled under its previous continuous
batch rules on load (D-704).
A paused game pauses production (D-541). Direct visitor crafting while actively
controlled in Walk mode has no 18:00 deadline; resident work orders remain
subject to normal eligibility (D-571). Saving preserves the selected product
and accrued work. Loading does not open Walk mode automatically; the action
resumes when the player enters Walk mode again (D-574). See `walk-around.md`
for resident orders, movement and the overall lifecycle.

Farm upgrades targeting level 13 or higher require fences; those targeting
level 15 or higher also require a grinding stone, which is not a daily
operating requirement (D-300). Each builder-led upgrade consumes one fence
and, from level 15, one grinding stone; builder skill does not reduce these
fixed quantities (D-313). D-72 automatic upgrades require no extra materials.

## Mockup interior (presentation only)
- The hidden wood, stone and iron crafting huts open from their map doors when
  the mockup's "Voorbeeldgebouwen tonen" checkbox is on. They are not built in
  the starter and do not count toward the village.
- Each shows one daytime workplace with a material pile, finished items, windows
  and a lamp: wood has a bench and a chair in progress, stone a kiln and bricks,
  iron an anvil and tools. The top shows today's output and building level.
- The bottom lists each worker's activity, including making a product or fetching
  material from the market. Products, amounts, worker names and market trips are
  demo values; they do not set production quantities or seller behavior.

## Closed questions (D-396)
- Decorative products: names, appearance and selection are presentation only;
  v1 has only the catalogue in this file (D-380).
- Builder project selection and cancellation: D-386.
- Tools are household stock, allocated in worker-ID order at the workplace,
  one per kind per person (D-301). Different kinds do not interact. Only
  adults buy tools at markets (D-87); pencils and other workplace tools are
  distributed by the D-254 principle in ID order.
- The 14:15 pencil roll runs after normal learning, in worker-ID order,
  before day-end rolls.
- Several workers wanting the same input: worker-ID order from household
  stock; at the market first come first served (D-360).

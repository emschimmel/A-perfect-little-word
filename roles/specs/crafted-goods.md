# Crafted goods and tools

Status: core product and crafting rules confirmed (D-79/D-297–D-301).
Builder-led construction costs are decided (D-310/D-313); inventory,
allocation and market details remain separate dependencies. The game engine
does not yet implement these rules.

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
(D-255/D-257). Make the roll after school at 14:15 (D-256); ordering against
other simultaneous events remains open.
The holder gets the pencil chance. When distributing pencils the teacher
takes one first, then gives the others to students they choose; at maximum
level the teacher prioritizes students and takes one last. Apply the same
distribution principle to tools at other workplaces (D-254). Availability,
eligible recipients and selection at other workplaces remain open.

Each whole D-76 output unit is one finished item (D-297). Wood, iron and
stone crafts use 10 units of their respective household raw material per
worker per day; no further ingredients are needed except nails. A worker above
wood-working skill level 20 consumes one nail per wooden item produced. If
there are not enough nails for the planned output, they produce nothing that
day and choose another activity (D-298/D-260). The main-building bonus applies
before per-worker rounding, and nails are counted against the final output
(D-342); input allocation remains separate.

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

## Open (`TODO(design)`)
- Names, appearance and selection of individual decorative products.
- Builder project selection and cancellation remain open; materials already
  paid on automatic completion remain consumed (D-321/D-322).
- How are purchases, ownership and allocation handled? Any interaction
  between different kinds of tools remains open; same-kind stacking and
  expiry are decided (D-301).
- How is the 14:15 roll ordered against simultaneous events? How are pencils obtained, assigned and
  transferred to students? A child cannot purchase one at a market (D-87),
  and a skill cannot exceed level 40 (D-73).
- How do market supply, producer prediction and communication resolve when
  several workers want the same input?

## Needed data-contract fields
- per crafting building: level, workers, current product/activity, today's output
- per worker: material-fetching vs crafting activity and target product
- input and finished-item stock shown in the interior

These are not in `shared/data-contract.md` yet; propose a versioned addition
after the remaining inventory and allocation details are decided, so the UI
does not invent them.

See [production-rates.md](production-rates.md),
[construction-upgrades.md](construction-upgrades.md) and
[jobs-assignment-ai.md](jobs-assignment-ai.md).

# Crafted goods and tools

Status: product catalog and stated effects decided in D-79; detailed quantities,
durations, tool use and some upgrade interactions remain open. The game engine
does not yet implement these rules.

Crafted goods are items people may want, including luxury items. The listed
amount is the price of each item in coins. Crafting skill thresholds determine
which products a worker may craft; they do not prevent an adult working at a
lower skill level on eligible products (D-77).

| Craft | Product | Minimum relevant crafting skill | Price | Effect or use |
|---|---|---:|---:|---|
| Wood | Random items | 1 | ❓ | Details open |
| Wood | Furniture | 6 | 300 | Can contribute to a house upgrade (D-80) |
| Wood | Fence | 12 | 100 | Needed for farm upgrades above level 12 (D-79) |
| Iron | Random items | 1 | ❓ | Details open |
| Iron | Nails | 6 | 200 | Required for wood crafts made by a worker above skill 20 |
| Iron | Shovel | 10 | 300 | Improves farming |
| Iron | Pencil | 10 | 300 | Improves a teacher or student: 1% chance of an extra skill level |
| Iron | Pickaxe | 14 | 300 | Improves stone and iron gathering |
| Iron | Gun | 16 | 300 | Improves hunting |
| Stone | Random items | 1 | ❓ | Details open |
| Stone | Bricks | 6 | 300 | Required instead of raw stone when upgrading buildings |
| Stone | Grinding stone | 14 | 500 | Needed for a farm above level 14 |

Purchased tools boost the relevant work efficiency by one level for 10 days
(D-79). The pencil's 1% chance is stated separately; whether it is additional
to the general tool boost needs a decision. Tools are sold via
markets; crafters anticipate demand through communication (D-79/D-81).
Children cannot buy them at a market (D-87). Any actual skill gain remains
subject to the hard level-40 maximum (D-73).

Wood, iron and stone crafts use their respective raw materials; higher-level
wood crafts also require nails (draft/D-79). The household's available raw
resources are checked for crafting (draft); additional input quantities and
how product units relate to D-76 output remain open.

## Mockup interior (presentation only)
- The hidden wood, stone and iron crafting huts open from their map doors when
  the mockup's "Voorbeeldgebouwen tonen" checkbox is on. They are not built in
  the starter and do not count toward the village.
- Each shows one daytime workplace with a material pile, finished items, windows
  and a lamp: wood has a bench and a chair in progress, stone a kiln and bricks,
  iron an anvil and tools. The top shows today's output and building level.
- The bottom lists each worker's activity, including making a product or fetching
  material from the market. Products, amounts, worker names and market trips are
  demo values; they do not set product units, input quantities, durations or
  seller behavior, which remain open below.

## Open (`TODO(design)`)
- Which specific random products, their price and effects? Does each listed
  price remain fixed or interact with trading skill?
- How do D-76's 10–50 output units map to discrete products and input
  quantities, including bricks, fences, furniture and nails?
- Does “above level 12/14” refer to the current or target farm level? Is the
  grinding stone needed for operation, upgrading or both? How many materials
  are required and are they consumed?
- Do bricks apply to automatic D-72 and furniture-driven house upgrades, or only
  construction upgrades? How do material requirements interact with D-72's
  cost-free automatic upgrade?
- Does each tool affect its user's effective skill, building level or another
  efficiency measure? What happens at skill level 40, how are durations,
  purchases, stacking and ownership handled, and does the tool expire?
- Is the pencil's 1% chance rolled per day, per lesson, or per other event;
  for whom, and is it additional to the 10-day +1 effect? Can a child use a
  pencil acquired by someone else? A child cannot purchase one at a market
  (D-87), and a skill cannot exceed level 40 (D-73).
- How do market supply, producer prediction and communication resolve when
  several workers want the same input?

## Needed data-contract fields
- per crafting building: level, workers, current product/activity, today's output
- per worker: material-fetching vs crafting activity and target product
- input and finished-item stock shown in the interior

These are not in `shared/data-contract.md` yet; propose a versioned addition
once product units and input quantities are decided, so the UI does not invent
them.

See [production-rates.md](production-rates.md),
[construction-upgrades.md](construction-upgrades.md) and
[jobs-assignment-ai.md](jobs-assignment-ai.md).

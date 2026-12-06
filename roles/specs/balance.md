# Balance tables

Status: working tables for D-07/D-08 and the economy. The decision log in
`../01-game-designer.md` remains authoritative; `❓` means not decided.
Do not treat examples or empty cells as implemented rules.

## Buildings (D-07)

Fill one row per building type and level, or record an approved formula.

| Building | Level | Worker/resident slots | Upgrade work-days | Wood | Iron | Bricks | Notes |
|----------|-------|-----------------------|-------------------|------|------|-------|-------|
| office (all) | 1 | 1 | ❓ | ❓ | ❓ | ❓ | |
| gathering/crafting office or farm | 2 | 1 | ❓ | ❓ | ❓ | ❓ | D-78 |
| gathering/crafting office or farm | 6 / 11 / 16 / 20 | 2 / 3 / 4 / 5 | ❓ | ❓ | ❓ | ❓ | D-78 |
| house | 1–2 / 3–4 / 5–6 / 7–9 | 2 / 3 / 4 / 5 residents | ❓ | ❓ | ❓ | ❓ | D-142 |
| house | 10 | 6 residents | — | — | — | — | maximum house level (D-142) |
| main | 1 | queen is sole resident | ❓ | ❓ | ❓ | ❓ | no maximum level |
| school | 1 | ❓ | ❓ | ❓ | ❓ | ❓ | |

## Skills (D-10/D-35/D-73/D-77)

| Skill | Category | Adulthood threshold | Effect per level | Max level |
|-------|----------|----------------|------------------|-----------|
| wood gathering | gathering | 10 | ❓ | 40 |
| building efficiency | crafting | 10 | ❓ | 40 |
| remaining skills | see [skills.md](skills.md) | 10 | ❓ | 40 |

## Daily economy

| Item | Value | Source |
|------|-------|--------|
| Food per adult per day | 10 | D-39 |
| Food per child per day | 5 | D-43 |
| Food per queen per day | 20 | D-43 |
| Starting food per house | 30 | D-42 |
| Starting food in main building | 100 | D-43 |
| Base gathering output per worker/day | 20 resource units | D-40 |
| Crafting input / output per worker/day | 10 / 10–50 units; D-76 formula | D-76 |
| Food per hunted wild animal | 20, independent of type | D-74/D-89 |
| Food consumed by a mouse near a house | 5 per mouse per night | D-89 |
| Farm food/day per farmer | 10–120, D-76 formula | D-76 |
| Fixed food payment | 15 food per teacher or builder per day; no other profession has a fixed payment | D-139 |
| Other worker income | ❓; market sales are separate | D-01/D-33/D-139 |
| Match bonus | ❓ | D-10 |
| House tax amount and frequency | ❓; recipient is the queen | D-02/D-20/D-138 |
| Seller market fee on a sale | None in v1; other market fees remain open | D-147 |
| Starting budget per adult | ❓, equal for all four starters | D-06/D-146 |
| Queen spending limit | None; unlimited funds | D-91 |
| Gathering chest chance / reward | 0.5% / 1,000 coins; roll frequency open | D-84 |
| Prices of food, wood, iron, stone and unspecified luxury items | ❓ | D-04 |

Prices and thresholds for specified crafts are in
[crafted-goods.md](crafted-goods.md) (D-79). Brick quantities and their
interaction with automatic upgrades remain open.

Once values are decided, record decisions in the designer log and update these
tables and the affected element specs. Store implementation constants in the
engine, not the UI.

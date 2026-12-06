# Balance tables

Status: working tables for D-07/D-08 and the economy. The decision log in
`../01-game-designer.md` remains authoritative; `❓` means not decided.
Do not treat examples or empty cells as implemented rules.

## Buildings (D-07)

Fill one row per building type and level, or record an approved formula.

| Building | Level | Worker/resident slots | Upgrade work-days | Wood | Iron | Stone | Notes |
|----------|-------|-----------------------|-------------------|------|------|-------|-------|
| office (all) | 1 | 1 | ❓ | ❓ | ❓ | ❓ | |
| gathering/crafting office or farm | 2 | 1 | ❓ | ❓ | ❓ | ❓ | D-78 |
| gathering/crafting office or farm | 6 / 11 / 16 / 20 | 2 / 3 / 4 / 5 | ❓ | ❓ | ❓ | ❓ | D-78 |
| house | 1 | 2 residents | ❓ | ❓ | ❓ | ❓ | |
| house | 10 | 6 residents | — | — | — | — | maximum house level |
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
| Food per hunted wild animal | 20 | D-74 |
| Farm food/day per farmer | 10–120, D-76 formula | D-76 |
| Wage per worker per day | ❓ | D-01/D-08 |
| Match bonus | ❓ | D-10 |
| House tax per person per day | ❓ | D-02/D-20 |
| Starting budget per adult | ❓ | D-06 |
| Queen daily spending limit by main-building level | ❓ | D-05 |
| Prices of food, wood, iron, stone and luxury items | ❓ | D-04 |

Once values are decided, record decisions in the designer log and update these
tables and the affected element specs. Store implementation constants in the
engine, not the UI.

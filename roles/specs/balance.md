# Balance tables

Status: building, production and many economy values are recorded; unspecified
prices are decided (D-317/D-380). The decision log in
`../01-game-designer.md` remains authoritative; `❓` means not decided.
Do not treat examples or empty cells as implemented rules.

## Buildings (D-07)

For builder-led work targeting level `N` (initial construction: `N = 1`):
base work is `min(N, 15)` workdays, base materials are `10N` wood, `5N` iron
and `5N` stone for construction or bricks for upgrades (D-310/D-311). House
upgrades to levels 2 and 3 require wood only (D-520); other costs are unchanged. Apply
the D-268 builder modifiers below. These are base costs, not a maximum elapsed
calendar time. A farm upgrade additionally consumes one fence at target level
13+ and one grinding stone at 15+, without a skill discount (D-313).
Furniture-driven house upgrades require no builder work or extra materials
(D-314); free D-72 automatic upgrades remain free.

**Funding (D-347):** household pays coin cost + materials for house upgrades;
queen pays costs for new-building construction and workplace-building upgrades.
Coin amounts: D-385 (houses) and D-386 (new buildings, workplace upgrades).

| Building | Level | Slots | Source |
|----------|-------|-------|--------|
| Gathering/crafting workplace or farm | 1–5 / 6–10 / 11–15 / 16–19 / 20 | 1 / 2 / 3 / 4 / 5 workers | D-78; max level 20 |
| Market | any | No seller/stall limit (D-359) | D-359 overrides D-312 market-slot limits |
| School | 1–5 / 6–10 / 11–15 / 16–19 / 20+ | 1 / 2 / 3 / 4 / 5 teachers | D-312; existing maximum-level rules unchanged |
| School | any | Up to 10 students per working teacher | D-312 |
| House | 1–2 / 3–4 / 5–6 / 7–9 / 10 | 2 / 3 / 4 / 5 / 6 residents | D-142; max level 10 |
| Main building | any | Queen is sole resident | D-43; no maximum level |
| Chicken coop | — | No worker care; manual additions only below 15 animals, natural hatching may exceed 15 | D-286/D-521 |

## Skills (D-10/D-35/D-73/D-77)

School full-day progress: `40 + teachingSkill + 2 × (schoolLevel − 1)` units;
40 units yield one level, with remainders retained per student and skill
(D-259).

Sale price per unit: base price × `(100 + max(0, tradingSkill − 1)) / 100`,
rounded to the nearest coin, halves up (D-267).

Builder-led project: 100 units per base workday; a full-day builder contributes
`100 + (effectiveSkill − 1)` units. Each material's required amount is
`ceil(baseAmount × (100 − (bestStartingEffectiveSkill − 1)) / 100)` and fixed
at project start (D-268/D-310/D-311). Fixed farm items are not discounted
(D-313).

Gathering/hunting sight radius in standard house-widths:
`1 + (effectiveSkill − 1) / 13` (D-273).

| Skill | Category | Adulthood threshold | Effect per level | Max level |
|-------|----------|----------------|------------------|-----------|
| wood gathering | gathering | 10 | Discovery radius: D-273 formula | 40 |
| building efficiency | crafting | 10 | Work and material modifiers: D-268 | 40 |
| remaining skills | see [skills.md](skills.md) | 10 | See D-76/D-259/D-267/D-273 and skill thresholds in D-79 | 40 |

## Daily economy

| Item | Value | Source |
|------|-------|--------|
| Food per adult per day | 10 | D-39 |
| Food per child per day | 5 | D-43 |
| Food per queen per day | 20 | D-43 |
| Morning / evening food | adult 5 / 5; child 2 / 3; queen 10 / 10 | D-158/D-159 |
| Starting food per house | 4 days × residents' daily need (2 adults = 80) | D-429 (was 30, D-42) |
| Food in a newly built house after game start | 0 | D-155 |
| Ordinary food spoilage | None in v1 at any storage location; eggs do not expire and chickens cannot die | D-156/D-157/D-351/D-352 |
| Starting food in main building | 100 | D-43 |
| Wood/iron/stone gathering per full worker-day | 20 units from two objects; workplace level adds slots, not yield per worker | D-40/D-62/D-302 |
| Crafting input / output per worker/day | 10 / 10–50 items at main-building level 1; D-342 bonus can raise rounded output at higher levels | D-76/D-342 |
| Food per hunted wild animal | 20, independent of type | D-74/D-89 |
| Food per collected edible plant | 10; two plants yield 20 | D-153 |
| Food consumed by a mouse | 5 per night from nearest eligible village house; death after 2 consecutive missed nights | D-178/D-179 |
| Cat limit / start | Up to 5 per house; 1 per starting house | D-199 |
| Cat roaming / detection | 3 / 1 standard house-widths; roaming speed equals adult speed | D-200/D-201 |
| Mouse appearance | 2% once daily at 19:00, at a randomly selected existing house | D-60/D-202 |
| Farm food/day per farmer | 70–840 at main-building level 1, using effective skill; D-342 bonus can raise rounded output at higher levels; same for all farm types | D-76/D-303/D-304/D-342/D-776 |
| Main-building production bonus | +1% per level above 1 on per-worker farm and craft output before rounding; no bonus cap | D-342 |
| Fixed food payment | 15 food per teacher or builder per day; no other profession has a fixed payment | D-139 |
| Worker coin income | Sales of goods at a market; no additional coin wages | D-295 |
| Separate skill or profession-match bonus | None in v1 beyond specified effects; trading skill affects sale prices | D-267/D-272/D-274 |
| Housing tax | At 00:00 including day 1, 1 coin per assigned adult except decided wage exemptions; children owe none; unpaid amount is debt without interest repaid from incoming money | D-226–D-238/D-241/D-248/D-249 |
| Market fees | None for buyers or sellers in v1 | D-147/D-235 |
| Starting budget per adult | 100 coins; 200 per starting house before tax | D-146/D-319 |
| Queen spending limit | None; unlimited funds | D-91 |
| Gathering chest chance / reward | 0.5% per object actually gathered / 1,000 coins | D-84/D-296 |
| Food / raw wood / iron / stone base price per unit | 10 coins each | D-317 |
| Prices of any future unnamed tradeable item | none in v1 (only named goods exist) | D-380/D-396 |

Prices and thresholds for crafts are in
[crafted-goods.md](crafted-goods.md) (D-79/D-299). Each crafting output unit
is one item; a woodworker above skill 20 consumes one nail per item (D-297/D-298).
Builder-led farm upgrades consume the fixed items above; D-72 automatic
upgrades require no extra resources, including bricks.

Once values are decided, record decisions in the designer log and update these
tables and the affected element specs. Store implementation constants in the
engine, not the UI.

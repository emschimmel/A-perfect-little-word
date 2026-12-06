# Production rates

Status: `Proposed`

## Purpose
Define how much work produces per day/tick and how inputs convert to outputs.

## Confirmed / recorded rules
- Gatherers get **20 resources/day** (D-40).
- Two visible gatherable objects represent one gatherer's full daily base yield
  (D-62); do not treat each object as one inventory unit.
- Each kind starts with four objects. A kind collected that day gains one;
  every uncollected kind gains a random 0–4. Exact replenishment timing remains
  open. These additions are available the
  following day, up to 50 map objects per kind (D-69). If fewer than two are available at the day's start, choose
  another occupation or learn instead; no partial gathering (D-62).
- Crafting consumes **10 input per worker/day**, if available. Output varies by
  skill and building level according to D-76 below.
- Wood, iron and stone crafting use wood, iron and stone respectively. The
  draft checks the household's available resources; product-specific additional
  inputs and allocation among workers remain open (D-79).
- Each hunted animal provides **20 food** to the hunter's household (D-74);
  two animals yield 40 food.
- Farm and crafting production are calculated **per worker** and combined
  (D-76), replacing the earlier D-75 farm formula and D-41 fixed output.
- School exists at start and never collapses from disuse (D-31).

## Farm and crafting formulas (D-76)

For worker skill `s` from 1–40 and building level `b` from 1–20:

```
p = ((s - 1) / 39 + (b - 1) / 19) / 2
farm food per worker/day = round(10 × 12^p)
crafting output per worker/day = round(10 × 5^p)
```

`round` means nearest whole unit; skill and building progress have equal weight
in the exponent. At skill 1/building 1, each farmer makes 10 food and each
craftsperson converts 10 input into 10 output. At skill 40/building 20, each
farmer makes 120 food and each craftsperson converts 10 input into 50 output.
Compute and round each worker's output before adding it to the building total.
An adult can work at skill 1 (D-77); capacity is limited by D-78.

## Open (`TODO(design)`)
- D-08 `blocking`: Rates and modifiers not covered by the farm and crafting
  formulas below, including gathering modifiers and plant yield.
- D-11: Learning rates (how fast adults/children learn, teacher effect).
- The output of each named wood/iron/stone gathering office matches its resource;
  additional workplace-to-output mappings remain open (D-71).
- Whether farm type modifies its per-worker rate (D-52/D-76).
- If inputs cannot cover all crafting workers, how are inputs allocated, and
  how does an unsuccessful workday affect skill growth (D-72)?
- How other building and skill modifiers affect gathering and other production.
- Resource growth/population scaling, competition, exact daily ordering and
  plant yield remain open (D-63).
- The relevant gathering skill increases sight distance and the chance of
  finding objects (D-67); its exact formula remains open (D-66).
- Market/trading throughput.

Detailed collection, replenishment and discovery questions are grouped in
[gathering-discovery.md](gathering-discovery.md); balance tables are in
[balance.md](balance.md).

## Needed data-contract fields
- Current output per workplace (not yet in the contract).
- Farm `producedToday` (proposed).

## Sources
- `roles/01-game-designer.md`: D-08, D-10, D-11, D-40, D-41, D-52, D-62, D-63
- `first-draft.md`: lines 45-49

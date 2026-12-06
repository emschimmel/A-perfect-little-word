# Production rates

Status: `Proposed`

## Purpose
Define how much work produces per day/tick and how inputs convert to outputs.

## Confirmed / recorded rules
- Gatherers get **20 resources/day** (D-40).
- Two visible gatherable objects represent one gatherer's full daily base yield
  (D-62); do not treat each object as one inventory unit.
- Each kind starts with four objects. At day end, a collected kind gains one;
  every uncollected kind gains a random 0–4. These additions are available the
  following day, up to 50 map objects per kind (D-69). If fewer than two are available at the day's start, choose
  another occupation or learn instead; no partial gathering (D-62).
- Crafting consumes **10 input/day** and produces **40 output/day** if input is available (D-41).
- School exists at start and never collapses from disuse (D-31).

## Open (`TODO(design)`)
- D-08 `blocking`: Full per-building/per-level/per-skill production rate table.
- D-11: Learning rates (how fast adults/children learn, teacher effect).
- Wood, iron and stone gathering offices are named in the draft; the resource
  skill mapping is decided (D-71), while any additional workplace-to-output
  mapping remains open.
- How building level and skills modify the per-worker base rates.
- Farm production rates per farm type/level (D-52 proposed).
- Resource growth/population scaling, competition, exact daily ordering and
  hunting/plant yield remain open (D-63).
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

# Bus stops

Status: bus service and visitor boarding are recorded in D-721/D-722 (bus);
D-725–D-732 and D-734/D-737/D-738 add clarifications. Implementation and
running-app verification remain partial; see the build plan. Some defaults
below remain proposals.

## Bus service and resident travel

- Same placement logic as telephone booths.
- Every house and every school has its own stop; stops are not shared (D-725).
- There is exactly 1 bus station, always present. If missing when loading a save, create it. Start position is on the bus station tile. Route starts/parks at the bus station tile at the edge of the village (end stop/parking place), so the bus does not block the school.
- If an existing save has no suitable free station site directly beside a road,
  extend the road as needed to make space and connect it (D-726). Existing road
  width and safe migration requirements still apply.
- Once per in-game hour a bus makes one round past every stop.
- Bus speed is 2x walking speed.
- At every stop the bus waits five real seconds at normal speed, or 24 in-game
  minutes. Pause and speed affect this wait through game time (D-725).
- The bus stays on the carriageway, off sidewalks and their fixtures (D-739).
  It goes around the village square, not across it (D-740). If no suitable
  route exists, add a connecting road (D-741).
- If a round lasts past the next departure, after returning to the station the
  bus waits until the next whole in-game hour before departing again (D-725).
- If a house and its stop disappear during a round, the bus still visits that
  stop during the current round; remove it from later rounds (D-729).
- Residents may take the bus to work or school only when the complete journey,
  including walking and waiting, takes less time than walking the whole way
  (D-728). If it would only be for 1 stop, they prefer walking.
- The bus is driven by an NPC, comparable to castle cooks: does the job but no name/identity gameplay.
- Bus capacity is unlimited.
- In Walk Around the bus is not bigger than the carriage.
- When figures are inside the bus, little figures are visible sitting through the windows.

Route, path and the light save/presentation approach were accepted for the bus
proposal; the remaining details below are proposals unless separately decided:
- Route order: deterministic fixed loop over road graph from bus station, visiting all stops (nearest-next with grid tie-break), returning to bus station.
- Path: over existing road tiles (`world.roads`) using existing route logic.
- Sim/presentation: light hybrid. Stops + bus schedule/timer/state in GameCore/snapshot for save/pause/speed correctness. Resident-AI bus usage is a later step; initial slice can be visual bus + schedule.
- NPC driver: dedicated cosmetic NPC (no resident record/name/skills/economy), like castle cooks.
- Missed bus/full bus: missed bus => normal walking route (proposed). No
  full-bus case (capacity unlimited). For one stop, residents prefer walking
  even if the bus would otherwise be faster (D-728).
- Passenger visibility: any rider (player/resident) shown as seated figure in available window seats; unlimited capacity, visual seats are limited by bus model.
- Save/contract: explicit `busStation`, `busStops[]`, `busState` (position/next stop/arrival timer/passenger refs/route) in world/snapshot, `schemaVersion` bump.
- Interaction with existing travel/arrival rules and minute scheduling remains to be detailed when resident-AI bus usage is implemented.

## Visitor boarding and interruptions

- Walk mode: player can click a bus stop.
- Player gets a map showing the stops and a line over the roads where the bus will go.
- Player clicks a stop, chooses destination in popup, then gets a timer (same interaction pattern as wood gathering).
- If the player does not wait the full timer and takes a step, the timer disappears and the player does not board.
- If the player waits the full timer and it reaches 0, the player is in the bus, which has come to stand next to them meanwhile.
- At the chosen end stop the player automatically disembarks.
- Save/load during wait resumes the same wait and destination exactly (D-727).
- If the selected destination stop disappears while the player is waiting,
  cancel the wait (D-730); the bus still completes its current round (D-729).
- If the stop where the player is waiting disappears, cancel the wait (D-732).
- If it disappears while the player is aboard and has already been passed in
  the current round, disembark at the next stop; otherwise the current round
  still visits the destination (D-731).
- The same stop-removal rules apply to residents waiting or riding; if the
  wait is cancelled, the resident walks to the original destination (D-738).
- A resident instructed by telephone while aboard disembarks at the next stop
  before executing the new instruction (D-734).
- If that work instruction is no longer executable at the next stop, cancel it,
  notify the player, and continue the original journey on foot (D-737).
- Localization: use localization files for all supported languages, not only nl/en.

Recommended defaults (assistant proposal, confirm before implementation):
- Destination choice: existing stops only.
- "Takes a step" means any movement input/displacement cancels the wait (same as gathering interruption).
- Timer is paused when game is paused; uses in-game/walk timer rules consistently.
- Boarding blocks other interactions until disembark (same as carriage ride).

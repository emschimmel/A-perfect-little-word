# Bus stops

Status: rules recorded in D-721/D-722 (bus), D-725–D-746, D-747 and D-774
(feast transition). Implementation is integrated in parts; edge-case and
running-app verification remain open; see the build plan.

D-786 adds two buses targeting one visit per stop every 30 game minutes;
initial implementation and saved-game migration are in place, with end-to-end
and running-app verification pending. With only two buses,
this interval cannot be guaranteed once a round exceeds one hour.

## Bus service and resident travel

- D-980: each building stop has two functional boarding points on opposite
  sides of the road. Buses keep right and pass one another; the selected side
  determines the direction. Residents compare both sides using the complete
  walking, waiting and riding time. Implementation and migration are open.
- Every house, school, market and plant or animal farm has its own stop; stops
  are not shared (D-725/D-783/D-787).
- The permanent train station also has a regular route stop; residents and the
  Walk visitor may use it with the existing stop rules (D-821).
- Exactly one bus station is always present. If an existing save has no
  suitable free station site beside a road, extend the road as needed (D-726).
- Each bus is scheduled to depart hourly, staggered by 30 in-game minutes, at
  twice walking speed. It waits five real seconds at normal speed (8 in-game
  minutes) at each stop. Pause and speed affect the wait through game time. If
  a round runs past its next departure, it waits for its next scheduled departure.
  A round already in progress on loading retains its saved leg timings and
  its original 24-minute stop waits; subsequent rounds use the new timings.
- Each bus starts and parks at the bus station at the village edge. Both follow
  the same shortest-time road loop in opposite directions: the first bus visits
  the train station last, the second first (D-975). With many stops the planner
  uses a fast approximation rather than hold up the game. It visits encountered
  village stops instead of postponing them where compatible with that order,
  recalculating the stop order along the reverse path for the second bus
  (D-974). Active saved rounds finish on their
  existing routes. A house's stop may move across the road where useful, without
  disrupting active journeys or passengers. The bus stays on the
  carriageway, avoids sidewalks and fixtures, and goes around the square
  (D-739–D-741).
- If a house and stop disappear during a round, finish that round's visit;
  remove the stop from later rounds (D-729).
- Residents take the bus when the complete trip, including walking and waiting,
  is faster than walking the whole way, including for one stop (D-783).
- If a resident's bus trip cannot continue, first try a normal walking route
  to its original target. If that path is impossible, abandon the trip at the
  next safe stop, clear the trip and job, leave the resident safe there, and
  emit a player event rather than retrying indefinitely (D-746).
- The driver is a cosmetic NPC with no name or identity gameplay. Capacity is
  unlimited. In Walk Around the bus is no larger than the carriage; visible
  riders sit in available window seats.
- Save station, stops, bus schedule/state, routes, passenger references and
  resident journey phases in `World`; project the state needed by the UI.
  Presentation does not infer travel or simulation rules.

## Migration of existing saves

- Add only free road tiles needed for safe connected stops. New road tiles
  must not overlap buildings or current journeys; do not move buildings or
  existing trips.
- If safe connected stops cannot be created, abort migration and preserve the
  original save (D-745).

## Visitor boarding and interruptions

- In Walk Around, the player selects a stop, sees the road route, chooses a
  destination, and waits for the bus. Taking a step cancels the wait; arrival
  at zero boards the player. The player automatically disembarks at the
  destination.
- The Mac route map opens further zoomed out by default; its existing zoom
  and pan controls remain available. Interactive validation remains open.
- Beside the Mac route map, show the selected bus's forecast in travel order,
  starting with the selected stop and continuing until that stop is reached
  again. Times are estimates; changes to service can invalidate them. If a
  forecast is incomplete or unavailable, show the existing bus-unavailable message.
- Saving while waiting preserves the wait and selected destination (D-727).
- If a selected stop disappears while waiting, cancel the wait; the bus still
  completes its current round (D-729–D-732). If a destination disappears
  aboard after the bus passed it, disembark at the next stop; otherwise the
  bus visits it during the current round.
- The same removal rules apply to residents; a cancelled wait continues on
  foot to the original destination (D-738).
- A resident given a new telephone instruction aboard disembarks at the next
  stop first (D-734). If that instruction is no longer executable there,
  cancel it, notify the player, and continue the original journey on foot
  (D-737).
- At feast transition, take an aboard resident to the next safe stop,
  disembark, and continue toward the original destination on foot. If no
  walking route exists, cancel the journey and notify the player (D-747;
  apply D-746).
- Localize event and presentation strings in every supported app language.

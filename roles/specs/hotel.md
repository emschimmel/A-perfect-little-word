# Hotel

Status: `Decided; implementation integrated`. D-765–D-770 resolve the
single-player rules below. Hotel migration, snapshot state, Walk presentation
and controller actions are wired; running-app acceptance remains open.

Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## User requirements

- Add a hotel building that does not collapse.
- The hotel has two floors. The ground floor has a central reception with an
  interactive non-player character and a furnished lounge. A staircase on the
  left leads upstairs.
- The upper floor has three rooms. Each room has a bed, a small desk and chair,
  and a room number on its door.
- Hotel interactions are available only in Walk mode. The player can enter an
  upstairs room only while holding its booking; a booking grants access only to
  that room.
- Interacting with the receptionist offers an overnight stay for 100 coins.
  After acceptance, the receptionist identifies the room and says the player
  must leave by 10:00 the following day.
- Clicking the booked room's bed advances the remaining day in no more than
  five real seconds and leaves the player at 07:00 the next morning.
- If the player remains in the room at 10:00 the following morning, an angry
  NPC forces the player into the hall. That room is no longer accessible to
  the player.
- Clicking a chair seats the visitor; moving stands them up.
- Hotel interactions do not directly alter residents. Sleeping advances the
  ordinary village simulation, so residents continue their normal activities.

## Single-player decisions

- **Placement and lifecycle (D-765):** One permanent hotel exists in each
  village, including older saves, without resident construction or collapse.
  Place it deterministically on a safe road-connected site without moving
  existing buildings, journeys or saved objects. If no safe site can be
  established, refuse to open the migrated game and leave the original save
  unchanged.
- **Payment (D-766):** Record the fixed 100-coin price in the booking as an
  external payment. Existing visitor purchases have no wallet or balance;
  no wallet is created or debited and no resident resources are changed.
- **Booking (D-767):** The visitor can have one booking. Assign rooms 1, 2 and
  3 in repeating order, starting with 1. It expires at 10:00 on the next
  in-game day. Only the assigned room is accessible; repeat reception
  interactions report the existing booking without charging again.
- **Sleep (D-768):** Before 07:00 on checkout day the booked bed advances the
  normal village simulation to that 07:00 within five real seconds,
  regardless of pause or speed. The bed is unavailable once that time is
  reached. Normal game-over and simulation-failure handling still applies.
- **Checkout and chairs (D-769):** At 10:00 the booking expires even if the
  visitor is elsewhere. If still in the room, an angry hotel NPC forces the
  visitor into the upstairs hall. Clicking a chair seats the visitor; moving
  stands them up. Hotel NPCs do not directly affect residents.
- **Persistence (D-770):** Save the hotel site, booking and deadline, allocation
  rotation and gameplay-relevant visitor hotel location in the world. Reload
  does not charge again or advance time; expired bookings grant no access.
  Snapshot projection provides the data needed by Walk presentation.

## Multiplayer extension (D-829)

- A connected visitor may book, move through, and sleep in a hotel in another
  connected village. The hotel-owning village's GameCore is authoritative for
  that booking and saves it locally, keyed to the visiting player. The visitor
  returns to their own station if their connection is lost; the owner's
  reservation remains until its normal checkout.
- Each connected player may have one active hotel booking at a time. A hotel
  has three guest rooms per floor. Add one guest floor for every additional
  group of up to three connected players, counting the host. Floors use the
  existing school-interior floor navigation and stair presentation. Never
  remove a floor while it contains a valid booking; after checkout, floor
  count follows the current connected-player capacity.
- While villages are connected, each continues at 1× and cannot be paused.
  At session start, villages align to 07:00. On later join or reconnect, only
  the joining village aligns to the host's current time. Alignment runs the
  normal simulation forward without skipping tasks or timed events; the day
  number advances normally if the target time has already passed (D-835).
- A player is considered asleep only while in their booked room after using
  its bed. When every connected player is asleep in a booked hotel bed,
  advance each village's own simulation to 07:00. Otherwise all clocks keep
  running normally at 1×.
- If a player disconnects while waiting, proceed once all remaining connected
  players are ready, including the host alone. On a save failure, report it
  and stop the sleep transition in all still-reachable villages, retaining
  existing saves (D-834).

## Walk-mode interaction outline

1. The player enters the ground-floor lounge and may interact with the
   receptionist.
2. A successful booking identifies one room and permits access only to that
   room for the agreed stay.
3. Before 07:00 on checkout day, the booked room's bed advances the simulation
   to 07:00 within five real seconds.
4. By the 10:00 checkout deadline, the player must leave. If still in the room,
   an angry NPC moves the player to the hall and the room becomes inaccessible
   to that player.
5. Unbooked rooms remain inaccessible in Walk mode. The lounge, reception,
   stairs and chairs are presentation and interaction surfaces; they do not
   assign work or change resident state.

## Layer boundaries

- `GameCore` owns placement, booking, payment, clock and deadline rules.
- `Persistence` stores decided hotel state; it does not invent booking behavior.
- `App` presents the hotel in Walk mode and requests actions through the
  controller. It does not charge money or independently advance simulation time.
- Adding hotel snapshot fields requires the usual version bump, compatibility
  handling and contract documentation.

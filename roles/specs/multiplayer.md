# Multiplayer (local network)

Status: `Proposed`. User requirements are recorded in D-764; transport,
synchronization and failure behavior remain open. No multiplayer runtime code
is implemented.

Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## User requirements (D-764)

- Add a **Multiplayer** tab in Settings. Each player can opt into local-network
  player search. A player can request a connection to another searching player;
  that player is asked to accept. Both receive confirmation when connected.
- An existing multiplayer session is discoverable. A new laptop can request to
  join; all connected players are notified when the player joins.
- A connected player can disconnect from the Multiplayer Settings tab.
- Each player controls a separate village on their own laptop. Local game saves
  remain on their originating laptop, and progress made during multiplayer is
  saved to the corresponding local game.
- When a multiplayer connection is established, set each village clock to
  00:00 without changing its day number. The day numbers may differ. While
  connected, every player is in Walk mode at 1×; pause and speed changes are
  unavailable.
- Each village has an outside train station and rail connection to the other
  participating villages. A clickable map board on the station starts travel
  to another village. The station/map interaction and journey follow the
  existing bus-travel interaction.
- In a visited village, a player may use existing Walk-mode interaction
  objects, but may not issue instructions to residents.
- A player may use a hotel in any connected village. If every connected
  player's visitor is in a hotel bed, multiplayer time advances to 07:00.
- Multiplayer is local-network only; the requirements do not authorize
  internet, cloud saves or third-party services.

## Open design decisions

Resolve these in the designer decision log before implementation:

| Topic | Decision needed |
|---|---|
| Network and discovery | Transport/API, peer discovery behavior, local-network permission UX, session identity and protection against unintended connections. |
| Joining and membership | Whether the host or every member must accept a new player; player limit; request timeout/cancellation; leave, host loss, network loss and reconnection behavior. |
| World authority and synchronization | How each local world is made available to visitors; which machine applies and saves remote interactions; conflict handling when multiple players use the same object; what state is synchronized and when. |
| Clock alignment | How resetting a village to 00:00 interacts with in-progress tasks and timed events; how clocks stay aligned during latency; whether day counts continue independently after the initial alignment. |
| Stations and train travel | Station placement, rail routing, journey timing, boarding and arrival rules, and what happens if a player disconnects or a session changes during a trip. Bus rules are a reference for interaction, not an automatic definition of train speed or routes. |
| Shared hotel sleep | Whether all hotels share one sleep transition; how each village's simulation advances; what happens if a player disconnects, leaves a bed or enters a hotel during the transition. Coordinate with [`hotel.md`](hotel.md). |
| Compatibility and recovery | Supported app/save versions, failed joins, partial synchronization and recovery without overwriting any local save. |

## Layer boundaries

- `App` owns the Settings tab, discovery/connection presentation, visitor
  controls and remote-village rendering.
- `GameCore` continues to own each village's simulation and visitor actions.
  Multiplayer must not move resident rules into the UI.
- `Persistence` keeps each local game's durable save on its owning laptop.
  Shared progress must be applied through the owning game's save path; do not
  sync or replace whole local save files.
- The multiplayer transport may communicate only over the local network.
  There is no cloud service or internet matchmaking.
- Do not add snapshot fields, schema changes or runtime networking until the
  open authority, synchronization and recovery rules are decided.

## Required verification after design closure

- Confirm discovery only appears after a player opts into search mode.
- Verify request/accept/decline and join notifications for two players and a
  later joining player.
- Verify differing local day numbers survive clock alignment and that pause and
  speed controls remain unavailable while connected.
- Travel in both directions and verify remote interactions affect only the
  correct originating village and remain in its local save after disconnect.
- Verify resident instructions are unavailable in every connected village.
- Verify shared hotel sleep reaches 07:00 only under the decided all-player
  condition, including disconnect and save/reload cases.

# Multiplayer (local network)

Status: D-818–D-821, D-826 and D-828–D-831/D-833–D-844 are decided. LAN discovery, the
permanent station, its regular bus-route stop and multi-village rail
presentation are implemented in `App`/GameCore. Connected villages' snapshots
are rendered as non-interactive scenery beside the local village; their entity
IDs are not used for local actions. Train visits and remote hotel
interactions are being implemented. Interactive, migration and multi-Mac
verification remain open. D-830/D-831 decide the multi-village map order,
continuous train route and reconnect placement. World authority outside hotel
actions, shared clock recovery and broader failure recovery remain open.
Station boards in the local and rendered connected villages can be opened in
Walk and show the session's villages. They identify their own station as the
origin, so the player's home village remains a selectable destination at a
remote board. Other remote scenery remains non-interactive until visited-village
actions are connected.
The route planner validates connected endpoints and computes straight-rail
travel time using the bus calculation; the journey model also computes
clock-driven progress and the last reached connected station. It rejects a
backwards clock and returns the local station when the traveller's own session
connection is lost. Selecting a destination starts the train interior with
clock-driven scenery and no exit during the journey. Arrival switches the Walk
map to the destination and places the visitor safely near its station. A
missing destination snapshot or invalid station is reported instead of using
the local village as a substitute. An unavailable or out-of-range village
layout is reported in the app rather than silently hiding the railway.
On connection, the app requests Walk mode, locks pause and speed controls, and
restores the previous local clock settings on disconnect when no temporary
interaction pause is involved. The map scene remains available when viewing
another tab. If Walk cannot start, the LAN connection is closed with an error.
Initial participants advance normally to 07:00; later or reconnecting clients
advance toward the moving host clock using a round-trip latency estimate.
Alignment retains completed progress on interruption and reports clock or
connection failures. It has not yet been validated interactively over LAN.
Connected villages produce brief join notifications in the notification
column, including later joins and reconnects. Local Walk interactions that
normally pause the game instead keep the clock running while connected;
interactive LAN verification remains open.

Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## Requirements and decisions

- Keep a **Multiplayer** tab in Settings. A player can open their village to
  local-network play; while open, it is advertised and discoverable by other
  players on the LAN.
- Discovered sessions are listed automatically by village name. A player
  selects a session and connects directly; there is no separate connection
  request or host accept/decline step. Show join/connection status to the
  players involved.
- A connected player can disconnect from the Multiplayer Settings tab.
- Each player controls a separate village on their own laptop. Local game saves
  remain on their originating laptop, and progress made during multiplayer is
  saved to the corresponding local game.
- When a multiplayer connection is established, each village is in Walk mode and
  each participating village aligns to 07:00. Day numbers may differ (for
  example day 1 and day 200). While connected, every player is in Walk mode at
  1×; the game is never paused and pause/speed changes are unavailable. For a
  later join or reconnect, only the joining village aligns to the host's
  current time. Advance the normal simulation to reach the target, processing
  tasks and timed events instead of skipping or reversing time; if needed,
  the day number advances normally (D-835). If the connection is lost during
  alignment, retain the progress already simulated (D-839).
  Conversations in the player's own village also leave time running while
  connected. Gifts and instructions require the selected resident and Walk
  context still to be valid; disconnecting must not override restored local
  clock settings. House and coop storage in that village also remains usable
  with the clock running; transfers use the latest local state. Outdoor animal
  and playground interactions and house/school yard interactions also leave the
  clock running, and end if their target leaves reach or disappears.
- Every village has one permanent, indestructible train-station building,
  approximately 9 map tiles south of the village square at the end of a road.
  Its architecture uses the same residential style as village houses (D-821).
  It has a regular stop on the existing bus route for residents and the Walk
  visitor (D-821).
  Rails between stations appear only during an active multiplayer session.
  Place village maps side by side with all stations aligned on one horizontal
  line; the host is rightmost and other villages extend left in connection
  order. Connect adjacent stations with one continuous pair of parallel
  horizontal tracks, one for each direction, with crossovers at stations
  (D-830). A clickable map board lets the Walk visitor select any connected
  destination and depart immediately without a timetable. The train passes
  intermediate stations without stopping. Travel duration reuses the bus trip
  timing for the rail distance. The visitor can look around inside the moving
  train but cannot exit until arrival (D-828/D-830).
  If a participant disconnects, reserve its existing position until the host
  ends the session. If it reconnects during that session, restore it to that
  position (D-831). Tracks remain continuous through the reserved position;
  trains may pass it without stopping (D-833).
- After arrival, the visitor may walk around and view the other player's live
  village snapshot. All normal Walk actions are allowed there, including
  purchases, chest interactions and resident instructions (D-837). Each
  village's simulation and save remain local.
  If two players try to buy the same last market item, the purchase processed
  first by that village succeeds; the other player is told it is unavailable
  (D-840). The same applies when two players try to take the same last item
  from a household chest (D-842). An instruction issued to a resident
  continues like an ordinary instruction after the visitor leaves that village
  (D-841).
  The receiving player sees transient train/visitor presentation; it is not
  saved or applied to GameCore. On a lost station/peer, safely route the
  traveller to the last available station; if the traveller's own connection
  is lost, return them to their own station (D-828/D-829).
- In a visited village, the visitor may use all normal Walk interactions
  (D-837), including the hotel (D-829), and use the station board to travel
  directly to any other connected village, including home (D-836). Outside
  the map, the interface remains focused on the player's own village, which
  continues simulating (D-837).
- Items a visitor buys or takes from a chest belong to that player and travel
  with them to other villages and home (D-838).
  If a village has saved a purchase but the buyer disconnects before receiving
  the item, deliver it after reconnection without charging again (D-843). If
  the village has saved an item being taken from a household chest but the
  visitor disconnects before receiving it, deliver it after reconnection
  (D-844).
- A hotel owner applies and saves reservations for visiting players in that
  village's local GameCore/save. Each connected player may hold one active
  hotel booking at a time. Hotels provide three guest rooms per floor; add a guest floor for
  each additional group of up to three connected players, using school-style
  floor and stair navigation. If any connected player is sleeping in a booked
  bed, the multiplayer sleep barrier waits until every connected player is in
  a booked hotel bed, then advances each village's own simulation to 07:00
  (D-829; see [`hotel.md`](hotel.md)). If a player disconnects while waiting,
  reconsider readiness using only remaining connected players, including the
  host alone. If a save fails during the transition, report the error, stop
  the transition in all still-reachable villages and retain existing saves
  (D-834).
- Multiplayer is local-network only; the requirements do not authorize
  internet, cloud saves or third-party services.

## LAN discovery and presentation (D-818)

Use the Minecraft Java Edition LAN pattern, not the Minecraft wire protocol:

1. A player explicitly opens their village to LAN. The app starts a direct
   connection listener and periodically advertises a small UDP multicast beacon
   containing the village name and the listener's connection port.
2. When a player opens the Multiplayer section, the app listens for LAN
   announcements and shows discovered village names in a list; there is no
   separate search opt-in. Selecting a row connects directly to that village's
   advertised endpoint; the host does not separately approve the connection.
3. Closing LAN hosting withdraws the advertisement and stops accepting new
   connections. Existing-player disconnect and recovery behavior remains
   subject to the open decisions below.

Minecraft Java Edition is the reference for the pattern: its LAN host
periodically multicasts an announcement containing a display message and
server port, and clients show the LAN world in the multiplayer list. This app
must use its own discovery group, message format and connection protocol; it
must not claim compatibility with Minecraft or reuse Minecraft's wire format.
The announcement's visible content is only the village name. Current
implementation details (not additional gameplay decisions): IPv4 multicast
`239.255.81.42:45444`, JSON advertisements every 1.5 seconds, discovery expiry
after 5 seconds without an announcement, a dynamically assigned TCP port, a
10-second metadata-handshake timeout, a 1 KiB discovery-announcement limit and
an 8 MiB limit per newline-delimited TCP frame. Protocol version `15` uses
snapshot schema `79` and sends the
village name, stable participant ID, station grid position, map bounds and
session size in the TCP handshake. The host distributes an ordered roster
including reserved station positions in host coordinates and their layouts. The host
relays each connected participant's read-only village snapshot to the other
participants, identified by its source participant ID. Subsequent TCP messages carry
layout/session-size updates, read-only village snapshots, transient
train/visitor presentation, participant-addressed hotel action requests/results, and transient
hotel-sleep readiness/start messages authorized by D-829. Snapshot exchange is
used only for visit display. The advertisement contains an ephemeral session
ID and TCP port.

On macOS, the intended Swift transport APIs are Apple's Network framework:
`NWConnectionGroup` with `NWMulticastGroup` for UDP multicast discovery, and
`NWListener`/`NWConnection` for direct host connections. This is an
implementation direction. D-819 authorizes implementing this transport layer
without transmitting game state.

The connection initially carried only the village name, protocol version and
D-826 layout metadata (D-819/D-826). D-828 additionally authorizes live
village snapshots for the visit view and ephemeral train/visitor presentation
messages. Snapshots remain display-only; D-837 permits remote Walk actions,
whose ownership and persistence are not yet fully designed or implemented.
A host accepts multiple clients with no app-level fixed maximum at this
transport stage. Rail presentation and snapshot transport support multiple
villages; traveller messages can also be relayed between connected villages.
Hotel requests can be routed through the host between connected villages and
are applied by the destination. A timeout or disconnect reports an unknown
outcome rather than retrying an action that may already have been saved;
destination save failures are reported separately from rejected actions.
The partial hotel interface matches replies to the pending action and game
generation, reports failures and permits only one outstanding request. In a
visited-village context, entry, booking, movement and sleep requests are sent
to the hotel owner; the interior displays the visiting player's guest record
from that village's snapshot. A remote guest is independent of the hotel
owner's active visitor action. A disconnect clears that guest's hotel location
while retaining the booking; loading a saved village clears stale remote hotel
locations. Session callbacks are tied to the game that opened the session.
If the traveller loses their own connection while in a visited-village context,
the context returns home and the next outdoor Walk placement targets their own
station using the existing collision-safe spawn selection. An existing local
visitor action is preserved and may take precedence over that placement.
Departure, arrival and in-transit recovery are connected. If a visited peer
disconnects while the session remains connected, the visitor is returned to the
last connected station in the journey history; if its snapshot is unavailable,
the app waits and reports the problem. Interactive multiplayer verification
remains open.
GameCore records pending purchase and household-stock requests, source
deliveries, rejections and visitor receipts in the respective local worlds.
Participant-addressed LAN messages route these records through the host, save
them before responding and replay pending requests and deliveries after clock
alignment, reconnection or recovery from a local save error. Replayed requests
and deliveries are identified without reapplying them; received items get IDs
from the visitor's own world. In a visited-village context, house fridges and
chests display that village's stock and send take requests through this
transport. A second request to the same house is disabled until the first resolves.
Depositing items, remote purchases and other Walk actions are not yet connected;
unrouted interactions must not change the local village. Multi-Mac verification
remains open.
Outdoor Walk position and the player's configured appearance are relayed
transiently and rendered in the corresponding connected village. Indoor,
mounted and bus/carriage presentation is not yet relayed. Train movement is
not yet displayed to other players, and visited-village Walk actions remain
incomplete.
Shared-sleep messages identify each transition and propagate save failures to
reachable participants, stopping their local sleep clocks. Readiness is cleared
for subsequent transitions. This recovery has not yet been verified across Macs.
If a connected village temporarily lacks a valid layout, rail placement reports
an error and is recalculated when a valid layout arrives. A participant that
disconnects before ever providing a layout has no physical position to reserve;
its roster order remains reserved for reconnection. On disconnect the host
reserves the last successfully placed station position and its corresponding
layout, even if a later layout was unavailable. This station remains at that
position on reconnect until the host session ends. The same host-coordinate
placements are translated to each player's local map; rails continue through
offline positions. If a changed layout cannot fit without overlapping a
reserved position, placement reports the existing railway error and is retried
when the layouts change.
Hosting and all active connections are closed when the local active game
changes.

References:

- [Minecraft Java Edition LAN protocol](https://minecraft.wiki/w/Java_Edition_protocol/Server_List_Ping)
- [Minecraft Java Edition multiplayer](https://minecraft.wiki/w/Multiplayer)
- [Apple Network framework: NWConnectionGroup](https://developer.apple.com/documentation/network/nwconnectiongroup)
- [Apple Network framework: NWMulticastGroup](https://developer.apple.com/documentation/network/nwmulticastgroup)

## Settings UI requirements (D-818)

- Keep Multiplayer as the last, always-visible Settings section.
- When disconnected, show an **Open to LAN** control and its hosting state.
  Opening Multiplayer starts discovery automatically; show an updated list of
  discovered villages with only the village name. Selecting one starts
  connecting without a separate acceptance dialog.
- When hosting, show the host state and the village names of connected clients;
  when connected as a client, show the host village and an explicit disconnect
  action. A client connects to one host at a time.
- Keep a small recognizable connected-state indicator between the village
  name and weather block in the main UI.
- Show actionable searching, empty, connecting, connected and failure states.
  A connection failure can be retried or dismissed. Detailed copy, layout,
  notification placement and exact indicator treatment remain open.

## Clarifications still needing a design decision

These points still need an explicit decision before implementation:

| Topic | Decision needed |
|---|---|
| Station/map implementation | D-820/D-830 fix the permanent station, host-rightmost ordering, station alignment and continuous two-track route. Multi-village roster and rail projection are implemented; existing maps and multi-Mac behavior still need validation. |
| Later join timing | D-835 aligns only the joining village by running its simulation forward to the host's current time. Coordination with the moving host clock is implemented; Walk/1×/pause state and LAN behavior remain unverified. |
| Disconnect behavior | D-828/D-829 define safe return for travel and hotel visits; D-831/D-833 reserve a disconnected village position with continuous tracks. D-834 defines the shared-sleep response to disconnect and save failure; implementation remains open. |
| Train travel details | D-828/D-830 decide immediate departure, bus-distance travel timing, in-train look-around with no exit while moving, intermediate-station pass-through and safe return after connection loss. D-837 permits normal Walk actions during visits. Implement and verify the multi-village flow. |
| Visited-village boundaries | D-836 permits travel to any other connected village. D-837 keeps outside-map UI focused on the player's own village. Decide how the UI indicates the current village and permissions. |

## Open design decisions

Resolve these in the designer decision log before implementation:

| Topic | Decision needed |
|---|---|
| Discovery privacy and membership | Local-network permission UX, session identity and protection against unintended connections. D-819 sets one host with multiple clients, no per-client approval and no app-level fixed client maximum at the transport stage. |
| LAN session lifecycle | Beacon expiry, host shutdown notification and broader network recovery. D-831 defines position retention and restoration for a reconnect during the same host session. |
| World authority and synchronization | D-837 permits all Walk actions in a visited village; D-838 assigns acquired items to the visitor, and D-840 decides competing purchases of the last market item. Decide remaining ownership and persistence for other cross-village actions, including other conflicts and failures when multiple players use the same object. D-829 already makes the hotel owner authoritative for bookings. |
| Stations and train travel | D-830/D-831 decide multi-village map/rail layout, station order and reconnect placement. Validate the safe station-migration candidate and implement/verify the route; D-828 defines safe return after connection loss. |
| Shared hotel sleep recovery | Verify D-834 disconnect and coordinated save-failure handling across reachable villages. Coordinate with [`hotel.md`](hotel.md). |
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
- LAN discovery and direct connection use the Minecraft Java-style
  advertise-and-connect pattern described above, implemented with macOS-
  supported Network framework APIs; the app is not Minecraft-protocol
  compatible.
- D-819 permits LAN discovery and the metadata-only transport handshake.
  D-828 permits village display snapshots and transient train/visitor
  presentation; snapshots do not mutate GameCore. D-829 makes the hotel owner
  authoritative for hotel bookings. D-837 permits other Walk actions, but
  their cross-village ownership and persistence remain to be decided.

## Required verification after design closure

- Verify opening/closing LAN hosting starts/stops discovery and that a second
  player sees the village name and can connect without a separate acceptance
  prompt.
- Verify the metadata-only handshake, host display of multiple client village
  names, client disconnect and host shutdown.
- Verify the permanent station on both maps and that the aligned horizontal
  rail appears only while the multiplayer session is active.
- Verify join notifications for two players and a later joining player.
- Verify 07:00 initial alignment and later host-time alignment run the ordinary
  simulation forward, including day rollover and scheduled tasks; pause and
  speed controls remain unavailable while connected.
- Travel in both directions; verify the destination snapshot is display-only,
  Walk actions are applied as decided, and the visitor can travel via station.
- Verify remote hotel bookings persist in the hotel owner's save, concurrent
  guests receive distinct rooms, the floor count follows connected players, and
  all players must be in booked beds before every village advances to 07:00.
- Verify normal Walk interactions and resident instructions are available in
  the visited village, while outside-map UI remains on the player's own village.
- Verify shared hotel sleep reaches 07:00 only under the decided all-player
  condition, including disconnect and save/reload cases.
- Verify a later-joining player gets the decided clock/Walk/speed state without
  corrupting existing players' saves or day numbers.
- Verify disconnect restores the decided local controls and safely resolves
  in-progress travel/visit/hotel states.

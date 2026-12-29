# LAN web frontend (local network)

Status: scope decided (D-908, D-909); implementation details partly open.

Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## Purpose

Provide a local-network web frontend alongside the preserved macOS app so the
game can be played from a browser on devices such as iPad/iPhone on the same
LAN. This is an access/runtime mode, not a replacement for the native macOS
app.

## Decisions (D-908, D-909)

- The existing macOS app remains preserved and leading on MacBooks.
- A web frontend may run on a Mac or Linux machine on the same local network.
- The Linux/server version is controlled through the web interface.
- Runtime is local-only: no internet, no cloud runtime, no cloud storage.
- Multiple devices may access the web interface on the LAN.
- Each device/user may play their own separate local game.
- Two devices may not open/control the same game at the same time.
- Language support is every language with a translation file available in the
  app bundle (D-909), not limited to Dutch/English.

## Confirmed scope (designer answers, 2026-12-29)

- **Separate spec**: this mode is tracked here, not inside
  [`multiplayer.md`](multiplayer.md) (D-764 is a different shared-village
  multiplayer concept).
- **Exclusive access**: when a game is opened, a second device may not open it
  at all (no read-only spectator mode).
- **Disconnect lock**: if the browser connection drops or the tab closes, the
  game lock is released only after a short timeout, so the same player can
  reconnect. Default timeout: **5 minutes** (designer allowed a provisional
  value; treat as adjustable technical setting until changed by decision).
- **Reconnect same session**: the same browser/device may automatically try to
  reconnect to its own open session after an accidental tab close/disconnect, so
  the player does not have to wait for the timeout.
- **Save persistence**: the game remains saved on the server. After the lock is
  released, the player can open that same saved game again. If the LAN server
  or host stops/crashes, the active game must be safely saved automatically (no
  progress loss), consistent with normal-quit/crash-recovery expectations.
- **No authentication**: no PIN/password/account requirement on the LAN web
  frontend. Any device on the local network may open any game that is not
  currently locked.
- **Mac app role**: the macOS app remains the primary native MacBook app and
  keeps working locally/standalone. It does not need a special "client of LAN
  server" mode. If a MacBook wants to use the Linux/server version, it can open
  the URL in Safari like any other device.
- **Feature scope**: the web frontend must provide the same playable
  functionality as the macOS app (create/load games, time/pause/speed,
  map/tables/interactions), even though the 3D rendering technology differs.
- **3D map**: the web map must also be 3D (a simple 2D-only first version is
  not the target). Visual pixel-identical parity with macOS/SceneKit is not
  required; same game information/elements/3D functionality are required, and a
  better-looking web presentation is acceptable.
- **No export/import**: no game export/import feature is required for this
  mode; saving on the server is sufficient.
- **Language**: the web frontend must support the same languages as the macOS
  app: every language with a translation file available (D-909), not limited
  to Dutch/English.
- **Settings**: the web frontend must show and allow editing of the same game
  settings as macOS (language, strictness/risk settings, sound, and other
  existing settings). Settings that are currently local (such as language and
  sound) are remembered per browser/device in web mode, not stored per game on
  the server.
- **Multiple games**: the LAN server manages multiple games/saves. Each game
  has its own saved state and lock status. The web frontend can create a new
  game, choose an existing game, rename an existing game, and delete an
  existing game, like the macOS app.
- **Locked-game visibility**: the games list must clearly show when a game is
  locked/busy and therefore cannot be opened.
- **Concurrent active games**: multiple different games may be actively played
  at the same time on the same LAN server by different devices, as long as no
  single game is opened by two devices at once.
- **Host platform**: the LAN web server may run on Mac or Linux (Mac allowed
  for testing/use as well).
- **Input**: the web frontend must fully support touch controls on iPad/iPhone
  (tap, swipe, zoom) as well as mouse/trackpad on desktop browsers.

## Obvious defaults / implied behavior (technical, unless designer overrides)

These points are implied by D-908 and existing project behavior; they are
listed to avoid ambiguity, not to invent new game rules.

- **Authoritative host**: the host runs the authoritative `GameCore` simulation
  and `Persistence` save for each hosted game. The browser is a client for
  input and rendering only.
- **One control session per game**: while a game is locked, the server rejects
  open/control requests for that same game from other browsers/devices. The
  game list may still show the game as locked/busy.
- **Lock owner identity (no auth)**: because there is no authentication, the
  server uses a browser-local session token/cookie/local storage value to
  recognize the same browser session for reconnect. This is a technical session
  identity, not a user account.
- **Reconnect before timeout**: if the same browser session returns before lock
  expiry, it may reclaim the lock automatically. After timeout expiry, the lock
  is released and any device may open the game (subject to no other lock).
- **Safe close**: leaving a game through the web UI saves the current state
  before releasing the lock. Unexpected disconnect keeps the lock until
  timeout; unexpected host/server stop/crash must still preserve the latest
  safely saved state.
- **Concurrent simulations**: different games are independent. Running one game
  does not pause or mutate another game. Each game keeps its own simulation
  clock/state/save.
- **Game management**: create/choose/rename/delete behavior mirrors macOS game
  management. Deleting a game requires explicit confirmation and removes only
  that game's local server-hosted data.
- **New game defaults**: starting a new game follows the same game rules and
  defaults as macOS. Web-local settings (language/sound etc.) remain per
  browser/device as decided above.
- **Settings parity**: all existing gameplay-relevant settings available in
  macOS must also be available in web mode. Browser/device-local settings are
  scoped to that browser/device, not shared by login (there is no login).
- **Local storage only**: saves and server-hosted game data stay on the host
  machine's local user-data location. They are never committed to git and never
  uploaded to cloud/internet services.
- **LAN-only exposure**: the server is intended for the local network. Default
  setup should not advertise or expose it as a public internet service.
- **No telemetry/accounts**: no analytics, tracking, third-party auth, or cloud
  account system.
- **Deployment/source access**: the Linux host has access to Git and OpenCode;
  getting the server version onto that machine can use the normal private-repo
  workflow (source stays in the same private project). Built/runtime save data
  still stays local and out of git.
- **Error handling**: failed save/load/lock actions must be shown clearly in
  the web UI; do not silently lose progress or pretend a save succeeded.

## Architecture constraints

- Reuse the existing separation: `GameCore` is pure Swift simulation/state,
  `Persistence` owns saves, and UI renders snapshots/state.
- The web frontend is an additional frontend, not a replacement for SwiftUI
  views or GameCore rules.
- The authoritative game state for a web-hosted game runs on the host machine
  (Mac or Linux on LAN); browser clients send input and render state.
- Game rules remain in `GameCore`; do not duplicate rules in the web client.
- LAN-only, opt-in. No internet matchmaking, no cloud services, no telemetry.
- If network payloads/snapshot transport formats are added or changed, update
  `roles/shared/data-contract.md` and bump `schemaVersion` per AGENTS.

## Confirmed implementation direction (2026-12-29)

- **Approved shape**: Swift host process on Mac/Linux runs `GameCore` +
  `Persistence` and exposes a local LAN API/WebSocket; browser web client is
  served as a separate frontend.
- **Repo layout**: keep `App/` unchanged; add `WebServer/` (Swift server/host)
  and `WebClient/` (browser UI/assets) in this same repo.
- **Dependencies**: web-side package dependencies are allowed when useful
  (NPM approved). macOS app remains no-Xcode / Command Line Tools.
- **Linux host**: has Git, OpenCode, Ollama and nginx available. Swift
  toolchain presence must be verified before building/running the Swift server.

## Open decisions / implementation details

- **Lock timeout value**: 5 minutes is a provisional default; confirm or change.
- **Lock implementation**: exact heartbeat/expiry/reclaim record; host restart
  behavior; whether expired locks are cleaned lazily or actively.
- **Session identity**: exact browser token/cookie/storage mechanism and
  rotation/expiry rules.
- **Server API/transport**: local HTTP/WebSocket endpoints, snapshot/event
  payloads, command protocol, and version compatibility.
- **Web 3D renderer**: technology choice and visual parity target for the 3D
  map (SceneKit is not reusable in browser).
- **Save location on Linux host**: exact directory/layout under the host's user
  data location; backup/recovery behavior for server-hosted games.
- **Start/stop UX**: server start should print/show a clear local LAN URL (for
  example `http://192.168.1.50:8700`) to type into iPad/browser; no automatic
  discovery required. Remaining detail: behavior when chosen port is
  unavailable.
- **Build/deploy shape**: how the Linux server binary/frontend assets are built
  and started; no Xcode requirement follows current project policy.
- **Linux-host dependencies**: the Linux server/web mode may use extra runtime
  or package dependencies on the Linux host when needed. This does not change
  the macOS app's no-Xcode / Command-Line-Tools-only build path.
- **Multi-game resource use**: whether there is a practical limit on concurrent
  active simulations on one host (technical limit, not a game rule).

## Not decided / not in scope

- No public internet hosting.
- No cloud sync or cloud saves.
- No shared control of the same game by multiple devices.
- No spectator/read-only access to a locked game.
- No export/import for server-hosted games.
- No D-764 shared-village multiplayer behavior; this spec is separate-play
  access over LAN.

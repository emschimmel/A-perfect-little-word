# LAN webfrontend - overdracht / handoff

Status: MVP in uitvoering (niet 3D-compleet). Laatste update: 2026-12-29.

## Doel

- Naast de macOS SwiftUI-app een lokale webfrontend op LAN (D-908).
- Eén Swift host/server (`WebServer/`) gebruikt `GameCore` + `Persistence`.
- Browser (`WebClient/`) toont snapshot en stuurt commando's.
- Geen cloud/internet, geen accounts. Alleen lokaal netwerk.
- 3D is **alleen** voor walk-modus/kaartbasis; overige UI is niet-3D.

## Wat werkt (code aanwezig)

- Server: `WebServer/` (SwiftPM, geen SwiftPM-deps behalve lokale packages).
- API: `/api/health`, `/api/status`, games list/create/open/snapshot/close/heartbeat/advance/settings/strictness/rename/delete/events, alias `/api/v1/...`.
- WebSocket: `/ws?gameID=...&sessionID=...` voor snapshot/heartbeat/advance/settings/strictness/events/close + periodieke snapshot-push.
- Lock: 1 actief spel tegelijk, same-session reclaim, timeout 5 min (provisioneel).
- Save: bij close/timeout/stop (SIGINT/SIGTERM) wordt sessie-state opgeslagen.
- WebClient: gamebeheer, difficulty bij nieuw spel, snapshot/advance/pauze/snelheid, events, taal/geluid per browser, strengheid per spel.
- Static serving: WebServer serveert `WebClient/dist` op dezelfde poort (SPA fallback).
- Gedeelde brondata: localizations uit `App/.../Localizable.strings` en config uit `Shared/.../game-config.yml` via export-script.
- Linux build script: `scripts/build-web-linux.sh`.

## Starten (Linux)

```sh
cd ~/A-perfect-little-word
git pull
./scripts/build-web-linux.sh --run
```

Standaard poort: `8700` (`APLW_WEB_PORT` om te overschrijven).
Open: `http://<LAN-IP>:8700/`

Handige env vars:
- `APLW_WEB_PORT` (default 8700)
- `APLW_GAMES_ROOT` (default GameStore root)
- `APLW_WEB_DIST` (default `./WebClient/dist`)

## Bekende issues / nog niet af

- Niet-3D web UI is nog niet “werkbaar/pariteit”: menu/tabs bestaan, maar UX/flows moeten op server in browser verder getest en gefixt worden.
- 3D kaart is alleen basis-scaffold (laatst); walk-modus 3D ontbreekt.
- Volledige macOS-pariteit ontbreekt (alle tabs/panelen/acties/settings/detailflows).
- Browser/LAN validatie op echte server is nog nodig.
- Geen tests toegevoegd voor nieuwe webfeature (pas na validatie door gebruiker).

## Waar kijken in code

- `WebServer/Sources/APerfectLittleWorldWebServer/main.swift` - routing, API, WS, static serving.
- `WebServer/Sources/APerfectLittleWorldWebServer/GameHost.swift` - locks/sessies/save/open/advance/settings.
- `WebServer/Sources/APerfectLittleWorldWebServer/WebSocket.swift` - WS handshake/frames.
- `WebClient/src/main.js` - UI state/API/WS/tabs.
- `WebClient/src/map3d.js` - 3D basis (alleen kaart/walk later).
- `WebClient/index.html` / `WebClient/src/style.css` - UI layout/menu.
- `scripts/build-web-linux.sh` - Linux build/run.
- `scripts/export-localizations-web.py` - export localizations/config naar WebClient.
- `roles/specs/lan-web-frontend.md` - spec (D-908/D-909/D-911).
- `roles/shared/v1-build-plan.md` - status.

## Snelle debug checklist

1. `./scripts/build-web-linux.sh --run` start zonder errors.
2. `curl http://127.0.0.1:8700/api/health` geeft JSON.
3. Browser opent `http://<LAN-IP>:8700/` (niet alleen JSON).
4. Nieuw spel met difficulty -> open -> advance/pause -> events -> close.
5. Tweede tab: zelfde spel openen geeft lock/conflict.
6. Browser console + server terminal log bij fouten.

## Git/werkwijze

- Niet committen/pushen tenzij gebruiker expliciet vraagt.
- Geen `.app` bouwen/launch zonder expliciete vraag.
- Geen tests toevoegen vóór feature-validatie door gebruiker.

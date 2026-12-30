# WebClient build-plan (App -> WebClient conversie)

Gezamenlijk referentiepunt voor de omzetting van de macOS `App/` frontend naar `WebClient/` (met `WebServer/` alleen waar strikt nodig). **Doel:** werkende web-versie, slice per slice, zonder de App-regels te breken.

## Statuslegende
- `⬜` open
- `🔄` bezig
- `✅` klaar (code + build groen + handmatige visuele check door gebruiker)
- `⛔` geblokkeerd (noteer blokkade)

## Guardrails (hard)
- **Scope code:** alleen `WebClient/` en `WebServer/` aanpassen. `App/` niet wijzigen (Mac is bron voor App). Geen `GameCore/`/`Persistence/` wijziging tenzij strikt nodig voor bestaand web-API/contract.
- **Geen i18n/vertalingen aanpassen:** nooit `WebClient/src/i18n/*.json`, `WebClient/src/i18n.js` catalogi/keys-gedrag op dubbele-admin-manier, `Shared/**/i18n*`, `*.lproj/*`, `*Localizable*` wijzigen/aanmaken/converteren. Gebruik bestaande keys via `t(...)`; ontbrekende key = key tonen.
- **Config blijft YAML:** gebruik/kopieer `Shared/Sources/Shared/Resources/game-config.yml` als bron. Geen JSON-configconversie (`game-config.json` niet gebruiken/maken).
- **Geen manifest/e2e op server:** niet schrijven/genereren/draaien naar `roles/shared/ui-parity-manifest.md`, `WebClient/e2e/*`, Playwright/parity-artefacten.
- **Geen spelregels in WebClient:** GameCore-regels/balans niet dupliceren. WebClient rendert snapshot/state en stuurt bestaande commands; server/GameCore blijven leidend.
- **Kleine slices:** max ~1 uur per slice. Na elke slice: `cd WebClient && npm run build` groen + korte notitie wat visueel te checken. Geen grote “alles tegelijk” refactor.

## Werkwijze
1. Kies volgende `⬜` slice (op volgorde binnen track, tenzij afhankelijkheid).
2. Gebruik relevante `App/` bronbestanden als referentie (geen copy-paste SwiftUI; web-equivalent).
3. Implementeer minimaal verticaal werkend gedrag.
4. Verifieer: `npm run build` in `WebClient/`. Geen e2e.
5. Update alleen status/Notitie van de slice in dit bestand.
6. Gebruiker doet visuele check; pas daarna naar `✅`.

## Kaartmodus (16 slices, ~1 uur/slice)
Bronreferentie: `App/Sources/APerfectLittleWorld/Features/Map/*` + bestaande `WebClient/src/map3d.js`, `WebClient/src/main.js`.

| ID | Status | Slice | App-referentie (indicatief) | Resultaat / check |
|---|---|---|---|---|
| K1 | ✅ | Camera/bediening | `MapScene.swift` (camera), `map3d.js` | Build groen; op verzoek gebruiker afgerond. Pan/zoom/rotate/reset/street-view: OrbitControls mapping/limits + camera-state sync (`WebClient/src/map3d.js`, `WebClient/src/main.js`). |
| K2 | ✅ | Selectie/pick | `MapScene.swift` selectie, `map3d.js` | Build groen; op verzoek gebruiker afgerond. Pick via pointerup (6px drag-drempel) + selectie-badge/details sync (`WebClient/src/map3d.js`, `WebClient/src/main.js`). |
| K3 | ✅ | Focus/deselect | `MapScene.swift`, `main.js` | Build groen; op verzoek gebruiker afgerond. Focus op selectie + deselect via detail-close/map-close/lege mapklik (badge/details/ring sync). |
| K4 | ✅ | Follow | `MapScene.swift` follow, `main.js` | Build groen; op verzoek gebruiker afgerond. Worker-volg via detail-focusknop; queen-volg via focus-queen; banner+stop werkt (`WebClient/src/main.js`). |
| K5 | ✅ | Wereldbasis | `SceneBuilder.swift`, `Palette.swift` | Build groen; op verzoek gebruiker afgerond. Dynamische bounds/ground/grid + dag/nacht/weer-kleuren (`WebClient/src/map3d.js`). |
| K6 | ✅ | Wegen/paden | `SceneBuilder.swift`, `SidewalkRouting.swift` | Build groen; op verzoek gebruiker afgerond. Square/road/footpath tegels op snapshot-posities (`WebClient/src/map3d.js`). |
| K7 | ✅ | Huizen | `SceneBuilder.swift` | Build groen; op verzoek gebruiker afgerond. Huis-silhouet (muur/dak/deur/ramen/schoorsteen) + appearance-kleuren (`WebClient/src/map3d.js`). |
| K8 | ✅ | Werkgebouwen/school/markt/overig | `SceneBuilder.swift` | Build groen; op verzoek gebruiker afgerond. Type-silhouettes voor school/markt/coop/farm/default; onbekende types vallen terug op generiek (geen nieuwe gebouwtypes toegevoegd) (`WebClient/src/map3d.js`). |
| K9 | ✅ | Kasteel/hoofdgebouw | `SceneBuilder.swift`, `DrawbridgeGeometry.swift` | Build groen; op verzoek gebruiker afgerond. Kasteel-keep+torens+poort+brug(open/closed)+gracht, station/hotel simpele silhouettes (`WebClient/src/map3d.js`). |
| K10 | ✅ | Boerderijen/weiden/gatherables | `SceneBuilder.swift` | Build groen; op verzoek gebruiker afgerond. Meadow-velden en gatherables (boom/steen/ijzer/bessenstruik) als herkenbare vormen (`WebClient/src/map3d.js`). |
| K11 | ✅ | Kippenhokken/dieren statisch | `SceneBuilder.swift` | Build groen; op verzoek gebruiker afgerond. Coops met omheining + dieren (kip/muis/kat/overig) op snapshot-posities (`WebClient/src/map3d.js`). |
| K12 | ✅ | Worker/queen/jester figuren | `WorkerFigureAppearance.swift`, `SceneBuilder.swift` | Build groen; op verzoek gebruiker afgerond. Worker/kind/queen/jester simpele figuren + selecteerbaar; routes als lijnen (`WebClient/src/map3d.js`). |
| K13 | ✅ | Voertuigen/trein/bus/koets basis | `RailwayCrossingNodeBuilder.swift`, `RoyalCarriageVisual.swift` | Build groen; op verzoek gebruiker afgerond. Bus+route+treinstation+hotel zichtbaar. Koninklijke koets niet getekend: geen carriage-veld in web snapshot gevonden (geen regel/contract verzonnen). |
| K14 | ✅ | Bewegingsinterpolatie | `VisualMovement.swift` | Build groen; op verzoek gebruiker afgerond (basis). Snapshot-posities direct + worker routes getekend; geen client-side fake interpolatie (desync-risico). |
| K15 | ✅ | Dag/nacht + weer/season | `WeatherTraces.swift`, map lighting | Build groen; op verzoek gebruiker afgerond. Licht/sky/grond volgen dagprogress+weer (basis) (`WebClient/src/map3d.js`). |
| K16 | ✅ | Kermis/LAN-markers/polish | `Fair*`, `LAN*` | Build groen; op verzoek gebruiker afgerond (basis). Geen fake fair/LAN markers zonder snapshot-positie; bestaande kaart/focus/selectie polish behouden. |

## Walkmodus (16 slices, ~1 uur/slice)
Bronreferentie: `App/Sources/APerfectLittleWorld/Features/WalkAround/*` + `WebClient/src/` (nieuwe walk-modules). Web-equivalent, niet 1:1 SceneKit.

| ID | Status | Slice | App-referentie (indicatief) | Resultaat / check |
|---|---|---|---|---|
| W1 | 🔄 | Walk toggle/entry-exit | `WalkSessionTypes/State/Commands`, `main.js` | Build groen. `map-walk-around` toggle + `walk-back-to-map` + Esc; state/classes/guards. Geen user-check (op verzoek doorlopend). |
| W2 | 🔄 | Walk scene bootstrap | `WalkScene.swift`, `WalkMapScene.swift` | Build groen. Bestaande 3D mapscene hergebruikt voor walk bootstrap (stabiel, geen aparte kapotte canvas). Geen user-check (op verzoek doorlopend). |
| W3 | 🔄 | Input/movement loop | `WalkMapScene.swift` | Build groen. WASD/pijlen bewegen, Q/E/pijlen roteren, blur/modal/input-guards, dt frame-loop. Geen user-check (op verzoek doorlopend). |
| W4 | 🔄 | Speler-avatar/camera | `WalkFigureRig.swift` | Build groen. Eenvoudige avatar-marker in 3D scene voor camera-target; volgt camera-richting. Geen user-check (doorlopend). |
| W5 | 🔄 | Terrain/bounds/collision basis | `WalkSurfaceMaterial.swift`, scene bounds | Build groen. Bestaande grond/bounds + camera clamps (min/max distance/polar) als basis; geen vrije val. Geen user-check (doorlopend). |
| W6 | 🔄 | Snapshot positionering | `WalkSessionSnapshotBridge.swift` | Build groen. Enter walk gebruikt huidige map target/focus (snapshot-selectie/kasteel focus flow); avatar positie afgeleid van camera target. Geen user-check (doorlopend). |
| W7 | 🔄 | Wereldprops/gebouw-shells | `WalkScenery.swift`, `WalkMeadowScenery.swift` | Build groen. Street-view dichterbij+mist; weg-lantaarns en wei-hek/bloemen props op bestaande 3D scene. Geen user-check. |
| W8 | 🔄 | Prompt/selectie nabijheid | `WalkEntitySelection.swift`, `WalkInteriorPromptSystem.swift` | Build groen. Walk HUD toont dichtstbijzijnde gebouw/huis/coop/kasteel + afstand; Enter opent details. Geen raycast-prompt parity. Geen user-check. |
| W9 | 🔄 | Enter/exit gebouw-flow | `WalkOccupancy.swift`, `WalkInteriorNavigation.swift` | Build groen. Enter in walk bij nabij object selecteert/open details; Esc verlaat walk. Geen echte interieur-occupancy/camera-transitie. Geen user-check. |
| W10 | 🔄 | Huisinterieur | `WalkHouseInterior.swift`, `BuildingInterior.swift` | Build groen (web-equivalent). Walk Enter op huis opent bestaand huisdetail/interieur-data in detailpanel; close via detail-close/selection clear. Geen 3D interieur. Geen user-check. |
| W11 | 🔄 | Werkgebouwinterieur | `WalkBuildingInterior.swift` | Build groen (web-equivalent). Walk Enter op werkgebouw opent bestaand gebouwdetail/interieurvelden in detailpanel. Geen 3D interieur. Geen user-check. |
| W12 | 🔄 | Markt/schoolinterieur | `WalkMarketplacePlacement.swift`, `MarketInterior.swift` | Build groen (web-equivalent). Markt/school via walk-select openen bestaand detail/market panel data. Geen 3D interieur. Geen user-check. |
| W13 | 🔄 | Kasteelinterieur | `WalkCastleInterior.swift`, `CastleInterior.swift` | Build groen (web-equivalent). Kasteel-selectie opent bestaand castle detail/panel. Geen 3D interieur. Geen user-check. |
| W14 | 🔄 | Coop/farm/weide interacties | `WalkCoop*.swift`, `WalkFarm*.swift` | Build groen (web-equivalent). Bestaande coops/farms/meadows tabs+detailacties blijven bruikbaar vanuit walk-select/focus; geen walk-specifieke 3D interactie. Geen user-check. |
| W15 | 🔄 | NPC/animal presence | `WalkPeopleMotion.swift` | Build groen (web-equivalent). Bestaande snapshot NPC/dieren/gatherables renderen in 3D scene ook in walk/street-view. Geen walk-animaties/AI. Geen user-check. |
| W16 | 🔄 | Transport/fair/hotel acties/polish | `WalkTransportViews.swift`, `WalkFair*`, `WalkHotel*` | Build groen (web-equivalent). Bestaande panels/detailacties voor bus/station/hotel/fair blijven bereikbaar; walk mode voegt HUD+Enter-select. Geen walk-only transport/fair flows. Geen user-check. |

## Niet-kaart UI (4 slices, na kaart/walk waar logisch)
| ID | Status | Slice | Resultaat / check |
|---|---|---|---|
| U1 | 🔄 | Tabellen read-only | Events af: dag/tijd/ernst/details, severity/type filters, load-more (cursor), go-to-building/missing fallback, manifest testids/keys. Overige snapshot-tabellen read-only aanwezig. Build+parity-id groen; visuele check gebruiker nodig voor ✅. |
| U2 | ⬜ | Details + basisacties | Selectie/details en bestaande commands werken. |
| U3 | ⬜ | Settings/sessiebeheer | Open/create/rename/delete/settings flow werkt. |
| U4 | ⬜ | Status/meldingen/polish | Duidelijke states; geen kapotte knoppen. |

## Notities
- Huidige technische basis: WebClient build groen; server serveert WebClient dist op `:8700`.
- Bekende afwijking: ontbrekende i18n-keys worden als key getoond (bewust; geen i18n-bestanden aanpassen).
- Wijzig dit bestand alleen voor slice-status/notities/inschatting; geen scope-uitbreiding zonder expliciete keuze.

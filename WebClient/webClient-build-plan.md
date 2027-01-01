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
| W1 | ✅ | Walk toggle/entry-exit | `WalkSessionTypes/State/Commands`, `main.js` | Code+build groen. Walk toggle/back-to-map/Esc, HUD/avatar/street-view, Enter selecteert nabij object; `tText`/`selectEntity`/coord-fix (`WebClient/src/main.js`, `map3d.js`). |
| W2 | ✅ | Walk scene bootstrap | `WalkScene.swift`, `WalkMapScene.swift` | Code+build groen. Bestaande 3D scene als walk-bootstrap; walk-entry activeert map-tab, street-view en avatar-render pad (`WebClient/src/main.js`, `map3d.js`). |
| W3 | ✅ | Input/movement loop | `WalkMapScene.swift` | Code+build groen. WASD/pijlen bewegen, Q/E roteren, Enter select, Esc exit, blur/modal/input guards, dt loop (`WebClient/src/main.js`). |
| W4 | ✅ | Speler-avatar/camera | `WalkFigureRig.swift` | Code+build groen. Avatar-marker in 3D scene volgt camera-target/richting; street-view camera (`WebClient/src/map3d.js`, `main.js`). |
| W5 | ✅ | Terrain/bounds/collision basis | `WalkSurfaceMaterial.swift`, scene bounds | Code+build groen. Ground/bounds + camera min/max/polar clamps; geen vrije val (map scene). |
| W6 | ✅ | Snapshot positionering | `WalkSessionSnapshotBridge.swift` | Code+build groen. Walk start op selectie/focus of kasteelpositie uit snapshot; target/avatar op world-coords. |
| W7 | ✅ | Wereldprops/gebouw-shells | `WalkScenery.swift`, `WalkMeadowScenery.swift` | Code+build groen. Bestaande 3D wereld + lantaarns/wei-hek/bloemen-props zichtbaar in walk/street-view (`WebClient/src/map3d.js`). |
| W8 | ✅ | Prompt/selectie nabijheid | `WalkEntitySelection.swift`, `WalkInteriorPromptSystem.swift` | Code+build groen. HUD toont dichtstbijzijnde entiteit + afstand; Enter selecteert/opent details (`WebClient/src/main.js`). |
| W9 | ✅ | Enter/exit gebouw-flow | `WalkOccupancy.swift`, `WalkInteriorNavigation.swift` | Code+build groen (web-equivalent). Enter bij nabij object opent detail/actie; Esc/“Terug naar kaart” verlaat walk. Geen 3D occupancy. |
| W10 | ✅ | Huisinterieur | `WalkHouseInterior.swift`, `BuildingInterior.swift` | Code+build groen (web-equivalent). Huisselectie toont huisdetails/inventaris/acties in detailpaneel. |
| W11 | ✅ | Werkgebouwinterieur | `WalkBuildingInterior.swift` | Code+build groen (web-equivalent). Werkgebouwselectie toont details/inventaris/productie/acties. |
| W12 | ✅ | Markt/schoolinterieur | `WalkMarketplacePlacement.swift`, `MarketInterior.swift` | Code+build groen (web-equivalent). Markt/school zichtbaar als gebouw en opent bestaande details. |
| W13 | ✅ | Kasteelinterieur | `WalkCastleInterior.swift`, `CastleInterior.swift` | Code+build groen (web-equivalent). Kasteel-selectie opent castle-detail/panel acties. |
| W14 | ✅ | Coop/farm/weide interacties | `WalkCoop*.swift`, `WalkFarm*.swift` | Code+build groen (web-equivalent). Coops/farms/meadows selecteerbaar; bestaande detailacties bruikbaar. |
| W15 | ✅ | NPC/animal presence | `WalkPeopleMotion.swift` | Code+build groen (web-equivalent). Workers/kinderen/koningin/nar/dieren renderen in walk scene uit snapshot. |
| W16 | ✅ | Transport/fair/hotel acties/polish | `WalkTransportViews.swift`, `WalkFair*`, `WalkHotel*` | Code+build groen (web-equivalent). Bus/station/hotel/fair selecteerbaar/openbaar via bestaande panelen; geen walk-only 3D flows. |

## Niet-kaart UI (4 slices, na kaart/walk waar logisch)
| ID | Status | Slice | Resultaat / check |
|---|---|---|---|
| U1 | 🔄 | Tabellen read-only | Alle tabs als Mac-kaarten (werkers, huizen, gebouwen, boerderijen/weides, kippenhokken, kasteel, kermis, gebeurtenissen) met App-keys; gebeurtenissen gevuld doordat WebServer engine-events nu opslaat. D-931–D-937: kermisstatus/producten, stemming en huishoudrisicoformules; handmatige visuele check open. |
| U2 | 🔄 | Details + basisacties | Inline hernoemen (dorp/koningin/bewoner/huis/gebouw/kat/paard/kippenhokdier), kat/kip/haan/kuiken/kippenhok toevoegen/verwijderen, huis- en algemeen risico, boerderijtype, uiterlijk, zoek koningin/nar, toon op kaart. Kaartbalk in Mac-volgorde met Straatbeeld (`map.control.streetView`). D-934–D-937: huisopslag/rugzak met servervalidatie, koninginsturing en strengheid, kaartknoppen voor krant en speurtochtstatus. Telefoongesprek en volledige speurtochtacties blijven Mac-only; entreeprijs wacht op D-927. Visuele check open. |
| U3 | 🔄 | Settings/sessiebeheer | Instellingen-sheet met Mac-zijbalk: opgeslagen spellen (verder/hernoem/verwijder/nieuw per moeilijkheid), algemeen (stijl/taal/geluid/speurtocht), spel (jacht/immigratie/strengheid/risico's), speler (Mac-only), meldingen (abonnement+ernst per type), multiplayer. Build groen; wacht op visuele check. |
| U4 | 🔄 | Status/meldingen/polish | Topbalk (dorp, seizoen/weer/temp, klok, pauze/snelheid, tandwiel), foutmeldingen, nieuwe-gebeurtenis-meldingen (subscripties+ernst), geen JS-fouten in headless rondgang langs alle tabs. Build groen; wacht op visuele check. |

## Notities
- Huidige technische basis: WebClient build groen; server serveert WebClient dist op `:8700`.
- Bekende afwijking: ontbrekende i18n-keys worden als key getoond (bewust; geen i18n-bestanden aanpassen).
- Wijzig dit bestand alleen voor slice-status/notities/inschatting; geen scope-uitbreiding zonder expliciete keuze.

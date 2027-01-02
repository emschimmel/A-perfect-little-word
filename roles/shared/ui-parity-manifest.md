# UI parity manifest (source of truth: macOS App/)

Status: expanded manifest generated from `App/` source scan (2026-12-29).
Owner: front-end parity / server web-sync.

## Purpose

Single spec for UI parity between the native macOS app (`App/`, source of truth)
and the LAN web frontend (`WebClient/` + `WebServer/`). This manifest describes
**user-visible UI/functionality parity**, not SwiftUI/SceneKit internals.

## Rules

- **Source of truth:** macOS `App/` behavior/presentation.
- **No new game rules:** this manifest does not invent simulation rules or balance.
  Game rules remain in GameCore/decision log/specs.
- **Parity target:** same playable functionality, controls, settings, and visible
  states where applicable (D-908). Visual pixel parity is not required.
- **Localization rule (required):** for every user-facing text label/button/field/state,
  record the i18n key in the `label/key` column when one exists (preferred: existing
  App/shared key). WebClient must use key-based localization (`i18n.t(key)`) and must
  not hardcode UI strings. If no key exists yet, add a key (do not add hardcoded text)
  and record it here. Use `n/a` only for non-text/icon-only controls.
- **Update rule (required):** when a Mac UI change is made in `App/`, update this
  manifest in the same change. When server web-sync updates web UI, update the
  `Web status` / notes for affected rows.
- **Web E2E rule:** web E2E tests should target manifest rows (use stable `id`
  and add `data-testid`/selectors in WebClient for `test_id`).

## Status values

- `done` = implemented in web and matches intended behavior
- `partial` = present but incomplete/different
- `missing` = not implemented in web
- `n/a` = Mac-only/internal visual detail with no web equivalent (must explain)

## Global shell / top bar

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| app.window.main | state | A Perfect Little World | `Application/APerfectLittleWorldApp.swift` (`ContentView`) | Main game window; loads selected game/snapshot | partial | `app-main` | Web has own shell/page. |
| topbar.clock | state | day/time/season/weather | `Application/APerfectLittleWorldApp.swift` (`VillageClock`) | Shows current day/time/season/weather context | partial | `topbar-clock` | |
| topbar.pause_resume | button | `Verder` / `Pauze` | `ContentView` | Toggle pause state; paused stops simulation | partial | `btn-pause` | Accessibility label uses localized pause/resume key. |
| topbar.speed.slider | slider | `Snelheid` | `ContentView` | Adjust simulation speed continuously/within allowed range | partial | `slider-speed` | |
| topbar.speed.preset | button | `1x/2x/...` | `ContentView` | Set speed preset | partial | `btn-speed-preset` | |
| topbar.settings | button | `settings.toolbar.label` | `ContentView` / `SettingsSheet` | Open settings sheet/dialog | partial | `btn-settings` | |
| topbar.multiplayer.indicator | state | `settings.multi.indicator` | `ContentView` | Shows multiplayer/LAN indicator when active | partial | `indicator-multiplayer` | Web mode shows localized LAN session-lock indicator (`settings.multi.indicator` / `web.multiplayerUnavailableShort`); no Mac multiplayer UI parity. |
| topbar.save_retry | button | `storage.retrySave` | `ContentView` | Retry save after save error | partial | `btn-save-retry` | Visible on save failure state. |
| topbar.notifications | state | event notifications | `Features/WorldViews/NotificationStack.swift` | Shows dismissible event notifications | partial | `notifications` | WebClient polls the stored event log and notifies new events for subscribed types with the effective severity; localized labels. |
| notifications.dismiss_event | button | `×` | `Features/WorldViews/NotificationStack.swift` | Dismiss single event notification | partial | `notification-dismiss` | WebClient renders dismiss button on real notification element with `data-testid` + localized `action.dismissNotice` aria-label (build+parity-id verified 2026-12-29). |
| notifications.dismiss_stack | button | `×` | `Features/WorldViews/NotificationStack.swift` | Dismiss notification stack | partial | `notification-dismiss-stack` | WebClient has dismiss-all button with `data-testid` + i18n aria-label (build verified 2026-12-29). |
| village.name.rename | field/action | editable village name | `ContentView` (`EditableTableName`) | Rename village when allowed | partial | `village-rename` | Uses `controller.renameVillage`. |
| notice.dismiss | button | `action.dismissNotice` | `ContentView` | Dismiss bridge/notice message | partial | `btn-dismiss-notice` | |
| notice.close | button | `action.close` | `ContentView` | Close multiplayer/issue dialog | partial | `btn-close-notice` | |
| confirm.cancel | button | `action.cancel` | `ContentView` confirmation dialog | Cancel destructive/confirm action | partial | `btn-confirm-cancel` | |
| confirm.action | button | dynamic action title | `ContentView` confirmation dialog | Confirm requested action (may be destructive) | partial | `btn-confirm-action` | |

## Game selection / lifecycle

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| game.new.menu | menu | `games.new.menu` | `ContentView` | Open new-game menu | partial | `game-new-menu` | |
| game.new.difficulty | picker | `difficulty.<id>` | `GameSelection` | Choose difficulty alongside the editable suggested name in the new-game popup; start or cancel | partial | `game-new-difficulty` | |
| game.select | action | select existing game | `Application/GameSelection.swift` / `ContentView` | Open selected game | partial | `game-select` | |
| game.rename | action | rename game | `GameSelection` / game management UI | Rename existing local game | partial | `game-rename` | D-908 requires web parity. |
| game.delete | action | delete game | `GameSelection` / game management UI | Delete existing local game with confirmation | partial | `game-delete` | Must confirm and only remove selected game. |
| game.continue | button | `games.action.continue` / `games.action.viewVillage` | `Application/GameSelection.swift` | Continue active game or view finished village | partial | `game-continue` | Label depends on game-over state. |
| game.recover | button | `games.action.recover` | `Application/GameSelection.swift` | Recover interrupted/crashed game save | partial | `game-recover` | Visible when recovery is available. |
| game.locked | state | locked/busy | web/server lock model (D-908) | Locked game cannot be opened by second device | partial | `game-lock-state` | Web required; show clearly in list. |
| game.active.independent | state | independent active game sessions | server/web runtime | Multiple different games may run independently on same LAN host | partial | `game-active-independent` | Server behavior; no shared control. |

## Map controls / overlays

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| map.canvas | state | 3D village map | `Features/Map/MapScene.swift`, `SceneBuilder.swift` | Renders current world snapshot on 3D map | partial | `map-canvas` | Web uses browser 3D renderer. |
| map.building.snow | state | n/a | `Features/Map/SceneBuilder.swift` | Show snow on configured building roofs at their current height | partial | `map-building-snow` | Mac presentation awaits interactive validation. |
| map.castle.crocodiles | state | decorative moat crocodiles | `Features/Map/SceneBuilder.swift`, `VisualMovement.swift` | Animate crocodiles within the castle moat | missing | `map-castle-crocodiles` | Mac presentation awaits interactive validation; no swimming hazard is implied. |
| map.zoom | slider | `map.mapZoom` | `ContentView` | Zoom map in/out | partial | `map-zoom` | |
| map.street_view | toggle | `map.control.streetView` | `ContentView` | Toggle low-angle/street view mode | partial | `map-street-view` | Mac label was hardcoded; now `map.control.streetView` in all locales. Web toggle button in Mac order with `map.hint.lowAngle` tooltip and `map.hint.panZoom`/`map.hint.rotatePan` hint line; reset also leaves street view. Camera feel awaits interactive review. |
| map.walk_around.enter | button | `map.walkAround` | `ContentView` | Enter walk-around mode | partial | `map-walk-around` | |
| map.rotate.left | button | `map.rotate.left` | `ContentView` (`mapButton`) | Rotate map left | partial | `map-rotate-left` | Web step is 1/10 turn, as on the Mac. |
| map.rotate.right | button | `map.rotate.right` | `ContentView` (`mapButton`) | Rotate map right | partial | `map-rotate-right` | Web step is 1/10 turn, as on the Mac. |
| map.reset | button | `map.reset` | `ContentView` (`mapButton`) | Reset map orientation/view | partial | `map-reset` | |
| map.close_popup | button | `map.close` / `action.close` | `ContentView` | Close map popup/meadow picker overlay | partial | `detail-close` | Meadow overview uses the standard red close button; visual verification remains open. The extra web toolbar close button (not on the Mac) was removed; the detail panel close remains. |
| map.select.entity | action | select house/building/person/animal | `MapScene` / `ContentView` | Select map entity and open details/focus | partial | `map-select-entity` | |
| map.focus.entity | action | focus/go-to | `VillageTables` / detail controls | Focus map/camera on selected entity | partial | `map-focus-entity` | |
| map.follow.worker.stop | button | `action.stop` | `ContentView` | Stop following worker on map | partial | `map-follow-worker-stop` | Visible only while following worker. |
| map.follow.queen.stop | button | `action.stop` | `ContentView` | Stop following queen on map | partial | `map-follow-queen-stop` | Visible only while following queen. |
| map.telephone_picker | picker/menu | telephone resident picker | `ContentView` (`telephoneResidentPicker`) | Pick resident for telephone interaction | partial | `map-telephone-picker` | Mac telephone booths are 120% of the Walk visitor's height. |
| map.meadow.menu | menu/state | meadow horse menu | `ContentView` (`MeadowHorseMenuCard`) | Open a compact meadow/horse interaction menu | partial | `map-meadow-menu` | Mac popup size awaits interactive validation. |
| map.meadow.pet | button | `walk.meadow.pet` | `ContentView` / `MeadowHorseMenuCard` | Pet horse | partial | `map-meadow-pet` | |
| map.meadow.brush | button | `walk.meadow.brush` | `ContentView` / `MeadowHorseMenuCard` | Brush horse | partial | `map-meadow-brush` | |
| map.meadow.ride | button | `walk.meadow.ride` | `ContentView` / `MeadowHorseMenuCard` | Ride horse | partial | `map-meadow-ride` | |
| map.meadow.dismount | button | `walk.meadow.dismount` | `ContentView` | Dismount horse beside it where there is room | partial | `map-meadow-dismount` | A waiting horse attempts a safe return after 15 seconds; hitching posts are half the Walk visitor's height and are placed in front of houses, clear of the doorway. Mac behavior awaits interactive verification. |
| map.meadow.send_home | button | `horse.sendHome` | `ContentView` / `MeadowHorseMenuCard` | Send a waiting horse to its meadow immediately | missing | `map-meadow-send-home` | Disabled when the horse is already home; Mac behavior awaits interactive validation. |
| map.meadow.horse.rename | field/action | editable horse name | `ContentView` / `MeadowHorseMenuCard` (`EditableTableName`) | Rename meadow horse | partial | `meadow-horse-rename` | Web meadow cards show 🐎 and editable horse names; visual check pending. |

## Main tabs / tables (VillageTables)

Source: `Features/WorldViews/VillageTables.swift`.

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| tab.map | tab | `table.title.map` | `VillageTables.swift` | Show map tab | partial | `tab-map` | |
| tab.workers | tab | `table.title.workers` | `VillageTables.swift` | Show workers/residents table | partial | `tab-workers` | |
| tab.houses | tab | `table.title.houses` | `VillageTables.swift` | Show houses table | partial | `tab-houses` | |
| tab.buildings | tab | `table.title.buildings` | `VillageTables.swift` | Show buildings table | partial | `tab-buildings` | |
| tab.farms | tab | `table.title.farms` | `VillageTables.swift` | Show separate farms and horse meadow sections | partial | `tab-farms` | Both sections have localized empty states. |
| tab.coops | tab | `table.title.coops` | `VillageTables.swift` | Show chicken coops/animals | partial | `tab-coops` | |
| tab.castle | tab | `table.title.castle` | `VillageTables.swift` | Show castle/main building info | partial | `tab-castle` | |
| tab.fair | tab | `table.title.fair` | `VillageTables.swift` / `FairTab.swift` | Show fair info/actions | partial | `tab-fair` | Web cards and available edits implemented; interactive comparison remains open. |
| tab.events | tab | `table.title.events` | `VillageTables.swift` | Show event history | partial | `tab-events` | |

## Workers / residents

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| workers.mood | state | `ui.mood.*` | `VillageTables.swift` | Show living residents’ mood | partial | `workers-open-detail` | Neutral mood is displayed; visual check pending. |
| workers.mobile_phone | button | `worker.action.phone` | `VillageTables.swift` | Start a mobile conversation | missing | `workers-mobile-phone` | Mac icon: green phone handset. Web: no conversation API yet. |
| workers.hide_deceased | toggle | `Verberg overleden personen` | `VillageTables.swift` | Hide/show deceased residents | partial | `workers-hide-deceased` | |
| workers.sort.workplace | button | `worker.sort.workplaceType` | `VillageTables.swift` | Sort by workplace/type | partial | `workers-sort-workplace` | |
| workers.sort.home | button | `worker.sort.homeName` | `VillageTables.swift` | Sort by home | partial | `workers-sort-home` | |
| workers.rename | field/action | editable name | `VillageTables.swift` (`EditableTableName`) | Rename worker when allowed | partial | `workers-rename` | Disabled for dead/not allowed. |
| workers.skills.expand | button | `resident.skills.more/fewer` | `VillageTables.swift` | Expand/collapse long skills list | partial | `workers-skills-expand` | |
| workers.construction_target | state | `resident.card.activity`, `resident.workplace.label` | `VillageTables.swift` | Show the snapshot construction target name beside the building activity, or unavailable if unknown | missing | `workers-construction-target` | Includes named new construction and house upgrades when provided by the snapshot. |
| workers.crafting_product | state | `resident.card.activity`, `walk.crafting.item` | `VillageTables.swift` | Show the snapshot craft product beside an active craft activity, or unavailable if unknown | missing | `workers-crafting-product` | Product names use the existing item translations; do not infer a product from production totals. |
| workers.row.open_detail | action | row select | `VillageTables.swift` / `EntityDetails.swift` | Open worker detail panel | partial | `workers-open-detail` | |
| workers.general_risk | slider | `village.risk.general` | `VillageTables.swift` (`RiskSlider`) | Adjust general village risk when allowed | partial | `risk-general` | |
| worker.detail.follow | button | `Volg op kaart` | `EntityDetails.swift` | Follow worker on map | partial | `worker-follow` | Disabled when dead/no position. |
| worker.detail.floor | picker | `detail.floor.label` | `EntityDetails.swift` | Select floor/context in detail view | partial | `worker-detail-floor` | |

## Houses / buildings / farms / coops / castle

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| house.rename | field/action | editable house name | `VillageTables.swift` | Rename house when allowed | partial | `house-rename` | Mac editor matches building-name width; the open button remains at the right. |
| house.resident.rename | field/action | editable resident name | `VillageTables.swift` | Rename a living resident from their house | partial | `—` | Uses the same worker rename action; unknown and deceased residents are not editable. |
| house.risk | slider | `house.card.riskSetting` | `VillageTables.swift` | Adjust house risk when allowed | partial | `house-risk` | |
| house.formula | state | `risk.formula.line` | `VillageTables.swift` | Show household risk formula | partial | `risk-formula-line` | Per-house D-944 distribution includes D-946 mood transfer; plan integration remains open. |
| house.storage | button | `walk.storage.chest`, `walk.storage.fridge` | `VillageTables.swift`, `WalkHouseStorageView.swift` | Transfer house stock and backpack | partial | `house-storage` | Single popup (App embedded sheet). Chest/fridge buttons sit in the footer row next to add-cat, with clear chest/fridge icons. |
| house.add_cat | button/action | add cat | `VillageTables.swift` (`AddCatButton`) | Add cat to house when allowed | partial | `house-add-cat` | Black-cat icon; same row as chest/fridge. |
| building.rename | field/action | editable building name | `VillageTables.swift` | Rename building/farm when allowed | partial | `building-rename` | |
| farm.type | picker/action | farm type | `VillageTables.swift` (`FarmTypePicker`), `EntityDetails.swift` | Change/select farm type where allowed | partial | `farm-type` | |
| meadow.overview | state | `meadow.list.title` | `VillageTables.swift` | Show horse meadows separately from farms | partial | `meadow-overview` | Mac meadow-name editors match building-name width; horse names keep their width when renamed. Web uses its standard inline rename editor. Visual check pending. |
| meadow.favorite | button | `horse.fav.set`, `horse.fav.clear` | `VillageTables.swift` | Toggle one favourite horse per local game | missing | `meadow-favorite` | Mac stores the selection as a per-game local preference. |
| farm.view | picker | `Weergave` | `EntityDetails.swift` | Switch farm/barn view | partial | `farm-view` | |
| building.appearance.layout | picker/menu | `Indeling` | `EntityDetails.swift` | Change house layout/appearance | partial | `building-layout` | |
| building.appearance.style | picker/menu | `Huisstijl` | `EntityDetails.swift` | Change house style | partial | `building-style` | |
| building.appearance.wall_color | color picker | wall color | `EntityDetails.swift` | Change wall color | partial | `building-wall-color` | |
| building.appearance.roof_color | color picker | roof color | `EntityDetails.swift` | Change roof color | partial | `building-roof-color` | |
| coop.new | button | `action.addCoop` | `VillageTables.swift` | Create new chicken coop when available | partial | `coop-new` | |
| coop.rename | field/action | editable coop name | `VillageTables.swift` | Rename coop | partial | `coop-rename` | |
| coop.add_rooster | button | `action.addRooster` | `VillageTables.swift` | Add rooster | partial | `coop-add-rooster` | Rooster icon ♂. |
| coop.add_hen | button | `action.addHen` | `VillageTables.swift` | Add hen | partial | `coop-add-hen` | Hen icon ♀. |
| coop.add_mother | button/action | `coop.add.mother` | `VillageTables.swift` | Assign/add mother relation | partial | `coop-add-mother` | |
| coop.add_chick | menu/button | `coop.kind.chick` / `web.coop.addAnimal` | `VillageTables.swift` | Add chick (choose mother) | partial | `coop-add-chick` | Chick icon; compact (narrow) menu/select. |
| coop.delete | button | `action.removeCoop` / `web.coop.confirmCoop` | `VillageTables.swift` | Delete coop when allowed | partial | `coop-delete` | Destructive. |
| animal.rename | field/action | editable animal name | `VillageTables.swift` | Rename animal when allowed | partial | `animal-rename` | |
| castle.strictness | slider | `settings.strictness.label` | `VillageTables.swift` | Change the same strictness as settings | partial | `castle-strictness` | Compact row (label · small slider · level: info) inside the queen-focus block. |
| castle.focus | action | `queen.focus.title` | `VillageTables.swift` | Choose queen focus | partial | `castle-focus` | Saved choice has no gameplay effect (D-936); visual check pending. |
| castle.risk_formula | state | `risk.formula.title` | `VillageTables.swift` | Show formula per household | partial | `risk-formula-table` | Per-house D-944 percentages and bars include D-946 mood transfer; plan integration remains open. |
| workers.workplace_label | state | `resident.workplace.label` / `resident.school.label` | `VillageTables.swift`, `DetailPresentation.swift` | Pupils show "Studeert in"; teachers "Werkt in" | done | `—` | Pupil = in `school.pupilIDs`, or child with school workplace and not a teacher. |
| castle.rename | field/action | castle name | `VillageTables.swift` | Rename castle/main building | partial | `castle-rename` | Mac editor matches building-name width; the open button remains at the right. |
| castle.go_to_queen | button | go to queen | `VillageTables.swift` | Focus/open queen details | partial | `castle-go-queen` | |
| castle.go_to_jester | button | go to jester | `VillageTables.swift` | Focus/open jester details | partial | `castle-go-jester` | |
| castle.rename_queen | field/action | editable queen name | `VillageTables.swift` | Rename queen when allowed | partial | `queen-rename` | |
| castle.rename_castle | field/action | editable castle name | `VillageTables.swift` | Rename castle/main building when allowed | partial | `castle-rename-main` | Mac editor matches building-name width; the open button remains at the right. |
| cat.rename | field/action | editable cat name | `VillageTables.swift` (`CatEditor` / `EditableTableName`) | Rename cat when allowed | partial | `cat-rename` | |
| coop.animal.rename | field/action | editable coop animal name | `VillageTables.swift` (`CoopAnimalEditor`) | Rename chicken/rooster/hen/chick when allowed | partial | `coop-animal-rename` | |
| fair.attraction.rename | field/action | editable fair attraction name and localized attraction type | `FairTab.swift` (`EditableTableName`), `FairSiteScenery.swift` | Rename fair attraction when allowed | partial | `fair-attraction-rename` | Web and Mac show the type separately from the editable name. Enter saves; X, Escape or an outside click cancels. Mac plaques and both layouts await visual verification. |
| fair.countdown | state | `fair.residents.tooFew` | `FairTab.swift` | Show next edition and eligibility | partial | `fair-wallet` | Uses v95 countdown and resident counts; visual check pending. |
| fair.stall.product | picker | `fair.stall.product` | `FairTab.swift`, `FairFoodStallScenery.swift` | Set a product for each visible stall | partial | `fair-stall-product` | Second stall appears only when open. App and web map scenery display the chosen product; visual verification remains open. |
| fair.stall.rename | field/action | editable fair stall name | `FairTab.swift` (`EditableTableName`) | Rename each visible food stall | partial | `fair-stall-rename` | Second stall appears only when open; visual verification remains open. |
| fair.search_name | field | `fair.searchName` key context | `FairTab.swift` | Edit/search name input for fair | partial | `fair-search-name` | |
| fair.cancel | button | cancel | `FairTab.swift` | Cancel fair edit/action | partial | `fair-cancel` | Web inline price and name editors support X, Escape and outside-click cancellation. |

## Events

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| events.filter.severity | picker | `Severity filter` | `VillageTables.swift` | Filter events by severity | partial | `events-filter-severity` | |
| events.filter.type | picker | `Event type` | `VillageTables.swift` | Filter events by type | partial | `events-filter-type` | WebClient options/list labels now rendered via existing `event.kind.*` locale keys (engine-type mapping in WebClient); real select has `data-testid` (build+parity-id verified 2026-12-30). |
| events.load_more | button | `Load more` | `VillageTables.swift` | Load more event rows | partial | `events-load-more` | WebServer now stores engine events after every advance/command in the App's `GameEventView` format, so web history and App saves share one event log. |
| events.goto_building | button | `Ga naar gebouw` | `VillageTables.swift` | Navigate from event to related building/house | partial | `events-goto-building` | |
| events.table.day | column | `events.table.day` | `VillageTables.swift` | Event day column | partial | `events-col-day` | |
| events.table.time | column | `Tijd` | `VillageTables.swift` | Event time column | partial | `events-col-time` | |
| events.table.severity | column | `events.table.severity` | `VillageTables.swift` | Event severity column | partial | `events-col-severity` | |
| events.table.details | column | `events.table.details` | `VillageTables.swift` | Event details column | partial | `events-col-details` | |

## Settings (SettingsSheet)

Source: `Application/APerfectLittleWorldApp.swift` (`SettingsSheet`).

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| settings.title | state | `settings.sheet.title` | `SettingsSheet` | Settings title shown | partial | `settings-title` | Web settings use the Mac sidebar sections (saved games, general, game, player, notifications, multiplayer); player profile editing stays Mac-only (`web.macOnly`). |
| settings.close | button | close button | `SettingsSheet` (`PopupCloseButton`) | Close settings | partial | `settings-close` | |
| settings.style | picker | `Beeldstijl` | `SettingsSheet` | Change visual style | partial | `settings-style` | |
| settings.language | picker | `Taal` | `SettingsSheet` | Change UI language | partial | `settings-language` | Web local per browser/device. |
| settings.sound | toggle | `Geluidseffecten` | `SettingsSheet` | Enable/disable sounds | partial | `settings-sound` | Web local per browser/device. |
| settings.hunt_animals | toggle | `hunt.setting.title` | `SettingsSheet` | Enable/disable animal hunting setting | partial | `settings-hunt-animals` | |
| settings.immigration | toggle | `Immigration` | `SettingsSheet` | Enable/disable immigration | partial | `settings-immigration` | |
| settings.strictness | slider | `settings.strictness.label` | `SettingsSheet` / `QueenStrictnessSlider` | Adjust queen strictness | partial | `settings-strictness` | Castle slider uses the same server setting; visual check pending. |
| settings.risk.general | slider | `settings.risk.general` | `SettingsSheet` | Adjust general risk | partial | `settings-risk-general` | |
| settings.risk.household | slider | `settings.risk.household` | `SettingsSheet` | Adjust per-household risk | partial | `settings-risk-household` | |
| settings.multiplayer.open | toggle | `settings.multi.open` | `SettingsSheet` | Open/close multiplayer/LAN setting | partial | `settings-multiplayer-open` | Only where applicable by mode. |
| settings.multiplayer.search | button | `settings.multi.searching` / `action.stop` | `SettingsSheet` | Explicitly start or stop local-network discovery | missing | `settings-multiplayer-search` | Mac two-laptop verification remains open. |
| settings.multiplayer.status | state | hosting/connected status | `SettingsSheet` | Show multiplayer host/client status | partial | `settings-multiplayer-status` | |
| settings.multiplayer.disconnect | button | `settings.multi.disconnect` | `SettingsSheet` | Disconnect/stop multiplayer | partial | `settings-multiplayer-disconnect` | |
| settings.multiplayer.retry | button | `settings.multi.retry` | `SettingsSheet` | Retry multiplayer connection | partial | `settings-multiplayer-retry` | |
| settings.multiplayer.close | button | `action.close` | `SettingsSheet` | Close multiplayer dialog | partial | `settings-multiplayer-close` | |
| settings.multiplayer.cancel | button | `action.cancel` | `SettingsSheet` | Cancel multiplayer action | partial | `settings-multiplayer-cancel` | |
| settings.local_dialogue.enabled | toggle | `Slimme praatjes (AI)` | `Application/LocalDialogueSettingsView.swift` | Enable/disable local AI dialogue | partial | `settings-local-dialogue-enabled` | |
| settings.local_dialogue.choose_model | button | `Kies AI-bestand` | `Application/LocalDialogueSettingsView.swift` | Choose local AI model file | partial | `settings-local-dialogue-model` | |
| settings.local_dialogue.choose_program | button | `Kies AI-programma` | `Application/LocalDialogueSettingsView.swift` | Choose local AI program | partial | `settings-local-dialogue-program` | |
| settings.local_dialogue.disable | button | `Zet slimme praatjes uit` | `Application/LocalDialogueSettingsView.swift` | Turn off local AI dialogue | partial | `settings-local-dialogue-disable` | |
| settings.event_subscription | toggle | `EventPresentation.key(kind)` | `SettingsSheet` | Subscribe/unsubscribe per event type | partial | `settings-event-subscription` | One row per event type. |
| settings.event_severity | picker | `settings.event.severity` | `SettingsSheet` | Override severity per event type | partial | `settings-event-severity` | |

## Details / entity panels

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| detail.close | button | popup close | `EntityDetails.swift` (`PopupCloseButton`) | Close detail panel | partial | `detail-close` | |
| detail.entity | state | entity details panel | `Features/WorldViews/EntityDetails.swift` | Shows selected resident/house/building/farm/coop/castle details | partial | `detail-entity` | Web uses localized activity and child-only age, and shows household capacity, duration, hunger, production and risk; school staff, pupils and playground; workplace and coop levels and upgrades; market status, prices and stalls. Linked residents can be followed and existing actions reused, including house storage. Coop uses the coop tab's controls. App 3D interiors and full detail parity remain missing. |
| detail.mood | state | mood presentation | `Features/WorldViews/PersonMoodPresentation.swift` | Shows mood/status indicators | partial | `detail-mood` | |
| detail.risk_slider | slider | risk slider | `Features/WorldViews/RiskSlider.swift` | Adjust risk where permitted | partial | `detail-risk-slider` | |
| detail.farm | state | farm details | `Features/WorldViews/FarmPresentation.swift` | Farm-specific details/visuals | partial | `detail-farm` | Web shows snapshot food stock, production, care and idle days, plus the existing farm-type action; farm/barn 3D views are missing. |
| detail.fair | state | fair details | `Features/WorldViews/FairTab.swift` | Fair-specific details/actions | partial | `detail-fair` | Mac and web show the wallet label left, balance centred and countdown right; souvenir and visitor cards are side by side or stacked when narrow. Park visitors have a people icon and admission has a money icon. Souvenir prices have a separate heading followed by current/last fair and all-time sales columns; visitor rows are indented. Attraction cards show type, visits and edition counts. Planned stalls and saved names appear before the first edition; known attendants or replacements are shown, old staffing stays unknown. Unavailable historical sales and incomplete food-stall totals stay unknown. Park-visitor counts are zero before the first fair and otherwise unavailable; stall portions are not revenue. The admission price is not yet editable (D-927). Failed price saves report the error. Both layouts await interactive review. |
| walk.fair.access | state | n/a | `Features/Map/MapScene.swift` | Close fair access and safely remove the visitor when admission is revoked | missing | `walk-fair-access` | Emergency repositioning excludes the known track corridor with a collision margin, including after a disconnect. Mac presentation awaits interactive validation. |
| walk.fair.approach | state | n/a | `Features/Map/FairSiteScenery.swift` / `SceneBuilder.swift` | Keep scenery away from the fair gate approach | missing | `walk-fair-approach` | Two rows of cells before the gate are reserved from decorative placements while the site is present; this does not establish a complete access route or railway safety. |
| walk.fair.coaster_boarding | state | n/a | `Features/Map/FairRideNodeBuilder.swift` | Show a clickable coaster boarding frame within reach of the boarding strip | missing | `walk-fair-coaster-boarding` | The car and rails are beyond the 1.2 reach from most of the strip; the frame posts are within it. Boarding position and reach checks are unchanged; Mac presentation awaits interactive validation. |
| walk.fair.ride_notice | state | `fair.ride.unavailable`, `fair.ride.finishError` | `Application/APerfectLittleWorldApp.swift` | Distinguish unavailable rides and failed ride completion from unavailable entry | missing | `walk-fair-ride-notice` | Mac presentation awaits interactive validation. |
| walk.fair.stall_staff | state | fair food-stall staffing | `Features/Map/MapScene.swift` | Show the assigned resident behind an open, staffed food stall | missing | `walk-fair-stall-staff` | Mac presentation awaits interactive validation. |

## Walk around / interiors / interactions (functional parity)

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| walk.enter | action | enter walk mode | `WalkMode.swift` / `ContentView` | Enter walk-around mode | partial | `walk-enter` | |
| walk.back_to_map | button | `walk.control.backToMap` | `WalkMode.swift` | Return to map | partial | `walk-back-to-map` | |
| walk.go_outside | button | `walk.control.goOutside` | `WalkMode.swift` | Leave interior to outside | partial | `walk-go-outside` | On Mac, walking through the market gate or hotel entrance also exits; interactive validation is still required. |
| walk.toggle_perspective | button | first/third person | `WalkMode.swift` | Toggle walk camera perspective | partial | `walk-toggle-perspective` | |
| walk.jump | button | `walk.control.jump` | `WalkMode.swift` | Jump action | partial | `walk-jump` | |
| walk.whistle | button | `horse.whistle` | `WalkMode.swift` | Call the favourite horse to follow outdoors | missing | `walk-whistle` | The Mac action uses a public-domain whistle design (filled only with a favourite), is unavailable indoors and only calls a horse from the local village; visual validation remains open. |
| walk.zoom | slider | zoom | `WalkMode.swift` | Adjust walk camera zoom | partial | `walk-zoom` | |
| walk.bus.choose | state | `walk.bus.choose` | `WalkBusRoute.swift` | Choose a destination by its stop on the route map | partial | `walk-bus-choose` | The stop popup no longer offers a bus interior action. |
| walk.bus.map.icons | state | n/a | `WalkBusRoute.swift` | Show recognizable building-type icons and snapshot names on the route map | missing | `walk-bus-map-icons` | Mac presentation awaits interactive validation. |
| walk.bus.map.roads | state | n/a | `WalkBusRoute.swift` | Show snapshot roads in light gray under the bus route | missing | `walk-bus-map-roads` | Mac presentation awaits interactive validation. |
| walk.bus.map.pan | gesture | n/a | `WalkBusRoute.swift` | Zoom and drag the map without changing the route or stop choice | missing | `walk-bus-map-pan` | Mac opens at 0.25 zoom; slider and trackpad zoom await interactive validation. |
| walk.bus.timetable | state | existing clock and stop labels | `WalkBusRoute.swift` | Show the selected bus's expected stops and times beside the map, starting at the selected stop | missing | `walk-bus-timetable` | Mac and LAN presentation await validation; forecasts can change. |
| walk.bus.close | button | popup close | `WalkBusRoute.swift` | Close bus UI | partial | `walk-bus-close` | |
| walk.bus.passenger.souvenir | state | n/a | `WalkBusRideScene.swift` | Show a passenger's current souvenir | missing | `walk-bus-passenger-souvenir` | Refresh when the snapshot changes; Mac presentation awaits interactive validation. |
| map.bus.passenger.souvenir | state | n/a | `SceneBuilder.swift` | Show a bus passenger's current souvenir on the map | missing | `map-bus-passenger-souvenir` | Refresh when the snapshot changes; Mac presentation awaits interactive validation. |
| walk.interior.resident.souvenir | state | n/a | `BuildingInterior.swift` / `WorkplaceInterior.swift` / `MarketInterior.swift` | Show a resident's current souvenir indoors | missing | `walk-interior-resident-souvenir` | Refresh on snapshot changes; hidden while sleeping. Mac presentation awaits interactive validation. |
| walk.interior.house.windows | state | n/a | `WalkBuildingInterior.swift` | Show the snapshot village through house windows, not inside rooms | missing | `walk-interior-house-windows` | Mac presentation awaits interactive validation. |
| walk.interior.house.activities | state | n/a | `BuildingInterior.swift` | Illustrate present residents' activities outside meals and sleep | missing | `walk-interior-house-activities` | Mac presentation is snapshot-based; interactive validation remains open. |
| walk.interior.stairwell | state | n/a | `InteriorStaircase.swift` | Line descending stairwells below the floor to prevent views through the building | missing | `walk-interior-stairwell` | Mac presentation awaits interactive validation. |
| walk.exterior.automatic_entrance | state | n/a | `MapScene.swift` | Enter a house or workplace by walking into an unobstructed door | missing | `walk-automatic-entrance` | Mounted visitors do not enter automatically; Mac behavior awaits interactive validation. |
| walk.interior.school.entrance | state | n/a | `BuildingInterior.swift` | Keep the right classroom entrance clear of pupil furniture on every floor | missing | `walk-school-entrance` | Twelve classroom seats accommodate a full teacher group; further occupants stand. Mac presentation awaits interactive validation. |
| walk.house.garden.village | state | n/a | `WalkGardenBackdrop.swift` | Show the snapshot village beyond the house garden | missing | `walk-house-garden-village` | Mac presentation awaits interactive validation. |
| map.multiplayer.trains | state | n/a | `SceneBuilder.swift` / `LANTravellerDisplay.swift` | Show travelling participants on the multiplayer railway | missing | `map-multiplayer-trains` | No independent decorative train; Mac presentation awaits interactive validation. |
| walk.train.close | button | popup close | `WalkTrainRoute.swift` | Close train UI | partial | `walk-train-close` | |
| walk.train.clock_error | state | `settings.multi.clockError` | `Application/APerfectLittleWorldApp.swift` | Report a train clock failure while keeping a held train stopped | missing | `walk-train-clock-error` | Mac presentation awaits interactive validation. |
| map.backpack | button | `visitor.storage.bagTitle` | `APerfectLittleWorldApp.swift` | Show visitor backpack in map mode | partial | `map-backpack` | Inventory and explicit legacy creation supported; visual check pending. |
| map.newspaper | button | `news.button` | `APerfectLittleWorldApp.swift` | Show the current newspaper | partial | `map-newspaper` | Snapshot stories and advertisements; visual check pending. |
| map.scavenger | button | `hunt.title` | `APerfectLittleWorldApp.swift` | Show hunt status | partial | `map-scavenger` | Snapshot status only; hunt actions remain Mac-only. |
| walk.newspaper.open | button | newspaper action | `WalkNewspaperView.swift` | Open newspaper with advertisements in bordered columns | partial | `walk-newspaper-open` | Mac advertisement layout awaits interactive validation. |
| walk.newspaper.close | button | popup close | `WalkNewspaperView.swift` | Close newspaper | partial | `walk-newspaper-close` | |
| walk.newspaper.fair_ad | state | `news.fairAd` | `WalkNewspaperView.swift` | Show the fair advertisement during fair week | partial | `map-newspaper` | Snapshot advertisement appears in web newspaper; visual check pending. |
| walk.scavenger_hunt.open | button | scavenger hunt button | `Features/ScavengerHunt/WalkScavengerHuntViews.swift` | Open scavenger hunt UI | partial | `walk-scavenger-open` | |
| walk.scavenger_hunt.close | button | close | `Features/ScavengerHunt/WalkScavengerHuntViews.swift` | Close scavenger hunt UI | partial | `walk-scavenger-close` | |
| walk.commerce.close | button | popup close | `WalkCommerceViews.swift` | Close commerce dialog | partial | `walk-commerce-close` | |
| walk.commerce.quantity | field/picker | `quantity` / `walk.quantity.maximum` | `WalkCommerceViews.swift` (`WalkQuantityPicker`) | Set quantity; quick max | partial | `walk-commerce-quantity` | |
| walk.commerce.buy | button | `walk.purchase.buy` | `WalkCommerceViews.swift` | Buy selected item | partial | `walk-commerce-buy` | |
| walk.backpack.create | button | `Maak een lege rugzak aan` | `WalkCommerceViews.swift` | Create empty backpack | partial | `walk-backpack-create` | |
| walk.storage.close | button | popup close | `WalkHouseStorageView.swift` | Close storage dialog | partial | `walk-storage-close` | |
| walk.storage.quantity | picker | quantity | `WalkHouseStorageView.swift` (`WalkQuantityPicker`) | Set transfer quantity | partial | `walk-storage-quantity` | |
| walk.storage.take | button | `walk.storage.take` | `WalkHouseStorageView.swift` | Take item/food from storage | partial | `walk-storage-take` | |
| walk.storage.deposit | button | `walk.storage.deposit` | `WalkHouseStorageView.swift` | Deposit item/food into storage | partial | `walk-storage-deposit` | |
| walk.hotel.book | button | `hotel.booking.action` | `WalkHotelInterior.swift` | Book hotel room | partial | `walk-hotel-book` | |
| walk.hotel.floor | picker/button | `hotel.floor.label` | `WalkHotelInterior.swift` | Choose hotel floor | partial | `walk-hotel-floor` | |
| walk.hotel.lighting | state | n/a | `WalkHotelInterior.swift` | Illuminate the lounge, hall and booked room at night | missing | `walk-hotel-lighting` | Mac presentation awaits interactive validation. |
| walk.hotel.sleep | state | n/a | `WalkHotelInterior.swift` / `LANInteriorPresence.swift` | Show a local or shared sleeping visitor beneath the duvet without weather-driven scene replacement | partial | `walk-hotel-sleep` | Mac presentation awaits interactive validation. |
| walk.castle.leave_carriage | button | `castle.carriage.leave` | `WalkCastleInterior.swift` | Leave carriage in castle context | partial | `walk-castle-leave-carriage` | |
| castle.room.navigate | button | room/door/stairs labels | `CastleInterior.swift` | Navigate castle room/stair/door target | partial | `castle-room-navigate` | Walk navigation also activates when approaching castle doors, stairs and the courtyard gate; popup stair openings have back walls. Visual verification remains open. |
| castle.balcony.village | state | snapshot village and residents | `CastleInterior.swift` | Show the snapshot village and outdoor residents from the balcony | missing | `castle-balcony-village` | Walk view refreshes on village, resident and souvenir changes; visual verification remains open. |
| castle.jester.go | button | jester room title | `CastleInterior.swift` | Go to jester location | partial | `castle-jester-go` | |
| castle.groom.go | button | groom place title | `CastleInterior.swift` | Go to groom location | partial | `castle-groom-go` | |
| castle.queen_activity.open | button | queen activity text | `CastleInterior.swift` | Open queen destination/activity | partial | `castle-queen-activity` | |
| walk.crafting.item | picker | `walk.crafting.item` | `WalkBuildingInterior.swift` | Select crafting item | partial | `walk-crafting-item` | |
| walk.crafting.stop_lose_materials | button | `walk.crafting.stopLoseMaterials` | `WalkBuildingInterior.swift` | Stop crafting and accept material loss warning | partial | `walk-crafting-stop` | |
| walk.crafting.close_workbench | button | `action.closeWorkbench` | `WalkBuildingInterior.swift` | Close workbench | partial | `walk-crafting-close` | |
| walk.workbench.action | button | craft action (dynamic) | `WalkBuildingInterior.swift` | Start/continue crafting action | partial | `walk-workbench-action` | |
| walk.interior.floor | picker | `house.floor.label` / `workplace.floor.label` | `BuildingInterior.swift`, `WorkplaceInterior.swift` | Switch floor in interior | partial | `walk-interior-floor` | |
| walk.interior.floor_prev | button | `Vorige verdieping` | `BuildingInterior.swift` | Go to previous floor | partial | `walk-floor-prev` | |
| walk.interior.floor_next | button | `Volgende verdieping` | `BuildingInterior.swift` | Go to next floor | partial | `walk-floor-next` | |
| walk.interior.view | picker | `View` | `WorkplaceInterior.swift` | Switch interior/barn view | partial | `walk-interior-view` | |
| walk.meadow.interior.view | picker | `Weergave` | `Features/Map/MeadowInteriorScene.swift` | Switch meadow interior/barn view | partial | `walk-meadow-view` | |
| walk.interior.reset | button | reset camera/view | `BuildingInterior.swift` | Reset interior camera/view | partial | `walk-interior-reset` | |
| walk.conversation.close | button | `Sluit` | `WalkAroundConversation.swift` | Close conversation | partial | `walk-conversation-close` | |
| walk.conversation.bye | button | bye label (localized) | `WalkAroundConversation.swift` | End conversation politely | partial | `walk-conversation-bye` | |
| walk.gift.quantity | picker | gift quantity | `WalkAroundConversation.swift` | Choose gift quantity | partial | `walk-gift-quantity` | |
| walk.gift.give | button | `walk.gift.give` | `WalkAroundConversation.swift` | Give gift | partial | `walk-gift-give` | |
| walk.visitor.sex | picker | `visitor.profile.sex` | `WalkVisitorSettings.swift` | Set visitor sex/profile | partial | `walk-visitor-sex` | |
| walk.visitor.skin | picker | `visitor.settings.skin` | `WalkVisitorSettings.swift` | Set visitor skin | partial | `walk-visitor-skin` | |
| walk.visitor.hair | color picker | `visitor.settings.hair` | `WalkVisitorSettings.swift` | Set visitor hair color | partial | `walk-visitor-hair` | |
| walk.visitor.clothes | color picker | `visitor.settings.clothes` | `WalkVisitorSettings.swift` | Set visitor clothes color | partial | `walk-visitor-clothes` | |
| walk.visitor.view | picker | `visitor.settings.view` | `WalkVisitorSettings.swift` | Set walk perspective preference | partial | `walk-visitor-view` | |

## Map standardization candidates (for web/E2E)

These are map-adjacent elements that can be standardized even when 3D rendering differs.

| id | type | label / i18n key | source (App/) | action / visible state | web_status | test_id | notes |
|---|---|---|---|---|---|---|---|
| map.state.loading | state | loading/empty map | `ContentView` / map scene | Map unavailable/loading state | partial | `map-state-loading` | |
| map.state.selected_entity | state | selected entity highlight | `MapScene` / selection state | Selected entity is visibly highlighted and detail panel opened | partial | `map-selected-entity` | Renderer differs; behavior same. |
| map.state.following_worker | state | following worker | `ContentView` | Follow mode active indicator + stop action | partial | `map-following-worker` | |
| map.state.following_queen | state | following queen | `ContentView` | Follow mode active indicator + stop action | partial | `map-following-queen` | |
| map.overlay.house_details | state | house/building popup | `ContentView` / details | Selecting building opens details/overlay | partial | `map-overlay-building` | Snapshot-based house, school, workplace, farm and market details and existing actions open over the web map. Active controls and unsaved appearance edits are retained during snapshot refresh. App 3D interiors and full parity are still missing; interactive verification remains open. |
| map.overlay.meadow | state | meadow menu overlay | `ContentView` | Meadow/horse overlay shown when meadow selected | partial | `map-overlay-meadow` | |
| map.overlay.telephone | state | telephone picker overlay | `ContentView` | Telephone interaction overlay | partial | `map-overlay-telephone` | |
| map.input.drag_rotate | action | drag rotate/pan | `MapScene` interaction | Drag gesture rotates/pans map (platform equivalent) | partial | `map-drag` | Web supports touch/mouse drag. |
| map.input.zoom_gesture | action | pinch/wheel zoom | `MapScene` interaction | Zoom gesture changes map zoom | partial | `map-zoom-gesture` | Web supports pinch/wheel. |
| map.input.tap_select | action | tap/click select | `MapScene` interaction | Tap/click selects entity | partial | `map-tap-select` | |

## Maintenance workflow (required)

When changing Mac UI (`App/`):
1. Update/add rows in this manifest (source, action/state, keys).
2. Update web implementation (`WebClient/`/`WebServer/` only) to match.
3. Update/add web E2E coverage for affected `test_id`s.
4. Set `web_status` and notes.

When running server web-sync:
- Read this manifest before making web changes.
- After web changes, update affected `web_status` rows.
- Do not mark `done` without verification evidence (build/test/manual check note).

## Appendix A — strict control scan mapping (App/)

Scan: `rg "Button(|Toggle(|Picker(|TextField(|Slider(|ColorPicker(|Menu(|confirmationDialog|alert(" App/Sources/APerfectLittleWorld` (166 matches on 2026-12-29).
Each scanned control occurrence is mapped to a manifest row ID or a contextual mapping note.

| scan # | source | control match | mapped manifest row(s) |
|---:|---|---|---|
| 1 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:53` | `Button(action: action) {` | detail.close/settings.close/generic close button component |
| 2 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:130` | `Menu(preferences.text("games.new.menu")) {` | game.new.menu/coop.add_chick (contextual menu) |
| 3 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:132` | `Button(preferences.text("difficulty.\(difficulty)")) {` | game.new.difficulty |
| 4 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:756` | `walk.meadowHorseMenu = MeadowHorseMenu(id: id, name: name)` | game.new.menu/coop.add_chick (contextual menu) |
| 5 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:1292` | `Button(preferences.text("storage.retrySave")) { _ = controller.saveGame() }` | topbar.save_retry |
| 6 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:1317` | `Button(preferences.text("action.close")) { multiplayer.dismissIssue() }` | notice.close/settings.multiplayer.close/detail.close (contextual close) |
| 7 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:1324` | `Button(preferences.text("action.close")) { multiplayer.dismissIssue() }` | notice.close/settings.multiplayer.close/detail.close (contextual close) |
| 8 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:1330` | `Button(preferences.text("action.dismissNotice")) { self.bridgeNotice = nil }` | notice.dismiss |
| 9 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:1601` | `Button(preferences.text("action.cancel"), action: cancelConfirmation)` | confirm.cancel/settings.multiplayer.cancel |
| 10 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:1602` | `Button(request.actionTitle, role: request.destructive ? .destructive : nil) {` | confirm.action |
| 11 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:2112` | `Button(preferences.text("walk.meadow.dismount")) {` | map.meadow.dismount |
| 12 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:2125` | `Button(preferences.text("action.stop")) { followWorkerID = nil }` | map.follow.worker.stop/map.follow.queen.stop |
| 13 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:2130` | `Button(preferences.text("action.stop")) { followQueen = false }` | map.follow.worker.stop/map.follow.queen.stop |
| 14 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:2284` | `WalkScavengerHuntButton(` | walk.scavenger_hunt.open |
| 15 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:2297` | `WalkBackpackButton(controller: controller, restoreInputFocus: {` | walk.backpack.create (open backpack flow) |
| 16 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:2783` | `walk.meadowHorseMenu = MeadowHorseMenu(id: id, name: name)` | game.new.menu/coop.add_chick (contextual menu) |
| 17 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3281` | `Button("\(Int(speed))×") { controller.setSpeed(speed) }` | topbar.speed.preset |
| 18 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3307` | `Slider(value: Binding(` | topbar.speed.slider/map.zoom/walk.zoom/castle.room.navigate (contextual slider) |
| 19 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3522` | `PopupCloseButton { selectedMeadowID = nil }` | map.close_popup |
| 20 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3444` | `Button(preferences.text("map.close")) {` | map.close_popup |
| 21 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3617` | `Slider(value: Binding(` | topbar.speed.slider/map.zoom/walk.zoom/castle.room.navigate (contextual slider) |
| 22 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3624` | `Toggle("Street view", isOn: $mapLowAngle)` | map.street_view |
| 23 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3627` | `Button(preferences.text("map.walkAround")) {` | map.walk_around.enter |
| 24 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3631` | `mapButton("rotate.left", preferences.text("map.rotate.left")) {` | map.rotate.left/map.rotate.right/map.reset |
| 25 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3635` | `mapButton("rotate.right", preferences.text("map.rotate.right")) {` | map.rotate.left/map.rotate.right/map.reset |
| 26 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:3639` | `mapButton("arrow.counterclockwise", preferences.text("map.reset")) {` | map.rotate.left/map.rotate.right/map.reset |
| 27 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4048` | `Button(preferences.text("map.close")) {` | map.close_popup |
| 28 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4602` | `private func mapButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {` | map.rotate.left/map.rotate.right/map.reset |
| 29 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4603` | `Button(action: action) { Image(systemName: icon) }` | detail.close/settings.close/generic close button component |
| 30 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4643` | `Slider(value: Binding(` | topbar.speed.slider/map.zoom/walk.zoom/castle.room.navigate (contextual slider) |
| 31 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4705` | `PopupCloseButton(action: close)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 32 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4772` | `Picker(preferences.text("Beeldstijl"), selection: $style) {` | settings.style |
| 33 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4778` | `Picker(preferences.text("Taal"), selection: $preferences.language) {` | settings.language |
| 34 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4786` | `Toggle(preferences.text("Geluidseffecten"), isOn: $preferences.soundsEnabled)` | settings.sound |
| 35 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4792` | `Toggle(preferences.text("hunt.setting.title"), isOn: Binding(` | settings.hunt_animals |
| 36 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4814` | `Toggle(preferences.text("Immigration"), isOn: Binding(` | settings.immigration |
| 37 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4831` | `QueenStrictnessSlider(controller: controller)` | settings.strictness |
| 38 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4833` | `RiskSlider(value: controller.snapshot.generalRiskLevel, label: preferences.text("settings.risk.general"), enabled: controller.canEditRisk) {` | settings.risk.general |
| 39 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4839` | `RiskSlider(value: house.riskLevel, label: "\(preferences.text("settings.risk.household")): \(house.name)", enabled: controller.canEditRisk) {` | settings.risk.household/house.risk |
| 40 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4863` | `Toggle(preferences.text("settings.multi.open"), isOn: Binding(` | settings.multiplayer.open |
| 41 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4884` | `Button(preferences.text("settings.multi.disconnect")) {` | settings.multiplayer.disconnect |
| 42 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4954` | `Button(preferences.text("action.cancel")) {` | confirm.cancel/settings.multiplayer.cancel |
| 43 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4972` | `Button(preferences.text("settings.multi.retry")) {` | settings.multiplayer.retry |
| 44 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:4976` | `Button(preferences.text("action.close")) {` | notice.close/settings.multiplayer.close/detail.close (contextual close) |
| 45 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:5000` | `Toggle(preferences.text(EventPresentation.key(kind)), isOn: Binding(get: { preferences.subscribed(kind) }, set: { controller.setSubscribed($0, for: kind) }))` | settings.event_subscription |
| 46 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:5002` | `Picker(preferences.text("settings.event.severity"), selection: Binding(get: { preferences.overrides[kind.rawValue] ?? "" }, set: { preferences.setSeverity(EventSeverity(rawValue: $0), for: kind) })) {` | settings.event_severity |
| 47 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:5041` | `Button(preferences.text("walk.meadow.pet")) {` | map.meadow.pet |
| 48 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:5046` | `Button(preferences.text("walk.meadow.brush")) {` | map.meadow.brush |
| 49 | `App/Sources/APerfectLittleWorld/Application/APerfectLittleWorldApp.swift:5052` | `Button(preferences.text("walk.meadow.ride")) {` | map.meadow.ride |
| 50 | `App/Sources/APerfectLittleWorld/Application/GameSelection.swift:17` | `Menu(preferences.text("action.newGame")) {` | game.new.menu |
| 51 | `App/Sources/APerfectLittleWorld/Application/GameSelection.swift:19` | `Button(preferences.text("difficulty.\(difficulty)")) {` | game.new.difficulty |
| 52 | `App/Sources/APerfectLittleWorld/Application/GameSelection.swift:49` | `Button(preferences.text(game.isGameOver ? "games.action.viewVillage" : "games.action.continue")) { if controller.openGame(id: game.id) { finish() } }` | game.continue |
| 53 | `App/Sources/APerfectLittleWorld/Application/GameSelection.swift:50` | `Button(preferences.text("games.action.recover")) {` | game.recover |
| 54 | `App/Sources/APerfectLittleWorld/Application/GameSelection.swift:58` | `Button(preferences.text("action.delete"), role: .destructive) {` | game.delete |
| 55 | `App/Sources/APerfectLittleWorld/Application/LocalDialogueSettingsView.swift:13` | `Toggle(preferences.language.rawValue == "nl" ? "Slimme praatjes (AI)" : "Smart chat (AI)", isOn: $preferences.localDialogueEnabled)` | settings.local_dialogue.enabled |
| 56 | `App/Sources/APerfectLittleWorld/Application/LocalDialogueSettingsView.swift:18` | `Button(preferences.language.rawValue == "nl" ? "Kies AI-bestand" : "Choose AI file") {` | settings.local_dialogue.choose_model |
| 57 | `App/Sources/APerfectLittleWorld/Application/LocalDialogueSettingsView.swift:27` | `Button(preferences.language.rawValue == "nl" ? "Kies AI-programma" : "Choose AI program") {` | settings.local_dialogue.choose_program |
| 58 | `App/Sources/APerfectLittleWorld/Application/LocalDialogueSettingsView.swift:31` | `Button(preferences.language.rawValue == "nl" ? "Zet slimme praatjes uit" : "Turn smart chat off") {` | settings.local_dialogue.disable |
| 59 | `App/Sources/APerfectLittleWorld/Features/WorldViews/NotificationStack.swift:14` | `Button("×", action: dismiss)` | notifications.dismiss_event/notifications.dismiss_stack |
| 60 | `App/Sources/APerfectLittleWorld/Features/WorldViews/NotificationStack.swift:75` | `Button("×", action: dismissStack)` | notifications.dismiss_event/notifications.dismiss_stack |
| 61 | `App/Sources/APerfectLittleWorld/Features/WorldViews/NotificationStack.swift:85` | `Button("×") { dismissEvent(event.id) }` | notifications.dismiss_event/notifications.dismiss_stack |
| 62 | `App/Sources/APerfectLittleWorld/Features/WorldViews/FairTab.swift:225` | `TextField(preferences.text(nameKey), text: $draft)` | fair.attraction.rename |
| 63 | `App/Sources/APerfectLittleWorld/Features/WorldViews/FairTab.swift:232` | `Button(action: cancel) {` | fair.cancel (contextual cancel) |
| 64 | `App/Sources/APerfectLittleWorld/Features/WorldViews/FarmPresentation.swift:95` | `let button = NSPopUpButton(frame: .zero, pullsDown: false)` | farm.type (AppKit picker used by farm type) |
| 65 | `App/Sources/APerfectLittleWorld/Features/WorldViews/RiskSlider.swift:20` | `Slider(value: Binding(get: { position }, set: { newValue in` | settings.risk.general/settings.risk.household/workers.general_risk/house.risk/detail.risk_slider |
| 66 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:64` | `PopupCloseButton(action: close)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 67 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:70` | `PopupCloseButton(action: close)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 68 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:110` | `ColorPicker(selection: colorBinding(wall: true, appearance: appearance), supportsOpacity: false) {` | building.appearance.wall_color/building.appearance.roof_color/walk.visitor.hair/walk.visitor.clothes |
| 69 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:114` | `ColorPicker(selection: colorBinding(wall: false, appearance: appearance), supportsOpacity: false) {` | building.appearance.wall_color/building.appearance.roof_color/walk.visitor.hair/walk.visitor.clothes |
| 70 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:124` | `appearanceMenu(AppLocalization.string("Indeling", language: preferences.language),` | building.appearance.layout/building.appearance.style |
| 71 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:127` | `appearanceMenu(AppLocalization.string("Huisstijl", language: preferences.language),` | building.appearance.layout/building.appearance.style |
| 72 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:134` | `private func appearanceMenu(_ label: String, selection: Binding<Int>, name: @escaping (Int) -> String) -> some View {` | building.appearance.layout/building.appearance.style |
| 73 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:137` | `Picker(label, selection: selection) {` | (contextual picker; see source row) |
| 74 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:282` | `Spacer(); PopupCloseButton(action: close)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 75 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:305` | `Picker(AppLocalization.string("Weergave", language: preferences.language), selection: $barn) {` | farm.view/walk.meadow.interior.view/walk.interior.view |
| 76 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:339` | `FarmTypePicker(controller: controller, building: building)` | farm.type |
| 77 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:379` | `Picker(preferences.text("detail.floor.label"), selection: $floor) {` | worker.detail.floor |
| 78 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:420` | `Button(preferences.text("Volg op kaart")) { follow(worker.id) }.disabled(worker.isDead \|\| (worker.position == nil && worker.insideBuildingID == nil))` | worker.detail.follow |
| 79 | `App/Sources/APerfectLittleWorld/Features/WorldViews/EntityDetails.swift:482` | `AddCatButton(controller: controller, houseID: house.id)` | house.add_cat |
| 80 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:83` | `Button(preferences.text("+ Nieuw kippenhok")) {` | coop.new |
| 81 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:106` | `Picker(preferences.text("Severity filter"), selection: $severityFilter) {` | events.filter.severity |
| 82 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:110` | `Picker(preferences.text("Event type"), selection: $kindFilter) {` | events.filter.type |
| 83 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:149` | `Button(preferences.text("Load more"), action: loadMoreEvents)` | events.load_more |
| 84 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:202` | `Button(expandedSkills.contains(worker.id) ? detailText("resident.skills.fewer", preferences) : "+\(worker.skills.count - 3) \(detailText("resident.skills.more", preferences))") {` | workers.skills.expand |
| 85 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:276` | `Button(action: goToQueen) { Image(systemName: "arrow.up.right.square") }` | castle.go_to_queen |
| 86 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:292` | `Button(action: goToJester) { Image(systemName: "arrow.up.right.square") }` | castle.go_to_jester |
| 87 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:343` | `Button(preferences.text("Ga naar gebouw")) { open("house:\(id)") }` | events.goto_building |
| 88 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:345` | `Button(preferences.text("Ga naar gebouw")) { open("building:\(id)") }` | events.goto_building |
| 89 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:368` | `RiskSlider(value: snapshot.generalRiskLevel, label: preferences.text("village.risk.general"), enabled: controller.canEditRisk) {` | settings.risk.general/settings.risk.household/workers.general_risk/house.risk/detail.risk_slider |
| 90 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:382` | `Toggle(preferences.text("Verberg overleden personen"), isOn: $hideDeceasedWorkers)` | workers.hide_deceased |
| 91 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:387` | `workerSortButton(.workplaceType,` | workers.sort.workplace/workers.sort.home |
| 92 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:393` | `workerSortButton(.homeName,` | workers.sort.workplace/workers.sort.home |
| 93 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:398` | `private func workerSortButton(_ sort: WorkerSort, title: String, help: String) -> some View {` | workers.sort.workplace/workers.sort.home |
| 94 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:607` | `FarmTypePicker(controller: controller, building: farm)` | farm.type |
| 95 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:745` | `RiskSlider(value: house.riskLevel, label: "\(preferences.text("house.card.riskSetting")): \(house.name)", enabled: controller.canEditRisk) {` | settings.risk.general/settings.risk.household/workers.general_risk/house.risk/detail.risk_slider |
| 96 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:757` | `AddCatButton(controller: controller, houseID: house.id,` | house.add_cat |
| 97 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:958` | `Button(role: .destructive) {` | coop.delete (destructive action) |
| 98 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:1207` | `TextField(preferences.text("rename.input.name"), text: $draft)` | workers.rename/house.rename/building.rename/castle.rename_castle/queen.rename/village.name.rename/cat.rename/coop.animal.rename/fair.attraction.rename/map.meadow.horse.rename/walk.commerce.quantity/walk.gift.quantity (contextual text input) |
| 99 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:1376` | `Button(preferences.text("Kat toevoegen")) {` | house.add_cat |
| 100 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:1431` | `Button(preferences.text("Haan toevoegen")) {` | coop.add_rooster |
| 101 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:1434` | `Button(preferences.text("Hen toevoegen")) {` | coop.add_hen |
| 102 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:1437` | `Menu(preferences.text("Kuiken toevoegen")) {` | coop.add_chick |
| 103 | `App/Sources/APerfectLittleWorld/Features/WorldViews/VillageTables.swift:1441` | `Button("\(detailText("coop.add.mother", preferences)): \(name)") {` | coop.add_mother |
| 104 | `App/Sources/APerfectLittleWorld/Features/ScavengerHunt/WalkScavengerHuntViews.swift:10` | `Button(action: action) {` | walk.scavenger_hunt.open/walk.scavenger_hunt.close |
| 105 | `App/Sources/APerfectLittleWorld/Features/ScavengerHunt/WalkScavengerHuntViews.swift:51` | `Button(action: onClose) {` | walk.scavenger_hunt.open/walk.scavenger_hunt.close |
| 106 | `App/Sources/APerfectLittleWorld/Features/Map/MeadowInteriorScene.swift:15` | `Picker(preferences.text("Weergave"), selection: $barn) {` | farm.view/walk.meadow.interior.view/walk.interior.view |
| 107 | `App/Sources/APerfectLittleWorld/Features/Map/MapScene.swift:1759` | `walkState?.meadowHorseMenu = MeadowHorseMenu(id: id, name: horseName)` | game.new.menu/coop.add_chick (contextual menu) |
| 108 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCommerceViews.swift:120` | `TextField(AppLocalization.string("quantity", language: language), text: $value)` | workers.rename/house.rename/building.rename/castle.rename_castle/queen.rename/village.name.rename/cat.rename/coop.animal.rename/fair.attraction.rename/map.meadow.horse.rename/walk.commerce.quantity/walk.gift.quantity (contextual text input) |
| 109 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCommerceViews.swift:128` | `Button(AppLocalization.string("walk.quantity.maximum", language: language)) {` | walk.commerce.quantity |
| 110 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCommerceViews.swift:210` | `PopupCloseButton(action: dismiss)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 111 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCommerceViews.swift:335` | `WalkQuantityPicker(value: $quantity, maximum: maxItems, language: preferences.language)` | walk.commerce.quantity/walk.storage.quantity/walk.gift.quantity |
| 112 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCommerceViews.swift:343` | `Button(text("walk.purchase.buy")) {` | walk.commerce.buy |
| 113 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCommerceViews.swift:371` | `Button(action: action) {` | walk.commerce.close/walk.commerce.quantity/walk.commerce.buy/walk.backpack.create |
| 114 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCommerceViews.swift:403` | `Button(text("Maak een lege rugzak aan")) {` | walk.backpack.create |
| 115 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkVisitorSettings.swift:204` | `Picker(text("visitor.profile.sex"), selection: $preferences.visitorSex) {` | walk.visitor.sex |
| 116 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkVisitorSettings.swift:212` | `Picker(text("visitor.settings.skin"), selection: $preferences.visitorSkin) {` | walk.visitor.skin |
| 117 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkVisitorSettings.swift:220` | `ColorPicker(text("visitor.settings.hair"), selection: colorBinding(` | building.appearance.wall_color/building.appearance.roof_color/walk.visitor.hair/walk.visitor.clothes |
| 118 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkVisitorSettings.swift:228` | `ColorPicker(text("visitor.settings.clothes"), selection: colorBinding(` | building.appearance.wall_color/building.appearance.roof_color/walk.visitor.hair/walk.visitor.clothes |
| 119 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkVisitorSettings.swift:237` | `Picker(text("visitor.settings.view"), selection: $preferences.walkPerspective) {` | walk.visitor.view |
| 120 | `App/Sources/APerfectLittleWorld/Features/WalkAround/CastleInterior.swift:272` | `Button(preferences.text(controller.snapshot.castle.queenActivityText), action: openQueenDestination)` | castle.queen_activity.open |
| 121 | `App/Sources/APerfectLittleWorld/Features/WalkAround/CastleInterior.swift:346` | `Button("\(preferences.text(link.stair ? "Trap" : "Deur")): \(placeTitle(link.target))") { navigate(link.target) }` | castle.room.navigate/castle.jester.go/castle.groom.go/castle.queen_activity.open |
| 122 | `App/Sources/APerfectLittleWorld/Features/WalkAround/CastleInterior.swift:402` | `Slider(value: Binding(` | topbar.speed.slider/map.zoom/walk.zoom/castle.room.navigate (contextual slider) |
| 123 | `App/Sources/APerfectLittleWorld/Features/WalkAround/CastleInterior.swift:460` | `Button(preferences.text(CastleRooms.title(jester.room))) {` | castle.room.navigate/castle.jester.go/castle.groom.go/castle.queen_activity.open |
| 124 | `App/Sources/APerfectLittleWorld/Features/WalkAround/CastleInterior.swift:469` | `Button(placeTitle(CastleStaffPresentation.groomPlace(snapshot: snapshot))) {` | castle.room.navigate/castle.jester.go/castle.groom.go/castle.queen_activity.open |
| 125 | `App/Sources/APerfectLittleWorld/Features/WalkAround/CastleInterior.swift:494` | `Button(preferences.text(CastleRooms.title(roomData.room))) {` | castle.room.navigate/castle.jester.go/castle.groom.go/castle.queen_activity.open |
| 126 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkAroundConversation.swift:394` | `Button(text("Sluit"), action: dismiss)` | walk.conversation.close/map.close_popup (contextual close) |
| 127 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkAroundConversation.swift:484` | `Button(WalkAroundDialogue.byeLabel(language: session.language)) {` | walk.conversation.bye |
| 128 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkAroundConversation.swift:490` | `Button(text("Sluit"), action: dismiss)` | walk.conversation.close/map.close_popup (contextual close) |
| 129 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkAroundConversation.swift:650` | `WalkQuantityPicker(value: $giftQuantity, maximum: items.count, language: session.language)` | walk.commerce.quantity/walk.storage.quantity/walk.gift.quantity |
| 130 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkAroundConversation.swift:654` | `Button(text("walk.gift.give")) {` | walk.gift.give |
| 131 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHouseStorageView.swift:97` | `PopupCloseButton(action: dismiss)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 132 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHouseStorageView.swift:189` | `WalkQuantityPicker(value: $quantity, maximum: maximum, language: preferences.language)` | walk.commerce.quantity/walk.storage.quantity/walk.gift.quantity |
| 133 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHouseStorageView.swift:192` | `Button(text("walk.storage.take")) { transferFood(foodKind, amount: amount, take: true) }` | walk.storage.take |
| 134 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHouseStorageView.swift:194` | `Button(text("walk.storage.deposit")) { transferFood(foodKind, amount: amount, take: false) }` | walk.storage.deposit |
| 135 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHouseStorageView.swift:203` | `WalkQuantityPicker(value: $quantity, maximum: maximum, language: preferences.language)` | walk.commerce.quantity/walk.storage.quantity/walk.gift.quantity |
| 136 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHouseStorageView.swift:206` | `Button(text("walk.storage.take")) { transfer(item, amount: amount, take: true) }` | walk.storage.take |
| 137 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHouseStorageView.swift:208` | `Button(text("walk.storage.deposit")) { transfer(item, amount: amount, take: false) }` | walk.storage.deposit |
| 138 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHotelInterior.swift:102` | `Button(text("hotel.booking.action")) {` | walk.hotel.book |
| 139 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHotelInterior.swift:124` | `Button(floorLabel(value)) { floor = value }` | walk.hotel.book/walk.hotel.floor |
| 140 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkHotelInterior.swift:651` | `Picker(AppLocalization.string("hotel.floor.label", language: language), selection: $floor) {` | walk.hotel.floor |
| 141 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBuildingInterior.swift:213` | `Button(AppLocalization.string("action.closeWorkbench", language: language)) {` | notice.close/settings.multiplayer.close/detail.close (contextual close) |
| 142 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBuildingInterior.swift:227` | `Button(AppLocalization.string("walk.crafting.stopLoseMaterials", language: language)) {` | walk.crafting.stop_lose_materials |
| 143 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBuildingInterior.swift:241` | `Picker(AppLocalization.string("walk.crafting.item", language: language),` | walk.crafting.item |
| 144 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBuildingInterior.swift:270` | `Button(AppLocalization.format(` | walk.crafting.item/walk.crafting.stop_lose_materials/walk.crafting.close_workbench/walk.workbench.action |
| 145 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBuildingInterior.swift:369` | `walk.meadowHorseMenu = MeadowHorseMenu(id: id, name: meadow.horseNames[index])` | game.new.menu/coop.add_chick (contextual menu) |
| 146 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WorkplaceInterior.swift:54` | `Picker(text("View"), selection: $barn) {` | walk.interior.view/walk.interior.floor |
| 147 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WorkplaceInterior.swift:61` | `Picker(text("workplace.floor.label"), selection: $restaurantFloor) {` | walk.interior.floor |
| 148 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkTrainRoute.swift:26` | `PopupCloseButton(action: close)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 149 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCastleInterior.swift:666` | `Button(AppLocalization.string("castle.carriage.leave", language: language)) {` | walk.castle.leave_carriage |
| 150 | `App/Sources/APerfectLittleWorld/Features/WalkAround/BuildingInterior.swift:155` | `Button(action: reset) {` | walk.interior.floor/walk.interior.floor_prev/walk.interior.floor_next/walk.interior.reset/house.add_cat |
| 151 | `App/Sources/APerfectLittleWorld/Features/WalkAround/BuildingInterior.swift:198` | `Picker(preferences.text("house.floor.label"), selection: $floor) {` | walk.interior.floor |
| 152 | `App/Sources/APerfectLittleWorld/Features/WalkAround/BuildingInterior.swift:205` | `Button(AppLocalization.string("Vorige verdieping", language: preferences.language)) { floor -= 1 }` | walk.interior.floor_prev |
| 153 | `App/Sources/APerfectLittleWorld/Features/WalkAround/BuildingInterior.swift:207` | `Button(AppLocalization.string("Volgende verdieping", language: preferences.language)) { floor += 1 }` | walk.interior.floor_next |
| 154 | `App/Sources/APerfectLittleWorld/Features/WalkAround/BuildingInterior.swift:213` | `AddCatButton(controller: controller, houseID: house.id)` | house.add_cat |
| 155 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkNewspaperView.swift:9` | `Button(action: action) {` | walk.newspaper.open/walk.newspaper.close |
| 156 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkNewspaperView.swift:44` | `PopupCloseButton(action: onClose)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 157 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBusRoute.swift` | `Button { choose(stop.buildingID) }` | walk.bus.choose |
| 158 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBusRoute.swift:46` | `PopupCloseButton(action: close)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 159 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkBusRoute.swift:73` | `PopupCloseButton(action: close)` | detail.close/settings.close/walk.*.close/map.close_popup (contextual close button) |
| 160 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkMode.swift:1330` | `private func iconButton(_ icon: String, _ text: String, _ help: String,` | walk.back_to_map/walk.go_outside/walk.toggle_perspective/walk.jump/walk.wave/walk.zoom |
| 161 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkMode.swift:1377` | `iconButton("figure.jumprope", label("walk.control.jump"),` | walk.back_to_map/walk.go_outside/walk.toggle_perspective/walk.jump/walk.wave |
| 162 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkMode.swift:1381` | `iconButton("hand.wave.fill", label("walk.control.wave"),` | walk.back_to_map/walk.go_outside/walk.toggle_perspective/walk.jump/walk.wave |
| 163 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkMode.swift:1393` | `iconButton("map.fill", label("walk.control.backToMap"),` | walk.back_to_map/walk.go_outside/walk.toggle_perspective/walk.jump/walk.wave |
| 164 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkMode.swift:1396` | `iconButton("leaf.fill", label("walk.control.goOutside"),` | walk.back_to_map/walk.go_outside/walk.toggle_perspective/walk.jump/walk.wave |
| 165 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkMode.swift:1399` | `iconButton(walk.effectivePerspective == .thirdPerson ? "video.fill" : "video",` | walk.back_to_map/walk.go_outside/walk.toggle_perspective/walk.jump/walk.wave/walk.zoom |
| 166 | `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkMode.swift:1412` | `Slider(value: $zoom, in: 35...85)` | topbar.speed.slider/map.zoom/walk.zoom/castle.room.navigate (contextual slider) |

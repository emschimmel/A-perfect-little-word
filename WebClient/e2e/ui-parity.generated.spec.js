import { test, expect } from '@playwright/test';

// AUTO-GENERATED from roles/shared/ui-parity-manifest.md by scripts/web-ui-parity.py generate-tests
// Do not hand-edit. Update manifest, then regenerate.
// Rows with web_status=done are active checks; others are fixme until implemented + data-testid exists.

const rows = [
  {
    "id": "app.window.main",
    "type": "state",
    "label": "A Perfect Little World",
    "source": "`Application/APerfectLittleWorldApp.swift` (`ContentView`)",
    "action": "Main game window; loads selected game/snapshot",
    "status": "partial",
    "test_id": "app-main",
    "notes": "Web has own shell/page."
  },
  {
    "id": "topbar.clock",
    "type": "state",
    "label": "day/time/season/weather",
    "source": "`Application/APerfectLittleWorldApp.swift` (`VillageClock`)",
    "action": "Shows current day/time/season/weather context",
    "status": "partial",
    "test_id": "topbar-clock",
    "notes": ""
  },
  {
    "id": "topbar.pause_resume",
    "type": "button",
    "label": "`Verder` / `Pauze`",
    "source": "`ContentView`",
    "action": "Toggle pause state; paused stops simulation",
    "status": "partial",
    "test_id": "btn-pause",
    "notes": "Accessibility label uses localized pause/resume key."
  },
  {
    "id": "topbar.speed.slider",
    "type": "slider",
    "label": "`Snelheid`",
    "source": "`ContentView`",
    "action": "Adjust simulation speed continuously/within allowed range",
    "status": "partial",
    "test_id": "slider-speed",
    "notes": ""
  },
  {
    "id": "topbar.speed.preset",
    "type": "button",
    "label": "`1x/2x/...`",
    "source": "`ContentView`",
    "action": "Set speed preset",
    "status": "partial",
    "test_id": "btn-speed-preset",
    "notes": ""
  },
  {
    "id": "topbar.settings",
    "type": "button",
    "label": "`settings.toolbar.label`",
    "source": "`ContentView` / `SettingsSheet`",
    "action": "Open settings sheet/dialog",
    "status": "partial",
    "test_id": "btn-settings",
    "notes": ""
  },
  {
    "id": "topbar.multiplayer.indicator",
    "type": "state",
    "label": "`settings.multi.indicator`",
    "source": "`ContentView`",
    "action": "Shows multiplayer/LAN indicator when active",
    "status": "partial",
    "test_id": "indicator-multiplayer",
    "notes": "Web mode shows localized LAN session-lock indicator (`settings.multi.indicator` / `web.multiplayerUnavailableShort`); no Mac multiplayer UI parity."
  },
  {
    "id": "topbar.save_retry",
    "type": "button",
    "label": "`storage.retrySave`",
    "source": "`ContentView`",
    "action": "Retry save after save error",
    "status": "partial",
    "test_id": "btn-save-retry",
    "notes": "Visible on save failure state."
  },
  {
    "id": "topbar.notifications",
    "type": "state",
    "label": "event notifications",
    "source": "`Features/WorldViews/NotificationStack.swift`",
    "action": "Shows dismissible event notifications",
    "status": "partial",
    "test_id": "notifications",
    "notes": "WebClient renders live snapshot/event notices; localized labels; no Mac event-center parity."
  },
  {
    "id": "notifications.dismiss_event",
    "type": "button",
    "label": "`×`",
    "source": "`Features/WorldViews/NotificationStack.swift`",
    "action": "Dismiss single event notification",
    "status": "partial",
    "test_id": "notification-dismiss",
    "notes": "WebClient renders dismiss button on real notification element with `data-testid` + localized `action.dismissNotice` aria-label (build+parity-id verified 2026-12-29)."
  },
  {
    "id": "notifications.dismiss_stack",
    "type": "button",
    "label": "`×`",
    "source": "`Features/WorldViews/NotificationStack.swift`",
    "action": "Dismiss notification stack",
    "status": "partial",
    "test_id": "notification-dismiss-stack",
    "notes": "WebClient has dismiss-all button with `data-testid` + i18n aria-label (build verified 2026-12-29)."
  },
  {
    "id": "village.name.rename",
    "type": "field/action",
    "label": "editable village name",
    "source": "`ContentView` (`EditableTableName`)",
    "action": "Rename village when allowed",
    "status": "partial",
    "test_id": "village-rename",
    "notes": "Uses `controller.renameVillage`."
  },
  {
    "id": "notice.dismiss",
    "type": "button",
    "label": "`action.dismissNotice`",
    "source": "`ContentView`",
    "action": "Dismiss bridge/notice message",
    "status": "partial",
    "test_id": "btn-dismiss-notice",
    "notes": ""
  },
  {
    "id": "notice.close",
    "type": "button",
    "label": "`action.close`",
    "source": "`ContentView`",
    "action": "Close multiplayer/issue dialog",
    "status": "partial",
    "test_id": "btn-close-notice",
    "notes": ""
  },
  {
    "id": "confirm.cancel",
    "type": "button",
    "label": "`action.cancel`",
    "source": "`ContentView` confirmation dialog",
    "action": "Cancel destructive/confirm action",
    "status": "partial",
    "test_id": "btn-confirm-cancel",
    "notes": ""
  },
  {
    "id": "confirm.action",
    "type": "button",
    "label": "dynamic action title",
    "source": "`ContentView` confirmation dialog",
    "action": "Confirm requested action (may be destructive)",
    "status": "partial",
    "test_id": "btn-confirm-action",
    "notes": ""
  },
  {
    "id": "game.new.menu",
    "type": "menu",
    "label": "`games.new.menu`",
    "source": "`ContentView`",
    "action": "Open new-game menu",
    "status": "partial",
    "test_id": "game-new-menu",
    "notes": ""
  },
  {
    "id": "game.new.difficulty",
    "type": "button",
    "label": "`difficulty.<id>`",
    "source": "`ContentView`",
    "action": "Start new game with selected difficulty",
    "status": "partial",
    "test_id": "game-new-difficulty",
    "notes": ""
  },
  {
    "id": "game.select",
    "type": "action",
    "label": "select existing game",
    "source": "`Application/GameSelection.swift` / `ContentView`",
    "action": "Open selected game",
    "status": "partial",
    "test_id": "game-select",
    "notes": ""
  },
  {
    "id": "game.rename",
    "type": "action",
    "label": "rename game",
    "source": "`GameSelection` / game management UI",
    "action": "Rename existing local game",
    "status": "partial",
    "test_id": "game-rename",
    "notes": "D-908 requires web parity."
  },
  {
    "id": "game.delete",
    "type": "action",
    "label": "delete game",
    "source": "`GameSelection` / game management UI",
    "action": "Delete existing local game with confirmation",
    "status": "partial",
    "test_id": "game-delete",
    "notes": "Must confirm and only remove selected game."
  },
  {
    "id": "game.continue",
    "type": "button",
    "label": "`games.action.continue` / `games.action.viewVillage`",
    "source": "`Application/GameSelection.swift`",
    "action": "Continue active game or view finished village",
    "status": "partial",
    "test_id": "game-continue",
    "notes": "Label depends on game-over state."
  },
  {
    "id": "game.recover",
    "type": "button",
    "label": "`games.action.recover`",
    "source": "`Application/GameSelection.swift`",
    "action": "Recover interrupted/crashed game save",
    "status": "partial",
    "test_id": "game-recover",
    "notes": "Visible when recovery is available."
  },
  {
    "id": "game.locked",
    "type": "state",
    "label": "locked/busy",
    "source": "web/server lock model (D-908)",
    "action": "Locked game cannot be opened by second device",
    "status": "partial",
    "test_id": "game-lock-state",
    "notes": "Web required; show clearly in list."
  },
  {
    "id": "game.active.independent",
    "type": "state",
    "label": "independent active game sessions",
    "source": "server/web runtime",
    "action": "Multiple different games may run independently on same LAN host",
    "status": "partial",
    "test_id": "game-active-independent",
    "notes": "Server behavior; no shared control."
  },
  {
    "id": "map.canvas",
    "type": "state",
    "label": "3D village map",
    "source": "`Features/Map/MapScene.swift`, `SceneBuilder.swift`",
    "action": "Renders current world snapshot on 3D map",
    "status": "partial",
    "test_id": "map-canvas",
    "notes": "Web uses browser 3D renderer."
  },
  {
    "id": "map.zoom",
    "type": "slider",
    "label": "`map.mapZoom`",
    "source": "`ContentView`",
    "action": "Zoom map in/out",
    "status": "partial",
    "test_id": "map-zoom",
    "notes": ""
  },
  {
    "id": "map.street_view",
    "type": "toggle",
    "label": "`Street view`",
    "source": "`ContentView`",
    "action": "Toggle low-angle/street view mode",
    "status": "partial",
    "test_id": "map-street-view",
    "notes": "WebClient uses `label.streetView` key (localized); no Mac street-view camera parity proven."
  },
  {
    "id": "map.walk_around.enter",
    "type": "button",
    "label": "`map.walkAround`",
    "source": "`ContentView`",
    "action": "Enter walk-around mode",
    "status": "partial",
    "test_id": "map-walk-around",
    "notes": ""
  },
  {
    "id": "map.rotate.left",
    "type": "button",
    "label": "`map.rotate.left`",
    "source": "`ContentView` (`mapButton`)",
    "action": "Rotate map left",
    "status": "partial",
    "test_id": "map-rotate-left",
    "notes": ""
  },
  {
    "id": "map.rotate.right",
    "type": "button",
    "label": "`map.rotate.right`",
    "source": "`ContentView` (`mapButton`)",
    "action": "Rotate map right",
    "status": "partial",
    "test_id": "map-rotate-right",
    "notes": ""
  },
  {
    "id": "map.reset",
    "type": "button",
    "label": "`map.reset`",
    "source": "`ContentView` (`mapButton`)",
    "action": "Reset map orientation/view",
    "status": "partial",
    "test_id": "map-reset",
    "notes": ""
  },
  {
    "id": "map.close_popup",
    "type": "button",
    "label": "`map.close`",
    "source": "`ContentView`",
    "action": "Close map popup/meadow picker overlay",
    "status": "partial",
    "test_id": "map-close",
    "notes": "Used in multiple overlay contexts."
  },
  {
    "id": "map.select.entity",
    "type": "action",
    "label": "select house/building/person/animal",
    "source": "`MapScene` / `ContentView`",
    "action": "Select map entity and open details/focus",
    "status": "partial",
    "test_id": "map-select-entity",
    "notes": ""
  },
  {
    "id": "map.focus.entity",
    "type": "action",
    "label": "focus/go-to",
    "source": "`VillageTables` / detail controls",
    "action": "Focus map/camera on selected entity",
    "status": "partial",
    "test_id": "map-focus-entity",
    "notes": ""
  },
  {
    "id": "map.follow.worker.stop",
    "type": "button",
    "label": "`action.stop`",
    "source": "`ContentView`",
    "action": "Stop following worker on map",
    "status": "partial",
    "test_id": "map-follow-worker-stop",
    "notes": "Visible only while following worker."
  },
  {
    "id": "map.follow.queen.stop",
    "type": "button",
    "label": "`action.stop`",
    "source": "`ContentView`",
    "action": "Stop following queen on map",
    "status": "partial",
    "test_id": "map-follow-queen-stop",
    "notes": "Visible only while following queen."
  },
  {
    "id": "map.telephone_picker",
    "type": "picker/menu",
    "label": "telephone resident picker",
    "source": "`ContentView` (`telephoneResidentPicker`)",
    "action": "Pick resident for telephone interaction",
    "status": "partial",
    "test_id": "map-telephone-picker",
    "notes": ""
  },
  {
    "id": "map.meadow.menu",
    "type": "menu/state",
    "label": "meadow horse menu",
    "source": "`ContentView` (`MeadowHorseMenuCard`)",
    "action": "Open meadow/horse interaction menu",
    "status": "partial",
    "test_id": "map-meadow-menu",
    "notes": ""
  },
  {
    "id": "map.meadow.pet",
    "type": "button",
    "label": "`walk.meadow.pet`",
    "source": "`ContentView` / `MeadowHorseMenuCard`",
    "action": "Pet horse",
    "status": "partial",
    "test_id": "map-meadow-pet",
    "notes": ""
  },
  {
    "id": "map.meadow.brush",
    "type": "button",
    "label": "`walk.meadow.brush`",
    "source": "`ContentView` / `MeadowHorseMenuCard`",
    "action": "Brush horse",
    "status": "partial",
    "test_id": "map-meadow-brush",
    "notes": ""
  },
  {
    "id": "map.meadow.ride",
    "type": "button",
    "label": "`walk.meadow.ride`",
    "source": "`ContentView` / `MeadowHorseMenuCard`",
    "action": "Ride horse",
    "status": "partial",
    "test_id": "map-meadow-ride",
    "notes": ""
  },
  {
    "id": "map.meadow.dismount",
    "type": "button",
    "label": "`walk.meadow.dismount`",
    "source": "`ContentView`",
    "action": "Dismount horse",
    "status": "partial",
    "test_id": "map-meadow-dismount",
    "notes": "Visible in riding state."
  },
  {
    "id": "map.meadow.horse.rename",
    "type": "field/action",
    "label": "editable horse name",
    "source": "`ContentView` / `MeadowHorseMenuCard` (`EditableTableName`)",
    "action": "Rename meadow horse",
    "status": "partial",
    "test_id": "meadow-horse-rename",
    "notes": "Uses `controller.renameMeadowHorse`."
  },
  {
    "id": "tab.map",
    "type": "tab",
    "label": "`table.title.map`",
    "source": "`VillageTables.swift`",
    "action": "Show map tab",
    "status": "partial",
    "test_id": "tab-map",
    "notes": ""
  },
  {
    "id": "tab.workers",
    "type": "tab",
    "label": "`table.title.workers`",
    "source": "`VillageTables.swift`",
    "action": "Show workers/residents table",
    "status": "partial",
    "test_id": "tab-workers",
    "notes": ""
  },
  {
    "id": "tab.houses",
    "type": "tab",
    "label": "`table.title.houses`",
    "source": "`VillageTables.swift`",
    "action": "Show houses table",
    "status": "partial",
    "test_id": "tab-houses",
    "notes": ""
  },
  {
    "id": "tab.buildings",
    "type": "tab",
    "label": "`table.title.buildings`",
    "source": "`VillageTables.swift`",
    "action": "Show buildings table",
    "status": "partial",
    "test_id": "tab-buildings",
    "notes": ""
  },
  {
    "id": "tab.farms",
    "type": "tab",
    "label": "`table.title.farms`",
    "source": "`VillageTables.swift`",
    "action": "Show farms table",
    "status": "partial",
    "test_id": "tab-farms",
    "notes": ""
  },
  {
    "id": "tab.coops",
    "type": "tab",
    "label": "`table.title.coops`",
    "source": "`VillageTables.swift`",
    "action": "Show chicken coops/animals",
    "status": "partial",
    "test_id": "tab-coops",
    "notes": ""
  },
  {
    "id": "tab.castle",
    "type": "tab",
    "label": "`table.title.castle`",
    "source": "`VillageTables.swift`",
    "action": "Show castle/main building info",
    "status": "partial",
    "test_id": "tab-castle",
    "notes": ""
  },
  {
    "id": "tab.fair",
    "type": "tab",
    "label": "`table.title.fair`",
    "source": "`VillageTables.swift` / `FairTab.swift`",
    "action": "Show fair info/actions",
    "status": "partial",
    "test_id": "tab-fair",
    "notes": ""
  },
  {
    "id": "tab.events",
    "type": "tab",
    "label": "`table.title.events`",
    "source": "`VillageTables.swift`",
    "action": "Show event history",
    "status": "partial",
    "test_id": "tab-events",
    "notes": ""
  },
  {
    "id": "workers.hide_deceased",
    "type": "toggle",
    "label": "`Verberg overleden personen`",
    "source": "`VillageTables.swift`",
    "action": "Hide/show deceased residents",
    "status": "partial",
    "test_id": "workers-hide-deceased",
    "notes": ""
  },
  {
    "id": "workers.sort.workplace",
    "type": "button",
    "label": "`worker.sort.workplaceType`",
    "source": "`VillageTables.swift`",
    "action": "Sort by workplace/type",
    "status": "partial",
    "test_id": "workers-sort-workplace",
    "notes": ""
  },
  {
    "id": "workers.sort.home",
    "type": "button",
    "label": "`worker.sort.homeName`",
    "source": "`VillageTables.swift`",
    "action": "Sort by home",
    "status": "partial",
    "test_id": "workers-sort-home",
    "notes": ""
  },
  {
    "id": "workers.rename",
    "type": "field/action",
    "label": "editable name",
    "source": "`VillageTables.swift` (`EditableTableName`)",
    "action": "Rename worker when allowed",
    "status": "partial",
    "test_id": "workers-rename",
    "notes": "Disabled for dead/not allowed."
  },
  {
    "id": "workers.skills.expand",
    "type": "button",
    "label": "`resident.skills.more/fewer`",
    "source": "`VillageTables.swift`",
    "action": "Expand/collapse long skills list",
    "status": "partial",
    "test_id": "workers-skills-expand",
    "notes": ""
  },
  {
    "id": "workers.row.open_detail",
    "type": "action",
    "label": "row select",
    "source": "`VillageTables.swift` / `EntityDetails.swift`",
    "action": "Open worker detail panel",
    "status": "partial",
    "test_id": "workers-open-detail",
    "notes": ""
  },
  {
    "id": "workers.general_risk",
    "type": "slider",
    "label": "`village.risk.general`",
    "source": "`VillageTables.swift` (`RiskSlider`)",
    "action": "Adjust general village risk when allowed",
    "status": "partial",
    "test_id": "risk-general",
    "notes": ""
  },
  {
    "id": "worker.detail.follow",
    "type": "button",
    "label": "`Volg op kaart`",
    "source": "`EntityDetails.swift`",
    "action": "Follow worker on map",
    "status": "partial",
    "test_id": "worker-follow",
    "notes": "Disabled when dead/no position."
  },
  {
    "id": "worker.detail.floor",
    "type": "picker",
    "label": "`detail.floor.label`",
    "source": "`EntityDetails.swift`",
    "action": "Select floor/context in detail view",
    "status": "partial",
    "test_id": "worker-detail-floor",
    "notes": ""
  },
  {
    "id": "house.rename",
    "type": "field/action",
    "label": "editable house name",
    "source": "`VillageTables.swift`",
    "action": "Rename house when allowed",
    "status": "partial",
    "test_id": "house-rename",
    "notes": ""
  },
  {
    "id": "house.risk",
    "type": "slider",
    "label": "`house.card.riskSetting`",
    "source": "`VillageTables.swift`",
    "action": "Adjust house risk when allowed",
    "status": "partial",
    "test_id": "house-risk",
    "notes": ""
  },
  {
    "id": "house.add_cat",
    "type": "button/action",
    "label": "add cat",
    "source": "`VillageTables.swift` (`AddCatButton`)",
    "action": "Add cat to house when allowed",
    "status": "partial",
    "test_id": "house-add-cat",
    "notes": ""
  },
  {
    "id": "building.rename",
    "type": "field/action",
    "label": "editable building name",
    "source": "`VillageTables.swift`",
    "action": "Rename building/farm when allowed",
    "status": "partial",
    "test_id": "building-rename",
    "notes": ""
  },
  {
    "id": "farm.type",
    "type": "picker/action",
    "label": "farm type",
    "source": "`VillageTables.swift` (`FarmTypePicker`), `EntityDetails.swift`",
    "action": "Change/select farm type where allowed",
    "status": "partial",
    "test_id": "farm-type",
    "notes": ""
  },
  {
    "id": "farm.view",
    "type": "picker",
    "label": "`Weergave`",
    "source": "`EntityDetails.swift`",
    "action": "Switch farm/barn view",
    "status": "partial",
    "test_id": "farm-view",
    "notes": ""
  },
  {
    "id": "building.appearance.layout",
    "type": "picker/menu",
    "label": "`Indeling`",
    "source": "`EntityDetails.swift`",
    "action": "Change house layout/appearance",
    "status": "partial",
    "test_id": "building-layout",
    "notes": ""
  },
  {
    "id": "building.appearance.style",
    "type": "picker/menu",
    "label": "`Huisstijl`",
    "source": "`EntityDetails.swift`",
    "action": "Change house style",
    "status": "partial",
    "test_id": "building-style",
    "notes": ""
  },
  {
    "id": "building.appearance.wall_color",
    "type": "color picker",
    "label": "wall color",
    "source": "`EntityDetails.swift`",
    "action": "Change wall color",
    "status": "partial",
    "test_id": "building-wall-color",
    "notes": ""
  },
  {
    "id": "building.appearance.roof_color",
    "type": "color picker",
    "label": "roof color",
    "source": "`EntityDetails.swift`",
    "action": "Change roof color",
    "status": "partial",
    "test_id": "building-roof-color",
    "notes": ""
  },
  {
    "id": "coop.new",
    "type": "button",
    "label": "`+ Nieuw kippenhok`",
    "source": "`VillageTables.swift`",
    "action": "Create new chicken coop when available",
    "status": "partial",
    "test_id": "coop-new",
    "notes": ""
  },
  {
    "id": "coop.rename",
    "type": "field/action",
    "label": "editable coop name",
    "source": "`VillageTables.swift`",
    "action": "Rename coop",
    "status": "partial",
    "test_id": "coop-rename",
    "notes": ""
  },
  {
    "id": "coop.add_rooster",
    "type": "button",
    "label": "`Haan toevoegen`",
    "source": "`VillageTables.swift`",
    "action": "Add rooster",
    "status": "partial",
    "test_id": "coop-add-rooster",
    "notes": ""
  },
  {
    "id": "coop.add_hen",
    "type": "button",
    "label": "`Hen toevoegen`",
    "source": "`VillageTables.swift`",
    "action": "Add hen",
    "status": "partial",
    "test_id": "coop-add-hen",
    "notes": ""
  },
  {
    "id": "coop.add_mother",
    "type": "button/action",
    "label": "`coop.add.mother`",
    "source": "`VillageTables.swift`",
    "action": "Assign/add mother relation",
    "status": "partial",
    "test_id": "coop-add-mother",
    "notes": ""
  },
  {
    "id": "coop.add_chick",
    "type": "menu/button",
    "label": "`Kuiken toevoegen`",
    "source": "`VillageTables.swift`",
    "action": "Add chick (choose mother)",
    "status": "partial",
    "test_id": "coop-add-chick",
    "notes": ""
  },
  {
    "id": "coop.delete",
    "type": "button",
    "label": "destructive delete action",
    "source": "`VillageTables.swift`",
    "action": "Delete coop when allowed",
    "status": "partial",
    "test_id": "coop-delete",
    "notes": "Destructive."
  },
  {
    "id": "animal.rename",
    "type": "field/action",
    "label": "editable animal name",
    "source": "`VillageTables.swift`",
    "action": "Rename animal when allowed",
    "status": "partial",
    "test_id": "animal-rename",
    "notes": ""
  },
  {
    "id": "castle.rename",
    "type": "field/action",
    "label": "castle name",
    "source": "`VillageTables.swift`",
    "action": "Rename castle/main building",
    "status": "partial",
    "test_id": "castle-rename",
    "notes": ""
  },
  {
    "id": "castle.go_to_queen",
    "type": "button",
    "label": "go to queen",
    "source": "`VillageTables.swift`",
    "action": "Focus/open queen details",
    "status": "partial",
    "test_id": "castle-go-queen",
    "notes": ""
  },
  {
    "id": "castle.go_to_jester",
    "type": "button",
    "label": "go to jester",
    "source": "`VillageTables.swift`",
    "action": "Focus/open jester details",
    "status": "partial",
    "test_id": "castle-go-jester",
    "notes": ""
  },
  {
    "id": "castle.rename_queen",
    "type": "field/action",
    "label": "editable queen name",
    "source": "`VillageTables.swift`",
    "action": "Rename queen when allowed",
    "status": "partial",
    "test_id": "queen-rename",
    "notes": ""
  },
  {
    "id": "castle.rename_castle",
    "type": "field/action",
    "label": "editable castle name",
    "source": "`VillageTables.swift`",
    "action": "Rename castle/main building when allowed",
    "status": "partial",
    "test_id": "castle-rename-main",
    "notes": ""
  },
  {
    "id": "cat.rename",
    "type": "field/action",
    "label": "editable cat name",
    "source": "`VillageTables.swift` (`CatEditor` / `EditableTableName`)",
    "action": "Rename cat when allowed",
    "status": "partial",
    "test_id": "cat-rename",
    "notes": ""
  },
  {
    "id": "coop.animal.rename",
    "type": "field/action",
    "label": "editable coop animal name",
    "source": "`VillageTables.swift` (`CoopAnimalEditor`)",
    "action": "Rename chicken/rooster/hen/chick when allowed",
    "status": "partial",
    "test_id": "coop-animal-rename",
    "notes": ""
  },
  {
    "id": "fair.attraction.rename",
    "type": "field/action",
    "label": "editable fair attraction name",
    "source": "`FairTab.swift` (`EditableTableName`)",
    "action": "Rename fair attraction when allowed",
    "status": "partial",
    "test_id": "fair-attraction-rename",
    "notes": ""
  },
  {
    "id": "fair.search_name",
    "type": "field",
    "label": "`fair.searchName` key context",
    "source": "`FairTab.swift`",
    "action": "Edit/search name input for fair",
    "status": "partial",
    "test_id": "fair-search-name",
    "notes": ""
  },
  {
    "id": "fair.cancel",
    "type": "button",
    "label": "cancel",
    "source": "`FairTab.swift`",
    "action": "Cancel fair edit/action",
    "status": "partial",
    "test_id": "fair-cancel",
    "notes": ""
  },
  {
    "id": "events.filter.severity",
    "type": "picker",
    "label": "`Severity filter`",
    "source": "`VillageTables.swift`",
    "action": "Filter events by severity",
    "status": "partial",
    "test_id": "events-filter-severity",
    "notes": ""
  },
  {
    "id": "events.filter.type",
    "type": "picker",
    "label": "`Event type`",
    "source": "`VillageTables.swift`",
    "action": "Filter events by type",
    "status": "partial",
    "test_id": "events-filter-type",
    "notes": "WebClient options/list labels now rendered via existing `event.kind.*` locale keys (engine-type mapping in WebClient); real select has `data-testid` (build+parity-id verified 2026-12-30)."
  },
  {
    "id": "events.load_more",
    "type": "button",
    "label": "`Load more`",
    "source": "`VillageTables.swift`",
    "action": "Load more event rows",
    "status": "partial",
    "test_id": "events-load-more",
    "notes": ""
  },
  {
    "id": "events.goto_building",
    "type": "button",
    "label": "`Ga naar gebouw`",
    "source": "`VillageTables.swift`",
    "action": "Navigate from event to related building/house",
    "status": "partial",
    "test_id": "events-goto-building",
    "notes": ""
  },
  {
    "id": "events.table.day",
    "type": "column",
    "label": "`events.table.day`",
    "source": "`VillageTables.swift`",
    "action": "Event day column",
    "status": "partial",
    "test_id": "events-col-day",
    "notes": ""
  },
  {
    "id": "events.table.time",
    "type": "column",
    "label": "`Tijd`",
    "source": "`VillageTables.swift`",
    "action": "Event time column",
    "status": "partial",
    "test_id": "events-col-time",
    "notes": ""
  },
  {
    "id": "events.table.severity",
    "type": "column",
    "label": "`events.table.severity`",
    "source": "`VillageTables.swift`",
    "action": "Event severity column",
    "status": "partial",
    "test_id": "events-col-severity",
    "notes": ""
  },
  {
    "id": "events.table.details",
    "type": "column",
    "label": "`events.table.details`",
    "source": "`VillageTables.swift`",
    "action": "Event details column",
    "status": "partial",
    "test_id": "events-col-details",
    "notes": ""
  },
  {
    "id": "settings.title",
    "type": "state",
    "label": "`settings.sheet.title`",
    "source": "`SettingsSheet`",
    "action": "Settings title shown",
    "status": "partial",
    "test_id": "settings-title",
    "notes": ""
  },
  {
    "id": "settings.close",
    "type": "button",
    "label": "close button",
    "source": "`SettingsSheet` (`PopupCloseButton`)",
    "action": "Close settings",
    "status": "partial",
    "test_id": "settings-close",
    "notes": ""
  },
  {
    "id": "settings.style",
    "type": "picker",
    "label": "`Beeldstijl`",
    "source": "`SettingsSheet`",
    "action": "Change visual style",
    "status": "partial",
    "test_id": "settings-style",
    "notes": ""
  },
  {
    "id": "settings.language",
    "type": "picker",
    "label": "`Taal`",
    "source": "`SettingsSheet`",
    "action": "Change UI language",
    "status": "partial",
    "test_id": "settings-language",
    "notes": "Web local per browser/device."
  },
  {
    "id": "settings.sound",
    "type": "toggle",
    "label": "`Geluidseffecten`",
    "source": "`SettingsSheet`",
    "action": "Enable/disable sounds",
    "status": "partial",
    "test_id": "settings-sound",
    "notes": "Web local per browser/device."
  },
  {
    "id": "settings.hunt_animals",
    "type": "toggle",
    "label": "`hunt.setting.title`",
    "source": "`SettingsSheet`",
    "action": "Enable/disable animal hunting setting",
    "status": "partial",
    "test_id": "settings-hunt-animals",
    "notes": ""
  },
  {
    "id": "settings.immigration",
    "type": "toggle",
    "label": "`Immigration`",
    "source": "`SettingsSheet`",
    "action": "Enable/disable immigration",
    "status": "partial",
    "test_id": "settings-immigration",
    "notes": ""
  },
  {
    "id": "settings.strictness",
    "type": "slider",
    "label": "`settings.strictness.label`",
    "source": "`SettingsSheet` / `QueenStrictnessSlider`",
    "action": "Adjust queen strictness",
    "status": "partial",
    "test_id": "settings-strictness",
    "notes": ""
  },
  {
    "id": "settings.risk.general",
    "type": "slider",
    "label": "`settings.risk.general`",
    "source": "`SettingsSheet`",
    "action": "Adjust general risk",
    "status": "partial",
    "test_id": "settings-risk-general",
    "notes": ""
  },
  {
    "id": "settings.risk.household",
    "type": "slider",
    "label": "`settings.risk.household`",
    "source": "`SettingsSheet`",
    "action": "Adjust per-household risk",
    "status": "partial",
    "test_id": "settings-risk-household",
    "notes": ""
  },
  {
    "id": "settings.multiplayer.open",
    "type": "toggle",
    "label": "`settings.multi.open`",
    "source": "`SettingsSheet`",
    "action": "Open/close multiplayer/LAN setting",
    "status": "partial",
    "test_id": "settings-multiplayer-open",
    "notes": "Only where applicable by mode."
  },
  {
    "id": "settings.multiplayer.status",
    "type": "state",
    "label": "hosting/connected status",
    "source": "`SettingsSheet`",
    "action": "Show multiplayer host/client status",
    "status": "partial",
    "test_id": "settings-multiplayer-status",
    "notes": ""
  },
  {
    "id": "settings.multiplayer.disconnect",
    "type": "button",
    "label": "`settings.multi.disconnect`",
    "source": "`SettingsSheet`",
    "action": "Disconnect/stop multiplayer",
    "status": "partial",
    "test_id": "settings-multiplayer-disconnect",
    "notes": ""
  },
  {
    "id": "settings.multiplayer.retry",
    "type": "button",
    "label": "`settings.multi.retry`",
    "source": "`SettingsSheet`",
    "action": "Retry multiplayer connection",
    "status": "partial",
    "test_id": "settings-multiplayer-retry",
    "notes": ""
  },
  {
    "id": "settings.multiplayer.close",
    "type": "button",
    "label": "`action.close`",
    "source": "`SettingsSheet`",
    "action": "Close multiplayer dialog",
    "status": "partial",
    "test_id": "settings-multiplayer-close",
    "notes": ""
  },
  {
    "id": "settings.multiplayer.cancel",
    "type": "button",
    "label": "`action.cancel`",
    "source": "`SettingsSheet`",
    "action": "Cancel multiplayer action",
    "status": "partial",
    "test_id": "settings-multiplayer-cancel",
    "notes": ""
  },
  {
    "id": "settings.local_dialogue.enabled",
    "type": "toggle",
    "label": "`Slimme praatjes (AI)`",
    "source": "`Application/LocalDialogueSettingsView.swift`",
    "action": "Enable/disable local AI dialogue",
    "status": "partial",
    "test_id": "settings-local-dialogue-enabled",
    "notes": ""
  },
  {
    "id": "settings.local_dialogue.choose_model",
    "type": "button",
    "label": "`Kies AI-bestand`",
    "source": "`Application/LocalDialogueSettingsView.swift`",
    "action": "Choose local AI model file",
    "status": "partial",
    "test_id": "settings-local-dialogue-model",
    "notes": ""
  },
  {
    "id": "settings.local_dialogue.choose_program",
    "type": "button",
    "label": "`Kies AI-programma`",
    "source": "`Application/LocalDialogueSettingsView.swift`",
    "action": "Choose local AI program",
    "status": "partial",
    "test_id": "settings-local-dialogue-program",
    "notes": ""
  },
  {
    "id": "settings.local_dialogue.disable",
    "type": "button",
    "label": "`Zet slimme praatjes uit`",
    "source": "`Application/LocalDialogueSettingsView.swift`",
    "action": "Turn off local AI dialogue",
    "status": "partial",
    "test_id": "settings-local-dialogue-disable",
    "notes": ""
  },
  {
    "id": "settings.event_subscription",
    "type": "toggle",
    "label": "`EventPresentation.key(kind)`",
    "source": "`SettingsSheet`",
    "action": "Subscribe/unsubscribe per event type",
    "status": "partial",
    "test_id": "settings-event-subscription",
    "notes": "One row per event type."
  },
  {
    "id": "settings.event_severity",
    "type": "picker",
    "label": "`settings.event.severity`",
    "source": "`SettingsSheet`",
    "action": "Override severity per event type",
    "status": "partial",
    "test_id": "settings-event-severity",
    "notes": ""
  },
  {
    "id": "detail.close",
    "type": "button",
    "label": "popup close",
    "source": "`EntityDetails.swift` (`PopupCloseButton`)",
    "action": "Close detail panel",
    "status": "partial",
    "test_id": "detail-close",
    "notes": ""
  },
  {
    "id": "detail.entity",
    "type": "state",
    "label": "entity details panel",
    "source": "`Features/WorldViews/EntityDetails.swift`",
    "action": "Shows selected resident/house/building/farm/coop/castle details",
    "status": "partial",
    "test_id": "detail-entity",
    "notes": ""
  },
  {
    "id": "detail.mood",
    "type": "state",
    "label": "mood presentation",
    "source": "`Features/WorldViews/PersonMoodPresentation.swift`",
    "action": "Shows mood/status indicators",
    "status": "partial",
    "test_id": "detail-mood",
    "notes": ""
  },
  {
    "id": "detail.risk_slider",
    "type": "slider",
    "label": "risk slider",
    "source": "`Features/WorldViews/RiskSlider.swift`",
    "action": "Adjust risk where permitted",
    "status": "partial",
    "test_id": "detail-risk-slider",
    "notes": ""
  },
  {
    "id": "detail.farm",
    "type": "state",
    "label": "farm details",
    "source": "`Features/WorldViews/FarmPresentation.swift`",
    "action": "Farm-specific details/visuals",
    "status": "partial",
    "test_id": "detail-farm",
    "notes": ""
  },
  {
    "id": "detail.fair",
    "type": "state",
    "label": "fair details",
    "source": "`Features/WorldViews/FairTab.swift`",
    "action": "Fair-specific details/actions",
    "status": "partial",
    "test_id": "detail-fair",
    "notes": ""
  },
  {
    "id": "walk.enter",
    "type": "action",
    "label": "enter walk mode",
    "source": "`WalkMode.swift` / `ContentView`",
    "action": "Enter walk-around mode",
    "status": "partial",
    "test_id": "walk-enter",
    "notes": ""
  },
  {
    "id": "walk.back_to_map",
    "type": "button",
    "label": "`walk.control.backToMap`",
    "source": "`WalkMode.swift`",
    "action": "Return to map",
    "status": "partial",
    "test_id": "walk-back-to-map",
    "notes": ""
  },
  {
    "id": "walk.go_outside",
    "type": "button",
    "label": "`walk.control.goOutside`",
    "source": "`WalkMode.swift`",
    "action": "Leave interior to outside",
    "status": "partial",
    "test_id": "walk-go-outside",
    "notes": ""
  },
  {
    "id": "walk.toggle_perspective",
    "type": "button",
    "label": "first/third person",
    "source": "`WalkMode.swift`",
    "action": "Toggle walk camera perspective",
    "status": "partial",
    "test_id": "walk-toggle-perspective",
    "notes": ""
  },
  {
    "id": "walk.jump",
    "type": "button",
    "label": "`walk.control.jump`",
    "source": "`WalkMode.swift`",
    "action": "Jump action",
    "status": "partial",
    "test_id": "walk-jump",
    "notes": ""
  },
  {
    "id": "walk.wave",
    "type": "button",
    "label": "`walk.control.wave`",
    "source": "`WalkMode.swift`",
    "action": "Wave action",
    "status": "partial",
    "test_id": "walk-wave",
    "notes": ""
  },
  {
    "id": "walk.zoom",
    "type": "slider",
    "label": "zoom",
    "source": "`WalkMode.swift`",
    "action": "Adjust walk camera zoom",
    "status": "partial",
    "test_id": "walk-zoom",
    "notes": ""
  },
  {
    "id": "walk.bus.choose",
    "type": "button",
    "label": "`walk.bus.choose`",
    "source": "`WalkBusRoute.swift`",
    "action": "Choose bus ride option",
    "status": "partial",
    "test_id": "walk-bus-choose",
    "notes": ""
  },
  {
    "id": "walk.bus.close",
    "type": "button",
    "label": "popup close",
    "source": "`WalkBusRoute.swift`",
    "action": "Close bus UI",
    "status": "partial",
    "test_id": "walk-bus-close",
    "notes": ""
  },
  {
    "id": "walk.bus.passenger.souvenir",
    "type": "state",
    "label": "carried fair souvenir",
    "source": "`WalkBusRideScene.swift`",
    "action": "Show a passenger's current souvenir",
    "status": "missing",
    "test_id": "walk-bus-passenger-souvenir",
    "notes": "Refresh when the snapshot changes; Mac presentation awaits interactive validation."
  },
  {
    "id": "walk.train.close",
    "type": "button",
    "label": "popup close",
    "source": "`WalkTrainRoute.swift`",
    "action": "Close train UI",
    "status": "partial",
    "test_id": "walk-train-close",
    "notes": ""
  },
  {
    "id": "walk.newspaper.open",
    "type": "button",
    "label": "newspaper action",
    "source": "`WalkNewspaperView.swift`",
    "action": "Open newspaper",
    "status": "partial",
    "test_id": "walk-newspaper-open",
    "notes": ""
  },
  {
    "id": "walk.newspaper.close",
    "type": "button",
    "label": "popup close",
    "source": "`WalkNewspaperView.swift`",
    "action": "Close newspaper",
    "status": "partial",
    "test_id": "walk-newspaper-close",
    "notes": ""
  },
  {
    "id": "walk.scavenger_hunt.open",
    "type": "button",
    "label": "scavenger hunt button",
    "source": "`Features/ScavengerHunt/WalkScavengerHuntViews.swift`",
    "action": "Open scavenger hunt UI",
    "status": "partial",
    "test_id": "walk-scavenger-open",
    "notes": ""
  },
  {
    "id": "walk.scavenger_hunt.close",
    "type": "button",
    "label": "close",
    "source": "`Features/ScavengerHunt/WalkScavengerHuntViews.swift`",
    "action": "Close scavenger hunt UI",
    "status": "partial",
    "test_id": "walk-scavenger-close",
    "notes": ""
  },
  {
    "id": "walk.commerce.close",
    "type": "button",
    "label": "popup close",
    "source": "`WalkCommerceViews.swift`",
    "action": "Close commerce dialog",
    "status": "partial",
    "test_id": "walk-commerce-close",
    "notes": ""
  },
  {
    "id": "walk.commerce.quantity",
    "type": "field/picker",
    "label": "`quantity` / `walk.quantity.maximum`",
    "source": "`WalkCommerceViews.swift` (`WalkQuantityPicker`)",
    "action": "Set quantity; quick max",
    "status": "partial",
    "test_id": "walk-commerce-quantity",
    "notes": ""
  },
  {
    "id": "walk.commerce.buy",
    "type": "button",
    "label": "`walk.purchase.buy`",
    "source": "`WalkCommerceViews.swift`",
    "action": "Buy selected item",
    "status": "partial",
    "test_id": "walk-commerce-buy",
    "notes": ""
  },
  {
    "id": "walk.backpack.create",
    "type": "button",
    "label": "`Maak een lege rugzak aan`",
    "source": "`WalkCommerceViews.swift`",
    "action": "Create empty backpack",
    "status": "partial",
    "test_id": "walk-backpack-create",
    "notes": ""
  },
  {
    "id": "walk.storage.close",
    "type": "button",
    "label": "popup close",
    "source": "`WalkHouseStorageView.swift`",
    "action": "Close storage dialog",
    "status": "partial",
    "test_id": "walk-storage-close",
    "notes": ""
  },
  {
    "id": "walk.storage.quantity",
    "type": "picker",
    "label": "quantity",
    "source": "`WalkHouseStorageView.swift` (`WalkQuantityPicker`)",
    "action": "Set transfer quantity",
    "status": "partial",
    "test_id": "walk-storage-quantity",
    "notes": ""
  },
  {
    "id": "walk.storage.take",
    "type": "button",
    "label": "`walk.storage.take`",
    "source": "`WalkHouseStorageView.swift`",
    "action": "Take item/food from storage",
    "status": "partial",
    "test_id": "walk-storage-take",
    "notes": ""
  },
  {
    "id": "walk.storage.deposit",
    "type": "button",
    "label": "`walk.storage.deposit`",
    "source": "`WalkHouseStorageView.swift`",
    "action": "Deposit item/food into storage",
    "status": "partial",
    "test_id": "walk-storage-deposit",
    "notes": ""
  },
  {
    "id": "walk.hotel.book",
    "type": "button",
    "label": "`hotel.booking.action`",
    "source": "`WalkHotelInterior.swift`",
    "action": "Book hotel room",
    "status": "partial",
    "test_id": "walk-hotel-book",
    "notes": ""
  },
  {
    "id": "walk.hotel.floor",
    "type": "picker/button",
    "label": "`hotel.floor.label`",
    "source": "`WalkHotelInterior.swift`",
    "action": "Choose hotel floor",
    "status": "partial",
    "test_id": "walk-hotel-floor",
    "notes": ""
  },
  {
    "id": "walk.castle.leave_carriage",
    "type": "button",
    "label": "`castle.carriage.leave`",
    "source": "`WalkCastleInterior.swift`",
    "action": "Leave carriage in castle context",
    "status": "partial",
    "test_id": "walk-castle-leave-carriage",
    "notes": ""
  },
  {
    "id": "castle.room.navigate",
    "type": "button",
    "label": "room/door/stairs labels",
    "source": "`CastleInterior.swift`",
    "action": "Navigate castle room/stair/door target",
    "status": "partial",
    "test_id": "castle-room-navigate",
    "notes": ""
  },
  {
    "id": "castle.jester.go",
    "type": "button",
    "label": "jester room title",
    "source": "`CastleInterior.swift`",
    "action": "Go to jester location",
    "status": "partial",
    "test_id": "castle-jester-go",
    "notes": ""
  },
  {
    "id": "castle.groom.go",
    "type": "button",
    "label": "groom place title",
    "source": "`CastleInterior.swift`",
    "action": "Go to groom location",
    "status": "partial",
    "test_id": "castle-groom-go",
    "notes": ""
  },
  {
    "id": "castle.queen_activity.open",
    "type": "button",
    "label": "queen activity text",
    "source": "`CastleInterior.swift`",
    "action": "Open queen destination/activity",
    "status": "partial",
    "test_id": "castle-queen-activity",
    "notes": ""
  },
  {
    "id": "walk.crafting.item",
    "type": "picker",
    "label": "`walk.crafting.item`",
    "source": "`WalkBuildingInterior.swift`",
    "action": "Select crafting item",
    "status": "partial",
    "test_id": "walk-crafting-item",
    "notes": ""
  },
  {
    "id": "walk.crafting.stop_lose_materials",
    "type": "button",
    "label": "`walk.crafting.stopLoseMaterials`",
    "source": "`WalkBuildingInterior.swift`",
    "action": "Stop crafting and accept material loss warning",
    "status": "partial",
    "test_id": "walk-crafting-stop",
    "notes": ""
  },
  {
    "id": "walk.crafting.close_workbench",
    "type": "button",
    "label": "`action.closeWorkbench`",
    "source": "`WalkBuildingInterior.swift`",
    "action": "Close workbench",
    "status": "partial",
    "test_id": "walk-crafting-close",
    "notes": ""
  },
  {
    "id": "walk.workbench.action",
    "type": "button",
    "label": "craft action (dynamic)",
    "source": "`WalkBuildingInterior.swift`",
    "action": "Start/continue crafting action",
    "status": "partial",
    "test_id": "walk-workbench-action",
    "notes": ""
  },
  {
    "id": "walk.interior.floor",
    "type": "picker",
    "label": "`house.floor.label` / `workplace.floor.label`",
    "source": "`BuildingInterior.swift`, `WorkplaceInterior.swift`",
    "action": "Switch floor in interior",
    "status": "partial",
    "test_id": "walk-interior-floor",
    "notes": ""
  },
  {
    "id": "walk.interior.floor_prev",
    "type": "button",
    "label": "`Vorige verdieping`",
    "source": "`BuildingInterior.swift`",
    "action": "Go to previous floor",
    "status": "partial",
    "test_id": "walk-floor-prev",
    "notes": ""
  },
  {
    "id": "walk.interior.floor_next",
    "type": "button",
    "label": "`Volgende verdieping`",
    "source": "`BuildingInterior.swift`",
    "action": "Go to next floor",
    "status": "partial",
    "test_id": "walk-floor-next",
    "notes": ""
  },
  {
    "id": "walk.interior.view",
    "type": "picker",
    "label": "`View`",
    "source": "`WorkplaceInterior.swift`",
    "action": "Switch interior/barn view",
    "status": "partial",
    "test_id": "walk-interior-view",
    "notes": ""
  },
  {
    "id": "walk.meadow.interior.view",
    "type": "picker",
    "label": "`Weergave`",
    "source": "`Features/Map/MeadowInteriorScene.swift`",
    "action": "Switch meadow interior/barn view",
    "status": "partial",
    "test_id": "walk-meadow-view",
    "notes": ""
  },
  {
    "id": "walk.interior.reset",
    "type": "button",
    "label": "reset camera/view",
    "source": "`BuildingInterior.swift`",
    "action": "Reset interior camera/view",
    "status": "partial",
    "test_id": "walk-interior-reset",
    "notes": ""
  },
  {
    "id": "walk.conversation.close",
    "type": "button",
    "label": "`Sluit`",
    "source": "`WalkAroundConversation.swift`",
    "action": "Close conversation",
    "status": "partial",
    "test_id": "walk-conversation-close",
    "notes": ""
  },
  {
    "id": "walk.conversation.bye",
    "type": "button",
    "label": "bye label (localized)",
    "source": "`WalkAroundConversation.swift`",
    "action": "End conversation politely",
    "status": "partial",
    "test_id": "walk-conversation-bye",
    "notes": ""
  },
  {
    "id": "walk.gift.quantity",
    "type": "picker",
    "label": "gift quantity",
    "source": "`WalkAroundConversation.swift`",
    "action": "Choose gift quantity",
    "status": "partial",
    "test_id": "walk-gift-quantity",
    "notes": ""
  },
  {
    "id": "walk.gift.give",
    "type": "button",
    "label": "`walk.gift.give`",
    "source": "`WalkAroundConversation.swift`",
    "action": "Give gift",
    "status": "partial",
    "test_id": "walk-gift-give",
    "notes": ""
  },
  {
    "id": "walk.visitor.sex",
    "type": "picker",
    "label": "`visitor.profile.sex`",
    "source": "`WalkVisitorSettings.swift`",
    "action": "Set visitor sex/profile",
    "status": "partial",
    "test_id": "walk-visitor-sex",
    "notes": ""
  },
  {
    "id": "walk.visitor.skin",
    "type": "picker",
    "label": "`visitor.settings.skin`",
    "source": "`WalkVisitorSettings.swift`",
    "action": "Set visitor skin",
    "status": "partial",
    "test_id": "walk-visitor-skin",
    "notes": ""
  },
  {
    "id": "walk.visitor.hair",
    "type": "color picker",
    "label": "`visitor.settings.hair`",
    "source": "`WalkVisitorSettings.swift`",
    "action": "Set visitor hair color",
    "status": "partial",
    "test_id": "walk-visitor-hair",
    "notes": ""
  },
  {
    "id": "walk.visitor.clothes",
    "type": "color picker",
    "label": "`visitor.settings.clothes`",
    "source": "`WalkVisitorSettings.swift`",
    "action": "Set visitor clothes color",
    "status": "partial",
    "test_id": "walk-visitor-clothes",
    "notes": ""
  },
  {
    "id": "walk.visitor.view",
    "type": "picker",
    "label": "`visitor.settings.view`",
    "source": "`WalkVisitorSettings.swift`",
    "action": "Set walk perspective preference",
    "status": "partial",
    "test_id": "walk-visitor-view",
    "notes": ""
  },
  {
    "id": "map.state.loading",
    "type": "state",
    "label": "loading/empty map",
    "source": "`ContentView` / map scene",
    "action": "Map unavailable/loading state",
    "status": "partial",
    "test_id": "map-state-loading",
    "notes": ""
  },
  {
    "id": "map.state.selected_entity",
    "type": "state",
    "label": "selected entity highlight",
    "source": "`MapScene` / selection state",
    "action": "Selected entity is visibly highlighted and detail panel opened",
    "status": "partial",
    "test_id": "map-selected-entity",
    "notes": "Renderer differs; behavior same."
  },
  {
    "id": "map.state.following_worker",
    "type": "state",
    "label": "following worker",
    "source": "`ContentView`",
    "action": "Follow mode active indicator + stop action",
    "status": "partial",
    "test_id": "map-following-worker",
    "notes": ""
  },
  {
    "id": "map.state.following_queen",
    "type": "state",
    "label": "following queen",
    "source": "`ContentView`",
    "action": "Follow mode active indicator + stop action",
    "status": "partial",
    "test_id": "map-following-queen",
    "notes": ""
  },
  {
    "id": "map.overlay.house_details",
    "type": "state",
    "label": "house/building popup",
    "source": "`ContentView` / details",
    "action": "Selecting building opens details/overlay",
    "status": "partial",
    "test_id": "map-overlay-building",
    "notes": ""
  },
  {
    "id": "map.overlay.meadow",
    "type": "state",
    "label": "meadow menu overlay",
    "source": "`ContentView`",
    "action": "Meadow/horse overlay shown when meadow selected",
    "status": "partial",
    "test_id": "map-overlay-meadow",
    "notes": ""
  },
  {
    "id": "map.overlay.telephone",
    "type": "state",
    "label": "telephone picker overlay",
    "source": "`ContentView`",
    "action": "Telephone interaction overlay",
    "status": "partial",
    "test_id": "map-overlay-telephone",
    "notes": ""
  },
  {
    "id": "map.input.drag_rotate",
    "type": "action",
    "label": "drag rotate/pan",
    "source": "`MapScene` interaction",
    "action": "Drag gesture rotates/pans map (platform equivalent)",
    "status": "partial",
    "test_id": "map-drag",
    "notes": "Web supports touch/mouse drag."
  },
  {
    "id": "map.input.zoom_gesture",
    "type": "action",
    "label": "pinch/wheel zoom",
    "source": "`MapScene` interaction",
    "action": "Zoom gesture changes map zoom",
    "status": "partial",
    "test_id": "map-zoom-gesture",
    "notes": "Web supports pinch/wheel."
  },
  {
    "id": "map.input.tap_select",
    "type": "action",
    "label": "tap/click select",
    "source": "`MapScene` interaction",
    "action": "Tap/click selects entity",
    "status": "partial",
    "test_id": "map-tap-select",
    "notes": ""
  }
];

test.describe('UI parity manifest (generated)', () => {
  test('manifest has rows', async () => {
    expect(rows.length).toBeGreaterThan(0);
  });

  for (const row of rows) {
    const title = `${row.id} [${row.status}] ${row.test_id} :: ${row.label}`;
    const run = row.status === 'done' ? test : test.fixme;
    run(title, async ({ page }) => {
      await page.goto('/');
      const loc = page.getByTestId(row.test_id);
      await expect(loc.first(), row.id).toBeAttached();
    });
  }
});

# Config-inventaris

Statusoverzicht van config-achtige waarden.

## Bron/configuratie (nu)

- **App/game config (YAML, bron):** `Shared/Sources/Shared/Resources/game-config.yml`
  - `global.app` (taal/default difficulty)
  - `global.visitor_defaults` (default naam/sex/skin/hair/clothes)
  - `global.names` (mannelijke/vrouwelijke/haan/hen namenlijsten)
  - `difficulties.default/laag/middel/hoog` (start/simulatie presets; default + overrides)
  - Balance/regelwaarden als top-level secties met sub-blokken (o.a. `time_and_calendar`, `queen`, `chicken`, `cat`, `newspaper`, `risk`, etc.)
- **Balance-debug testconfig (blijft apart):** `start-values.md` (gebruikt door `scripts/balance-debug.sh`)

## Runtime gebruikt

- `difficulties` + `global.app.default_difficulty` → startconfig in `App/.../EngineController.swift` / `GameCore/.../GameStartConfiguration.swift` / `World.init`.
- Balance/regelwaarden uit YAML → toegepast op `GameCore.Balance` via `GameCore/.../BalanceConfigApplier.swift` bij app-start.
- `start-values.md` → gebruikt door `scripts/balance-debug.sh` (bewust los van app-config).

## Nog niet (volledig) runtime-gewired

- `global.visitor_defaults` en `global.names` staan in YAML, maar worden nog niet overal gebruikt door runtime-code:
  - Visitor defaults vallen deels nog terug op hardcoded waarden in `Persistence/StoreModels.swift` en `App/Preferences.swift`.
  - Namenlijsten worden nog hardcoded gebruikt in `GameCore` (`PersonNames.swift`, `World.swift`, `Population.swift`) en `BuildingNames.swift`.
- Speciale mapping/skip in balance-applier:
  - `marketPriorityKinds` (enum-lijst) wordt niet uit YAML overschreven.
  - `defaultCollapseAfterDays` loopt via bestaande debug override-hook.

## Bewust niet als vrije YAML-config omgezet

- Spelregels/besluiten uit D-log (structuur/logica) en codegedrag zelf; YAML bevat nu vooral waarden/parameters.
- UI-teksten/localization (`*.lproj`), layout/positie-opzet, en veel Preferences/UserDefaults-instellingen staan nog in code/UserDefaults.

# Config-inventaris

Statusoverzicht van config-achtige waarden.

## Bron/configuratie (nu)

- **App/start-config (YAML):** `Shared/Sources/Shared/Resources/game-config.yml`
  - `global.app` (taal/default difficulty)
  - `global.visitor_defaults` (default naam/sex/skin/hair/clothes)
  - `global.names` (mannelijke/vrouwelijke/haan/hen namenlijsten)
  - `difficulties.default/laag/middel/hoog` (start/simulatie presets; default + overrides)
- **Regel-config (YAML, gesplitst per domein):** `Shared/Sources/Shared/Resources/rules/*.yml`
  - één bestand per domein/onderdeel (o.a. `queen.yml`, `chicken.yml`, `cat.yml`, `newspaper.yml`, `market-and-economy.yml`, `time-and-calendar.yml`, etc.)
- **Balance-debug testconfig (blijft apart):** `start-values.md` (gebruikt door `scripts/balance-debug.sh`)

## Runtime gebruikt

- `game-config.yml` (`difficulties` + `global.app.default_difficulty`) → startconfig in `App/.../EngineController.swift` / `GameCore/.../GameStartConfiguration.swift` / `World.init`.
- `rules/*.yml` → toegepast op `GameCore.Balance` via `GameCore/.../BalanceConfigApplier.swift` bij app-start.
- `start-values.md` → gebruikt door `scripts/balance-debug.sh` (bewust los van app-config).

## Nog niet (volledig) runtime-gewired

- `global.visitor_defaults` en `global.names` staan in YAML, maar worden nog niet overal gebruikt door runtime-code:
  - Visitor defaults vallen deels nog terug op hardcoded waarden in `Persistence/StoreModels.swift` en `App/Preferences.swift`.
  - Namenlijsten worden nog hardcoded gebruikt in `GameCore` (`PersonNames.swift`, `World.swift`, `Population.swift`) en `BuildingNames.swift`.
- Speciale mapping/skip in balance-applier:
  - `marketPriorityKinds` (enum-lijst) wordt niet uit YAML overschreven.
  - `defaultCollapseAfterDays` loopt via bestaande debug override-hook.

## Duplicatie/opruiming

- Namenlijst-duplicatie in Swift defaults verwijderd (YAML is bron).
- Nog resterende code-fallbacks/duplicatie: `VisitorDefaults`/`StartValues` defaults, `BalanceConfig` Swift defaults, en `GameCore/Balance.swift` waarden. YAML is de beoogde config-bron; code-defaults blijven (deels) als fallback/gegenereerde structuur.

---
name: App Localization Presentation
description: Use when adding or changing user-facing App text, labels, formatting, or icon/text mappings. Keeps localization consistent across supported languages and presentation-only.
---

# App localization and presentation

## Use for
- `App/Sources/APerfectLittleWorld/Application/AppLocalization.swift`
- `App/Sources/APerfectLittleWorld/Features/WorldViews/*Presentation*.swift`
- UI labels, popups, event/log text, settings labels

## Read first
- `AGENTS.md` and `roles/04-front-end-developer.md`
- `roles/shared/glossary.md`
- `roles/specs/events-log.md` (for event text/notifications)
- Existing code:
  - `App/Sources/APerfectLittleWorld/Application/AppLocalization.swift`
  - `App/Sources/APerfectLittleWorld/Application/Preferences.swift`
  - `App/Sources/APerfectLittleWorld/Features/WorldViews/EventPresentation.swift`

## House style
- Keep text presentation in App; no gameplay rules.
- Use `AppLocalization`/existing localization helpers for user-facing strings.
- Support **all languages supported by the app settings/translation files** (not just NL/EN) when adding new user-facing text.
- Keep keys/naming consistent with existing locale key style; provide safe fallback behavior consistent with current code.
- Map snapshot enums/IDs to icons/labels in presentation helpers, not ad hoc in many views.
- Follow glossary terms (house/workplace etc.) and existing Dutch naming.

## Checklist
1. Add localization keys/values for every supported language file.
2. Route UI through localization/presentation helpers.
3. Keep formatting (numbers/time/currency) consistent with existing helpers.
4. For new events/settings, also update relevant spec/contract only if required by actual behavior/data.

## Avoid
- Hardcoded user-facing strings in views when a localized path exists.
- Adding language support in only one locale file.

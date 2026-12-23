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
- Name each key for the text's purpose and UI location, never for its current wording. Keep that key stable when copy changes.
- Use dotted namespaces with lower camelCase segments, e.g. `checkout.summary.title`. Keep the full key at or below 25 characters.
- Group shared actions in a common namespace. Give visually or semantically distinct uses separate keys, even when their current copy is identical.
- Use placeholders for runtime values. Keep complete localized sentences intact; do not assemble sentences from translated fragments. Use separate complete keys when grammatical structure varies.
- Update every locale catalog and the lookup call sites together. Do not derive resource keys by slugging displayed English or Dutch copy.
- Preserve safe fallback behavior consistent with current code.
- Map snapshot enums/IDs to icons/labels in presentation helpers, not ad hoc in many views.
- Follow glossary terms (house/workplace etc.) and existing Dutch naming.

## Checklist
1. Choose a stable, contextual key from the feature, screen/component and purpose; do not use the sentence itself as a key.
2. Route each lookup through that key and update all seven supported locale files with the same key set.
3. Keep each key namespaced, lower camelCase, and no longer than 25 characters; add focused tests for format, parity, placeholders and lookup behavior.
4. Keep formatting (numbers/time/currency) consistent with existing helpers.
5. For new events/settings, also update relevant spec/contract only if required by actual behavior/data.

## Avoid
- Hardcoded user-facing strings in views when a localized path exists.
- Adding language support in only one locale file.
- Reusing a key for a different context just because its English text matches.
- English-sentence keys, flat ungrouped catalogs, ambiguous keys, and fragment-based sentence construction.

# Events / log

Status: v1 event and settings behavior decided (D-204–D-209).
This is a specification, not an implemented feature.

## Event types and initial severity

Record each actual occurrence in the following catalog, including its relevant
participants, location, cause, amounts or levels where applicable. These are
notifications of existing rules, not new triggers for the underlying actions.
Severity is a user-adjustable **per-type presentation preference**.

| Event type | When recorded | Default |
|---|---|---|
| Game over | Last villager dies | Critical |
| Villager death | A villager dies, with cause | Critical |
| Queen intervention | Queen directs or forces a gameplay intervention, including forced relocation or death; ordinary shopping is not an intervention | High |
| Starvation warning | Each missed villager meal except the fatal fourth, with consecutive count (D-208) | High |
| Child at risk | A parentless or no-adult deadline starts for a child; include which deadline | High |
| Building collapse | A building collapses | High |
| Homelessness | A villager becomes homeless | High |
| Birth | A child is born | Normal |
| Adulthood | A child becomes an adult | Normal |
| Adoption | An adoption completes | Normal |
| Move | A villager changes house or is housed again | Normal |
| Pregnancy started | A resident starts a pregnancy | Normal |
| Starvation recovery | A complete meal ends a villager's run of missed meals | Normal |
| Skill level-up | A skill actually increases, with skill and new level | Normal |
| Building completed | A new building is completed | Normal |
| Building upgrade completed | An upgrade completes, including automatic upgrades | Normal |
| Upgrade/construction abandoned | Construction or upgrade progress is lost | Normal |
| Market opened | A market opens | Normal |
| Gathering chest | A chest is found, with reward and recipient; a finder without a house delivers it to the main building (D-391) | Normal |
| Mouse food loss | A mouse eats household food | Normal |
| Cat catches mouse | A cat catches a mouse | Low |
| Mouse appears or dies of hunger | Each appearance or hunger death | Low |
| Building work started | Construction or upgrade begins | Low |
| Market trade | A completed sale/purchase, including queen purchases; one event per transaction | Low |
| Job or study assignment | A villager starts or changes work or study | Low |
| Cat assigned or rehomed | A cat is assigned or rehomed | Low |
| Coop egg and animal lifecycle | An egg is laid, collected, incubated or hatches; an animal dies | Low |
| Seasonal feast started | A seasonal feast begins at 00:00 | Normal |

Each table row is one type with its own filter, notification and severity
settings; rows listing several actions store the specific action as event data.
Record queen interventions and their distinct consequences as separate events,
so a queen-caused death is both an intervention and a death. Log actual
interventions, not every routine choice or ordinary purchase by the queen.
Record no warning for the queen's food shortage: she cannot starve (D-173).
Any future important event gets a stable type and a default severity through
the decision log before being added.

## History and filters

- Each event has a stable ID, in-game day and clock time, type and structured
  facts. Preserve names as they were at the time as well as entity IDs, so a
  rename or removed entity does not erase historical meaning (D-204).
- Building events record the building type at the time of the event. Completed
  buildings can be opened from the log while they still exist. Older events may
  lack a type; the current type, if available, is labelled as current rather
  than asserted to be historical.
- Keep all events for the lifetime of the game; no automatic deletion or
  maximum-day limit (D-209). Events are newest first; order same-time events by
  descending ID. Browse the full history, with pagination or incremental
  loading rather than loading it all into every snapshot.
- Filters by type and current severity are independent, combine with AND, and
  default to showing all. Changing them does not affect recording or side
  notifications. Empty results show a localized empty state.
- Completed-day autosaves retain events through that boundary; exact saves on
  switching or normal quit retain events through the save time. Mid-day
  game-over saves include the final death and game-over events (D-152/D-211).
  After a crash, events after the latest successful save are rolled back.
- Storage errors must be shown to the player; never silently discard history
  or report a failed save as successful.

## Language and settings

- Provide a settings menu with every language that has a translation file in
  the app bundle (D-909; not limited to Dutch and English). Initialize from the
  Mac's preferred language when supported, otherwise English.
- Translate the entire game UI, event types, severity labels, event messages,
  dates/numbers and visible notifications. Preserve player/entity names
  unchanged. Store language-neutral event types and structured facts, not only
  rendered text, so historical events translate immediately on language change.
- Configure per-type notification subscription and severity in the same menu.
  All types are subscribed initially. Severity choices are low, normal, high,
  critical; an override applies immediately to old and new events, including
  active filters and visible notifications. Resetting an override restores
  that type's catalog default (D-207).
- Preferences are local to the Mac and survive app restart, but starting a new
  game resets subscriptions, severity overrides and filters to defaults while
  preserving language (D-205/D-213). They are not synced with a game save.

## Side notifications

- Group newly emitted subscribed events by type in dismissible stacks on the
  right, independently of the event-list filters (D-518). A stack shows its
  count and can be expanded to inspect and dismiss individual notifications or
  dismissed as a whole; the history retains every event.
- Show at most three types at once; queue other types in first-arrival order.
  Additional events join their visible type. A collapsed stack disappears two
  **real** seconds after it appears, is collapsed, or receives another event.
  An expanded stack stays visible until closed or collapsed. Dismissal makes
  room for the next type. Pause and speed do not affect these timers.
- Turning off a type immediately dismisses its visible notifications and
  removes its queued notifications; turning it on affects new events only.
  On switching games or quit/relaunch discard visible and queued notifications
  for the departed game and never replay old events when it is opened again.
  Dismissing a notification never removes its history entry.
- Notifications must remain readable and dismissible with keyboard and
  accessibility tools; the persistent log is available for events that vanish.

## Interface and implementation dependencies

Contract v5 (D-399) introduced structured events (`kind`, `facts`,
`minuteOfDay`), `newEvents` and controller-mediated history paging. The old v2
contract's latest-200 list was insufficient and is not the current interface.
The UI must not query SQLite directly. Implementation and verification status
are tracked in the [build plan](../shared/v1-build-plan.md).

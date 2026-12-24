# Weekly newspaper

Status: `Implementation in progress` (D-800–D-813).

## Purpose

Give the village a weekly newspaper with a humorous account of recent events
and advertisements from households. Occasional voluntary gifts help in acute
need without replacing the market or guaranteeing survival (D-809–D-811).

## Publication and reading

- The first issue appears on day 7; later issues appear every seven days,
  on days 14, 21 and so on (D-802).
- An issue appears at 05:30 and is available for exactly 24 in-game hours,
  until 05:30 on the following day. This includes residents who have an early
  breakfast (D-804/D-805).
- Residents receive and read the issue at breakfast (D-800).
- Publication and expiry follow the simulation clock, including pause and
  speed controls. Switching games or saving and reloading must not create an
  extra issue or extend its availability.
- A save made before newspaper tracking was introduced reconstructs an active
  issue from events before its publication time; it does not recreate an
  issue whose 24-hour window has ended.

## Walk-mode presentation

- While an issue is available, show an email icon beside the backpack and
  before the scavenger-hunt icon when the hunt is enabled. Match the existing
  Walk-mode icon layout (D-800).
- Clicking the icon opens a popup titled as the weekly newspaper of the
  current village. A red cross in the upper-right corner closes it.
- The popup contains a funny story based on that week's event history, with
  a funny illustration related to the story alongside it. Advertisements
  appear below the story and illustration (D-800).
- The preliminary presentation uses a suitable recorded event, localised
  event-specific commentary and a pictogram; a fallback makes no claim that
  the week was uneventful. Visual and story acceptance remain open.
- The newspaper must work locally without internet services, analytics or
  external content-generation APIs. Text and controls support the app's
  existing languages; names remain unchanged.

## Advertisements and gifts

- Households may advertise surplus goods or ask for goods they need.
  Advertisements can cover all tradeable goods, not just food (D-800/D-803).
- A household can decide to collect an advertised gift or deliver a gift to
  another household that needs it. A newspaper gift is free and does not
  require a market stall or a market transaction (D-800/D-803).
- The queen may also make gifts through the newspaper (D-813).
- Gifts are limited to acute need and intended to avoid extreme mortality.
  Households decide autonomously whether to respond; nobody is forced to give.
  They remain sceptical about giving because it earns no money (D-810/D-811).
- Lower-risk households retain a larger reserve than higher-risk households
  when considering a gift. The decision must not temporarily or permanently
  change either household or general risk settings (D-801).
- Normal provisioning and income continue to rely on the market. The
  newspaper must not reduce the need for a market; it is not an alternative
  ordinary trading system (D-809–D-811).
- Goods must exist in the donor's stock and retain their identity and ownership
  during collection or delivery. A gift must not duplicate goods, create
  currency or silently transfer resources between household inventories.
  Existing travel, capacity, food-item and save-safety rules still apply.

## Work and travel

- Collection or delivery takes place before the resident goes to work. Use
  actual resident travel, not an instantaneous transfer (D-800).
- If the trip does not fit before the normal work start, the resident leaves
  for work and starts later (D-806).
- Production after a late start is proportional to the time actually worked.
  Gatherers instead retain their normal yield for each object actually
  collected; do not reduce that per-object yield again (D-807/D-808).
- The existing evening-meal and return-home deadlines continue to apply.
  Missing a meal or a late return must not be hidden or treated as a
  successful delivery.

## Delegated implementation details

The designer delegated the remaining operational details (D-812), including
the exact acute-need assessment, advertisement and gift selection, travel
coordination, local story and illustration generation, and risk-dependent
reserve and willingness. These must be specified and calibrated against the
existing risk profiles before claiming the feature complete. In particular:

- Define how need and available surplus are checked again when goods are
  collected, including competing or outdated advertisements.
- Define how late starts affect each non-gathering profession, school, wages
  and construction without contradicting existing deadlines.
- Define deterministic, saved choices and recovery for interrupted journeys,
  changed households, death and saving mid-transfer.
- Define a local, language-aware story and illustration fallback for a week
  with no suitable events; do not fabricate events.
- Verify that the market remains necessary for normal trade and income and
  that newspaper gifts do not change household risk settings.

The engine-to-UI contract and compatibility plan must be updated when the
newspaper is implemented. No newspaper snapshot or save format is defined by
this document alone.

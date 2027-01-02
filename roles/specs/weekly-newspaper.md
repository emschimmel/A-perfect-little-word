# Weekly newspaper

Status: `Implementation in progress` (D-800–D-817).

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
- Residents present for their household's breakfast record the publication
  day; the reading state is saved and drives the restaurant promotion. Reading
  away from home remains open because the implemented breakfast system serves
  residents at home.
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
- The Walk button uses the standard centred in-window popup, with the usual
  dimmed backdrop and close control. It closes when the issue expires or Walk
  mode ends; running-app acceptance remains open.
- The popup contains a funny story based on that week's event history, with
  a funny illustration related to the story alongside it. Advertisements
  appear below the story and illustration (D-800).
- The current presentation uses up to three suitable recorded events in
  chronological order, localised event-specific commentary and a locally
  drawn reporter illustration keyed to the latest event. A fallback makes no
  claim that the week was uneventful. Visual and story acceptance remain open.
- The newspaper must work locally without internet services, analytics or
  external content-generation APIs. Text and controls support the app's
  existing languages; names remain unchanged.

## Advertisements and gifts

- Promote the upcoming seasonal feast and include advertisements promoting
  restaurants (D-814). Each issue promotes the next feast strictly after its
  publication day. The feast date is projected and presented in every
  supported language; running-app verification is open.
- An issue published during fair week carries a fair advertisement (D-866).
  The normal publication schedule remains unchanged; the advertisement is
  informational and adds no separate attendance modifier (D-898). Its
  publication-day status is projected in the snapshot; running-app validation
  remains open. The advertisement invites readers to the rides and food stalls.
- Existing restaurants advertise at publication; the saved list and names do
  not change if a restaurant is renamed or removed afterward. A living member
  of a household must have read the issue for the advertisement to influence
  its decision that day. Older editions without saved restaurant advertisements
  do not apply the effect.
- Restaurant advertising makes households 25% more likely to dine out on the
  issue day (D-814/D-815/D-853). v1 baseline is 80% on normal eligible days,
  raised relatively to 100% after reading an advertised issue (x1.25).
  This changes normal days from automatic selection to an 80% choice. A deterministic per-household, per-day draw preserves replay.
  Existing affordability, restaurant staff, food, table, travel and feast
  closure requirements remain in force; the effect does not guarantee a meal.
- Households may advertise surplus goods or ask for goods they need.
  Advertisements can cover all tradeable goods, not just food (D-800/D-803).
- Each household may place at most one request and at most one offer per new
  issue (D-979). An offer includes a small image of the offered product and
  must not exceed what the household can spare after its own needs and existing
  commitments. The earlier total limit of one advertisement is superseded.
  Existing issues retain their saved ads. Ads save the household name, product,
  crafted subtype and amount at publication, but do not reserve inventory.
  Implementation and the conservative surplus calculation remain to be verified.
- One acute food request per household can trigger a gift only when a resident
  has missed at least two meals; the gift is capped at that household's current
  dinner shortfall. A non-food request is one unit and is fulfilled only while
  that product is still absent. Donors recheck current stock and reserves.
  The household's known building, stoneworking and needed-tool reserves are
  also rechecked at transfer, not only when the issue is published. Other
  non-food needs remain an open design question.
  Below maximum effective risk, a household retains one unit of each non-food
  product; at maximum it may give all advertised surplus. Food uses the
  existing risk-sensitive adult-learning reserve. The seeded willingness
  chance rises from 12.5% to 25% with effective risk and never changes a risk
  setting (D-801/D-816).
- A requesting household gets at most one gift courier per issue. An adult
  with an ordinary gathering, farm, craft, building, school or market job may
  carry the gift; special visitor orders, errands and restaurant shifts are
  not eligible. A seeded choice makes the recipient collect or the donor
  deliver when that route is feasible; otherwise the feasible route is used.
  A round-trip estimate uses the outward arrival time to calculate the return
  bus connection, and never starts before the current simulation time or the
  courier's own household departure.
  New gifts are planned and taken only while both households still have
  living residents. Goods already in transit retain their saved owner.
  The queen also advertises stock above a 20-food and one-non-food reserve,
  after retaining food for outstanding planned wages and due builder claims,
  with a 25% seeded willingness chance; a resident physically collects from
  the main building. Changed or sold-out offers are not taken.
- Transfers use real saved walking/bus journeys, keep the exact product,
  subtype, food composition and recipient ownership in transit, and resume the
  gathering worker's route afterward. Home and work orders are rejected while
  a trip is planned or active rather than corrupting or losing its cargo.
If a saved active leg is unexpectedly missing, the engine replans that same
phase to its saved destination. An unrelated journey diversion or an
unreachable saved destination stops the simulation with an explicit error
rather than silently discarding the trip. When ordinary bus recovery
abandons a bus leg, it preserves the newspaper trip and work assignment so
the newspaper route can resume on foot.
  Market reservation or an outdated ad can reduce a gift to zero. A transfer
  creates no money or goods and never performs a market transaction.
- This is a conservative D-812 implementation. Household collection, donor
  delivery, non-food goods, queen goods and ordinary non-gatherer couriers are
  wired. Farm output, market sales and school lessons use their existing
  actual-work accounting; crafting output and inputs are prorated at workplace
  arrival, and ordinary construction preserves fractional work across days.
  The market remains the normal source for routine supplies and income; this
  feature is not accepted as balanced until village runs verify that it remains
  necessary. Older issues without saved advertisements show them unavailable.
- A household can decide to collect an advertised gift or deliver a gift to
  another household that needs it. A newspaper gift is free and does not
  require a market stall or a market transaction (D-800/D-803).
- The queen may also make gifts through the newspaper (D-813).
- Food gifts are limited to acute need and intended to avoid extreme
  mortality; other gifts are limited to one unit of a product the requester
  lacks. Households decide autonomously whether to respond; nobody is forced
  to give. They remain sceptical because giving earns no money (D-810/D-811).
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
- If a courier's route extends past normal departure, the saved trip takes
  priority and the worker heads to the workplace after the gift journey.
  Gatherers retain their normal yield for each object actually collected
  (D-806–D-808). Farm output, market sales and school lessons are limited by
  existing actual-work accounting. Craft output and inputs are prorated from
  actual workplace arrival; output rounds down, and input rounds up only when
  output is produced. If no work time remains, craft inputs are fully refunded.
  Fractional construction units persist across workdays (D-817).
- The existing evening-meal and return-home deadlines continue to apply.
  Missing a meal or a late return must not be hidden or treated as a
  successful delivery.

## Delegated implementation details

The designer delegated operational details (D-812); the initial policy is
recorded in D-816. These choices must still be calibrated against the existing
risk profiles before claiming the feature complete. In particular:

- Define how need and available surplus are checked again when goods are
  collected, including competing or outdated advertisements.
- Validate proportional late-start settlement for every eligible profession,
  including craft-input refunds and fractional construction progress.
- Verify saved-leg recovery, death settlement and save/reload mid-transfer.
  Changed or collapsed households and actual bus-service failure paths remain
  open; do not silently discard goods or treat an incomplete route as delivery.
- Verify that the local event-based story and illustration are humorous,
  relevant and acceptable in the running app; do not fabricate events.
- Verify that the market remains necessary for normal trade and income and
  that newspaper gifts do not change household risk settings.

The engine-to-UI contract and compatibility plan must be updated when the
newspaper is implemented. No newspaper snapshot or save format is defined by
this document alone.

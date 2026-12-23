# Feast

Status: rules recorded in D-726 (seasonal feast), D-742 (square), and
D-747–D-762. GameCore saves and projects active feast stalls, settles their
state at day end, resolves meal purchases and the queen's goods-stall shopping.
App presentation/music and running-app verification are tracked in the build
plan.

## Feast day

- The final day of each 20-day season is feast all day. Ordinary businesses,
  restaurants and the market close; no bus runs. Residents are free except
  those working at feast market stalls.
- At transition, cancel ordinary work, orders and reservations and safely
  return reserved resources. Mandatory feast closure does not increment
  market, farm, building-use, construction-idle or workplace-demand timers.
  Divine market orders remain paused with their saved request and reservation
  until the next ordinary market day (D-748/D-761/D-762).
- If a resident is aboard the bus, take them to the next safe stop, disembark
  and continue on foot toward the original destination. If it is unreachable,
  cancel the journey and notify the player (D-747; see `bus-stops.md`).
- Feast market stalls and food stalls are temporary, separate from ordinary
  market and restaurant service.
- The square starts at 6 × 6 standard house-widths, grows each dimension by
  one house-width after every 10 additional houses, and never shrinks. Place
  buildings around it, the road behind them and pedestrian paths to it. Move
  a building blocking expansion safely; avoid a large asphalt area (D-742).
- Use available square spaces first for stalls, then safe adjacent street
  spaces. Placement is deterministic (D-753).
- Market stalls use existing market offer, price, reservation and settlement
  rules. Select sellers only from underfunded households under the existing
  market logic; preserve household food reserves (D-753).
- The queen shops the remaining goods-stall offers at 22:00 after resident meal
  purchases, using the existing seeded per-item market purchase chance and
  food/housing priorities. Record seller proceeds and trade events; return
  unsold goods at day end (D-757).
- Each restaurant employee has a food stall. Sell whole existing food
  inventory; adult portions are 10 food, child portions 5, and the queen's
  portion 20 (D-39/D-43). A portion costs 50 coins per individual. A food
  seller eats from their household stock. Offer only the employee household's
  surplus above its ordinary market reserve; serving portions does not create
  food from raw ingredients (D-754/D-758).
- A food-stall purchase satisfies only the selected outstanding meal
  obligation for that individual. It cannot count twice; household members
  may buy separately, and home meals remain fallback (D-755). At regular
  breakfast/dinner settlement, first use sufficient household stock. If the
  household cannot cover the full scheduled portion, try affordable stalls in
  seller-ID order. A successful purchase replaces only that meal obligation;
  otherwise keep the existing meal outcome (D-759).
- Keep seller proceeds and unsold stock with the stall until end-of-day
  settlement (D-756).
- The queen and jester occupy the first two free square cells in y/x order;
  project both positions. Emit one normal-severity `feastStarted` event for
  each feast (D-760).
- Divine market orders are paused, not canceled or unreserved, during feast
  closure. No offer can sell while closed; resume the existing order on the
  next ordinary market day (D-761).
- The queen and jester attend. Residents celebrate; the jester's friendliness
  makes them extra cheerful. Decorations and music run 07:00–22:00.

## Saved state and presentation

- Persist feast effects and stall transaction state in `World`; expose the
  active feast and required stall/meal state through snapshot contract v63.
  The UI renders projected state and does not infer simulation rules.
- Localize event and presentation strings in every supported app language.
- Save/reload, event delivery, localization and running-app verification
  remain open.

## Implementation status

- The GameCore model saves stall offers, purchases, settlement proceeds and
  attendee positions. The snapshot projects this state through contract v63.
- Goods-stall purchases use the queen's existing purchase behavior at 22:00.
- Food portions use whole existing household food stock; no extra food is
  manufactured at the stall.
- App stalls, decorations, attendee visuals, synthesized local feast music and
  localized feast-start notifications are implemented. Running-app behavior
  still requires user validation.

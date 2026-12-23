# Restaurants

Status: rules recorded in D-724/D-725 (restaurants), D-733/D-735/D-736
(Cooking), and D-749–D-752. Implementation is integrated in parts; end-to-end
and running-app verification remain open; see the build plan.

## Work and meals

- Cooking is a resident skill and school subject, learned under the existing
  school rules, with maximum level 40 (D-733/D-735). A randomly selected adult
  present earns 1 Cooking XP per evening meal prepared at home; a later meal
  prepared for a returning resident earns another 1 XP. Simultaneous returning
  residents share a meal; no adult present means no Cooking XP (D-736).
- At Cooking level 10, a restaurant can be built and a resident with Cooking
  level 10 can work there. Building/workplace costs, footprint, upgrades and
  worker slots follow existing workplace rules.
- A restaurant is open 16:00–22:00. A household may choose to eat there at
  breakfast coordination if it can afford 50 coins per person. Having food at
  home does not rule out dining out. Available food and places matter; if
  places or food are scarce, prioritize households by least food per resident,
  then travel time, then house ID (D-750). Apply existing destination and
  evening-return rules.
- Each table seats one whole household for a one-hour meal. The household
  pays 50 coins per person, split equally among the restaurant employees, and
  consumes no household food for that meal. If no place or food is available,
  use the household's normal meal option.
- A restaurant employee works after school or another daytime job when
  eligible. They eat a free evening meal, count as having eaten, and consume
  no food or money from the household; the rest of the household eats without
  them. Ordinary restaurant work and dining do not occur on feast day.

## Stock, capacity and layout

- Working villagers carry food from their household stocks to the restaurant.
  At least 200 food is required per household served. If workers cannot bring
  enough, the restaurant does not open that day. Leftovers return home.
- Choose food donors by shortest travel time, then house ID; within a house,
  choose the carrier by employee ID. Consume delivered food in actual arrival
  order, then house ID, and consume each 200-point household meal FIFO across
  contributions (D-751).
- If a carrier dies or cannot finish travel, return the remaining contribution
  to its source house. Invalidate only unserved reservations that the remaining
  food cannot cover (D-752).
- Cross-midnight returns continue normally. If feast bus closure interrupts a
  return, use the next-safe-stop/on-foot rule in `bus-stops.md`; do not strand
  a resident or stock (D-747/D-752).
- Restaurant maximum level is 20. Capacity is 1/2/3/4/5 tables at levels
  1/5/10/15/20. The third table at level 10 is on the terrace; the fifth at
  level 20 is on an extra floor with stairs. Each room holds two tables:
  level 1 and 5 tables are downstairs, levels 10 and 15 add terrace tables,
  and level 20 adds the extra-floor table (D-749).
- Every restaurant has a kitchen and three decorative castle-kitchen-style
  NPC cooks; cooks have no identity gameplay. The skilled resident worker
  handles restaurant work.

## Implementation boundary

- Save restaurant stock, contribution ownership, reservations, carriers and
  settlement state in `World`; project required service and attendance state
  through the snapshot contract. Keep simulation decisions out of the UI.
- Event and presentation strings must be localized in all supported app
  languages.
- Travel, service, interruption, save/reload and running-app verification
  remain open.

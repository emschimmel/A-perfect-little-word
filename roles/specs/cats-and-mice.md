# Cats and mice

Status: D-56/D-58/D-60 confirmed; other cat details are proposed or open.
This is a specification, not an implemented simulation.

## Recorded behavior
- The mockup assigns cats to houses and proposes a limit of five per house.
  Names are randomly generated and optionally editable (D-56/D-58).
- Once per in-game day there is a 2% chance of a mouse appearing (D-60).
  Uncaught mice remain and can accumulate; a nearby nearest cat pounces and
  catches the mouse, which then disappears.
- Each mouse close enough to a house consumes **5 food** from that household
  every night (D-89). Cats and mice cannot be hunted by workers, although cats
  still catch mice. Their appearance is for entertainment; food loss and
  catching are gameplay effects.
- In the HTML mockup cats can be added, renamed and removed. These controls do
  not by themselves establish player actions in the finished game.

## Proposed behavior
- Cats roam visibly; in the evening some return home and others may stay
  outside. Cats can hunt at night.

## Open questions for the designer
- What distance counts as close enough for a cat to detect a mouse (D-61)?
- How do cats roam, how are equal distances and competing catches resolved,
  and where can mice appear (D-61)?
- What distance is close enough to a house, which house is affected when
  several are near, and what happens if it has less than 5 food (D-89)?
- When during the night does food loss occur relative to catching and household
  consumption, and are there any effects beyond the specified loss (D-61/D-89)?
- Are the five-cat limit and evening behavior game rules or mockup-only?
  What are cat ownership, feeding, lifecycle and transfer rules?

## Data and persistence
- The contract does not yet include cat/mouse state. Propose the required
  ownership and simulation-visible identity/position or equivalent data before
  changing it. Preserve uncaught mice, relevant cat and house proximity state,
  food-loss timing as defined, and RNG state for deterministic continuation.

See [animals-wildlife.md](animals-wildlife.md) for other animals and
[chickens.md](chickens.md) for chicken rules.

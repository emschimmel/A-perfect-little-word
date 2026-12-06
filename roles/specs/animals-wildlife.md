# Animals and wildlife (proposal)

Status: `Proposed` (D-49/D-53), except the confirmed rules in D-55/D-56/D-59/D-60.

## Rules
- Chicken and coop requirements, including capacity, mother/chick relationship,
  eggs and rooster, are in [chickens.md](chickens.md) (D-49/D-55).
- Chickens/chicks can peck and should have small random peck/scratch animations.
- Chickens and chicks can have names; names are editable by clicking in UI.
- UI needs a separate chicken-coop tab showing number of chickens/chicks and names per coop.
- Wild animals can appear at map side (not in houses) and can be hunted.
- Fish swim in pond and may jump.
- Cats belong to a house. Each house can have max 5 cats. Cat names are editable;
  a newly added cat receives a random default name (D-56).
- In the evening some cats return to their house; some may stay outside.
- Cats and chickens visibly move around the map; chickens go inside at night
  and chicks stay near their mothers (D-49/D-55/D-59).
- Once per in-game day there is a **2% chance** of a mouse appearing (D-60).
  Mice remain until caught and may accumulate into an infestation when no cats
  catch them. Cats roam; when a cat comes close to a mouse, the nearest cat
  pounces and catches it. The caught mouse disappears. Cats can hunt at night.

## Open (`TODO(design)`)
- Which wild animals, spawn rates, and danger/benefit.
- Chicken reproduction/feeding details (see `chickens.md`).
- How close a cat must be to detect a mouse; roaming, competing catches, mouse
  appearance location and any effects of an infestation beyond accumulated
  mice (D-61).
- Which animals are decorative vs simulated entities.
- Coop ownership/placement rules.

## Needed data-contract fields
- Optional animal entities/state for chickens/cats if simulated.
- Coop entities (`chickenCount`, `chickCount`, names).
- House cat ownership/list (max 5).
- Mouse identities/positions and cat positions or equivalent state for the
  simulation to choose the nearest cat; preserve uncaught mice and RNG state.
  These are requested fields, not yet part of the data contract.

# Animals and wildlife (proposal)

Status: `Proposed` (D-53)

## Rules
- Chickens live in a chicken coop and go inside at night.
- Chickens are group animals: minimum 3 per group.
- Chickens/chicks can peck and should have small random peck/scratch animations.
- Chickens and chicks can have names; names are editable by clicking in UI.
- UI needs a separate chicken-coop tab showing number of chickens/chicks and names per coop.
- Wild animals can appear at map side (not in houses) and can be hunted.
- Fish swim in pond and may jump.
- Cats belong to a house. Each house can have max 5 cats. Cat names are editable.
- In the evening some cats return to their house; some may stay outside.
- Cats can occasionally hunt a mouse (also at night).

## Open (`TODO(design)`)
- Which wild animals, spawn rates, and danger/benefit.
- Chicken reproduction/feeding details.
- Cat behavior probabilities and mouse interaction effects.
- Which animals are decorative vs simulated entities.
- Coop ownership/placement rules.

## Needed data-contract fields
- Optional animal entities/state for chickens/cats if simulated.
- Coop entities (`chickenCount`, `chickCount`, names).
- House cat ownership/list (max 5).

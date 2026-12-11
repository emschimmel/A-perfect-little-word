# Animals and wildlife

Status: `Decided` (D-89, D-398); individual animal systems are in the linked
specifications.

## Rules
- Chicken and coop requirements are in [chickens.md](chickens.md).
- Cat and mouse requirements are in [cats-and-mice.md](cats-and-mice.md).
- Animals are not dangerous to people except crocodiles when a character swims
  in the moat (D-89/D-343).
- Wild animals are huntable gatherable objects; each yields **20 food**
  regardless of type (D-74/D-89). Their gathering and replenishment are in
  [gathering-discovery.md](gathering-discovery.md).
- Workers cannot hunt chickens, cats, mice or farm animals (D-89). Chickens
  provide backup food, cats catch mice, and mice can consume household food.
  Their appearance is for entertainment, but these gameplay effects require
  simulation. Chickens cannot die in v1 (D-351); collected eggs provide food.
- Fish are purely decorative and provide no gameplay effects (D-89); the pond
  can show them swimming and occasionally jumping.

- Seasons ([`seasons.md`](seasons.md)) can freeze the pond in winter
  and add optional summer swimmers; no effect on fish (D-89) or movement (D-390).

## Closed questions (D-398)
- Wild animal visual varieties and their distribution are presentation only;
  the replenishment rules stay D-62/D-69.
- D-513: wildlife should not be visible within the village. The map hides
  gatherable wildlife within the bounding rectangle of roads and buildings;
  this does not move animals or implement simulated fleeing from people.
- Chicken details: [chickens.md](chickens.md) (D-395).

## Needed data-contract fields
- Wildlife state needed to distinguish gatherable animals from decoration.

# Feast

Status: user proposal recorded as D-726 (seasonal feast). See the build plan
for implementation and verification; the proposal is not evidence that the
complete feast is playable.

## Proposed rules (user input)

- On the last day at the end of the season it is feast all day.
- During a feast all restaurants are closed, the market is closed, and other businesses are closed too. Everyone is free (except those who work at the market stalls on the square during the feast).
- Instead there are market stalls on the square (where villagers sell goods) and food stalls (where restaurant owners/employees sell food for 50 coins per meal; dish names are chosen). Each restaurant employee has their own stall.
- If not everything fits on the square, use the streets that day as well. No bus runs that day.
- Decorations/music: garlands, balloons, colored lights, and music (between 07:00 and 22:00).
- Everyone dances, laughs, talks to each other, is cozy. If someone has too little money, they sell something with a market stall. If a food seller needs food, they quickly cook it at a nearby market stall.
- The queen and the jester are definitely there. The jester is friendly to everyone, so everyone is extra cheerful.
- If someone buys something at a food stall, their meal is not missed. If they do not want to or cannot eat at a food stall, they eat at home as usual. The obligation for everyone to eat together is waived that day, so it can be handled flexibly. Eating out in a restaurant is not an option that day because restaurants are closed.

## Notes / constraints from existing rules

- Seasons are 20 days starting in summer (`seasons.md` D-397/D-398). "Last day at end of season" means the season's last day.
- Regular market/restaurants/businesses closed; feast stalls are a separate temporary setup on the square.
- D-742 calls for a square starting at 6 × 6 house-widths, increasing each
  dimension by one house-width after every 10 additional houses and never
  shrinking, with buildings around it, pedestrian paths leading to it, and
  the road behind the buildings.
- Restaurant owners sell food at food stalls (links to `restaurants.md`).

## Open points to decide before implementation

- Save/contract impact (`World`/snapshot/schemaVersion), events/logging, and tests. (Implementation work, not game-rule gaps.)

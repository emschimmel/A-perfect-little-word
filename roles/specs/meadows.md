# Meadows

Status: meadow slice decided (D-720, meadows). Horse riding is accepted for
implementation (D-723, horse riding); meadow presentation follows D-771.
The Walk Around interaction and return route are implemented, but running-app
acceptance remains open in the build plan.

## Meadows (D-720, initial slice)

- 2 meadows per world, or fewer if no valid location exists.
- Placement is deterministic from world seed, using the same placement logic as parks: separate free tile, not on water/road/building/park/other meadow.
- Decorative only, non-blocking, no pathing/simulation effect.
- Each meadow follows the cow-farm meadow layout and has its own stable (same model as the castle stable) with 3 horse places, so 3 horses per meadow.
- Horses are cosmetic only (deterministic IDs/names), separate from the queen's horses and farm animals.
- Initial map behavior: not clickable (superseded by D-727).
- Walk Around: clicking a horse opens a popup for Pet, Brush and name editing.
  The original slice had no riding; D-723 (horse riding) adds it below.
- Meadow state is explicit in world + snapshot (`schemaVersion` 55, `WorldSnapshot.meadows`) and added once when loading existing saves.

## Map and Walk presentation (D-771)

- Match the cow farm's map overview, including pasture and stable, and its Walk
  entry and movement between the pasture and stable. Clicking a horse in the
  map overview does not open a menu or start a ride.
- List meadows in the farms menu without production or a removal action (D-772).
- In Walk, clicking a horse offers petting, brushing, renaming and riding.
  Petting and brushing animate; riding starts mounted outside the meadow and
  the ridden horse is no longer visible inside it.
- A horse returning to its meadow cannot be selected (D-723).
- The cow-farm-style overview and Walk interior are implemented; their visual
  and interactive acceptance in the packaged app remains open.

## Horse riding (D-723, iteration 3)

Prerequisites already done/planned: meadows (iteration 1), variable speeds introduced by bus stops, horse interaction popup (iteration 2).

- Add an option to the horse popup to ride the horse.
- Workers/villagers cannot ride horses.
- Mounted visitor movement is half its former speed (D-798); resident and bus
  speeds are unchanged.
- A popup in the middle of the screen shows an option to dismount.
- A player may ride anywhere on the map, but while riding cannot click objects or houses. So they cannot enter a house with a horse and horses cannot swim.
- Horses can jump; they can jump 80% of a villager's jump height.
- Winter slip/slide effect applies while riding: if the player on a horse jumps into a villager, use the slide logic. The horse is startled and lands back on the same spot on the ground (even if the villager is small enough to jump over).
- Horses try to avoid objects: if the player rides straight toward a tree, the horse still avoids it and rides around.
- When the player dismounts, the horse waits 15 seconds at that spot and then walks back to its meadow. While walking back, the horse is not clickable.
- The outdoor presentation uses a pasture opening and a real-time return timer,
  including while the simulation is paused. If a safe route is unavailable it
  logs the failure and retries; interactive verification remains open.

## Favourite and tethered horses (D-966)

- Each building has a wooden hitching post. Selecting it while riding dismounts
  and ties the horse; a following horse can also be tied while the visitor is
  on foot. A tethered horse stays until mounted, called or sent home. The post
  is half the Walk visitor's height, with the rope attached to its ring.
  At every building it is in front, away from the doorway, never behind it.
  If necessary, move the building a short safe distance away from the road;
  this also applies to saved villages after ongoing journeys finish (D-969).
- The horse tab selects at most one favourite, and selecting it again clears
  the favourite. The outdoor whistle is enabled only with a favourite and calls
  it to run to and follow the visitor, releasing its tether if necessary.
- Meadow horses have varied natural coat colours.
- Horses do not follow indoors. An untethered horse returns to its meadow when
  the visitor enters a building; the horse popup also offers a return-home action.
- The current tether state is presentation-only and does not survive recreating
  the map view or restarting the app.

Confirmed/more specific:
- Mount: if the horse is still standing after dismount, the player can click the horse again (e.g. to mount again). Otherwise the player can only mount in the meadow/stable.

Additional details (proposals except where covered by D-723):
- Mount also requires being within normal walk interaction reach.
- Dismount: via popup button only.
- Collision: horse can move on normal walkable ground; cannot enter water/moat or buildings; bridges allowed where normal walk pathing allows. Horse avoids obstacles/trees automatically.
- "Cannot click objects or houses while riding": all world clicks/interactions disabled except the dismount popup and hitching posts (D-966).
- Return path: normal walkable pathing back to home meadow; if blocked/stuck, nudge to nearest free walkable tile then continue.
- Save/load while ridden/returning: horse resets to its meadow (simple, no stuck state after reload).
- Camera/animation: same walk camera, faster movement + gallop bob; jump uses 0.8x villager jump height.

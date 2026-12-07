# Population / lifecycle

Status: `Proposed`

## Purpose
Define birth, aging, adulthood, death, and adoption.

## Confirmed / recorded rules
- 4 starters: 2 male and 2 female, with the gathering/hunting and building
  starting skills listed in the designer summary (draft).
- There is no fixed population maximum; warn if performance deteriorates
  without blocking growth. Detection and presentation remain implementation
  decisions (D-335).
- Starter placement: 2 houses (D-28), each with one male and one female adult
  (D-141). Distribute the starters and their professions randomly while
  respecting that constraint (D-145).
- When a man and woman live in a house they can make a child (takes 1 day).
  A spare slot and one day's food including the child are required, with no
  separate money minimum or birth charge (D-34/D-327/D-328).
- A child normally cannot live without at least 1 adult in the home (D-37).
  After a queen-directed transfer to a house without an adult, the child can
  wait two in-game days for an adult to move in before dying (D-104), but
  D-45's one-day parentless-child rule can still apply (D-105), with its timer
  starting when the child enters the new house (D-111). The two-day no-adult
  timer also starts on entry (D-112). An assigned adult prevents the one-day
  parentless death without adoption; a completed adult move at that deadline
  is processed first (D-334). A completed adult move at the two-day deadline
  is also processed first (D-114).
- If a child remains in a house without parents or another assigned adult,
  the one-day parentless rule can apply (D-45/D-334).
- Another house with a spare resident slot can adopt an orphan by paying 100
  currency to the queen and having enough food for all residents, including
  the adopted child and any incoming adopting adult, for one day
  (D-45/D-109/D-110). With one adult and one child and no other residents,
  this is 15 food (D-39/D-43).
- No house for 2 days -> worker death (draft line 74).
- Residents cannot be evicted; a normal move is only to an available house and
  must not cause homelessness (D-169). Exceptional causes of homelessness
  remain open; the two-day rule still applies if they occur.
- Four consecutive missed meals cause death regardless of money (D-165),
  superseding the draft starvation condition.
- Queen cannot die (draft line 89).
- When all villagers, adults and children, have died and only the queen remains,
  the game ends with a game-over screen (D-148), offering a new game or viewing
  the village (D-149). Starting over requires confirmation and a local backup
  of the old game (D-150). Game over appears immediately after the final death
  (D-151), and reopening restores the game-over state (D-152).
  Simultaneous-event ordering remains open; D-210–D-216 cover save management
  and backup retention/restoration.
- A child may learn multiple skills. The child's age is their highest skill
  level. As soon as any skill reaches level 10, the child becomes an adult.
  Only adults may work; adults can work with skill level 1 (D-77/D-343).
- Female workers desire children. In very strict mode, the queen never forces
  a woman who already has two children to have another (D-81). D-90 adds a
  more-strict two-child rule and an extremely-strict forced-child decision
  even for a woman living as the only adult; their interaction and effects on
  D-34/D-37 requirements remain open.
- At more strict, no child can be added to a house already containing two
  children. At very strict, only when a house has more than two children (D-100),
  the queen moves children to another house with a
  spare room; if none is available she seeks to accelerate a child's adulthood
  so they can leave. At extremely strict the same more-than-two trigger applies
  (D-101); if she cannot move the child, she
  kills the child and charges the former household 1,000 coins, or all its
  available money if less, paid to the queen without debt for the shortfall
  (D-92/D-237).
- Evaluate the trigger daily and immediately on strictness changes or a child
  joining a house (D-102); event ordering remains open.
- For this intervention choose the child with the lowest sum of all skill
  levels (D-94), randomly among ties (D-99); for a transfer prioritize the eligible house with a spare room
  and the most food (D-95); equal-food ties go to the house with the most
  money (D-96); ties on both go to the house with the fewest residents (D-97).
  If still tied, choose randomly (D-98). The destination needs a spare slot and
  fewer than two children, but the queen does not require an adult, food or
  money there. An adult who wants to save the child may move in (D-103) within
  the two-day window (D-104). An unrelated adult assigned there prevents the
  one-day parentless death without formal adoption, payment or an adoption
  food check (D-334). Formal adoption remains optional and costs 100 coins,
  with one day's food for all residents (D-45/D-109/D-110). The existing
  food allowance and household tax-debt rules apply to the adult's move.
- To accelerate adulthood, the child reaches level 10 in a skill at school.
  Friendly children may favor several skills at level 9; under extreme
  strictness children most likely focus on one skill to reach 10 and leave
  sooner, in support of village expansion (D-93).
- Newly adult children desire their own home without leaving another child to
  die; they may prefer an opposite-gender partner, learn building and seek a
  home or suitable workplace, with communication and queen direction (D-81).
- When an adult moves from an existing house, they may take food to last two days. If the old house
  has less, they may take its available food plus enough money to buy the
  shortfall; if sufficient food and money are unavailable, they cannot move
  (D-118/D-119). Calculate the cost using the current market price of food;
  use available offers cheapest first, pricing each offered quantity; use the
  most recent known food price for any remainder or when no offer exists; if
  several prices are equally recent, use the lowest (D-120–D-122/D-124–D-126).
  Other old-household money
  stays there (D-117). If food is insufficient and no price has ever been
  known, the adult cannot move until enough food or a known price is available
  (D-123). Deduct the allowance from the old household and add it to the new
  household when the move completes (D-127), except that the money first
  repays the receiving household's tax debt (D-230). Any remaining money for a
  food shortfall is not reserved and may be spent on anything (D-131). This
  requirement does not prevent an adult without an old house from moving into
  a house (D-132). Food taken must leave at least one day's food for the old
  household's remaining residents (D-133); this reserve is protected, while
  money may cover the moving adult's food shortfall (D-134). If that reserve
  is already insufficient, the adult cannot move even without taking food
  (D-135). If the adult is the only resident, the reserve is zero (D-136).
  The adult may take money for their shortfall even if the old household
  cannot afford additional food afterwards (D-137).
- A house with a spare slot strongly desires to take in a child left without
  adults. A woman with strong desire in a full house may give a child to a
  house with space even if it lacks food or money, unless a very strict queen
  disallows it (D-81). This family transfer is not automatically equated to
  D-45 orphan adoption; their relationship and fees remain open.

## Open (`TODO(design)`)
- D-17: Household money and goods remain on a resident's death (D-330); if the
  house becomes empty they remain there until vacant-house collapse, then go to
  the main building (D-331). A dead villager remains visible in the worker table
  with a died remark, no job, and name cannot be changed (D-349). Other household
  disappearance and items outside its stock remain open.
- D-15 `v1`: Eligible couples have a seeded 10% daily chance (D-326). Require
  one day's food for all current residents and the prospective child, with no
  separate money-balance minimum (D-327). Birth itself has no extra food or
  coin cost (D-328); the couple may try again from the next day if eligible,
  with no cooldown (D-329). Timing and queen-directed births remain open.
- D-37 details: "adult in the home" exact rule during moves/deaths same tick.
- D-334: An assigned adult prevents parentless death without adoption;
  timing when the adult later leaves remains open.
- D-81: How do family transfers interact with D-45's orphan adoption fee and
  food requirement, and D-37's adult-in-home rule? Who decides and pays?
- D-80/D-81: How are child desire, risk tolerance and the two-children condition
  calculated, and how do they interact with D-34's birth prerequisites?
- D-90: Does extreme strictness override the two-child rule, partner, capacity
  or food/money conditions? How is a child protected under D-37 when only one
  adult lives in the house?
- D-92–D-113: How are trigger events ordered and adult moves handled? How are
  other simultaneous deadlines resolved, and when is adoption food assessed
  relative to consumption?
- D-118–D-127: When are allowance food and later purchases consumed?
  How do forced transfers interact with D-45 and D-37? The queen receives the
  D-92 household payment (D-237).
- Gender representation details beyond draft (be respectful/consistent; follow design decisions).

## Needed data-contract fields
- Worker kind (adult/child) exists. For children, age is the highest skill level (D-343); adult age is not decided.
- Household adult/child counts (exist).
- Orphan/adoption state is likely internal sim state; may need event/log visibility.

## Sources
- `roles/01-game-designer.md`: D-15, D-16, D-34, D-37, D-39, D-45
- `first-draft.md`: lines 42-43, 69-76

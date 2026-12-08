# Population / lifecycle

Status: `Decided`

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
  do not exist in v1 (D-389); the two-day rule still applies.
- Four consecutive missed meals cause death regardless of money (D-165),
  superseding the draft starvation condition.
- Queen cannot die (draft line 89).
- When all villagers, adults and children, have died and only the queen remains,
  the game ends with a game-over screen (D-148), offering a new game or viewing
  the village (D-149). Starting over requires confirmation and a local backup
  of the old game (D-150). Game over appears immediately after the final death
  (D-151), and reopening restores the game-over state (D-152).
  Event ordering: D-389; D-210–D-216 cover save management
  and backup retention/restoration.
- A child may learn multiple skills. The child's age is their highest skill
  level. As soon as any skill reaches level 10, the child becomes an adult.
  Only adults may work; adults can work with skill level 1 (D-77/D-343).
- Female workers desire children. In very strict mode, the queen never forces
  a woman who already has two children to have another (D-81). D-90 adds a
  more-strict two-child rule and an extremely-strict forced-child decision
  even for a woman living as the only adult; interaction: D-389.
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
  joining a house (D-102); event ordering: D-389.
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
- As soon as a child becomes an adult, they look for their own house (D-416).
  Moves still happen at 00:00 and must obey capacity, food allowances and the
  rule against leaving another child without an adult (D-37/D-389).
  Newly adult children desire their own home without leaving another child to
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
  D-45 orphan adoption; relationship and fees: D-389.

## Closed questions (D-389)
- An adult assigned under D-334 who later leaves: the child counts as without
  an adult again and the one-day rule restarts at that moment.
- Family transfer (D-81) is not adoption: free, no food check, no queen
  decision; the child moves at 00:00 to the house with space.
- Extreme strictness overrides only the woman's wish and the two-child rule;
  the D-326 chance, D-327 food and a free slot stay required. A child in a
  house with one adult stays protected by D-37.
- Daily order: 1) deaths (hunger/homeless), 2) moves at 00:00, 3) queen
  interventions (D-92), 4) adoption, 5) birth check, 6) work; by worker ID
  within a step. Game over ends the day immediately (D-151).
- Moving adult's food is added to the new house when the move completes and
  counts for the next meal; shortfall purchases happen before departure at
  the known price.
- Births are decided at the daily 00:00 check; a newborn has age 0 (no skill
  progress). The queen cannot force a birth outside D-90.
- Items outside household stock do not exist in v1; a household disappears
  only through vacant-house collapse (D-331).
- Adult age is not modelled; gender representation follows the draft.

## Needed data-contract fields
- Worker kind (adult/child) exists. For children, age is the highest skill level (D-343); adult age is not decided.
- Household adult/child counts (exist).
- Orphan/adoption state is likely internal sim state; may need event/log visibility.

## Sources
- `roles/01-game-designer.md`: D-15, D-16, D-34, D-37, D-39, D-45, D-389
- `first-draft.md`: lines 42-43, 69-76

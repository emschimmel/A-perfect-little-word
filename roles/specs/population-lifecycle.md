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
- Immigration is optional and disabled by default (D-546/D-548). Enabling or
  re-enabling schedules a new random interval of 30–45 in-game days; further
  families arrive at random 30–45-day intervals while enabled. Each family
  consists of an adult man and woman, each with a random existing skill at
  level 10, and a boy and girl without skills. A new house of the minimum
  required level has 1,000 food, 1,000 coins and 50 each wood, stone and iron.
  The house is placed instantly; the queen pays the normal minimum-level
  construction materials from stock, then buys available missing quantities
  from unsold market offers at their listed prices. Any remaining material
  shortage is forgiven (D-563). A due family arrives at 00:00 after deaths,
  moves and adoptions, before births and work (D-565). If no safe house site
  exists, the family remains pending and is retried at the next midnight;
  it is neither skipped nor a reason to stop the simulation (D-566).
- When both immigrant children are adults, they may remain together in their
  original family home but may not move into the same other house (D-546).
  If no suitable house site exists, extend a deterministic shortest side road
  to the nearest valid site without crossing water, buildings or existing roads
  (D-562). Missing adult workplaces are placed instantly and their regular
  level-1 costs are charged to the immigrant household. A missing farming
  workplace is a grain plant farm (D-564).
  - At arrival, assign the household one seeded-random language from the
  app's bundled localization list, excluding the user's selected language.
  Save the assignment on the household and its four original residents.
  Those residents reply in that language during phone and in-person Walk
  conversations on the arrival day and following 179 days. Residents born or
  adopted later do not inherit it. The house displays the matching flag for
  the same 180-day period; from day 180 onward, normal conversation language
  applies and the flag is hidden (D-589).
- Starter placement: 2 houses (D-28), each with one male and one female adult
  (D-141). Distribute the starters and their professions randomly while
  respecting that constraint (D-145).
- When a man and woman live in a house they can make a child (takes 1 day).
  A spare slot and one day's food including the child are required, with no
  separate money minimum or birth charge (D-34/D-327/D-328).
- Family relationships must be recorded so grown children remain identifiable
  and a brother and sister cannot have a child together (D-899). When several
  suitable fathers live in the household, the saved random sequence selects
  the father, who is recorded (D-900). Unknown relationships do not block a
  pregnancy, but known biological siblings are excluded (D-901/D-903).
  Adoption alone does not exclude an adult relationship or pregnancy with an
  adoptive parent (D-957). Existing relationships must not be guessed from
  co-residence alone. New births record the mother and the father selected at
  pregnancy start; a pre-existing pregnancy can have an unknown father.
  The birth home is recorded; unambiguous birth events recover the mother and
  home from older saves. Immigrant
  families record their parents and their existing sibling link. The two
  arriving children are biological siblings (D-904); the link does not by
  itself establish their biological parents. For older immigrant saves, the
  original parents are recovered only when the original consecutive IDs,
  reciprocal sibling links and arrival event all agree. A recorded adoptive home, including
  one recovered from an unambiguous adoption event, identifies a grown child
  still living there without identifying adoptive parents. These records
  survive a save and reload; old saves can still lack them.
- Eligible households have a 20% base chance per daily check to start a
  pregnancy. Risk and queen modifiers still apply, capped at 100% (D-777).
- A woman's ongoing wish for a child can motivate finding a suitable partner
  and making room (D-955), even before a partner is present. This does not
  change the pregnancy probability or remove its eligibility conditions.
  Tracking, mood and initial partner/house-expansion plans are implemented;
  end-to-end planning and verification remain incomplete.
- When the queen's interest leads a plan for more residents, creating space
  can precede the attempt; the plan-influence draw is separate from the
  pregnancy chance (D-945). See [risk-level.md](risk-level.md).
- Determine the baby's sex with saved seeded randomness at the start of
  pregnancy, not at birth (D-646). D-522 implementation remains incomplete.
- No valid existing save contains an active pregnancy; apply these rules to
  pregnancies started after implementation, with no legacy sex inference or
  pregnancy migration (D-677).
- Count slots reserved for unborn babies as occupied when planning house
  construction and upgrades (D-647).
- Pregnancy prevents work and studying. Existing household errands remain
  permitted, and any active divine work order is cancelled when pregnancy
  starts, with carried goods handled through existing cancellation and
  settlement rules (D-522/D-648/D-678/D-679).
- Record pregnancy start in local event history and show a side notification
  according to the existing notification settings; its default severity is
  normal, like a birth (D-649/D-650/D-657).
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
  with one day's food for all residents (D-45/D-109/D-110). A mover takes
  nothing along (D-427 Q12).
- To accelerate adulthood, the child reaches level 10 in a skill at school.
  Friendly children may favor several skills at level 9; under extreme
  strictness children most likely focus on one skill to reach 10 and leave
  sooner, in support of village expansion (D-93).
- As soon as a child becomes an adult, they look for their own house (D-416).
  Moves still happen at 00:00 and must obey capacity and the
  rule against leaving another child without an adult (D-37/D-389).
  Newly adult children desire their own home without leaving another child to
  die; they may prefer an opposite-gender partner, learn building and seek a
  home or suitable workplace, with communication and queen direction (D-81).
- A newly adult child leaving their household for the first time takes exactly
  100 food from that household to the destination. If it has less than 100,
  the move waits (D-781). Other movers take no food; nobody takes money or
  materials (D-427 Q12). Other move and child-safety requirements still apply.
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

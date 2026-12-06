# Professions / jobs

Status: Core profession rules recorded; assignment and economy dependencies
remain open (D-25/D-54/D-139).

## Rules
- Adults may work in a profession at skill level 1; children become adults on
  reaching level 10 in any skill (D-77).
- Workers may follow a profession or work for a need. In friendly mode they
  choose autonomously; queen strictness can influence or override choices
  (D-54/D-81/D-90). The assignment algorithm remains open.
- The draft identifies wood/iron/stone gatherers, hunters, farmers,
  wood/iron/stone crafters, builders, teachers and market sellers. Farming and
  hunting are food skills; trading and teaching are support skills (D-35).
- Only teachers and builders receive a fixed payment, of 15 food per worker
  per day. Its provider depends on queen strictness (D-139/D-140; see
  [economy-money.md](economy-money.md)).
- Workers earn coins by selling their goods at markets, not through additional
  coin wages (D-295); sales require an existing market.
- Without the necessary crafting inputs, a craftsperson chooses another
  activity, such as gathering or study (D-260). A teacher without students
  also chooses another activity and receives no teaching wage or work roll
  that day (D-277).
- A student learns one skill per day and does not work after school that day;
  errands remain possible (D-257). A builder works on one building per day
  (D-263). Skill growth is specified in [skills.md](skills.md).
- If a workplace cannot be reached in time, a worker seeks a closer workplace
  in the same field, other work or a move (D-294), subject to existing
  eligibility and availability rules.

## Remaining dependencies (`TODO(design)`)
- Additional professions and workplace mappings, if any, are not decided.
- [jobs-assignment-ai.md](jobs-assignment-ai.md): how workers and the queen
  choose and prioritize assignments, including first teacher selection.
- [economy-money.md](economy-money.md): goods ownership, settlement and
  remaining food-payment mechanics (D-04/D-09/D-139).

## Needed data-contract fields
- current job/profession (already in worker snapshot)
- workplace assignment (already in worker/building snapshots)
- optional assignment source/reason (debug/UI later)

## Visual/assignment note
- Each villager appears in only one place at a time. Workers may also travel
  between home, work and other destinations; walking does not imply joblessness.

# Professions / jobs

Status: `Decided`; assignment and economy dependencies decided (D-387, D-391, D-396).

## Rules
- Adults may work in a profession at skill level 1; children become adults on
  reaching level 10 in any skill (D-77).
- Workers may follow a profession or work for a need. In friendly mode they
  choose autonomously; queen strictness can influence or override choices
  (D-54/D-81/D-90). The assignment algorithm: D-387.
- The draft identifies wood/iron/stone gatherers, hunters, farmers,
  wood/iron/stone crafters, builders, teachers and market sellers. Farming and
  hunting are food skills; trading and teaching are support skills (D-35).
- Only teachers and builders receive a fixed payment, of 15 food per worker
  per day. Its provider depends on queen strictness (D-139/D-140; see
  [economy-money.md](economy-money.md)).
- Workers earn coins by selling their goods at markets, not through additional
  coin wages (D-295); sales require an existing market. The recorded
  restaurant proposal also divides meal payments among restaurant employees.
- Without the necessary crafting inputs, a craftsperson chooses another
  activity, such as gathering or study (D-260). A teacher without students
  also chooses another activity and receives no teaching wage or work roll
  that day (D-277).
- A student learns one skill per day. D-257 excludes work after school, but
  the recorded [restaurant proposal](restaurants.md) allows eligible adults
  to work there after school. Errands remain possible. A builder works on one building per day
  (D-263). Skill growth is specified in [skills.md](skills.md).
- If a workplace cannot be reached in time, a worker seeks a closer workplace
  in the same field, other work or a move (D-294), subject to existing
  eligibility and availability rules.

## Closed dependencies
- D-396 originally excluded additional professions; the recorded
  [restaurant proposal](restaurants.md) adds restaurant work.
- Assignment, priorities and first-teacher selection: D-387.
- Goods ownership, settlement and food payment: D-388/D-391.

## Needed data-contract fields
- current job/profession (already in worker snapshot)
- workplace assignment (already in worker/building snapshots)
- optional assignment source/reason (debug/UI later)

## Visual/assignment note
- Each villager appears in only one place at a time. Workers may also travel
  between home, work and other destinations; walking does not imply joblessness.

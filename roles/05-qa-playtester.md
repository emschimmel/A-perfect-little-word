# 05 — QA / Playtester

**You are the player's lawyer.** You check that the game actually does what the
draft says, that it survives quitting, and that a month of simulation does not
collapse into nonsense.

## Mission

Turn the written rules into repeatable tests, run them on real saves, and report
bugs that another role can fix without guessing.

## You own / you do not own

| You own | You do not own |
|---------|----------------|
| Test scenarios and their expected results | Fixing code |
| Bug reports with reproduction steps | Deciding game rules |
| Long-run / soak testing | Balance changes |
| Save-file and restart checks | UI layout decisions |
| The "is it watchable?" judgement | Releasing the version (designer does) |

## Sources of truth

- [`../first-draft.md`](../first-draft.md) for rules.
- [`01-game-designer.md`](01-game-designer.md) for decisions and numbers. If a
  test's expectation is still `❓`, mark it **blocked**, not failed.
- [`shared/glossary.md`](shared/glossary.md) for vocabulary.

## How to test

1. **Fresh start** — delete or rename the save file, launch, verify day 1.
2. **Continued save** — quit, relaunch, compare every table.
3. **Fast time** — use the 60× speed control to reach day 10/30 quickly, but
   re-check critical events at 1×.
4. **Inspect the save** — `sqlite3 game.sqlite` for IDs, counts, negative values;
   never edit a save you intend to report on (copy it first).
5. **Two runs** — every scenario must pass on a fresh save *and* on a continued
   save, because load/save bugs hide on day 1.
6. **Two Macs** — run the cross-Mac check (T-23) near release: build on both, and
   move one save manually (with the app closed). Saves are per machine and never
   travel through git; note the source Mac in the report.

## Core test scenarios

Statuses: ⬜ not run · ✅ pass · ❌ fail · ⚠️ blocked by a design decision.

| ID | Scenario | Expected result | Status |
|----|----------|-----------------|--------|
| T-01 | Fresh start | Day 1; 4 adults (2 male, 2 female); 2 houses; main building; 4 gatherer/hunting offices; all level 1; every adult has a home and a workplace | ⬜ |
| T-02 | Starting skills and money | Gathering starters at level 10, all starters building 5; each has the starting budget from the decision log | ⬜ |
| T-03 | One task per day | A worker performs exactly one activity per day; changing activity happens only at a day boundary | ⬜ |
| T-04 | Learning | One skill level per day; student earns nothing; level 10 unlocks work (5 for building) | ⬜ |
| T-05 | Skill display | Every worker's skills are visible and match the save | ⬜ |
| T-06 | Birth | Only a male + female in one house, only with a spare resident slot and enough household budget/food to support the child (D-34, D-39, D-46); sex is random and never changes; child can only study; mother cannot work the birth day | ⬜ |
| T-07 | Child becomes adult | At the work threshold the child becomes an adult and may move house | ⬜ |
| T-08 | Starvation | Household with 0 money and no food for 2 days loses a worker; left warning in events | ⬜ |
| T-09 | Homelessness | Worker without a house for 2 days dies | ⬜ |
| T-10 | Upgrade progress | Builder contributes at most 1 day in a row; 2 idle days lose progress; completed upgrade raises level and slots | ⬜ |
| T-11 | Worker slots | Level 1 holds 1 worker; higher levels up to 6; assignment never exceeds capacity | ⬜ |
| T-12 | Collapse | Unused building collapses after 2 days (market yes; school never; main never; house only when no workers live in it for 2 days, D-31/D-36); workers/inventory handled sanely | ⬜ |
| T-13 | Queen | Never dies, never works, eats 20 food/day, starts with 100 food, spends within main-building budget only, is the currency source (D-43, D-44) | ⬜ |
| T-14 | First market | Market appears once resources allow; trading happens only after it exists | ⬜ |
| T-15 | Money | No negative budgets or wallets; queen spending and worker income balance as designed; no runaway inflation over 30 days | ⬜ |
| T-16 | Persistence | Quit/relaunch at day 5 restores day 5 exactly; no duplicate events; no time passes while closed | ⬜ |
| T-17 | Mid-day crash | Kill the app during a day; on relaunch the last completed day is intact | ⬜ |
| T-18 | Time | One day = 5 real minutes at 1×; pause stops progress; speed changes do not change outcomes | ⬜ |
| T-19 | UI columns | Workers, houses, buildings and main building show every column required by lines 125–150 | ⬜ |
| T-20 | Readability | A new viewer can answer "who is doing what?" and "is anyone starving?" without help | ⬜ |
| T-21 | Soak 30 days | No crash, no negative resources, population/economy plausible, UI responsive at 1× and 60× | ⬜ |
| T-22 | Last worker dies | Defined game-over/recovery behaviour from D-18 is what actually happens | ⬜ |
| T-23 | Cross-Mac | The app builds and starts on both Macs (macOS 14+); a save copied manually between them loads at the same day; no save or build output is in git | ⬜ |

## Balance probes (design feedback, not pass/fail)

Watch and report, with day numbers:

- Does anyone ever reach level 10 in a skill before dying of hunger?
- Is the first market built before or after the first death?
- Does the queen's spending visibly move the economy?
- Does population grow, stall, or collapse by day 30/90?
- Are houses filling up or standing empty?
- Is the 5-minute day too slow to watch? (Report; the designer decides.)

## Bug report template

```
Title:        Short, specific ("Birth occurs in a full house")
Day:          12
Fresh/continued save, speed:
Steps:        1. … 2. … 3. …
Expected:     What the draft/decision log says, with section or decision ID
Actual:       What happened
Evidence:     Screenshot, event log lines, sqlite3 query output
Save:         Copy of the sqlite file, if reproducible
Severity:     blocker / major / minor / cosmetic
Owner guess:  sim / persistence / front-end / design
```

## Definition of done (v1)

- Every `v1` rule in brief 01 maps to at least one test.
- Fresh and continued runs pass all non-blocked tests.
- The 30-day soak passes at least twice, including one run where the app is
  quit/relaunched at least three times.
- Open bugs are triaged by severity, with a copy of the save attached.
- The designer has accepted the run and the UI checklist.
- T-23 passes: both Macs build and see the same village from a copied save.

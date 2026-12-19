# Code structure baseline

Measured on 2026-12-19 against the current working tree, including uncommitted
changes. Use this as the baseline for the requested organization and
deduplication work.

The counts are physical lines in `.swift` files, including blank lines and
comments. They exclude package manifests, documentation, resources, generated
files and build output. Source and test counts are reported separately; test
counts follow the current test directories, not necessarily every feature
covered by a test.

## App

| Area | Source lines | Test lines |
|---|---:|---:|
| Application | 4,622 | 235 |
| Map | 5,219 | 694 |
| Telephone | 276 | 440 |
| WalkAround, including scavenger hunt | 12,574 | 2,919 |
| WorldViews | 2,975 | 0 |
| SkillProgressPresentation.swift | 6 | 0 |
| **Total** | **25,672** | **4,288** |

## GameCore

| Area | Source lines | Test lines |
|---|---:|---:|
| Buildings | 909 | 1,314 |
| Economy | 2,848 | 3,753 |
| Farms | 823 | 377 |
| Population | 2,021 | 3,326 |
| Simulation | 5,100 | 2,307 |
| Visitors, including scavenger hunt | 2,715 | 957 |
| Work | 6,491 | 916 |
| **Total** | **20,907** | **12,950** |

## Persistence

| Area | Source lines | Test lines |
|---|---:|---:|
| Storage, SQLite and models | 860 | 564 |
| **Total** | **860** | **564** |

## Deduplication benchmark

| Scope | Baseline lines |
|---|---:|
| Production Swift | 47,439 |
| Test Swift | 17,802 |
| **Production and tests combined** | **65,241** |

The goal of deduplication is to reduce duplicated code and bring the combined
count below **65,241**, while retaining behavior and test coverage. Do not
remove useful tests or compress code merely to reduce the count. New functionality
or tests added later should be identified separately when comparing totals.

To repeat the total measurement, run from the repository root:

```sh
find App/Sources/APerfectLittleWorld GameCore/Sources/GameCore \
  Persistence/Sources/Persistence -name '*.swift' -print0 | xargs -0 wc -l
find App/Tests/TelephoneFeatureTests GameCore/Tests/GameCoreTests \
  Persistence/Tests/PersistenceTests -name '*.swift' -print0 | xargs -0 wc -l
```

If test directories are renamed, use their new paths and keep the same scope.
Breakdowns by directory can change when files move; compare combined totals as
well as the affected features.

## Interim comparison: 2026-12-19

The working tree contains **47,474 production lines** and **17,838 test
lines**, for **65,312 combined**, 71 more than the baseline. This includes
other uncommitted fixes, tests and new presentation code; it is not an
isolated measurement of refactoring. The scavenger-hunt files have been
grouped within their existing targets and marker construction extracted, but
the broader deduplication and test reorganization remain open.

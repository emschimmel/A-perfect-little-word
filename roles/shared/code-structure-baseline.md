# Code structure baseline

The original benchmark below was measured on 2026-12-19, including then
uncommitted changes. The current working-tree measurements appear in the
comparison section; keep the original benchmark for deduplication comparisons.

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

To repeat the current automated total measurement, run from the repository root:

```sh
find App/Sources/APerfectLittleWorld GameCore/Sources/GameCore \
  Persistence/Sources/Persistence -name '*.swift' -print0 | xargs -0 wc -l
find App/Tests/APerfectLittleWorldTests GameCore/Tests/GameCoreTests \
  Persistence/Tests/PersistenceTests -name '*.swift' -print0 | xargs -0 wc -l
```

The App test scope now includes restored files absent from the original count.
Breakdowns by directory can change when files move; compare combined totals as
well as the affected features.

## Current comparison: 2026-12-20

The working tree includes uncommitted changes. Source and automated test
lines are counted with the same scope as the original benchmark above.
Standalone App checks are counted separately.

| Package / area | Source lines | Automated test lines | Standalone check lines |
|---|---:|---:|---:|
| App / Application | 4,690 | 945 | 27 |
| App / Features/Map | 5,370 | 1,561 | 107 |
| App / Features/ScavengerHunt | 602 | 98 | 0 |
| App / Features/Telephone | 276 | 440 | 85 |
| App / Features/WalkAround | 12,478 | 3,547 | 283 |
| App / Features/WorldViews | 3,067 | 236 | 0 |
| App / other Features | 6 | 0 | 0 |
| App / test-target root | 0 | 20 | 0 |
| **App total** | **26,489** | **6,847** | **502** |
| GameCore / Buildings | 909 | 1,314 | 0 |
| GameCore / Economy | 3,401 | 3,785 | 0 |
| GameCore / Farms | 862 | 377 | 0 |
| GameCore / Population | 2,470 | 3,636 | 0 |
| GameCore / ScavengerHunt | 992 | 0 | 0 |
| GameCore / Simulation | 5,256 | 2,589 | 0 |
| GameCore / Visitors | 2,134 | 968 | 0 |
| GameCore / Work | 6,550 | 916 | 0 |
| **GameCore total** | **22,574** | **13,585** | **0** |
| **Persistence total** | **860** | **628** | **0** |
| **All packages** | **49,923** | **21,060** | **502** |

Production plus automated tests total **70,983**, an increase of 5,742
against the original 65,241-line benchmark and 572 against the preceding
working-tree measurement. This includes new features, tests and other
uncommitted work; it is not an isolated measure of deduplication. Including the
standalone checks gives **71,485** lines. Before the subsequent Walk-window
cleanup, all 238 automated App tests passed; 25 Persistence tests and the
selected 35 GameCore tests passed. The standalone checks were not run.

Count `App/Tests/Manual` separately; those files are not in the SwiftPM test
target.

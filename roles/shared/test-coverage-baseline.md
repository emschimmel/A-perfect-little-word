# Testcoveragebenchmark

Laatste metingen op 20 december 2026 met Apple Swift 6.3.3 en Command Line
Tools, op de werkboom inclusief niet-gecommitte wijzigingen. De runs gebruikten
de SwiftPM-buildmappen; er is geen `.app`-bundel gebouwd of gestart. De
App-suite is niet geslaagd; de GameCore-meting betreft een beperkte selectie.

Dit is **lijndekking van uitvoerbare, geïnstrumenteerde Swift-regels** volgens
LLVM: hoeveel van die regels ten minste één keer is uitgevoerd. Het is geen
maat voor de kwaliteit van assertions, visuele acceptatie, alle mogelijke
uitkomsten of branchcoverage. De aantallen uitvoerbare regels verschillen van
de fysieke regels in [code-structure-baseline.md](code-structure-baseline.md).
Testbestanden en gekoppelde dependencies zijn niet meegeteld bij de percentages
van een productiepackage. Percentages zijn per bestand bij elkaar opgeteld,
gewogen naar het aantal meetbare regels.

## Laatste volledige App-meting

De volledige App-suite is uitgevoerd met `--enable-code-coverage
--no-parallel`: **238 tests in 51 suites, waarvan drie tests faalden met
50 meldingen**. De falende tests zijn
`RoadSquareDepthTests.widenedRoadsStayBelowSquareAndMoatApproachAcrossSceneRebuilds`
en de twee `RoadVisualTests` `continuousRoadsAndSidewalksFollowOnlySnapshotCells`
en `squareJoinsRoadWithoutPavingOverItOrBlockingWalking`. De oorzaak en de
actuele werking van de verbrede wegen moeten nog worden onderzocht.

De run eindigde zonder crash maar met een testfout; het profiel is daarom
handmatig uit de ruwe Swift Testing-coverage geëxporteerd. De gemeten
App-productielijndekking is **13.271 / 37.077 regels (35,79%)**, inclusief code
die door de falende tests is uitgevoerd. Dit is geen geslaagde App-suite of
visuele acceptatie.

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Application | 1.240 / 7.740 | 16,02% |
| Features/Map | 4.150 / 5.553 | 74,73% |
| Features/ScavengerHunt | 257 / 870 | 29,54% |
| Features/Telephone | 289 / 299 | 96,66% |
| Features/WalkAround | 7.103 / 15.936 | 44,57% |
| Features/WorldViews | 228 / 6.675 | 3,42% |
| Overige `Features`-bron | 4 / 4 | 100,00% |

Vier standalone checks staan afzonderlijk in `App/Tests/Manual/`; zij zijn
niet uitgevoerd en tellen niet mee.

## Huidige GameCore-meting

De beperkte selectie `VisitorCraftingTests`, `VisitorGiftDeliveryTests` en
`ContractTests` is uitgevoerd met `--enable-code-coverage
--no-parallel`: **39 tests in 4 suites slaagden**. De gemeten dekking is
**9.675 / 26.889 regels (35,98%)**. Dit is geen coverage van de volledige
GameCore-suite.

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Buildings | 760 / 1.357 | 56,01% |
| Economy | 2.227 / 4.683 | 47,55% |
| Farms | 139 / 962 | 14,45% |
| Population | 1.104 / 2.921 | 37,80% |
| ScavengerHunt | 7 / 1.131 | 0,62% |
| Simulation | 4.147 / 6.047 | 68,58% |
| Visitors | 638 / 2.218 | 28,76% |
| Work | 653 / 7.570 | 8,63% |

## Huidige Persistence-meting

De volledige Persistence-suite slaagde na de migratierefactor op 20 december
2026 met `--enable-code-coverage --no-parallel`: **25 tests in 1 suite**.
De gemeten productielijndekking is **732 / 857 regels (85,41%)**.
Een gekopieerde echte oude save is niet getest.

## Persistence per bronbestand — huidige meting

| Bestand | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| GameStore.swift | 259 / 308 | 84,09% |
| GameStoreMigration.swift | 151 / 151 | 100,00% |
| GameStorePaths.swift | 0 / 39 | 0,00% |
| GameStoreQueries.swift | 175 / 194 | 90,21% |
| SQLiteDatabase.swift | 65 / 66 | 98,48% |
| SQLiteRow.swift | 16 / 27 | 59,26% |
| SaveTimestamp.swift | 9 / 15 | 60,00% |
| StoreModels.swift | 57 / 57 | 100,00% |

## Opnieuw meten

Gebruik voor vergelijkingen dezelfde Swift-versie, werkboom, testselectie en
brondirectories. De `GameCore`-selectie hierboven is alleen vergelijkbaar met
dezelfde selectie; meet daarnaast de volledige suite wanneer die kan worden
afgerond. Extra tests of functies kunnen het percentage veranderen.

De Command Line Tools hebben de framework- en rpath-vlaggen uit de README
nodig. Voorbeeld voor een volledige package-suite:

```sh
swift test --package-path Persistence --enable-code-coverage \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/usr/lib
```

Vervang de package door `App` of `GameCore`; voor de beperkte GameCore-meting
voeg `--filter 'VisitorCraftingTests|VisitorGiftDeliveryTests|ContractTests'`
toe. Gebruik `--no-parallel` voor vergelijking met bovenstaande metingen.
Bij een geslaagde run exporteert SwiftPM de coverage-JSON onder
`.build/.../debug/codecov/`; bij een falende maar normaal afgesloten App-suite
kan het ruwe `.profraw`-bestand met `llvm-profdata merge` en `llvm-cov export`
worden geëxporteerd. Een crash kan profielen onvolledig of onbruikbaar maken.

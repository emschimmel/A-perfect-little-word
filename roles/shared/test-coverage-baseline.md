# Testcoveragebenchmark

Meting op 20 december 2026 met Apple Swift 6.3.3 en Command Line Tools, op de
werkboom inclusief niet-gecommitte wijzigingen. De huidige App-run gebruikte
de SwiftPM-buildmap; er is geen `.app`-bundel gebouwd of gestart.
Sinds deze meting zijn onder meer werkbankcode en tests gewijzigd; de huidige
lijndekking is niet opnieuw gemeten.

Dit is **lijndekking van uitvoerbare, geïnstrumenteerde Swift-regels** volgens
LLVM: hoeveel van die regels ten minste één keer is uitgevoerd. Het is geen
maat voor de kwaliteit van assertions, visuele acceptatie, alle mogelijke
uitkomsten of branchcoverage. De aantallen uitvoerbare regels verschillen van
de fysieke regels in [code-structure-baseline.md](code-structure-baseline.md).
Testbestanden en gekoppelde dependencies zijn niet meegeteld bij de percentages
van een productiepackage. Percentages zijn per bestand bij elkaar opgeteld,
gewogen naar het aantal meetbare regels.

## Laatste volledige App-meting

De volledige `APerfectLittleWorldTests`-target is op 20 december 2026 met
`--enable-code-coverage --no-parallel` uitgevoerd. De volledige suite is
opnieuw uitgevoerd ter bevestiging: **alle 238 tests in 51 suites slaagden**.
De gemeten App-productielijndekking is **13.278 / 36.925 regels (35,96%)**.
Deze meting dateert van vóór de daaropvolgende Walk-window-opruiming.

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Application | 1.235 / 7.823 | 15,79% |
| Features/Map | 4.147 / 5.533 | 74,95% |
| Features/ScavengerHunt | 257 / 869 | 29,57% |
| Features/Telephone | 289 / 299 | 96,66% |
| Features/WalkAround | 7.074 / 15.617 | 45,30% |
| Features/WorldViews | 272 / 6.780 | 4,01% |
| Overige `Features`-bron | 4 / 4 | 100,00% |

De drie nieuwe speurtochtpresentatietests controleren de catalogus en de
buiten- en interieurpresentatie. Vier standalone checks staan afzonderlijk in
`App/Tests/Manual/`; zij zijn niet uitgevoerd en tellen niet mee. De hogere
dekking is mede het gevolg van de grotere testselectie en bewijst geen correcte
werking of visuele acceptatie.

## Huidige GameCore-meting

De latere uitvoering van alle 13 `WorkDayTests` en de 100-dagen-boerderijsoak
slaagde zonder nieuwe coveragemeting; de percentages hieronder blijven dus
historisch.

Na de werkbankwijzigingen slaagden ook 37 gerichte contract-, werkbank- en
speurtochtchecks. Twaalf `FoodWholeItemTests` controleerden de selectiehelpers en
de migratie van oude voedselvoorraden bij laden; selectie van hele artikelen
is nog niet aangesloten op de gameplay. De aangepaste risicotest controleert
zwangerschap vóór geboorte. Deze checks zijn niet met
coverage-instrumentatie uitgevoerd en wijzigen de percentages hieronder niet.
De afzonderlijke seed-42-boerderijregressie faalt nog.

Een recentere gerichte run na de weg- en fruitintegratie slaagde voor 25 tests
in vijf suites, waaronder fruit, voedselhelpers, speurtocht en twee maaltijd-/
risicoregressies. Een aparte selectie voor wegmigratie, routeomleiding en
bezoekershandel slaagde voor die suites; de bredere run eindigde met een
processignaal en bevatte mislukte tests bij een inmiddels teruggedraaide
gedeeltelijke maaltijdintegratie. Geen van deze runs heeft de onderstaande
coveragepercentages opnieuw gemeten.

Na herstel van herhaalde voedselmigratie slaagden 59 gerichte tests voor
kippen, handmatige hokken en voedselmigratie, plus drie capaciteitstests.
Na het beperken van stackgebruik slaagden 121 gerichte kippen-, voedsel- en
loon-/woningtests, inclusief de eerder crashende overvol-hoktest. Daarnaast
slaagden 31 bestaande App-interieurtests. De nieuwe verzamelpresentatie wacht
op visuele acceptatie voordat App-featuretests worden uitgebreid. Een bredere
bouwplanningsselectie had 15 mislukte verwachtingen in `WorkplaceCapacityTests`;
de aparte `queenBuildsHouseAtRoadFrontage`-fixture crasht door een nil-project.
Twee van die capaciteitsgevallen en de bouwfixture falen ook zonder de
betreffende werkplanner-/bouwrefactor. De 100-dagen-enginecheck faalde op het
minimumaantal seeds met geboortes; de oorzaak is nog niet vastgesteld. Deze
runs zijn niet met coverage-instrumentatie uitgevoerd.

De beperkte selectie `VisitorCraftingTests`, `VisitorGiftDeliveryTests` en
`ContractTests` is op 20 december 2026 met
`--enable-code-coverage --no-parallel` uitgevoerd: **35 tests in 4 suites
slaagden**. De gemeten dekking is **9.807 / 25.729 regels (38,12%)**; dit is
geen coverage van de volledige GameCore-suite.

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Buildings | 499 / 904 | 55,20% |
| Economy | 2.497 / 4.470 | 55,86% |
| Farms | 139 / 981 | 14,17% |
| Population | 1.201 / 2.893 | 41,51% |
| ScavengerHunt | 7 / 1.083 | 0,65% |
| Simulation | 4.218 / 5.846 | 72,15% |
| Visitors | 440 / 2.040 | 21,57% |
| Work | 806 / 7.512 | 10,73% |

## Huidige Persistence-meting

De volledige Persistence-suite slaagde op 20 december 2026: **25 tests in 1
suite**. De gemeten dekking bleef **695 / 764 regels (90,97%)**.

## Eerdere App-metingen

Op 19 december 2026 is de App-suite opnieuw uitgevoerd met
`--enable-code-coverage --no-parallel` in een afzonderlijke buildmap.
**136 tests in 33 suites slaagden.** De gemeten productielijndekking is
**11.153 / 35.740 regels (31,21%)**. Deze meting beschrijft de werkboom op het
moment van bouwen; latere wijzigingen zijn niet automatisch inbegrepen.

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Application | 967 / 7.731 | 12,51% |
| Features/Map | 3.567 / 5.392 | 66,15% |
| Features/ScavengerHunt | 0 / 782 | 0,00% |
| Features/Telephone | 289 / 299 | 96,66% |
| Features/WalkAround | 6.244 / 15.034 | 41,53% |
| Features/WorldViews | 86 / 6.498 | 1,32% |
| Overige `Features`-bron | 0 / 4 | 0,00% |

**Belangrijke beperking:** ten tijde van deze eerdere meting was
`App/Tests/APerfectLittleWorldTests/` niet opgenomen in het testtarget. De 16
herstelde testbestanden zijn dus niet uitgevoerd en dragen niet bij aan die
meting. Die omvatte alleen `App/Tests/TelephoneFeatureTests/`; zij zegt
niets over het slagen van de herstelde tests. De `ScavengerHunt`-map bevat
SwiftUI/SceneKit-presentatiecode; deze meting omvat niet de gelijknamige
GameCore-map.

## Resultaat en betrouwbaarheid

De volgende tabel bevat historische metingen; de actuele App-, GameCore- en
Persistence-resultaten staan hierboven.

| Package | Uitgevoerde selectie | Gedekte / meetbare regels | Lijndekking | Status |
|---|---|---:|---:|---|
| App | Volledige App-suite | 11.138 / 35.630 | **31,26%** | 136 tests; 1 test faalde met 4 assertions. Profiel handmatig geëxporteerd na de fout. |
| GameCore | Alleen `VisitorCraftingTests`, `VisitorGiftDeliveryTests` en `ContractTests` | 9.266 / 23.760 | **39,00%** | 33 tests geslaagd; **geen volledige suite**. |
| Persistence | Volledige Persistence-suite | 695 / 764 | **90,97%** | 24 tests geslaagd. |

De App-coverage omvat ook code uitgevoerd door de falende test. De volledige
GameCore-suite beëindigde voortijdig met signaal 10 en leverde geen bruikbaar
coverageprofiel op. Een tweede poging zonder `MarketTests` stopte eveneens
voortijdig. De volledige runs rapporteerden ook bestaande testfouten,
waaronder schema 36 verwacht tegenover 42, en werk-/schoolverwachtingen.
Daarom is **volledige GameCore-coverage onbekend**. Het selectiepercentage
mag niet worden voorgesteld als de coverage van alle GameCore-tests.

## Oudere App-meting per bronmap

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Application | 967 / 7.688 | 12,58% |
| Features/Map | 3.571 / 5.402 | 66,11% |
| Features/Telephone | 290 / 299 | 96,99% |
| Features/WalkAround | 6.224 / 15.739 | 39,55% |
| Features/WorldViews | 86 / 6.498 | 1,32% |
| Overige `Features`-bron | 0 / 4 | 0,00% |

De falende App-test was
`WalkHouseStorageConfirmedTests.houseHingesFollowStoragePresentationWhileRunningOrPaused`:
de koelkastdeur voldeed in beide pauzestanden niet aan de verwachte hoek.

## Eerdere GameCore-meting — uitsluitend de toenmalige selectie

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Buildings | 501 / 910 | 55,05% |
| Economy | 2.151 / 3.928 | 54,76% |
| Farms | 193 / 932 | 20,71% |
| Population | 976 / 2.283 | 42,75% |
| Simulation | 4.053 / 5.641 | 71,85% |
| Visitors | 422 / 2.613 | 16,15% |
| Work | 970 / 7.453 | 13,01% |

## Persistence per bronbestand — huidige meting

| Bestand | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| GameStore.swift | 398 / 447 | 89,04% |
| GameStoreQueries.swift | 175 / 194 | 90,21% |
| SQLiteDatabase.swift | 65 / 66 | 98,48% |
| StoreModels.swift | 57 / 57 | 100,00% |

## Opnieuw meten

Gebruik voor vergelijkingen dezelfde Swift-versie, werkboom, testselectie en
brondirectories. De `GameCore`-selectie hierboven is alleen vergelijkbaar met
dezelfde selectie; voer daarnaast de volledige suite opnieuw uit zodra de
crash is opgelost. Extra tests of functies kunnen het percentage veranderen.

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
toe. Bij een geslaagde run exporteert SwiftPM de coverage-JSON onder
`.build/.../debug/codecov/`; bij een falende maar normaal afgesloten App-suite
kan het ruwe `.profraw`-bestand met `llvm-profdata merge` en `llvm-cov export`
worden geëxporteerd. Een crash kan profielen onvolledig of onbruikbaar maken.

# Testcoveragebenchmark

Meting op 19 december 2026 met Apple Swift 6.3.3 en Command Line Tools, op de
werkboom inclusief niet-gecommitte wijzigingen. De tests zijn gebouwd in
afzonderlijke tijdelijke buildmappen; er zijn geen bestaande spelstanden
gebruikt.

Dit is **lijndekking van uitvoerbare, geïnstrumenteerde Swift-regels** volgens
LLVM: hoeveel van die regels ten minste één keer is uitgevoerd. Het is geen
maat voor de kwaliteit van assertions, visuele acceptatie, alle mogelijke
uitkomsten of branchcoverage. De aantallen uitvoerbare regels verschillen van
de fysieke regels in [code-structure-baseline.md](code-structure-baseline.md).
Testbestanden en gekoppelde dependencies zijn niet meegeteld bij de percentages
van een productiepackage. Percentages zijn per bestand bij elkaar opgeteld,
gewogen naar het aantal meetbare regels.

## Huidige App-meting na samenvoeging van tests

De volledige nieuwe `APerfectLittleWorldTests`-target is op 19 december 2026
met `--enable-code-coverage --no-parallel` uitgevoerd in een afzonderlijke
buildmap en met geïsoleerde gebruikersinstellingen. **219 van 233 tests
slaagden; 14 tests faalden met 168 meldingen.** Het proces sloot normaal af;
het profiel is na de mislukte run handmatig geëxporteerd. De gemeten
App-productielijndekking is **12.573 / 35.740 regels (35,18%)**, inclusief
code uitgevoerd door falende tests. De resterende fouten moeten inhoudelijk
worden onderzocht: onder meer interieurs, camera/volgen, brug en kaart.

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Application | 1.218 / 7.731 | 15,75% |
| Features/Map | 3.917 / 5.392 | 72,64% |
| Features/ScavengerHunt | 0 / 782 | 0,00% |
| Features/Telephone | 289 / 299 | 96,66% |
| Features/WalkAround | 6.877 / 15.034 | 45,74% |
| Features/WorldViews | 272 / 6.498 | 4,19% |
| Overige `Features`-bron | 0 / 4 | 0,00% |

De 16 teruggezette bestanden en de eerdere telefoon- en Walk-tests zitten nu
in de target. Vier standalone checks staan afzonderlijk in `App/Tests/Manual/`;
zij zijn niet uitgevoerd en tellen niet mee. De hogere dekking is mede het
gevolg van de grotere testselectie en bewijst geen correcte werking of
visuele acceptatie. De GameCore- en Persistence-metingen hieronder zijn
historisch en zijn na deze wijzigingen niet opnieuw uitgevoerd.

## Eerdere aanvullende App-meting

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

Een afzonderlijke herhaalde meting van Persistence met dezelfde opties liet
**24 geslaagde tests** en **695 / 764 regels (90,97%)** zien. De uitsplitsing
per bestand hieronder is daarmee ongewijzigd.

## Resultaat en betrouwbaarheid

De volgende tabel en uitsplitsingen zijn eerdere metingen, niet de huidige
App-meting hierboven.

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

## App per huidige bronmap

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

## GameCore per huidige bronmap — uitsluitend de genoemde selectie

| Onderdeel | Gedekte / meetbare regels | Lijndekking |
|---|---:|---:|
| Buildings | 501 / 910 | 55,05% |
| Economy | 2.151 / 3.928 | 54,76% |
| Farms | 193 / 932 | 20,71% |
| Population | 976 / 2.283 | 42,75% |
| Simulation | 4.053 / 5.641 | 71,85% |
| Visitors | 422 / 2.613 | 16,15% |
| Work | 970 / 7.453 | 13,01% |

## Persistence per bronbestand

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

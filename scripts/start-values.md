# Balance debug startwaarden

Instelbare variabelen voor `scripts/balance-debug.sh`.

| Categorie | Variabele | Laagste moeilijkheid | Middelste moeilijkheid | Moeilijkste moeilijkheid | Effect |
|---|---|---:|---:|---:|---|
| Simulatie | `SEEDS` | `101 102 103 104 105` | `101 102 103 104 105` | `101 102 103 104 105` | Seeds per risiconiveau (5 runs per risico). |
| Simulatie | `RISKS` | `0 3 6` | `0 3 6` | `0 3 6` | Risiconiveaus: laag/medium/hoog (0-6). |
| Simulatie | `DAYS` | `80` | `80` | `80` | Aantal gesimuleerde dagen. |
| Simulatie | `LANGUAGE` | `dutch` | `dutch` | `dutch` | Taal (`dutch` of `english`). |
| Startpopulatie/huishoudens | `START_HOUSES` | `2` | `2` | `2` | Totaal aantal starthaushoudens (minimaal 2). |
| Startpopulatie/huishoudens | `START_ADULTS_PER_HOUSE` | `2` | `2` | `2` | Volwassenen per huishouden (1 of 2). |
| Startpopulatie/huishoudens | `EXTRA_HOUSE_RANDOM_OCCUPATIONS` | `buildingEfficiency farming woodGathering ironGathering stoneGathering hunting` | `buildingEfficiency farming woodGathering ironGathering stoneGathering hunting` | `buildingEfficiency farming woodGathering ironGathering stoneGathering hunting` | Random beroepen voor extra huishoudens. |
| Startniveaus | `START_HOUSE_LEVEL` | `1` | `1` | `1` | Startniveau van huizen. |
| Startniveaus | `START_BUILDING_LEVEL` | `1` | `1` | `1` | Startniveau van werkplekken/school/markt (niet hoofdkasteel). |
| Startniveaus | `START_MAIN_LEVEL` | `1` | `1` | `1` | Startniveau van hoofdkasteel. |
| Startvaardigheden | `START_TRADE_SKILL` | `10` | `10` | `10` | Startniveau van het beroepsvak van volwassenen. |
| Startvaardigheden | `START_BUILDING_SKILL` | `5` | `5` | `5` | Startniveau bouwvaardigheid (`buildingEfficiency`) van volwassenen. |
| Startvoorraden/economie | `START_FOOD_PER_HOUSE` | leeg (standaard D-429) | leeg (standaard D-429) | leeg (standaard D-429) | Startvoedsel per huishouden; leeg = `bewoners × dagelijkse behoefte × 4`. |
| Startvoorraden/economie | `START_MAIN_FOOD` | `100` | `100` | `100` | Startvoedsel in hoofdkasteel/koningin. |
| Startvoorraden/economie | `START_HOUSE_BUDGET` | leeg (standaardformule) | leeg (standaardformule) | leeg (standaardformule) | Startbudget per huishouden; leeg = `starterCoinsPerAdult * starterHouseCapacity` (nu 200). |
| Startvoorraden/economie | `START_WOOD_PER_HOUSE` | `0` | `0` | `0` | Extra starthout per huishouden. |
| Startvoorraden/economie | `START_STONE_PER_HOUSE` | `0` | `0` | `0` | Extra startsteen per huishouden. |
| Startvoorraden/economie | `START_IRON_PER_HOUSE` | `0` | `0` | `0` | Extra startijzer per huishouden. |
| Startvoorraden/economie | `START_GOODS_PER_HOUSE` | `0` | `0` | `0` | Startgoederen per huishouden. |
| Startvoorraden/economie | `START_NAILS_PER_HOUSE` | `0` | `0` | `0` | Startspijkers per huishouden. |
| Startvoorraden/economie | `START_BRICKS_PER_HOUSE` | `0` | `0` | `0` | Startbakstenen per huishouden. |
| Startvoorraden/economie | `START_WOOL_PER_HOUSE` | `0` | `0` | `0` | Startwol per huishouden (`0` laat het veld leeg/nil). |
| Startwereld/opzet | `START_FARMS` | `0` | `0` | `0` | Aantal startboerderijen (nu geen startfarm). |
| Startwereld/opzet | `START_FARM_TYPE` | `grain` | `grain` | `grain` | Starttype voor toegevoegde boerderijen (`cows`, `chickens`, `pigs`, `goats`, `sheep`, `grain`, `potatoes`, `corn`). |
| Startwereld/opzet | `START_MARKETS` | `1` | `1` | `1` | Aantal startmarkten (nu 1 via D-502). |
| Startwereld/opzet | `START_OBJECTS_PER_KIND` | `4` | `4` | `4` | Aantal startgrondstofobjecten per soort (`tree`, `wildAnimal`, `stone`, `iron`, `plant`). |
| Startwereld/opzet | `START_COOP_HENS` | `4` | `4` | `4` | Aantal starterhennen in de kippenren (naast 1 haan; standaard `Balance.coopStarterHens`). |
| Startwereld/opzet | `START_COLLAPSE_AFTER_DAYS` | `10` | `10` | `10` | Aantal dagen na ongebruik/leegstand waarna een gebouw instort (markt/boerderij/leeg huis; D-718 standaard 10). |

Vast (niet instelbaar): simulatiesnelheid `x60`.


./scripts/balance-debug.sh CONFIG_MD=start-values.md CONFIG_COLUMN="Middelste moeilijkheid" SEEDS_LIMIT=1
./scripts/balance-debug.sh CONFIG_MD=start-values.md CONFIG_COLUMN="Moeilijkste moeilijkheid" SEEDS_LIMIT=1

Dan per keer één moeilijkheidsgraad (alle seeds uit de tabel):
./scripts/balance-debug.sh CONFIG_MD=start-values.md CONFIG_COLUMN="Laagste moeilijkheid"
Daarna eventueel:
./scripts/balance-debug.sh CONFIG_MD=start-values.md CONFIG_COLUMN="Middelste moeilijkheid"
./scripts/balance-debug.sh CONFIG_MD=start-values.md CONFIG_COLUMN="Moeilijkste moeilijkheid" 

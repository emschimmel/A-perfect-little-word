# Balance debug startwaarden

Instelbare variabelen voor `scripts/balance-debug.sh`.

| Categorie | Variabele | Standaard | Effect |
|---|---|---:|---|
| Simulatie | `SEEDS` | `101 102 103 104 105` | Seeds per risiconiveau (5 runs per risico). |
| Simulatie | `RISKS` | `0 3 6` | Risiconiveaus: laag/medium/hoog (0-6). |
| Simulatie | `DAYS` | `80` | Aantal gesimuleerde dagen. |
| Simulatie | `LANGUAGE` | `dutch` | Taal (`dutch` of `english`). |
| Startpopulatie/huishoudens | `START_HOUSES` | `2` | Totaal aantal starthaushoudens (minimaal 2). |
| Startpopulatie/huishoudens | `START_ADULTS_PER_HOUSE` | `2` | Volwassenen per huishouden (1 of 2). |
| Startpopulatie/huishoudens | `EXTRA_HOUSE_RANDOM_OCCUPATIONS` | `buildingEfficiency farming woodGathering ironGathering stoneGathering hunting` | Random beroepen voor extra huishoudens. |
| Startniveaus | `START_HOUSE_LEVEL` | `1` | Startniveau van huizen. |
| Startniveaus | `START_BUILDING_LEVEL` | `1` | Startniveau van werkplekken/school/markt (niet hoofdkasteel). |
| Startniveaus | `START_MAIN_LEVEL` | `1` | Startniveau van hoofdkasteel. |
| Startvaardigheden | `START_TRADE_SKILL` | `10` | Startniveau van het beroepsvak van volwassenen. |
| Startvaardigheden | `START_BUILDING_SKILL` | `5` | Startniveau bouwvaardigheid (`buildingEfficiency`) van volwassenen. |
| Startvoorraden/economie | `START_FOOD_PER_HOUSE` | leeg (standaard D-429) | Startvoedsel per huishouden; leeg = `bewoners × dagelijkse behoefte × 4`. |
| Startvoorraden/economie | `START_MAIN_FOOD` | `100` | Startvoedsel in hoofdkasteel/koningin. |
| Startvoorraden/economie | `START_HOUSE_BUDGET` | leeg (standaardformule) | Startbudget per huishouden; leeg = `starterCoinsPerAdult * starterHouseCapacity` (nu 200). |
| Startvoorraden/economie | `START_WOOD_PER_HOUSE` | `0` | Extra starthout per huishouden. |
| Startvoorraden/economie | `START_STONE_PER_HOUSE` | `0` | Extra startsteen per huishouden. |
| Startvoorraden/economie | `START_IRON_PER_HOUSE` | `0` | Extra startijzer per huishouden. |
| Startvoorraden/economie | `START_GOODS_PER_HOUSE` | `0` | Startgoederen per huishouden. |
| Startvoorraden/economie | `START_NAILS_PER_HOUSE` | `0` | Startspijkers per huishouden. |
| Startvoorraden/economie | `START_BRICKS_PER_HOUSE` | `0` | Startbakstenen per huishouden. |
| Startvoorraden/economie | `START_WOOL_PER_HOUSE` | `0` | Startwol per huishouden (`0` laat het veld leeg/nil). |

Vast (niet instelbaar): simulatiesnelheid `x60`.

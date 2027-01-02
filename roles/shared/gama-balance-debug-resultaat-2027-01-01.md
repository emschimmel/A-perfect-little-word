# Voorlopige balansmeting — 1 januari 2027

D-945/D-947 zijn nog niet volledig in de gameplay verwerkt; deze meting is
geen eindvalidatie van die besluiten. De oorspronkelijke template blijft behouden.
De standaardwaarden uit `scripts/start-values.md` zijn gebruikt: 80 dagen,
twee starthuizen, vriendelijke koningin en immigratie uit. De bestaande
debugrunner laadt niet alle YAML-regels; de cijfers volgen die runner.
Engine-runner SHA-256: `67c1bcdfa40efeade8b7f681c06e0be781845e87e2830e66462f05cc6fbc0948`.

### Balanse benchmarks

bij het laagste risico gehalte voor alle huishoudens en op drop niveau, koningin vriendelijk, immigratie uit:
- Uiterlijk op dag 30 is minimaal 1 kind geboren.
- Er sterft niemand de eerste 80 dagen.
- Binnen 60 dagen zijn er 2 gebouwen bijgebouwd.
- Uiterlijk op dag 60 is minimaal 1 kind volwassen en heeft een eigen huis gebouwd en er heen verhuist.
- Uiterlijk op dag 20 is er een boerderij gebouwd en in gebruik genomen voor minimaal 1 dag.

bij het medium risico gehalte voor alle huishoudens en op drop niveau, koningin vriendelijk, immigratie uit:
- Uiterlijk op dag 50 zijn minimaal 2 kind geboren.
- Er sterft niemand de eerste 50 dagen.
- Uiterlijk op dag 50 is minimaal 1 kind volwassen en heeft een eigen huis gebouwd en er heen verhuist.
- Uiterlijk op dag 30 is er een boerderij gebouwd en in gebruik genomen voor minimaal 3 dagen.

bij het hoogste risico gehalte voor alle huishoudens en op drop niveau, koningin vriendelijk, immigratie uit:
- Uiterlijk op dag 30 zijn minimaal 2 kind geboren.
- Er sterft niemand de eerste 20 dagen.
- Uiterlijk op dag 40 is minimaal 1 kind volwassen en heeft een eigen huis gebouwd en er heen verhuist.
- Uiterlijk op dag 40 is er een boerderij gebouwd en in gebruik genomen voor minimaal 3 dagen.

### Regels
Een huishouden mag nooit een ander risico level krijgen dan wat er vast gesteld is bij de start van de simulatie.
De Immigratie feature staat uit.
De Koningin staat op niveau vriendelijk.

### Hoe

Run 5 simulaties voor elk van de 3 risico niveaus, en noteer de resultaten.
Gebouwen die geteld worden zijn alleen de gebouwen die door de bewoners gebouwd zijn, niet de gebouwen die al in het dorp aanwezig waren bij de start van de simulatie. (dit is inclusief de boerderij, woonhuizen, werkplaatsen, extra markt, school etc).

Samenvatting:

| Resultaten | Laag | Medium | Hoog |
|---|---|---|---|
| Aantal kinderen geboren regel | 5/5 | 5/5 | 2/5 |
| Sterfteregel | 5/5 | 5/5 | 5/5 |
| Aantal kinderen uit huis regel | 0/5 | 0/5 | 0/5 |
| Aantal gebouwde boerderijen regel | 0/5 | 1/5 | 5/5 |
| Aantal gebouwen gebouwd regel | 4/5 | n.v.t. | n.v.t. |
| Alle toepasselijke regels | 0/5 | 0/5 | 0/5 |

Alle 15 runs bereikten dag 80 zonder game-over of simulatiefout. In één run
(hoog risico, seed 102) overleden tussen dag 60 en 80 twee bewoners. De
sterfteregel hierboven gebruikt per risico de deadline uit de template.
Geen run voldoet aan alle benchmarkregels; in geen run verhuisde een geboren
kind binnen de betreffende deadline na volwassenwording naar een nieuw huis.

Bij volwassenen was koken 912 van de 1260 daadwerkelijk gevolgde
leerling-vakdagen (72,4%); de overige 348 betroffen andere vakken.
Bij kinderen was dat 193 van de 1460 leerling-vakdagen (13,2%).

`onbekend` betekent dat een deadline niet werd bereikt of dat niet te
bewijzen is dat de verhuizer zelf het huis bouwde. Dit is niet als
geslaagd of mislukt meegeteld. Een run zonder verhuizing voldoet niet
aan de verhuisregel.

Detail niveau:

| Resultaat | min Laag | avg Laag | max Laag | min Medium | avg Medium | max Medium | min Hoog | avg Hoog | max Hoog |
|---|---|---|---|---|---|---|---|---|---|
| Economische waarde (dag 60) | 17765 | 26842,2 | 35064 | 14122 | 23334,8 | 31625 | 14618 | 21811,2 | 24234 |
| Sterfte tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Sterfte tot dag 40 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Sterfte tot dag 50 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Sterfte tot dag 60 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Geboorte tot dag 30 | 1 | 1,6 | 2 | 1 | 1,2 | 2 | 1 | 1,4 | 2 |
| Geboorte tot dag 40 | 1 | 1,6 | 2 | 2 | 2 | 2 | 1 | 1,4 | 2 |
| Geboorte tot dag 50 | 1 | 1,6 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Geboorte tot dag 60 | 1 | 1,6 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Aantal kinderen uit huis tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal kinderen uit huis tot dag 40 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal kinderen uit huis tot dag 50 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal kinderen uit huis tot dag 60 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Gebouwen gebouwd tot dag 30 | 0 | 0,6 | 2 | 0 | 1,2 | 3 | 1 | 1,6 | 3 |
| Gebouwen gebouwd tot dag 40 | 0 | 1,2 | 2 | 0 | 1,4 | 3 | 1 | 1,8 | 3 |
| Gebouwen gebouwd tot dag 50 | 0 | 1,6 | 2 | 1 | 1,6 | 3 | 1 | 2 | 3 |
| Gebouwen gebouwd tot dag 60 | 0 | 2 | 3 | 1 | 1,6 | 3 | 1 | 2 | 3 |
| Gebouwen geupgrade tot dag 30 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Gebouwen geupgrade tot dag 40 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Gebouwen geupgrade tot dag 50 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Gebouwen geupgrade tot dag 60 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Woonhuizen tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Woonhuizen tot dag 40 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Woonhuizen tot dag 50 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Woonhuizen tot dag 60 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Busreizen tot dag 30 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 |
| Busreizen tot dag 40 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 |
| Busreizen tot dag 50 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 |
| Busreizen tot dag 60 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 | ≥0 |
| Koningin geld uitgegeven tot dag 30 | 830 | 2320 | 5050 | 780 | 1990 | 3940 | 1310 | 2760 | 4410 |
| Koningin geld uitgegeven tot dag 40 | 1520 | 6062 | 9420 | 1200 | 4240 | 7260 | 2330 | 4992,2 | 6981 |
| Koningin geld uitgegeven tot dag 50 | 3720 | 9884 | 14360 | 3820 | 7760,4 | 11900 | 5970 | 7558,2 | 9421 |
| Koningin geld uitgegeven tot dag 60 | 7610 | 12555,4 | 16719 | 6370 | 10657,8 | 14626 | 6610 | 10389,2 | 12109 |
| Geld verzameld tot dag 30 | 1590 | 3526 | 6660 | 1480 | 2864 | 4380 | 2270 | 4070 | 5970 |
| Geld verzameld tot dag 40 | 2850 | 7692 | 11560 | 2090 | 5584 | 9370 | 3570 | 6744,2 | 8560 |
| Geld verzameld tot dag 50 | 5130 | 11778 | 16950 | 5250 | 9522 | 14580 | 8450 | 9917,4 | 11500 |
| Geld verzameld tot dag 60 | 9110 | 14499,6 | 19309 | 7800 | 12584,2 | 17640 | 9750 | 13129,8 | 14390 |
| Voedsel verzameld tot dag 30 | 1096 | 1192,6 | 1261 | 1090 | 1147,2 | 1248 | 1096 | 1235,8 | 1291 |
| Voedsel verzameld tot dag 40 | 1492 | 1655,6 | 1809 | 1422 | 1590,4 | 1738 | 1477 | 1611,6 | 1692 |
| Voedsel verzameld tot dag 50 | 1954 | 2210,8 | 2437 | 1849 | 2104,2 | 2370 | 1959 | 2066,2 | 2189 |
| Voedsel verzameld tot dag 60 | 2262 | 2551,6 | 2861 | 2293 | 2467,2 | 2739 | 2285 | 2489,4 | 2661 |
| Hout verzameld tot dag 30 | 108 | 176 | 236 | 110 | 156,4 | 174 | 132 | 160,8 | 216 |
| Hout verzameld tot dag 40 | 130 | 188,8 | 256 | 174 | 190,8 | 212 | 132 | 191,2 | 282 |
| Hout verzameld tot dag 50 | 152 | 202 | 256 | 174 | 217,2 | 240 | 196 | 234,4 | 324 |
| Hout verzameld tot dag 60 | 152 | 218,8 | 278 | 174 | 217,2 | 240 | 196 | 243,2 | 324 |
| Ijzer verzameld tot dag 30 | 20 | 73,6 | 154 | 20 | 70 | 154 | 42 | 51,6 | 66 |
| Ijzer verzameld tot dag 40 | 20 | 73,6 | 154 | 42 | 74,4 | 154 | 42 | 56 | 66 |
| Ijzer verzameld tot dag 50 | 42 | 78 | 154 | 62 | 86,8 | 154 | 62 | 68,8 | 88 |
| Ijzer verzameld tot dag 60 | 42 | 91,2 | 154 | 62 | 100 | 154 | 62 | 72,8 | 88 |
| Steen verzameld tot dag 30 | 44 | 101,2 | 154 | 22 | 57,2 | 88 | 22 | 35,2 | 66 |
| Steen verzameld tot dag 40 | 44 | 105,6 | 154 | 22 | 61,6 | 88 | 22 | 35,2 | 66 |
| Steen verzameld tot dag 50 | 44 | 105,6 | 154 | 22 | 61,6 | 88 | 22 | 43,2 | 66 |
| Steen verzameld tot dag 60 | 44 | 105,6 | 154 | 22 | 61,6 | 88 | 22 | 51,6 | 88 |
| Aantal gemiste werkdagen tot dag 30 | 9 | 17 | 27 | 11 | 15 | 19 | 14 | 19 | 24 |
| Aantal gemiste werkdagen tot dag 40 | 16 | 29 | 41 | 17 | 26,4 | 35 | 23 | 31 | 38 |
| Aantal gemiste werkdagen tot dag 50 | 22 | 37,8 | 51 | 27 | 36,2 | 47 | 35 | 40,4 | 47 |
| Aantal gemiste werkdagen tot dag 60 | 33 | 46,8 | 60 | 40 | 48,2 | 58 | 46 | 52,2 | 57 |
| Aantal restaurants gebouwd tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal restaurants gebouwd tot dag 40 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0,2 | 1 |
| Aantal restaurants gebouwd tot dag 50 | 0 | 0,2 | 1 | 0 | 0 | 0 | 0 | 0,4 | 1 |
| Aantal restaurants gebouwd tot dag 60 | 0 | 0,6 | 1 | 0 | 0 | 0 | 0 | 0,4 | 1 |
| Aantal dagen op boerderij gewerkt tot dag 30 | 0 | 2 | 6 | 0 | 1,6 | 6 | 1 | 6,6 | 12 |
| Aantal dagen op boerderij gewerkt tot dag 40 | 0 | 6,4 | 12 | 0 | 4,8 | 13 | 4 | 11,8 | 17 |
| Aantal dagen op boerderij gewerkt tot dag 50 | 0 | 12,4 | 20 | 0 | 10,2 | 21 | 9 | 17,2 | 22 |
| Aantal dagen op boerderij gewerkt tot dag 60 | 0 | 15,6 | 25 | 0 | 14,2 | 26 | 13 | 22,4 | 28 |
| Krant giften tot dag 30 | — | — | — | — | — | — | — | — | — |
| Krant giften tot dag 40 | — | — | — | — | — | — | — | — | — |
| Krant giften tot dag 50 | — | — | — | — | — | — | — | — | — |
| Krant giften tot dag 60 | — | — | — | — | — | — | — | — | — |

Alle aantallen zijn cumulatief. De bereikte meetdagen per risico staan
hieronder; gemiddelden gebruiken uitsluitend daadwerkelijk bereikte dagen.
Busreizen zijn ondergrenzen (uurlijkse steekproeven kunnen korte reizen
missen). Krantgiften zijn niet betrouwbaar geregistreerd en staan als `—`.
Economische waarde is de ruwe proxy van de bestaande debugrunner.
Gebouwde gebouwen zijn nieuwe gebouwen, exclusief starters; upgrades
tellen ieder gebouw eenmaal. Detail verhuizingen telt geboren kinderen die
na volwassenwording naar een nieuw huis verhuisden, ongeacht wie bouwde.
Boerderijdagen tellen dagen met werk op minstens één nieuwe boerderij.
Een gemiste werkdag is volgens de debugrunner een dag zonder werk of les,
ook bij feestdag, zwangerschap of overlijden; gedeeltelijk werk telt mee.

| Bereikte meetdag | Laag | Medium | Hoog |
|---|---:|---:|---:|
| 20 | 5/5 | 5/5 | 5/5 |
| 30 | 5/5 | 5/5 | 5/5 |
| 40 | 5/5 | 5/5 | 5/5 |
| 50 | 5/5 | 5/5 | 5/5 |
| 60 | 5/5 | 5/5 | 5/5 |
| 80 | 5/5 | 5/5 | 5/5 |

## Gevolgde scholing

Leerling-vakdagen tellen per persoon en vak één keer per dag waarop werkelijk
les is gevolgd; één persoon kan op een dag meerdere vakken volgen. Kind of
volwassene is bepaald aan het begin van de dag.

| Risico | Volwassenen: koken | Volwassenen: alle vakken | Kinderen: koken | Kinderen: alle vakken |
|---|---:|---:|---:|---:|
| Laag | 325 | 429 | 57 | 472 |
| Medium | 317 | 428 | 55 | 510 |
| Hoog | 270 | 403 | 81 | 478 |

### Vakken per risiconiveau

**Laag**
- Volwassenen: cooking: 325, farming: 7, hunting: 9, ironGathering: 14, ironWorking: 16, stoneGathering: 12, stoneWorking: 2, teaching: 10, trading: 6, woodGathering: 13, woodWorking: 15.
- Kinderen: buildingEfficiency: 60, cooking: 57, farming: 46, hunting: 43, ironGathering: 40, ironWorking: 37, stoneGathering: 34, stoneWorking: 33, teaching: 33, trading: 31, woodGathering: 28, woodWorking: 30.

**Medium**
- Volwassenen: cooking: 317, farming: 8, hunting: 13, ironGathering: 16, ironWorking: 17, stoneGathering: 10, stoneWorking: 5, teaching: 7, trading: 4, woodGathering: 16, woodWorking: 15.
- Kinderen: buildingEfficiency: 55, cooking: 55, farming: 48, hunting: 46, ironGathering: 45, ironWorking: 43, stoneGathering: 41, stoneWorking: 40, teaching: 39, trading: 36, woodGathering: 33, woodWorking: 29.

**Hoog**
- Volwassenen: cooking: 270, farming: 6, hunting: 9, ironGathering: 21, ironWorking: 20, stoneGathering: 10, stoneWorking: 15, teaching: 10, trading: 3, woodGathering: 19, woodWorking: 20.
- Kinderen: buildingEfficiency: 90, cooking: 81, farming: 75, hunting: 36, ironGathering: 36, ironWorking: 33, stoneGathering: 30, stoneWorking: 25, teaching: 20, trading: 18, woodGathering: 17, woodWorking: 17.

Lijst van vroegtijdige game over of simulatiefouten:

| Seed | Risico | Laatst voltooide dag | Reden |
|---:|---|---:|---|

Top 15 van de beste simulaties:

Rangschikking op het aantal behaalde toepasselijke benchmarkregels; runs
met onbekende regels krijgen geen rang. Gelijke scores delen een plaats.

| Plaats | Risico | Seed | Behaald/toepasselijk | Laatste dag | Geboorten dag 60 | Sterfte dag 60 | Nieuwe gebouwen dag 60 | Zelf gebouwd en verhuisd | Boerderijdagen dag 60 |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | Laag | 101 | 3/5 | 80 | 1 | 0 | 2 | 0 | 25 |
| 1 | Laag | 102 | 3/5 | 80 | 1 | 0 | 2 | 0 | 12 |
| 1 | Laag | 104 | 3/5 | 80 | 2 | 0 | 3 | 0 | 19 |
| 1 | Laag | 105 | 3/5 | 80 | 2 | 0 | 3 | 0 | 22 |
| 5 | Medium | 103 | 3/4 | 80 | 2 | 0 | 1 | 0 | 26 |
| 5 | Hoog | 101 | 3/4 | 80 | 2 | 0 | 3 | 0 | 20 |
| 5 | Hoog | 104 | 3/4 | 80 | 2 | 0 | 2 | 0 | 13 |
| 8 | Laag | 103 | 2/5 | 80 | 2 | 0 | 0 | 0 | 0 |
| 9 | Medium | 101 | 2/4 | 80 | 2 | 0 | 3 | 0 | 21 |
| 9 | Medium | 102 | 2/4 | 80 | 2 | 0 | 1 | 0 | 13 |
| 9 | Medium | 104 | 2/4 | 80 | 2 | 0 | 1 | 0 | 11 |
| 9 | Medium | 105 | 2/4 | 80 | 2 | 0 | 2 | 0 | 0 |
| 9 | Hoog | 102 | 2/4 | 80 | 2 | 0 | 2 | 0 | 27 |
| 9 | Hoog | 103 | 2/4 | 80 | 2 | 0 | 2 | 0 | 24 |
| 9 | Hoog | 105 | 2/4 | 80 | 2 | 0 | 1 | 0 | 28 |

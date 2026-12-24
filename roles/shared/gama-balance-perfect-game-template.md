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
| Aantal kinderen geboren regel | 5/5 | 3/5 | 1/5 |
| Sterfteregel | 4/5 | 4/5 | 5/5 |
| Aantal kinderen uit huis regel | 0/5 | 0/5 | 0/5 |
| Aantal gebouwde boerderijen regel | 0/5 | 0/5 | 0/5 |
| Aantal gebouwen gebouwd regel | 2/5 | n.v.t. | n.v.t. |
| Alle toepasselijke regels | 0/5 | 0/5 | 0/5 |

Nieuwe metingen op 23 december 2026: seeds 101–105 voor risico 0, 3 en 6,
vriendelijke koningin en immigratie uit. Gemeten met de actuele werkboom
inclusief D-782–D-784; niet met oude resultaten. Laag is gevolgd tot dag 80,
medium en hoog tot dag 60, tenzij hieronder anders vermeld.

In een geïsoleerde meetkopie kregen nieuwe huizen direct het gekozen
algemene risico; de gewone spelcode blijft op dit punt ongewijzigd.
Bij alle runs is gecontroleerd dat geen huishouden een afwijkend risico had.
De kinderwens-prioriteit (vol huis met volwassen paar) is experimenteel.

De uit-huisregel hierboven telt alleen een geboren kind dat volwassen werd,
zelf aan het nieuwe huis bouwde en erheen verhuisde. Als iemand anders mag
bouwen zijn de aantallen gehaald: 1/5, 1/5, 0/5 (laag, medium, hoog).

Per run zijn geboorten, sterfte, zelfbouw en boerderijdagen gemeten tot
hun risicospecifieke deadline; gebouwen tot dag 60. Boerderijdagen tellen
de meest gebruikte afzonderlijke nieuwe boerderij. — betekent niet meetbaar
omdat de run de deadline niet bereikte.

| Risico | Seed | Laatste dag | Geboorten | Sterfte | Nieuwe gebouwen dag 60 | Zelf gebouwd en verhuisd | Boerderijdagen |
|---|---:|---:|---:|---:|---:|---:|---:|
| Laag | 101 | 80 | 1 | 0 | 0 | 0 | 0 |
| Laag | 102 | 80 | 1 | 0 | 3 | 0 | 0 |
| Laag | 103 | 80 | 2 | 0 | 1 | 0 | 0 |
| Laag | 104 | 80 | 1 | 0 | 7 | 0 | 0 |
| Laag | 105 | 80 | 2 | 1 | 0 | 0 | 0 |
| Medium | 101 | 60 | 1 | 0 | 0 | 0 | 0 |
| Medium | 102 | 60 | 2 | 0 | 0 | 0 | 0 |
| Medium | 103 | 60 | 1 | 0 | 0 | 0 | 0 |
| Medium | 104 | 60 | 4 | 0 | 6 | 0 | 2 |
| Medium | 105 | 60 | 3 | 3 | 0 | 0 | 0 |
| Hoog | 101 | 60 | 1 | 0 | 0 | 0 | 0 |
| Hoog | 102 | 60 | 1 | 0 | 8 | 0 | 1 |
| Hoog | 103 | 60 | 2 | 0 | 3 | 0 | 0 |
| Hoog | 104 | 60 | 1 | 0 | 0 | 0 | 0 |
| Hoog | 105 | 60 | 1 | 0 | 3 | 0 | 0 |

Detail niveau:
| Resultaat | min Laag | avg Laag | max Laag | min Medium | avg Medium | max Medium | min Hoog | avg Hoog | max Hoog |
|---|---|---|---|---|---|---|---|---|---|
| Sterfte tot dag 30 | 0 | 0,2 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| Sterfte tot dag 40 | 0 | 0,2 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| Sterfte tot dag 50 | 0 | 0,2 | 1 | 0 | 0,6 | 3 | 0 | 0 | 0 |
| Sterfte tot dag 60 | 0 | 0,2 | 1 | 0 | 0,6 | 3 | 0 | 0,4 | 2 |
| Geboorte tot dag 30 | 1 | 1,4 | 2 | 1 | 1,4 | 2 | 1 | 1,2 | 2 |
| Geboorte tot dag 40 | 1 | 1,6 | 2 | 1 | 1,8 | 3 | 1 | 1,6 | 2 |
| Geboorte tot dag 50 | 1 | 1,6 | 2 | 1 | 2,2 | 4 | 1 | 1,6 | 2 |
| Geboorte tot dag 60 | 1 | 1,8 | 2 | 1 | 2,8 | 5 | 1 | 2,6 | 4 |
| Aantal kinderen uit huis tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal kinderen uit huis tot dag 40 | 0 | 0 | 0 | 0 | 0,2 | 1 | 0 | 0 | 0 |
| Aantal kinderen uit huis tot dag 50 | 0 | 0 | 0 | 0 | 0,2 | 1 | 0 | 0,2 | 1 |
| Aantal kinderen uit huis tot dag 60 | 0 | 0,2 | 1 | 0 | 0,2 | 1 | 0 | 0,6 | 1 |
| Gebouwen gebouwd tot dag 30 | 0 | 0 | 0 | 0 | 0,6 | 3 | 0 | 0,6 | 3 |
| Gebouwen gebouwd tot dag 40 | 0 | 0 | 0 | 0 | 1,2 | 6 | 0 | 0,8 | 4 |
| Gebouwen gebouwd tot dag 50 | 0 | 0,2 | 1 | 0 | 1,2 | 6 | 0 | 1,4 | 4 |
| Gebouwen gebouwd tot dag 60 | 0 | 2,2 | 7 | 0 | 1,2 | 6 | 0 | 2,8 | 8 |
| Gebouwen geupgrade tot dag 30 | 1 | 1,8 | 2 | 1 | 1,8 | 2 | 1 | 1,8 | 2 |
| Gebouwen geupgrade tot dag 40 | 1 | 1,8 | 2 | 1 | 1,8 | 2 | 1 | 1,8 | 2 |
| Gebouwen geupgrade tot dag 50 | 1 | 1,8 | 2 | 2 | 2 | 2 | 1 | 1,8 | 2 |
| Gebouwen geupgrade tot dag 60 | 1 | 1,8 | 2 | 2 | 2 | 2 | 1 | 1,8 | 2 |
| Woonhuizen tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Woonhuizen tot dag 40 | 0 | 0 | 0 | 0 | 0,6 | 3 | 0 | 0 | 0 |
| Woonhuizen tot dag 50 | 0 | 0,2 | 1 | 0 | 0,6 | 3 | 0 | 0,4 | 2 |
| Woonhuizen tot dag 60 | 0 | 1 | 4 | 0 | 0,6 | 3 | 0 | 1,4 | 3 |
| Busreizen tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Busreizen tot dag 40 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Busreizen tot dag 50 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Busreizen tot dag 60 | 0 | 0 | 0 | 0 | 0,2 | 1 | 0 | 0 | 0 |
| Koningin geld uitgegeven tot dag 30 | 2150 | 2968 | 3870 | 1840 | 2762 | 4860 | 1870 | 3180 | 5310 |
| Koningin geld uitgegeven tot dag 40 | 2760 | 3852 | 5220 | 2870 | 4760 | 7410 | 1870 | 4044 | 6160 |
| Koningin geld uitgegeven tot dag 50 | 3770 | 5402 | 8550 | 3630 | 6224 | 9950 | 1870 | 5205,8 | 10009 |
| Koningin geld uitgegeven tot dag 60 | 4040 | 7802 | 11110 | 4770 | 8878 | 17410 | 1870 | 6109,8 | 12369 |
| Geld verzameld tot dag 30 | 155 | 182,6 | 197 | 136 | 177 | 199 | 135 | 167,2 | 192 |
| Geld verzameld tot dag 40 | 204 | 216,6 | 227 | 203 | 218 | 234 | 165 | 209 | 228 |
| Geld verzameld tot dag 50 | 244 | 262,4 | 277 | 262 | 266,8 | 271 | 195 | 249 | 269 |
| Geld verzameld tot dag 60 | 274 | 305,2 | 330 | 285 | 311,8 | 333 | 225 | 284 | 313 |
| Voedsel verzameld tot dag 30 | 1020 | 1158 | 1240 | 1130 | 1180 | 1240 | 1120 | 1210 | 1270 |
| Voedsel verzameld tot dag 40 | 1300 | 1514 | 1650 | 1470 | 1596,4 | 1680 | 1400 | 1560 | 1700 |
| Voedsel verzameld tot dag 50 | 1690 | 1938 | 2160 | 1750 | 2100 | 2550 | 1910 | 2059,8 | 2309 |
| Voedsel verzameld tot dag 60 | 1970 | 2282 | 2560 | 2030 | 2490,6 | 3303 | 2280 | 2585,8 | 2950 |
| Hout verzameld tot dag 30 | 100 | 212 | 300 | 80 | 212 | 320 | 200 | 284 | 340 |
| Hout verzameld tot dag 40 | 100 | 268 | 420 | 120 | 268 | 400 | 240 | 348 | 440 |
| Hout verzameld tot dag 50 | 120 | 336 | 560 | 140 | 340 | 560 | 320 | 436 | 620 |
| Hout verzameld tot dag 60 | 140 | 400 | 720 | 160 | 388 | 680 | 320 | 500 | 780 |
| Ijzer verzameld tot dag 30 | 20 | 168 | 340 | 60 | 144 | 200 | 120 | 188 | 300 |
| Ijzer verzameld tot dag 40 | 20 | 216 | 460 | 60 | 172 | 240 | 160 | 244 | 360 |
| Ijzer verzameld tot dag 50 | 40 | 276 | 600 | 60 | 236 | 400 | 180 | 332 | 460 |
| Ijzer verzameld tot dag 60 | 80 | 340 | 760 | 60 | 292 | 500 | 220 | 424 | 620 |
| Aantal gemiste werkdagen tot dag 30 | 11 | 16 | 19 | 11 | 16 | 20 | 10 | 14 | 16 |
| Aantal gemiste werkdagen tot dag 40 | 16 | 26,6 | 31 | 17 | 25,8 | 35 | 20 | 25,2 | 29 |
| Aantal gemiste werkdagen tot dag 50 | 17 | 35,6 | 44 | 24 | 32,6 | 46 | 22 | 32,8 | 41 |
| Aantal gemiste werkdagen tot dag 60 | 30 | 54 | 69 | 30 | 49,2 | 63 | 35 | 46,6 | 57 |
| Aantal restaurants gebouwd tot dag 30 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal restaurants gebouwd tot dag 40 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal restaurants gebouwd tot dag 50 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Aantal restaurants gebouwd tot dag 60 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0,2 | 1 |
| Aantal dagen op boerderij gewerkt tot dag 30 | 0 | 0 | 0 | 0 | 0,4 | 2 | 0 | 0,2 | 1 |
| Aantal dagen op boerderij gewerkt tot dag 40 | 0 | 0 | 0 | 0 | 0,8 | 4 | 0 | 0,4 | 2 |
| Aantal dagen op boerderij gewerkt tot dag 50 | 0 | 0 | 0 | 0 | 2,4 | 12 | 0 | 2,2 | 10 |
| Aantal dagen op boerderij gewerkt tot dag 60 | 0 | 0 | 0 | 0 | 4,2 | 21 | 0 | 5 | 17 |

Definities: aantallen zijn cumulatief. Gebouwen en woonhuizen zijn nieuwe
gebouwen, exclusief starters; bij upgrades telt elk gebouw maximaal één keer.
Kinderen uit huis in de detailtabel zijn geboren kinderen die na volwassenwording
naar een nieuw gebouwd huis verhuisden, ongeacht wie bouwde. Busreizen tellen
instapmomenten van bewoners. Geld uitgegeven en verzameld zijn respectievelijk
de totale uitgaven en inkomsten van de koningin; de laatste is een expliciete
interpretatie van de ongespecificeerde rij ‘Geld verzameld’. Voedsel, hout en
ijzer zijn geregistreerde productie, geen voorraden. Boerderijdagen tellen
kalenderdagen waarop minstens één nieuwe boerderij werd bewerkt. Een gemiste
werkdag is een dag waarop een volwassene helemaal niet werkte, ook zonder
werkopdracht; deels werken telt als gewerkt. Volwassenen die bij het begin
van de dag leefden of die dag volwassen werden tellen mee, ook op feestdagen
en bij zwangerschap of overlijden die dag.

Lijst van vroegtijdige game over of simulatiefouten:
| ID | Risico niveau | Dag | Reden |
|---|---|---|---|

Top 15 van de beste simuaties:
| Risico | Seed | Laatste dag | Geboorten | Sterfte | Nieuwe gebouwen dag 60 | Zelf gebouwd en verhuisd | Boerderijdagen |
|---|---:|---:|---:|---:|---:|---|---|
| Laag | 104 | 80 | 1 | 0 | 0 | 0 | 0 |

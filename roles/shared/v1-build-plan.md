# v1 build plan

## Multiplayer

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Dorpsvolgorde en rails | Deels | 1–3 uur | Dorpsvolgorde, gereserveerde plekken en doorlopende rails zijn gebouwd; ontbrekende of ongeldige dorpsindelingen geven een foutmelding, herstel ontbreekt nog. | Nee |
| 🟡 Dorpsgegevens doorgeven | Deels | 2–5 uur | Dorpsindeling, sessievolgorde en snapshots worden via de host doorgegeven; bezoekersinformatie en hotelacties tussen alle spelers ontbreken nog. | Nee |
| 🟡 Stationsbord | Deels | 2–4 uur | Bord en dorpskeuze zijn gebouwd, maar een keuze start nog geen trein; sluit de reis aan en maak het bord ook in bezochte dorpen bruikbaar (D-836). | Nee |
| 🟡 Treinreis | Deels | 7–14 uur | Routeplanning en reistijdberekening zijn gebouwd; vertrek, voortgang, passerende tussenstations, treininterieur, aankomst en uitstapblokkering ontbreken. | Nee |
| ⬜ Bezoek aan ander dorp | Open | 8–16 uur | Live dorp tonen, Walk met alle gebruikelijke acties aansluiten en menu’s buiten de kaart op het eigen dorp houden (D-837). | Deels: overig eigenaarschap en opslag van acties en voorwerpen |
| ⬜ Spelers zichtbaar voor elkaar | Open | 3–6 uur | Treinen en bezoekers tijdelijk zichtbaar maken voor de ontvangende speler. | Nee |
| ⬜ Terugreis en verbindingsverlies | Open | 4–8 uur | Terugreis, veilige aankomst en terugkeer naar eigen station bij verlies van verbinding. | Nee |
| 🟡 Hotel op afstand | Deels | 6–12 uur | Bestaande hotelacties koppelen aan het bezochte dorp, inclusief kamer, verdieping en bed. | Nee |
| 🟡 Hotelboekingen en opslagfouten | Deels | 3–6 uur | Eén actieve boeking per speler afdwingen en fouten correct afhandelen zonder saves te overschrijven. | Nee |
| 🟡 Gezamenlijk slapen | Deels | 4–8 uur | Gereedheid, wegvallende spelers, alleen overblijvende host en gezamenlijk stoppen bij opslagfouten afronden. | Nee |
| 🟡 Sessiestatus | Deels | 1–3 uur | Walk en 1× bij verbinding, behoud van de kaart bij tabwissels en herstel van normale lokale klokinstellingen zijn gebouwd; aanmeldmeldingen en afhandeling van tijdelijke interactiepauzes ontbreken nog. | Nee |
| ⏸️ Walk-acties tussen dorpen | Geblokkeerd | 8–16 uur | Werk veilige overdracht en opslag van bezoekersvoorwerpen, transacties en opdrachten uit; gekochte of uit kisten gepakte spullen blijven van de bezoeker (D-837/D-838). | Deels: overige eigenaarschap- en opslagvragen |

## Spelregels, economie en techniek

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Weekkrant: publicatie en advertenties | Deels | 2–6 uur | Werk de voorlopige promotie- en restaurantbalans van de weekkrant uit. | Nog niet vastgesteld |
| 🟡 Beginnend planten verzamelen | Deels | 2–6 uur | Los onbedoeld gemiste werkdagen op zonder een ontbrekende spelregel te verzinnen. | Ja: alternatief bij gebrek aan geschikte taken (D-393) |
| 🟡 Balans: vaste risico-instellingen | Deels | Nog te bepalen | Werk de balans voor overleving, geboorten, boerderijen, eigen huizen en risiconiveaus uit. | Nog niet vastgesteld |
| ⬜ Balans: meting gemiste werkdagen | Open | 1–3 uur | Tel lessen voor volwassenen niet als gemiste werkdagen; behoud telling van echt niet-ingedeelde dagen. | Nee |
| ⬜ Balans: restaurant in drie sjablonen | Open | 4–8 uur | Los bouw- en bevoorradingsknelpunten voor restaurants op. | Nog niet vastgesteld |
| 🟡 Balans: voedselplanning en sterfte | Deels | 6–12 uur | Los de gekoppelde rooster-, verzamel- en marktfouten op die voedseltekort en sterfte veroorzaken. | Nog niet vastgesteld |
| ⬜ Balans: restaurantreserveringen en maaltijden | Open | 6–12 uur | Los de keten van aanbod, personeelsindeling, vertrek en gezamenlijke aankomst van restaurantgasten op. | Nog niet vastgesteld |
| ⬜ Balans: ontbrekend hout voor huisupgrade | Open | 2–6 uur | Onderzoek waarom een huishouden met geld het ontbrekende hout voor een huisupgrade niet verkrijgt. | Nog niet vastgesteld |
| 🟡 Kinderwens en uitbreidingsprioriteit | Deels | Nog te bepalen | Rond de kinderwenstrigger en de prioriteit voor woning- en boerderijbouw af; ontbrekende regels vereisen een ontwerpbeslissing. | Deels: definitieve kinderwenstrigger |
| 🟡 Risico-instelling nieuwe huizen | Deels | 2–6 uur | Pas de gekozen risico-instelling toe bij de atomaire middernachtovergang voor nieuwe huizen. | Nee |
| 🟡 Voedsel bij eerste verhuizing volwassen kind | Deels | 2–6 uur | Rond de voedseloverdracht of het wachten bij onvoldoende voorraad bij de eerste verhuizing af. | Nee |
| 🟡 Vaardigheden, projecten en boerderijvoedsel | Deels | Nog te bepalen | Rond wijzigingen in vaardigheidscurve, werkervaring, boerderijvoedsel en gelijktijdige projecten af. | Nog niet vastgesteld |
| ⬜ Niet-dringende bouwbehoeften vergelijken | Open | Nog te bepalen | Voltooi de algemene vergelijking van bouwbehoeften buiten noodsituaties. | Ja: afweging nieuw huis of upgrade (D-407) |
| ⬜ Voedseltoegang bij nieuwe huishoudens | Open | 2–6 uur | Onderzoek de werkselectie en betaalbare voedseltoegang van nieuwe huishoudens. | Nog niet vastgesteld |
| 🟡 Zwangerschapskans | Deels | Nog te bepalen | Werk de resterende balanskalibratie van zwangerschap uit. | Nog niet vastgesteld |
| 🟡 Boerderijproductie | Deels | Nog te bepalen | Werk de resterende balanskalibratie van boerderijproductie uit. | Nog niet vastgesteld |
| ⬜ Balans en reistijd: immigranten | Open | 2–6 uur | Onderzoek de werk- en schoolkeuze van immigranten in Knetterveen. | Nog niet vastgesteld |
| 🟡 Gemelde integratieproblemen | Deels | Nog te bepalen | Onderzoek gemelde problemen rond marktkeuze, vensters en Walk-context. | Nog niet vastgesteld |
| 🟡 Kasteelbrug en slotgracht | Deels | 2–6 uur | Onderzoek de melding dat de kasteelbrug open blijft staan. | Nog niet vastgesteld |
| 🟡 Lokalisatiesleutels | Deels | 2–4 uur | Bepaal de context van de resterende oude sleutels en verwijder daarna de oude slug-opzoekroute. | Nee |
| 🟡 Bus: uiterlijk, passagiers en parkeren | Deels | 2–6 uur | Rond het rijden van de bus op de rijbaan af. | Nog niet vastgesteld |
| 🟡 Wegen: breedte en geometrie | Deels | 4–8 uur | Corrigeer wegbreedte bij vormen, kruisingen, parkeren en groei. | Nog niet vastgesteld |
| 🟡 Wegen: voertuigen en trottoirs | Deels | 4–8 uur | Werk voertuigpaden, vrije ruimte in bochten, trottoirs en verbindingen voor andere kaartindelingen af; bus en koets moeten van trottoirs en objecten af blijven. | Nog niet vastgesteld |
| 🟡 Dorpscentrum en groei | Deels | 4–8 uur | Implementeer groei van het dorpscentrum na tien extra huizen en veilige verplaatsing van obstakels. | Nog niet vastgesteld |
| 🟡 Bushaltes: bewonersritten | Deels | 4–8 uur | Rond timing en afhandeling van bewonersritten naar werk en school af. | Nog niet vastgesteld |
| 🟡 Vroeg ontbijt en bereikbare bestemmingen | Deels | 4–8 uur | Breid vroege planning uit naar andere werk- en schoolbestemmingen. | Deels: bouwvraag vóór 05:30 (D-719) |
| ⏸️ Luxevoorwerpen: geboorte- en risico-effect | Geblokkeerd | Nog te bepalen | Numerieke effecten van meubels op geboorte en risico vereisen een ontwerpbeslissing. | Ja: numerieke meubeleffecten (D-80) |
| ⏸️ Refactor: bezoekerscrafting | Geblokkeerd | Nog te bepalen | Deel craftingvalidatie en allocatie nadat de huidige craftingfunctionaliteit is afgerond. | Nee |
| ⏸️ Refactor: bewonersinstructies | Geblokkeerd | Nog te bepalen | Los bestaande afwijkingen in bewonersinstructies op vóór verdere extractie. | Nee |
| ⬜ Refactor: App-presentatie en lokalisatie | Open | Nog te bepalen | Verminder resterende duplicatie in App-presentatie en lokalisatie waar nodig. | Nee |
| ⬜ Bewonersinstructies: bestaande regressies | Open | Nog te bepalen | Onderzoek afwijkingen rond late opdrachten, werkplekcapaciteit, onderbreking en vaardigheden. | Nog niet vastgesteld |
| 🟡 Voedsel: hele items en oude voorraad | Deels | Nog te bepalen | Onderzoek resterende problemen rond marktgedrag en langlopende simulaties. | Nog niet vastgesteld |
| ⬜ Werkdag- en bouwregressies | Open | Nog te bepalen | Onderzoek werkdag- en bouwproblemen en de onzekerheid over stackgebruik. | Nog niet vastgesteld |
| 🟡 Zwangerschap en geboorte | Deels | 4–8 uur | Rond resterende ondersteuning voor oude saves, opdrachtannulering en contract/UI-integratie af. | Nog niet vastgesteld |
| 🟡 Codeorganisatie: verdere opschoning | Deels | Nog te bepalen | Splits grote gemengde bestanden en deel Walk-presentatie en navigatie waar passend. | Nee |

## Wereld en interface

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Bewonersopdrachten en onderbrekingen | Deels | 4–8 uur | Rond resterende werkopdrachten en veilige onderbrekingen af volgens D-592/D-593. | Nog niet vastgesteld |
| 🟡 Walk: binnennavigatie | Deels | 4–8 uur | Maak deuren, trappen, botsingen en flikkering betrouwbaar. | Nee |
| 🟡 Walk: haperende beweging en prestaties | Deels | 2–6 uur | De gebruiker meldt schokkerige beweging en slechte prestaties; volledige opbouw van de buitenscène blijft een mogelijke oorzaak. | Nee |
| 🟡 Koets: dubbel parkeren | Deels | 1–3 uur | Voorkom dat de koets tijdens het eerste uitgaande traject tegelijkertijd op de kaart en in de binnenplaatspopup verschijnt. | Nee |
| ⬜ Crash bij bezoekersknutselen steenwerkplaats | Open | 2–6 uur | Oorzaak en verantwoordelijke component zijn onbekend; onderzoek en herstel staan open. Het beschikbare crashrapport bevat geen stackframes. | Nog niet vastgesteld |
| ⏸️ Ophaalbrug: handmatig sluiten | Geblokkeerd | Nog te bepalen | Los eerst brugbezetting en onbekende toestand op, ook voor oudere saves; daarna kan handmatig sluiten worden geïmplementeerd. | Nee |
| 🟡 Balkon: trap en uitzicht | Deels | 2–4 uur | De trap beneden moet naast het balkon; het dorpsuitzicht oogt verschoven in plaats van één geheel met het balkon. | Nee |
| 🟡 Balkon: bewegende dorpsbewoners | Deels | 2–4 uur | Voeg bewegende dorpsbewoners aan het vereenvoudigde snapshot-uitzicht toe; dit is geen live kaart. | Nee |
| 🟡 Troonzaal: troonactiviteit | Deels | Nog te bepalen | De live engine meldt nog niet dat de koningin op de troon zit; haar zithouding en decoratief publiek volgen die snapshotactiviteit. | Nog niet vastgesteld |
| 🟡 Huizen: persoonlijke slaapkamers | Deels | Nog te bepalen | Richt slaapkamers in naar de slaper en geef aan van wie de kamer is. Werkelijke kamer- en bedtoewijzing ontbreken in de snapshot; de huidige indeling is illustratief. | Onbekend: regels voor kamertoewijzing |
| 🟡 Huizen: bewonersinteracties | Deels | Nog te bepalen | Werk de overige in de mock gedocumenteerde interacties en thuisactiviteiten uit; kamerplaatsing blijft illustratief. | Nog niet vastgesteld |
| ⬜ Late eerste boerderij en woninguitbreiding | Open | 2–6 uur | Onderzoek de gemelde late eerste boerderij en eerste kindmogelijk makende woningupgrade bij maximaal huishoudrisico; rapporteer een eventueel benodigde balansbeslissing. D-386 staat annulering van projecten niet toe. | Nog niet vastgesteld |
| ⬜ Geen volgend kind na vertrek | Open | 2–6 uur | Onderzoek de melding in het betrokken huishouden; de oorzaak in die save is niet vastgesteld. | Nog niet vastgesteld |
| ⬜ Verschillende woningupgrades bij maximaal risico | Open | 2–6 uur | Onderzoek waarom twee huishoudens verschillend upgraden; het vastgestelde huidige ijzertekort verklaart niet noodzakelijk eerdere keuzes. | Nog niet vastgesteld |
| ⬜ Pannenkoekstad: derde huis en werkkeuze | Open | 2–6 uur | Onderzoek op een kopie van de save de gemelde werkkeuze en het uitblijven van verkoop en voedselverzameling; de oorzaak van de eerdere melding is niet vastgesteld. | Nog niet vastgesteld |

## Walk en interacties

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Basis — getypeerde interfaces | Deels | 2–4 uur | Rond getypeerde interfaces voor bezoekersinvoer, interacties, engine-acties, fouten en klokbesturing af. | Nee |
| 🟡 Interieurs — maten en overlap D-622 | Deels | 2–6 uur | Uitlijning van deuren, ramen en personen en bijzondere geometrie zijn nog niet afgerond; deur- en raamoverlap voorkomen. | Nee |
| 🟡 Interieurs — kippenhokken | Deels | 2–6 uur | Herstel gemelde buitendeuren en de uitgang van het kippenhok; welke andere huisjes zijn getroffen is nog onduidelijk. | Nee |
| 🟡 Gesprekken — tekstgeneratie annuleren | Deels | 1–3 uur | Lopende tekstgeneratie bij sluiten annuleren; late antwoorden mogen geen gesprek heropenen of speltoestand wijzigen. | Nee |
| 🟡 Gesprekken — lokaal model instellen | Deels | 2–6 uur | Gebruiker meldt dat kiezen van lokale runtime en model niet werkt; herstellen. Geen downloads tijdens spelen. | Nee |
| 🟡 Gesprekken — modeluitvoer beperken | Deels | 1–3 uur | Lokale modeluitvoer uitsluitend koppelen aan gesprekstekst, niet aan spelacties. | Nee |
| 🟡 Gesprekken — grenzen en terugval | Deels | 2–6 uur | Runtime, geheugen en uitvoer begrenzen; stoppen bij fout, timeout of geheugendruk en terugvallen op voorbeelden met bruikbare diagnose. | Nee |
| 🟡 Bewonersopdrachten — capaciteit en planning | Deels | 4–8 uur | Concurrentie om plaatsen, tijdgrens en opslag blijven open; beschikbare plaatsen en vaardigheden, onderbreken, herplannen en fouten zijn deels aangesloten. | Nog niet vastgesteld |
| 🟡 Bewonersopdrachten — onderbrekingen en opbrengst | Deels | 4–8 uur | Verdiende goederen, inkomen, vaardigheidstoekenning en reserveringen behouden bij ondersteunde onderbrekingen, reizen en terugkeer na verhuizing. | Nog niet vastgesteld |
| 🟡 Cadeaus — behoud en verhuizing | Deels | 2–6 uur | Mogelijke levering van een gedragen cadeau aan het oude huishouden corrigeren bij een verhuisde verkoper met verouderd aanbod; behoud bij thuiskomst, verhuizing, overlijden en opslag is onderdeel van de taak. | Nee |
| 🟡 Transacties — opslag en foutmeldingen | Deels | 4–8 uur | Voltooide transacties opslaan en opslag- of actiefouten tonen. Crashconsistentie tussen afzonderlijke SQLite-transacties voor aankoopgebeurtenissen en wereldopslag is onopgelost. | Nee |
| 🟡 Integratie — verzamelen en maakwerk | Deels | 4–8 uur | Rond resterende bewonersopdrachten, belgedrag en andere interacties af. | Nog niet vastgesteld |

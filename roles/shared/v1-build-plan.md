# v1 build plan

## Multiplayer

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|

## LAN-webfrontend (D-908, D-909)

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Spec/afspraken (LAN-only, geen cloud, eigen spel per apparaat) | Deels | 0.5–1 uur | Kern staat in `roles/specs/lan-web-frontend.md` (D-908/D-909). Open details blijven techniek/UX (lock-implementatie, API, web-3D stack, save-pad Linux). | Nee |
| 🟡 Server MVP (`WebServer/`, poort 8700) | Deels | 1–2 uur | `swift build --package-path WebServer` compileert. API: games list/create/open/close/rename/delete + snapshot + heartbeat + advance + settings; exclusieve lock + 5 min timeout. Nog niet door jou gevalideerd in lopende server. | Nee |
| 🟡 Linux build/run script (aparte script voor Linux-doos) | Deels | 0.5–1 uur | `scripts/build-web-linux.sh` toegevoegd (server build, optioneel webclient build, `--run` start op poort 8700 en toont LAN-URL). Nog niet op de Linux-host gevalideerd. | Nee |
| 🟡 WebClient scaffold (Vite + Three.js) | Deels | 1–2 uur | Basis staat in `WebClient/` (game-lijst/lock-flow + eenvoudige 3D snapshotweergave). `npm install`/build nog niet op doelhost uitgevoerd. | Nee |
| 🟡 Server hardening MVP | Deels | 2–4 uur | SIGINT/SIGTERM-safe save, 404 voor ontbrekende save/game, events endpoint, WS timeout/push, port-fallback (probeert volgende poorten), `/api/status` observability. Nog niet op Linux gevalideerd. | Nee |
| 🟡 Web UI gamebeheer compleet | Deels | 3–6 uur | Lijst met lock-status, nieuw/open/hernoem/verwijder met bevestiging, sessie-herstel, heartbeat, snapshot-refresh, events-paneel. Nog niet in browser gevalideerd. | Nee |
| 🟡 Simulatiebediening in web (play/pause/speed/tick) | Deels | 4–8 uur | API + UI-knoppen (+1 min/+1 uur/+1 dag, pauze/snelheid), continue tick-loop, WS-sync met HTTP fallback. Nog niet in browser gevalideerd. | Nee |
| 🟡 Snapshot/command protocol (LAN API/WebSocket) | Deels | 2–4 uur | `/api/v1` alias, health/status met `apiVersion/schemaVersion`, HTTP+WS commands, events cursor (day/minute/id) + limit. Nog open: formeel versiebeleid op brekende wijzigingen; niet gevalideerd. | Nee |
| 🟡 Web 3D kaart v1 (snapshot-weergave) | Deels | 1–3 dagen | Basis gelegd: aparte `map3d.js`, snapshot-render voor roads/buildings/houses/workers/animals/gatherables + camera controls. Echte 3D-pariteit/assets/interactie ontbreken (laatst). | Nee |
| ⬜ Web interacties/map-acties/pariteit | Open | 3–7 dagen | Klik/selectie, contextacties, tabellen/panelen; doel is dezelfde speelbare functionaliteit als macOS (D-908). | Nee |
| 🟡 Web instellingen (taal/geluid/risico/strengheid) | Deels | 1–2 dagen | Taal + geluid per browser/device; strengheid per spel via API/WS. Overige macOS-specifieke instellingen nog niet volledig gespiegeld; niet gevalideerd. | Nee |
| ⬜ Linux deploy-check (poort 8700/nginx/Swift) | Open | 1–3 uur | Start server op `http://<LAN-IP>:8700/`; nginx reverse proxy/static serving afstemmen. Swift install/check op Linux. | Nee |

## Spelregels, economie en techniek

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Balans: vaste risico-instellingen | Deels | Nog te bepalen | Werk de balans voor overleving, geboorten, boerderijen, eigen huizen en risiconiveaus uit. | Nog niet vastgesteld |
| ⬜ Balans: meting gemiste werkdagen | Open | 1–3 uur | Tel lessen voor volwassenen niet als gemiste werkdagen; behoud telling van echt niet-ingedeelde dagen. | Nee |
| ⬜ Balans: restaurant in drie sjablonen | Open | 4–8 uur | Los bouw- en bevoorradingsknelpunten voor restaurants op. | Nog niet vastgesteld |
| 🟡 Balans: voedselplanning en sterfte | Deels | 6–12 uur | Los de gekoppelde rooster-, verzamel- en marktfouten op die voedseltekort en sterfte veroorzaken. | Nog niet vastgesteld |
| ⬜ Balans: restaurantreserveringen en maaltijden | Open | 6–12 uur | Los de keten van aanbod, personeelsindeling, vertrek en gezamenlijke aankomst van restaurantgasten op. | Nog niet vastgesteld |
| ⬜ Balans: ontbrekend hout voor huisupgrade | Open | 2–6 uur | Onderzoek waarom een huishouden met geld het ontbrekende hout voor een huisupgrade niet verkrijgt. | Nog niet vastgesteld |
| 🟡 Knetterveen: werk en eerste boerderij | Deels | 4–8 uur + app-controle | Na de laatste verkoperswijziging liep een herhaling vanaf een kopie van dag 50 tot dag 75 zonder gemelde simulatiefout of negatieve huisvoedselvoorraad. Een huis bereikte niveau 2; op dag 61 begon een boerderijproject en vanaf dag 62 produceerde de boerderij voedsel. Op dag 56 en 64 had telkens een volwassene geen baan; werkgebouwen bleven niveau 1 en werk na vroegtijdige afronding is niet aangetoond. | Ontwerpbesluit bij gebrek aan geschikte taken; werkgebouwgroei en app-controle |
| 🟡 Simulatietests: werk, bouw en koningin | Deels | Nog te bepalen | De volledige markt-, werkdag-, bouw- en werkplaatscapaciteitssuites plus drie gerichte boerderij- en reisontbijttests slagen samen met 136 tests. De volledige koninginbezoeksuite met 17 tests slaagt. De volledige GameCore-suite en lange voedselsoak zijn niet opnieuw gedraaid. | Overige suites en lange simulaties |
| 🟡 Niet wachten op marktaanbod (D-912) | Deels | 2–6 uur + app-controle | Een boodschap vertrekt niet voor goederen waarvan de verkoper nog niet aanwezig is; niet-ingedeelden kunnen later alsnog inkopen. Een hongerige potentiële verkoper wordt niet vooraf gereserveerd voor verkoop wanneer geen bereikbaar voedseloverschot bestaat en uitvoerbaar voedselwerk beschikbaar is; de gerichte jagertest slaagt. Controleer de overige reisgevallen en de effecten in bestaande dorpen. | D-913 voor marktbezoeken tijdens werk |
| 🔴 Marktbezoek tijdens werktijd (D-913) | Geblokkeerd | 1–3 dagen + app-controle | Werkenden behalve school/leren/restaurant mogen een uur weg en moeten terugkeren. Implementeer beschikbare aankopen, onderbreken en hervatten, reistijd, bewaren/herladen en behoud van voorraad en projecten. | Ontwerpbesluit nodig: telt een onderbroken bouw- of productiedag volledig, niet of naar werkelijk gewerkte tijd? Gebruiker was niet beschikbaar voor de vraag. |
| 🟡 Vaardigheden, projecten en boerderijvoedsel | Deels | Nog te bepalen | Rond wijzigingen in vaardigheidscurve, werkervaring, boerderijvoedsel en gelijktijdige projecten af. | Nog niet vastgesteld |
| 🟡 Zwangerschapskans | Deels | Nog te bepalen | Werk de resterende balanskalibratie van zwangerschap uit. | Nog niet vastgesteld |
| 🟡 Boerderijproductie | Deels | Nog te bepalen | Werk de resterende balanskalibratie van boerderijproductie uit. | Nog niet vastgesteld |
| ⬜ Balans en reistijd: immigranten | Open | 2–6 uur | Onderzoek de werk- en schoolkeuze van immigranten in Knetterveen. | Nog niet vastgesteld |
| 🟡 Gemelde integratieproblemen | Deels | Nog te bepalen | Onderzoek gemelde problemen rond marktkeuze, vensters en Walk-context. | Nog niet vastgesteld |
| 🟡 App-bouw: resourcebundel | Deels | 5–10 min + gebruikerscontrole | Het script ondersteunt zowel vlakke SwiftPM-bundels als macOS-bundels met `Contents/Resources`; de configuratie is in beide gekopieerde vormen vindbaar. Controleer het volledige bouwscript bij de volgende gebruikersbuild. | Gebruikersbuild |
| 🟡 Knetterveen: simulatiefout | Deels | App-controle | De marktafhandeling en gericht herstel zijn aangepast. Op een savekopie kwamen 13 marktstenen, 10 geschonken stenen en 325 munt eenmaal thuis aan; mislukte reparatie en andere foutmeldingen blijven ongewijzigd. De oorspronkelijke save is niet aangeraakt. | Nieuwe app bouwen en Knetterveen interactief controleren |
| 🟡 Kasteelbrug en slotgracht | Deels | 2–6 uur + app-controle | De deur is losgekoppeld van de brug en blijft dicht; alleen een klik op de deur of het entreevlak kan in Walk het kasteel openen. Deze nieuwe wijziging is nog niet interactief gevalideerd. Ramen en twee krokodillen zijn aanwezig. De oorzaak van de melding dat de brug open blijft staan is niet vastgesteld; handmatig sluiten is nog geblokkeerd. | Geometrische en interactieve controle |
| 🟡 Kasteel en koets: afmetingen | Deels | 1–3 dagen + app-controle | Het hoofdgebouw is verder naar achteren verlengd en de heuvel aangepast; deze laatste wijziging is nog niet gevalideerd. De kaartkoets is kleiner. De volledige koets op hellingen en in bochten, aangrenzende wegen en visuele aansluiting in bestaande dorpen zijn nog niet gevalideerd. | Geometrische controle en app-controle |
| 🟡 Lokalisatiesleutels | Deels | 2–4 uur | Bepaal de context van de resterende oude sleutels en verwijder daarna de oude slug-opzoekroute. De bestaande canonieke-sleuteltest faalt onder meer op `games.summary.difficulty` en drie `difficulty.*`-sleutels. | Nee |
| 🟡 Bus: uiterlijk, passagiers en parkeren | Deels | 2–6 uur | Rond het rijden van de bus op de rijbaan af. | Nog niet vastgesteld |
| 🟡 Businterieur: ramen, stoelen en rondkijken | Deels | 15–30 min + app-controle | Ramen sluiten aan op de bus, stoelen hebben rugleuningen en tijdens de rit kan de camera worden gedraaid; controle in de app blijft open. | Nee |
| 🟡 Koetsinterieur: rondkijken en uitzicht | Deels | 1–2 uur + app-controle | De cabine heeft doorlopende wandpanelen, aangesloten raamkozijnen en banken met rugleuningen; ook achterin is een raam. Muissleep, zichtbare aangespannen paarden en uitzicht op het binnenhof bij parkeren zijn aangepast. Geometrie, vertrek en terugkomst moeten nog in de app worden gecontroleerd. Het uitstappaneel staat rechtsonder voor vrij zicht, afwijkend van de gecentreerde positie in D-623. | App-controle; positie uitstappaneel |
| 🟡 Koets: koningin komt niet | Deels | 1–3 uur | In een herhaling van een Knetterveen-kopie vonden op meerdere dagen koninginbezoeken plaats; andere dagen niet. D-463 garandeert geen dagelijks bezoek. De oorzaak van de gemelde dag is zonder de betrokken speltoestand niet vastgesteld. | Betrokken spel en dag nog onbekend; app-controle |
| 🟡 Koningin: eten in de eetzaal | Deels | 30–60 min + app-controle | De eetactiviteit laat haar op een eetkamerstoel zitten met eetbeweging; App-package bouwt. Interactieve controle staat nog open. | App-controle |
| 🟡 Huizen: zichtbare maaltijden | Deels | Nog te bepalen + app-controle | Bewoners met een bevestigde avondmaaltijd krijgen een eetbeweging en illustratief eten op hun bord, ook bij het tuindiner. Voor ontbijt ontbreekt een bevestigde maaltijdstatus in de snapshot. Interactieve controle staat nog open. | Ontbijtstatus/contractbesluit en app-controle |
| 🟡 Kaart: voorraadbalk verwijderen | Deels | App-controle | De voorraadbalk is uit de kaartweergave verwijderd; visuele controle blijft open. | Nee |
| 🟡 Treininterieur: ramen en rondkijken | Deels | 15–30 min + app-controle | Ruiten sluiten aan op de bestaande treinwand; camera en interieur moeten in multiplayer visueel worden gecontroleerd. | Nee |
| 🟡 Wegen: breedte en geometrie | Deels | 4–8 uur | Corrigeer wegbreedte bij vormen, kruisingen, parkeren en groei. De bestaande stoep-routetimingcontrole gebruikt nu de dag van 15 minuten volgens D-774; de weg- en grachtaansluitingcontroles slagen. | Nog niet vastgesteld |
| 🟡 Stationsweg: twee rijstroken | Deels | 1–3 uur + app-controle | Nieuwe dorpen zijn op twee tegels breedte gecontroleerd. De migratie wacht op afgeronde busritten en verplaatst haltes transactioneel; de Knetterveen-kopie bleef na herladen doorspelen. Een rechte weg op afwijkende afstand en één bochtige testindeling zijn verbreed en herladen; een geblokkeerde testindeling bleef ongewijzigd. Bij oude dorpen zonder station wordt de stationsroute nu vóór nieuwe weides aangelegd; 16 gegenereerde oude testwerelden zijn herladen. De verouderde busfixture gebruikt nu een ontbrekend station en slaagt. Andere oude indelingen en interactieve controle blijven open. | Vrije veilige aansluiting en app-controle |
| 🟡 Wegen: voertuigen en trottoirs | Deels | 4–8 uur | Werk voertuigpaden, vrije ruimte in bochten, trottoirs en verbindingen voor andere kaartindelingen af; bus en koets moeten van trottoirs en objecten af blijven. Een controle over twee speldagen op de Knetterveen-kopie vond ook diagonale routesegmenten en segmenten zonder aangrenzende parallelle wegcellen; alleen de positie op rechte, brede wegen verschuiven is daarom onvoldoende. | Veilige volledige voertuigcontour en aansluiting op bestaande routes |
| 🟡 Dorpscentrum en groei | Deels | 4–8 uur | Implementeer groei van het dorpscentrum na tien extra huizen en veilige verplaatsing van obstakels. | Nog niet vastgesteld |
| 🟡 Bushaltes: bewonersritten | Deels | 4–8 uur | Rond timing en afhandeling van bewonersritten naar werk en school af. | Nog niet vastgesteld |
| 🟡 Vroeg ontbijt en bereikbare bestemmingen | Deels | 4–8 uur | Breid vroege planning uit naar andere werk- en schoolbestemmingen. Geen speciale bouwvraag vóór 05:30 (D-845). | Nee |
| ⏸️ Refactor: bezoekerscrafting | Geblokkeerd | Nog te bepalen | Deel craftingvalidatie en allocatie nadat de huidige craftingfunctionaliteit is afgerond. | Nee |
| ⏸️ Refactor: bewonersinstructies | Geblokkeerd | Nog te bepalen | Los bestaande afwijkingen in bewonersinstructies op vóór verdere extractie. | Nee |
| ⬜ Refactor: App-presentatie en lokalisatie | Open | Nog te bepalen | Verminder resterende duplicatie in App-presentatie en lokalisatie waar nodig. | Nee |
| ⬜ Bewonersinstructies: bestaande regressies | Open | Nog te bepalen | Onderzoek afwijkingen rond late opdrachten, werkplekcapaciteit, onderbreking en vaardigheden. | Nog niet vastgesteld |
| 🟡 Voedsel: hele items en oude voorraad | Deels | Nog te bepalen | Onderzoek resterende problemen rond marktgedrag en langlopende simulaties. Een bestaande immigratie-herlaadtest wijkt af door `farmFoodInventory` na migratie. | Nog niet vastgesteld |
| ⬜ Werkdag- en bouwregressies | Open | Nog te bepalen | Onderzoek werkdag- en bouwproblemen en de onzekerheid over stackgebruik. | Nog niet vastgesteld |
| 🟡 Zwangerschap en geboorte | Deels | 4–8 uur | Rond resterende ondersteuning voor oude saves, opdrachtannulering en contract/UI-integratie af. De bestaande `projectionTracksCurrentConditionsAndNotMoney`-test verwacht `noSpace` waar D-848 een mogelijke uitbreiding toestaat. | Nog niet vastgesteld |
| 🟡 Codeorganisatie: verdere opschoning | Deels | Nog te bepalen | Splits grote gemengde bestanden en deel Walk-presentatie en navigatie waar passend. | Nee |
| 🟡 Familiebanden: registratie en oude saves | Deels | 1–3 uur + app-controle | Moeder en gekozen vader worden opgeslagen; immigrantenfamilies krijgen ouderbanden. Eenduidige oude geboorte- en adoptie-events leveren moeder en adoptiehuis op. Onbekende gegevens blijven onbekend; registratie van adoptieouders en interactieve verificatie staan open. | Ja: beschikbare oude gegevens |
| 🟡 Familiebanden: geboorte en kinderkamers | Deels | 1–3 uur + app-controle | Bekende biologische broer-zusparen zijn uitgesloten; contract v81 geeft bekende ouder- en immigrantenbroer/zusgegevens aan de slaapkamerindeling. Oude onbekende relaties en adoptie beperken herkenning; interactieve verificatie en aansluitende featuretests staan open. | Ja: adoptie en app-controle |

## Kermis

De kermis is nog niet als geheel speelbaar. Tijden zijn grove schattingen
per onderdeel, geen doorlooptijd; afhankelijkheden en gedeeld werk kunnen de
totale inspanning veranderen. Open ontwerpkeuzes staan uitsluitend in de
[kermisspec](../specs/kermis.md).

| Onderdeel | Status | Tijd | Impact en afhankelijkheden | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Jaarplanning en openingstijden | Deels | App-controle | Lenteweek en openingstijden zijn in GameCore geïmplementeerd; interactieve controle volgt wanneer de kermis speelbaar is. | Afhankelijk van speelbare kermis |
| ⬜ Terrein en bereikbaarheid | Open | 2–4 dagen | GameCore/kaart/Walk: tijdelijk terrein ten zuiden van het station en aansluiting op bestaande routes; volledige bereikbaarheid hangt af van de spoorwegovergang. | Nee |
| 🟡 Spoorwegovergang: vormgeving | Deels | 2–4 uur + app-controle | Losse SceneKit-builder voor wegdek en twee slagbomen; plaatsing, aansluiting, standen en visuele controle ontbreken. | Afhankelijk van terrein en veilige aansturing |
| 🟡 Spoorwegovergang: treinafstemming | Deels | 1–3 dagen | Losse host-reserveringslogica is aanwezig; LAN-berichten, treinvertrek en voetgangers moeten nog worden aangesloten en bij verbindingsverlies veilig worden afgehandeld. | Nee |
| ⬜ Spoorwegovergang: routes en veiligheid | Open | 1–2 dagen | Slagbomen en Walk- en bewonersroutes koppelen; oversteken elders verhinderen, wachten en veilig uitlopen mogelijk maken; ook solo bereikbaar houden. | Afhankelijk van terrein en treinafstemming |
| ⬜ Spoorwegovergang: interactieve controle | Open | 2–6 uur | Slagbomen, wachten, uitlopen, meerdere treinen en verbindingsverlies in de app en tussen Macs controleren; daarna gerichte regressietests. | Afhankelijk van implementatie |
| ⬜ Bezoek en begeleiding | Open | 2–4 dagen | GameCore: bewoners plannen optionele bezoeken en begeleiden kinderen, met bestaande risico-, werk-, school- en reisregels. Volledige werking hangt af van terrein en bereikbaarheid. | Nee |
| 🟡 Entree en kermiskas | Deels | 1–3 dagen | De kas blijft bewaard; GameCore kan de externe Walk-entree per lokale of externe bezoeker eenmaal per dag registreren. Voor succesvolle externe verzoeken blijven ID, speler, dag en antwoord bewaard; herhaling na herladen of een dagwisseling boekt niet opnieuw. Er is nog geen toegang gekoppeld: veilige terrein- en LAN-afhandeling inclusief opslaan vóór antwoorden, bewonersentree, personeelsvrijstelling en salaris ontbreken. | Terrein, toegang en betrouwbare LAN-verzoeken |
| ⬜ Voedselkramen en maaltijden | Open | 2–4 dagen | GameCore: restaurant- en vervangend kermispersoneel, voedselverstrekking, vergoeding en afhandeling van de verplichte maaltijd zonder dubbeltelling. | Nee |
| ⬜ Stemming en bonussen | Open | 1–3 dagen | GameCore: feeststemming en extra leer- en werkbonus de volgende dag voor daadwerkelijk kwalificerende bezoekers en begeleiders. Sluit aan op het bestaande stemmingswerk. | Nog open: gedeelde stemmingsregels |
| 🟡 Souvenirprijzen | Deels | 1–3 uur + app-controle | Drie afzonderlijke prijzen worden direct gewijzigd en opgeslagen; controle van bediening en herladen in de app staat open. | Afhankelijk van app-controle |
| ⬜ Souveniraankopen | Open | 1–3 dagen | GameCore: aankoopkeuze en risicoafweging, huishoudafrekening en opbrengst naar de kas. | Nee |
| 🟡 Statistieken verzamelen | Deels | 1–2 dagen | GameCore bewaart tellers per attractie en voedselkraam, per editie en cumulatief; daadwerkelijke telling en weergave zijn nog niet gekoppeld aan ritten en voedselafhandeling. | Ritten, voedselafhandeling en snapshotkoppeling |
| 🟡 Opslaan en herstel | Deels | 1–3 dagen | Kalender, kas, souvenirprijzen en statistiekfundament worden bewaard; verificatie van oude saves en herladen, daadwerkelijke telling en lopende acties volgt. | Afhankelijk van verificatie en overige onderdelen |
| 🟡 Snapshotcontract en compatibiliteit | Deels | 1–3 dagen | Contract v84 projecteert de prijzen en krantenadvertentie; projectie van bezoeken, attracties en statistieken volgt. | Afhankelijk van overige onderdelen |
| ⬜ Kermisomgeving en kramen | Open | 2–4 dagen | App/SceneKit: tijdelijk terrein, aankleding en voedselkramen in kaart en Walk tonen, alleen tijdens de kermisweek. Volledige aansluiting hangt af van terrein en snapshot. | Nee |
| ⬜ Achtbaan en draaimolen | Open | 3–6 dagen | App/SceneKit en GameCore: bereikbare attracties en instappen, rit, camera en uitstappen in Walk; koppeling met rittellingen en pauze. | Nee |
| ⬜ Zichtbare souvenirs | Open | 1–3 dagen | GameCore-snapshot en App: ballon, knuffel en feesthoedje bij bewoners tonen, ook in het dorp, tot zeven speldagen na aankoop. Volledige werking hangt af van aankopen en snapshot. | Nee |
| 🟡 Kermistab en prijsbediening | Deels | 1–3 dagen + app-controle | Jaarrond tab met kas en prijsbediening is gebouwd in zeven talen; aantallen per editie en totaal en interactieve controle ontbreken. | Afhankelijk van statistieken en app-controle |
| 🟡 Krantenadvertentie | Deels | App-controle | De informatieve advertentie verschijnt tijdens de kermisweek zonder bezoekmodifier (D-898); controle in de app blijft open. | Interactieve controle |
| ⬜ Multiplayer-integratie | Open | 1–3 dagen | Bestaande LAN-snapshot- en versiecompatibiliteit controleren en benodigde aansluiting realiseren. Volledige werking hangt af van overweg, contract en kermisacties. | Nee |
| ⏸️ Integratie en gebruikersvalidatie | Geblokkeerd | 1–3 dagen | App-controle van terrein, ritten, bewoners, eten, kas, statistieken, krant en bewaren/herladen; daarna gerichte regressietests. | Afhankelijk van implementatie en interactieve controle |

## Wereld en interface

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Bewonersopdrachten en onderbrekingen | Deels | 4–8 uur | Rond resterende werkopdrachten en veilige onderbrekingen af volgens D-592/D-593. | Nog niet vastgesteld |
| 🟡 Walk: binnennavigatie | Deels | 4–8 uur | Maak deuren, trappen, botsingen en flikkering betrouwbaar. | Nee |
| 🟡 Walk: haperende beweging en prestaties | Deels | 2–6 uur | De gebruiker meldt schokkerige beweging en slechte prestaties; volledige opbouw van de buitenscène blijft een mogelijke oorzaak. | Nee |
| 🟡 Koets: dubbel parkeren | Deels | App-controle | De binnenplaats toont de koets alleen wanneer zij daadwerkelijk geparkeerd is; bij vertrek wordt ook de Walk-scène ververst. Controleer vertrek en terugkomst in beide weergaven. | App-controle |
| ⏸️ Ophaalbrug: handmatig sluiten | Geblokkeerd | Nog te bepalen | Los eerst brugbezetting en onbekende toestand op, ook voor oudere saves; daarna kan handmatig sluiten worden geïmplementeerd. | Nee |
| 🟡 Balkon: trap en uitzicht | Deels | 2–4 uur | De trap beneden moet naast het balkon; het dorpsuitzicht oogt verschoven in plaats van één geheel met het balkon. | Nee |
| 🟡 Balkon: bewegende dorpsbewoners | Deels | 2–4 uur | Voeg bewegende dorpsbewoners aan het vereenvoudigde snapshot-uitzicht toe; dit is geen live kaart. | Nee |
| 🟡 Troonzaal: troonactiviteit | Deels | Nog te bepalen | De live engine meldt nog niet dat de koningin op de troon zit; haar zithouding en decoratief publiek volgen die snapshotactiviteit. | Nog niet vastgesteld |
| 🟡 Huizen: bewonersinteracties | Deels | Nog te bepalen | Werk de overige in de mock gedocumenteerde interacties en thuisactiviteiten uit; kamerplaatsing blijft illustratief. | Nog niet vastgesteld |
| ⬜ Late eerste boerderij en woninguitbreiding | Open | 2–6 uur | Onderzoek de gemelde late eerste boerderij en eerste kindmogelijk makende woningupgrade bij maximaal huishoudrisico; rapporteer een eventueel benodigde balansbeslissing. D-386 staat annulering van projecten niet toe. | Nog niet vastgesteld |
| ⬜ Geen volgend kind na vertrek | Open | 2–6 uur | Onderzoek de melding in het betrokken huishouden; de oorzaak in die save is niet vastgesteld. | Nog niet vastgesteld |
| ⬜ Verschillende woningupgrades bij maximaal risico | Open | 2–6 uur | Onderzoek waarom twee huishoudens verschillend upgraden; het vastgestelde huidige ijzertekort verklaart niet noodzakelijk eerdere keuzes. | Nog niet vastgesteld |
| ⬜ Pannenkoekstad: derde huis en werkkeuze | Open | 2–6 uur | Onderzoek op een kopie van de save de gemelde werkkeuze en het uitblijven van verkoop en voedselverzameling; de oorzaak van de eerdere melding is niet vastgesteld. | Nog niet vastgesteld |

## Walk en interacties

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Lokale AI-chat: eenvoudige setup | Deels | 2–4 uur | Kindvriendelijke UI (AI aan/uit + simpele status + model kiezen), runtime auto-detect, auto-uit bij geheugenprobleem, fallback naar gewone praatjes. Nog: echte ingebouwde AI zonder installatie/modeldownload (botst met lege Mac/weinig geheugen en no-internet-regel). | Nee |
| 🟡 Basis — getypeerde interfaces | Deels | 2–4 uur | Rond getypeerde interfaces voor bezoekersinvoer, interacties, engine-acties, fouten en klokbesturing af. | Nee |
| 🟡 Interieurs — maten en overlap D-622 | Deels | 2–6 uur | Uitlijning van deuren, ramen en personen en bijzondere geometrie zijn nog niet afgerond; deur- en raamoverlap voorkomen. | Nee |
| 🟡 Hotel: trappen, verdieping en buitendeur | Deels | 10–20 min | Trapopening bekleed, camerastandpunt bij etagewissel hersteld en de buitendeur op de bestaande lokale/LAN-verlaatroute aangesloten. App-package bouwt; visuele en interactieve controle blijft open. | Nee |
| 🟡 Hotel: kamernummers | Deels | 5–10 min | Contrasterende, geschaalde nummerbordjes op de kamerdeuren toegevoegd; visuele controle blijft open. | Nee |
| 🟡 Hotel: boekingsvenster sluiten | Deels | 5–10 min | De tekstknop is vervangen door het gebruikelijke rode sluitkruisje; visuele en interactieve controle blijft open. | Nee |
| 🟡 Paardpopup: naam en sluitknop | Deels | 5–10 min + app-controle | De naam gebruikt dezelfde aanklikbare editor als huizen; rechtsboven staat het gebruikelijke rode sluitkruisje. Visuele en interactieve controle blijft open. | Nee |
| 🟡 Walk: dakborden verzamelkantoren | Deels | 5–10 min + app-controle | Borden en paaltjes staan verder op het dak en volgen de gebouwhoogte; visuele controle blijft open. | Nee |
| 🟡 Walk: schoolbelcamera | Deels | 10–20 min + app-controle | De buitencamera richt zich tijdelijk op de schooluitgang en zoekt bij een versperd vooraanzicht een vrijer standpunt. Dit is op gegenereerde scènes en met een geplaatst obstakel gecontroleerd; beeld en interactie in de app blijven open. | Nee |
| 🟡 Paarden: terugkeer naar de weide | Deels | 15–30 min + app-controle | De weide-ingang is geopend; decoratie, gewone straatlantaarns en telefooncellen vermijden de aanloop. De verplichte pleinlantaarns blijven staan. In 16 gegenereerde dorpen zijn poort en thuispositie bereikbaar; een echt obstakel blijft de route blokkeren. Interactieve controle van uiteenlopende vertrekpunten en obstakels blijft nodig. | Nee |
| 🟡 Huizen: eigen kinderkamers en zolder | Deels | 1–3 uur + app-controle | De illustratieve indeling geeft kinderen afzonderlijke kamers; vanaf vier slaapkamers is er een derde etage. Bekende volwassen kinderen blijven apart van ouders en bekende broers/zussen; bij ontbrekende historische familiegegevens is herkenning niet gegarandeerd. Visuele controle blijft open. De bestaande `nightLightsAndWindows`-test faalt op een ontbrekende venster-node. | Herkenning bij onbekende familiebanden |
| 🟡 Speurtocht: voorwerpen in werkplaatsen | Deels | 15–30 min | Contract v80 en plaatsing, tonen en verzamelen in maakwerkplaatsen en verzamelkantoren zijn aangesloten; controleer bereikbaarheid, zichtbaarheid en beloning in de app, ook na herladen en in multiplayer. | Nee |
| 🟡 Speurtocht: luxe beloningen | Deels | App-controle | De beloningskeuze behoudt de kansen per categorie en kiest daarbinnen een specifiek gemaakt voorwerp; het beloningsvenster toont de naam van dat voorwerp. Controleer selectie, rugzak en venster, ook bij multiplayer en herladen. Het voltooide opdrachtenoverzicht bewaart alleen de categorie. | App-controle |
| ⬜ Speurtocht: overige gebouwen D-672 | Open | 1–3 dagen | Ondersteun ook de overige toegankelijke gebouwtypen uit D-672 met bereikbare plaatsing, weergave en verzamelen; buiten de huidige werkplaatsmelding. | Nee |
| 🟡 Kasteel: blauwe gaten bij trappen | Deels | 5–10 min | Trapportalen in Walk hebben nu een achterwand, zijwanden en plafond, ook bij binnenhof en kerker; visuele controle en navigatie in de app zijn nog nodig. | Nee |
| 🟡 Kasteel: grote dozen rond trappen | Deels | 5–10 min + app-controle | De hoge zijwanden en het plafond steken niet meer boven de trap uit; visuele controle en controle op blauwe gaten blijven open. | Nee |
| 🟡 Kasteel: personen in eetkamertafel | Deels | 5–10 min + app-controle | Koningin en hofnar staan naast de tafel; visuele controle blijft open. | Nee |
| 🟡 Kasteel: kaartpopup-navigatie | Deels | 5–10 min + app-controle | Ruimte- en trapknoppen staan boven de ruimteweergave; visuele controle blijft open. | Nee |
| 🟡 Kasteel: knop naar buiten | Deels | 5–10 min | De Walk-knop is niet langer uitgeschakeld in het kasteel en controleert of de ophaalbrug open is; interactieve validatie is nog nodig. | Nee |
| 🟡 Map: gras rond vijver en kasteel | Deels | 5–10 min | Afgeronde grondstukken gebruiken nu dezelfde SceneKit-belichting als de omliggende grond; visuele controle in de app blijft nodig. | Nee |
| 🟡 Markt: Walk-achtergrond | Deels | 5–10 min | Seizoensgroene grond toegevoegd om de blauwe leegte rond het marktplein te vullen; visuele acceptatie in de app is nog nodig. | Nee |
| 🟡 Gesprekken — lokaal model instellen | Deels | 2–6 uur | Gebruiker meldt dat kiezen van lokale runtime en model niet werkt; herstellen. Geen downloads tijdens spelen. | Nee |
| 🟡 Gesprekken — modeluitvoer beperken | Deels | 1–3 uur | Lokale modeluitvoer uitsluitend koppelen aan gesprekstekst, niet aan spelacties. | Nee |
| 🟡 Gesprekken — grenzen en terugval | Deels | 2–6 uur | Runtime, geheugen en uitvoer begrenzen; stoppen bij fout, timeout of geheugendruk en terugvallen op voorbeelden met bruikbare diagnose. | Nee |
| 🟡 Bewonersopdrachten — capaciteit en planning | Deels | 4–8 uur | Concurrentie om plaatsen, tijdgrens en opslag blijven open; beschikbare plaatsen en vaardigheden, onderbreken, herplannen en fouten zijn deels aangesloten. | Nog niet vastgesteld |
| 🟡 Bewonersopdrachten — onderbrekingen en opbrengst | Deels | 4–8 uur | Verdiende goederen, inkomen, vaardigheidstoekenning en reserveringen behouden bij ondersteunde onderbrekingen, reizen en terugkeer na verhuizing. | Nog niet vastgesteld |
| 🟡 Cadeaus — behoud en verhuizing | Deels | 2–6 uur | Mogelijke levering van een gedragen cadeau aan het oude huishouden corrigeren bij een verhuisde verkoper met verouderd aanbod; behoud bij thuiskomst, verhuizing, overlijden en opslag is onderdeel van de taak. | Nee |
| 🟡 Markt: voorraadsubcategorieën | Deels | 15–30 min | Elke voedsel- en maakwerk-subcategorie staat nu als selecteerbare rij met eigen voorraad en prijs; de bestaande lokale en externe aankooproutes krijgen de gekozen subtype mee. Interactieve validatie in de app is nog nodig. | Nee |
| 🟡 Walk: telefoongesprekken herstellen | Deels | 15–30 min | De telefoonbron gebruikt de geselecteerde context; stemmingsupdates behouden nu de gepauzeerde klokstatus. Een directe voorbeeldbegroeting voorkomt wachten op het optionele lokale taalmodel. App-validatie is nog nodig. | Nee |
| 🟡 Walk: cadeau geven aan inwoner | Deels | 15–30 min | De stemmingsupdate behoudt nu de klokstatus die de gespreksvalidatie gebruikt; transacties synchroniseren de klok en controleren daarna de context opnieuw. Interactieve validatie in de app is nog nodig. | Nee |
| 🟡 Walk: koelkast aanklikbaar | Deels | 5–10 min | Klik op de zichtbare koelkast opent nu de voedselopslag zonder extra afstandsfilter; interactieve validatie in de app is nog nodig. | Nee |
| 🟡 Walk: huishoudenkist zonder popup | Deels | 5–10 min | Verwijderde de onderste popup; de in-wereldreactie en stemming blijven behouden volgens D-827/D-829. | Nee |
| 🟡 Paardenweide: hek aan straatzijde | Deels | 5–10 min | De positieve Z-zijde heeft een opening voor paarden, met hek aan weerszijden; visuele validatie in de app is nog nodig. | Nee |
| 🟡 Walk: stal openen via deurklik | Deels | 15–30 min | Een klik op de zichtbare stalpoort opent direct de stal, ook buiten de loopafstandsdrempel; daarnaast falen de twee bestaande tests voor lopend in/uit de stal en moeten die overgangen worden onderzocht. | Nee |
| 🟡 Transacties — opslag en foutmeldingen | Deels | 4–8 uur | Voltooide transacties opslaan en opslag- of actiefouten tonen. Crashconsistentie tussen afzonderlijke SQLite-transacties voor aankoopgebeurtenissen en wereldopslag is onopgelost. | Nee |
| 🟡 Integratie — verzamelen en maakwerk | Deels | 4–8 uur | Rond resterende bewonersopdrachten, belgedrag en andere interacties af. | Nog niet vastgesteld |

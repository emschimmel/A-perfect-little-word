# v1 build plan

## Multiplayer

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|

## Spelregels, economie en techniek

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Balans: vaste risico-instellingen | Deels | Nog te bepalen | Werk de balans voor overleving, geboorten, boerderijen, eigen huizen en risiconiveaus uit. | Nog niet vastgesteld |
| ⬜ Balans: meting gemiste werkdagen | Open | 1–3 uur | Tel lessen voor volwassenen niet als gemiste werkdagen; behoud telling van echt niet-ingedeelde dagen. | Nee |
| ⬜ Balans: restaurant in drie sjablonen | Open | 4–8 uur | Los bouw- en bevoorradingsknelpunten voor restaurants op. | Nog niet vastgesteld |
| 🟡 Balans: voedselplanning en sterfte | Deels | 6–12 uur | Los de gekoppelde rooster-, verzamel- en marktfouten op die voedseltekort en sterfte veroorzaken. | Nog niet vastgesteld |
| ⬜ Balans: restaurantreserveringen en maaltijden | Open | 6–12 uur | Los de keten van aanbod, personeelsindeling, vertrek en gezamenlijke aankomst van restaurantgasten op. | Nog niet vastgesteld |
| ⬜ Balans: ontbrekend hout voor huisupgrade | Open | 2–6 uur | Onderzoek waarom een huishouden met geld het ontbrekende hout voor een huisupgrade niet verkrijgt. | Nog niet vastgesteld |
| 🟡 Vaardigheden, projecten en boerderijvoedsel | Deels | Nog te bepalen | Rond wijzigingen in vaardigheidscurve, werkervaring, boerderijvoedsel en gelijktijdige projecten af. | Nog niet vastgesteld |
| 🟡 Zwangerschapskans | Deels | Nog te bepalen | Werk de resterende balanskalibratie van zwangerschap uit. | Nog niet vastgesteld |
| 🟡 Boerderijproductie | Deels | Nog te bepalen | Werk de resterende balanskalibratie van boerderijproductie uit. | Nog niet vastgesteld |
| ⬜ Balans en reistijd: immigranten | Open | 2–6 uur | Onderzoek de werk- en schoolkeuze van immigranten in Knetterveen. | Nog niet vastgesteld |
| 🟡 Gemelde integratieproblemen | Deels | Nog te bepalen | Onderzoek gemelde problemen rond marktkeuze, vensters en Walk-context. | Nog niet vastgesteld |
| 🟡 Knetterveen: simulatiefout | Deels | 30–90 min + app-controle | De kopie toont een vastgelopen marktverkoper met bezoekercadeaus. Afhandeling en gericht herstel worden aangepast; behoud van goederen, opbrengst en de oorspronkelijke save moet worden gecontroleerd. | Verificatie op savekopie en in app |
| 🟡 Kasteelbrug en slotgracht | Deels | 2–6 uur | Onderzoek de melding dat de kasteelbrug open blijft staan. | Nog niet vastgesteld |
| 🟡 Lokalisatiesleutels | Deels | 2–4 uur | Bepaal de context van de resterende oude sleutels en verwijder daarna de oude slug-opzoekroute. De bestaande canonieke-sleuteltest faalt onder meer op `games.summary.difficulty` en drie `difficulty.*`-sleutels. | Nee |
| 🟡 Bus: uiterlijk, passagiers en parkeren | Deels | 2–6 uur | Rond het rijden van de bus op de rijbaan af. | Nog niet vastgesteld |
| 🟡 Businterieur: ramen, stoelen en rondkijken | Deels | 15–30 min + app-controle | Ramen sluiten aan op de bus, stoelen hebben rugleuningen en tijdens de rit kan de camera worden gedraaid; controle in de app blijft open. | Nee |
| 🟡 Treininterieur: ramen en rondkijken | Deels | 15–30 min + app-controle | Ruiten sluiten aan op de bestaande treinwand; camera en interieur moeten in multiplayer visueel worden gecontroleerd. | Nee |
| 🟡 Wegen: breedte en geometrie | Deels | 4–8 uur | Corrigeer wegbreedte bij vormen, kruisingen, parkeren en groei. | Nog niet vastgesteld |
| 🟡 Stationsweg: twee rijstroken | Deels | 2–6 uur + app-controle | De aanleg van nieuwe stations zoekt een veilige twee tegels brede aansluiting; bestaande stations, waaronder Knetterveen, hebben nog een veilige migratie en interactieve controle nodig. | Bestaande objecten, reizen en bushaltes |
| 🟡 Wegen: voertuigen en trottoirs | Deels | 4–8 uur | Werk voertuigpaden, vrije ruimte in bochten, trottoirs en verbindingen voor andere kaartindelingen af; bus en koets moeten van trottoirs en objecten af blijven. | Nog niet vastgesteld |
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
| 🟡 Entree en kermiskas | Deels | 1–3 dagen | De kas blijft bewaard; dagelijkse entree, personeelsvrijstelling, externe Walk-betaling en aanvulling door de koningin moeten nog met bezoek, verkoop en salaris worden gekoppeld. | Nee |
| ⬜ Voedselkramen en maaltijden | Open | 2–4 dagen | GameCore: restaurant- en vervangend kermispersoneel, voedselverstrekking, vergoeding en afhandeling van de verplichte maaltijd zonder dubbeltelling. | Nee |
| ⬜ Stemming en bonussen | Open | 1–3 dagen | GameCore: feeststemming en extra leer- en werkbonus de volgende dag voor daadwerkelijk kwalificerende bezoekers en begeleiders. Sluit aan op het bestaande stemmingswerk. | Nog open: gedeelde stemmingsregels |
| 🟡 Souvenirprijzen | Deels | 1–3 uur + app-controle | Drie afzonderlijke prijzen worden direct gewijzigd en opgeslagen; controle van bediening en herladen in de app staat open. | Afhankelijk van app-controle |
| ⬜ Souveniraankopen | Open | 1–3 dagen | GameCore: aankoopkeuze en risicoafweging, huishoudafrekening en opbrengst naar de kas. | Nee |
| ⬜ Statistieken verzamelen | Open | 1–2 dagen | GameCore: telling per attractie en voedselkraam, per editie en cumulatief; daadwerkelijke telling hangt af van ritten en voedselafhandeling. | Nee |
| 🟡 Opslaan en herstel | Deels | 1–3 dagen | Kalender, kas en souvenirprijzen worden bewaard; verificatie van oude saves en herladen, statistieken en lopende acties volgt. | Afhankelijk van verificatie en overige onderdelen |
| 🟡 Snapshotcontract en compatibiliteit | Deels | 1–3 dagen | Contract v83 projecteert de prijzen en LAN vereist v83; projectie van bezoeken, attracties en statistieken volgt. | Afhankelijk van overige onderdelen |
| ⬜ Kermisomgeving en kramen | Open | 2–4 dagen | App/SceneKit: tijdelijk terrein, aankleding en voedselkramen in kaart en Walk tonen, alleen tijdens de kermisweek. Volledige aansluiting hangt af van terrein en snapshot. | Nee |
| ⬜ Achtbaan en draaimolen | Open | 3–6 dagen | App/SceneKit en GameCore: bereikbare attracties en instappen, rit, camera en uitstappen in Walk; koppeling met rittellingen en pauze. | Nee |
| ⬜ Zichtbare souvenirs | Open | 1–3 dagen | GameCore-snapshot en App: ballon, knuffel en feesthoedje bij bewoners tonen, ook in het dorp, tot zeven speldagen na aankoop. Volledige werking hangt af van aankopen en snapshot. | Nee |
| 🟡 Kermistab en prijsbediening | Deels | 1–3 dagen + app-controle | Jaarrond tab met kas en prijsbediening is gebouwd in zeven talen; aantallen per editie en totaal en interactieve controle ontbreken. | Afhankelijk van statistieken en app-controle |
| ⬜ Krantenadvertentie | Open | 2–6 uur | GameCore/App/lokalisatie: informatieve advertentie in de bestaande weekkrant tijdens de kermisweek, zonder bezoekmodifier (D-898). | Nee |
| ⬜ Multiplayer-integratie | Open | 1–3 dagen | Bestaande LAN-snapshot- en versiecompatibiliteit controleren en benodigde aansluiting realiseren. Volledige werking hangt af van overweg, contract en kermisacties. | Nee |
| ⏸️ Integratie en gebruikersvalidatie | Geblokkeerd | 1–3 dagen | App-controle van terrein, ritten, bewoners, eten, kas, statistieken, krant en bewaren/herladen; daarna gerichte regressietests. | Afhankelijk van implementatie en interactieve controle |

## Wereld en interface

| Onderdeel | Status | Tijd | Nog te doen / afhankelijkheid | Blokkade door onduidelijke regels? |
|---|---|---:|---|---|
| 🟡 Bewonersopdrachten en onderbrekingen | Deels | 4–8 uur | Rond resterende werkopdrachten en veilige onderbrekingen af volgens D-592/D-593. | Nog niet vastgesteld |
| 🟡 Walk: binnennavigatie | Deels | 4–8 uur | Maak deuren, trappen, botsingen en flikkering betrouwbaar. | Nee |
| 🟡 Walk: haperende beweging en prestaties | Deels | 2–6 uur | De gebruiker meldt schokkerige beweging en slechte prestaties; volledige opbouw van de buitenscène blijft een mogelijke oorzaak. | Nee |
| 🟡 Koets: dubbel parkeren | Deels | 1–3 uur | Voorkom dat de koets tijdens het eerste uitgaande traject tegelijkertijd op de kaart en in de binnenplaatspopup verschijnt. | Nee |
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
| 🟡 Walk: schoolbelcamera | Deels | 10–20 min + app-controle | De buitencamera richt zich tijdelijk op de schooluitgang en de terugkerende leraar; controle van beeld en obstakels in de app blijft open. | Nee |
| 🟡 Paarden: terugkeer naar de weide | Deels | 15–30 min + app-controle | De weide-ingang is geopend en de terugweg kan via de ingang worden gepland; interactieve controle van uiteenlopende vertrekpunten en obstakels blijft nodig. | Nee |
| 🟡 Huizen: eigen kinderkamers en zolder | Deels | 1–3 uur + app-controle | De illustratieve indeling geeft kinderen afzonderlijke kamers; vanaf vier slaapkamers is er een derde etage. Bekende volwassen kinderen blijven apart van ouders en bekende broers/zussen; bij ontbrekende historische familiegegevens is herkenning niet gegarandeerd. Visuele controle blijft open. De bestaande `nightLightsAndWindows`-test faalt op een ontbrekende venster-node. | Herkenning bij onbekende familiebanden |
| 🟡 Speurtocht: voorwerpen in werkplaatsen | Deels | 15–30 min | Contract v80 en plaatsing, tonen en verzamelen in maakwerkplaatsen en verzamelkantoren zijn aangesloten; controleer bereikbaarheid, zichtbaarheid en beloning in de app, ook na herladen en in multiplayer. | Nee |
| ⬜ Speurtocht: luxe beloningen | Open | 1–3 uur | Onderzoek waarom luxe voorwerpen mogelijk niet meer als beloning verschijnen. | Oorzaak nog niet vastgesteld |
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
| 🟡 Paardenweide: hek aan straatzijde | Deels | 5–10 min | Hekrails en palen toegevoegd over de opening aan de positieve Z-zijde; visuele validatie in de app is nog nodig. | Nee |
| 🟡 Walk: stal openen via deurklik | Deels | 15–30 min | Een klik op de zichtbare stalpoort opent direct de stal, ook buiten de loopafstandsdrempel; daarnaast falen de twee bestaande tests voor lopend in/uit de stal en moeten die overgangen worden onderzocht. | Nee |
| 🟡 Transacties — opslag en foutmeldingen | Deels | 4–8 uur | Voltooide transacties opslaan en opslag- of actiefouten tonen. Crashconsistentie tussen afzonderlijke SQLite-transacties voor aankoopgebeurtenissen en wereldopslag is onopgelost. | Nee |
| 🟡 Integratie — verzamelen en maakwerk | Deels | 4–8 uur | Rond resterende bewonersopdrachten, belgedrag en andere interacties af. | Nog niet vastgesteld |

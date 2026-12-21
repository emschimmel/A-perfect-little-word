# A Perfect Little World — versie 1.0.0

Een overzicht van hoe het spel werkt en wat je als speler kunt doen in versie 1.0.0.

> **Status:** dit document beschrijft de beoogde versie 1.0.0. Niet alles is al gebouwd of in de app gecontroleerd; met name bewonersreizen met de bus, restaurants en het seizoensfeest zijn nog in ontwikkeling. De actuele voortgang staat in het [bouwplan](../../roles/shared/v1-build-plan.md).

## Wat voor spel is dit?

*A Perfect Little World* is een rustig, autonoom dorpsimulatiespel voor macOS (14 of nieuwer). Je kijkt neer op een klein dorp dat grotendeels op eigen houtje draait: bewoners zoeken eten en grondstoffen, werken, leren, bouwen, krijgen kinderen en handelen op de markt. Jij bestuurt niet elke handeling rechtstreeks, maar je kunt het dorp volgen, pauzeren, versnellen, instellingen aanpassen en als bezoeker door de wereld rondlopen.

Het spel werkt lokaal en offline. Er zijn geen netwerkcalls, geen accounts en geen cloud-opslag. Spelstanden worden lokaal op de Mac bewaard.

## Hoe het spel werkt

### Tijd en dagritme

- Eén spel-dag duurt **5 echte minuten** op snelheid 1×.
- De klok loopt van **00:00** tot de volgende **00:00**. Een nieuwe game begint op dag 1 om 00:00.
- **Pauze** stopt de spel-tijd. **Snelheid** (1× t/m 60×, met presets 1×, 2×, 5×, 20× en 60×) verandert alleen hoe snel dagen voorbijgaan, niet de uitkomst van een dag.
- Er gaat geen spel-tijd voorbij terwijl de app niet draait of terwijl een ander spel actief is.

De dag heeft een vast ritme:

- **06:00–06:30** — ontbijt thuis voor bewoners (volwassenen eten 5, kinderen 2). Als iemand eerder moet vertrekken om op tijd te zijn, ontbijt het hele huishouden eerder, maar niet vóór 05:30.
- **06:30** — normaal vertrek naar werk of school (ook vóór zonsopgang); wie eerder moet vertrekken, gaat na het vervroegde ontbijt op weg.
- **07:00** — zonsopgang; school begint. De koningin wordt wakker en ontbijt tot 07:30.
- **09:00** — de koningin kan (als het uitkomt) maximaal één bezoek per dag aan een huis, school of andere werkplek overwegen.
- **Tot 14:15** — schooltijd; daarna mogen schoolkinderen op het schoolplein spelen (zonder erbij te leren).
- **18:00–18:30** — normaal avondeten thuis (volwassenen eten 5, kinderen 3). Een huishouden kan ook in een restaurant eten. Voedsel-lonen worden om 18:00 uitbetaald vóór het avondeten.
- **19:00** — zonsondergang; de kaart wordt donkerder en kippen gaan de ren in.
- **Nacht** — licht brandt in de huizen en het dorp wordt donkerder.
- **22:00–07:00** — de koningin slaapt.

Voor werk en school kiezen bewoners de bus alleen als de hele reis, inclusief
lopen en wachten, sneller is dan helemaal lopen. Voor een rit van één halte
lopen ze liever. Bij elk huis en elke school hoort een eigen bushalte.

### Het startdorp

Een nieuw spel begint met:

- **4 volwassenen** (2 mannen, 2 vrouwen), verdeeld over 2 huizen.
- **2 huizen** (level 1).
- **1 hoofgebouw** (level 1), waar de koningin woont.
- **1 school**.
- **1 houtkantoor, 1 ijzerkantoor, 1 steenkantoor** en **1 jachtkantoor** (verzamel/werkgebouwen, level 1).
- **1 markt** (werkend, vanaf de start).
- Geen boerderijen bij de start.

Startvoorraden: elk starthuis heeft eten voor 4 dagen voor zijn bewoners (2 volwassenen = 80 voedsel). Het hoofgebouw start met 100 voedsel. Elke startvolwassene heeft 100 munten; die worden per huishouden samengevoegd (200 munten per starthuis vóór de eerste belasting). De koningin heeft onbeperkt geld maar geen andere goederen dan haar startvoedsel.

### Bewoners en levenscyclus

- Volwassenen kunnen werken vanaf **skill level 1**. Kinderen kunnen niet werken.
- Een kind kan meerdere vaardigheden leren. De **leeftijd van een kind** is gelijk aan zijn/haar hoogste skill-level. Zodra een skill **level 10** bereikt, wordt het kind volwassen.
- Elke vaardigheid heeft een maximum van **level 40**.
- Een man en vrouw in hetzelfde huis kunnen een kind krijgen (duurt 1 dag), als er een vrije plek is en er genoeg eten is voor één dag inclusief het kind.
- Een kind heeft normaal een volwassene in huis nodig. Zonder ouders/ toegewezen volwassene gelden speciale veiligheidsregels; na een koninklijke verhuizing kan een kind maximaal twee dagen wachten op een volwassene, maar de een-dag-regel zonder ouder kan ook gelden.
- Een weeshuis-situatie kan worden opgelost door adoptie: een ander huis met vrije plek kan een kind adopteren voor **100 munten** aan de koningin, als er genoeg eten is voor alle bewoners (inclusief het kind) voor één dag.
- Zodra een kind volwassen wordt, zoekt het een eigen huis.
- Er is geen vast bevolkingsmaximum.
- **Immigratie** is optioneel en staat standaard uit. Als immigratie is ingeschakeld, kan periodiek een nieuw gezin arriveren (man, vrouw en twee kinderen) met eigen startregels en voorraad, mits er een geschikte huisplek mogelijk is.

**Dood en game over:**

- Zonder huis gedurende 2 dagen sterft een bewoner.
- **4 gemiste maaltijden op rij** leiden tot overlijden (ongeacht geld). Een volledige maaltijd reset de teller.
- Een dakloze bewoner kan niet eten totdat hij/zij weer een huis heeft; gemiste maaltijden tellen mee.
- De koningin kan niet sterven.
- Als alle dorpsbewoners (volwassenen en kinderen) zijn overleden en alleen de koningin over is, is het **game over**. Je krijgt een game-over-scherm met de optie een nieuw spel te starten of het dorp nog te bekijken.

### Eten, geld en huishouden

- **Eten per dag (basis):** volwassene 10, kind 5, koningin 20.
- Voedsel wordt per huishouden gedeeld. Dorpsbewoners krijgen alleen complete porties; bij tekort krijgt de persoon met de langste reeks gemiste maaltijden eerst. De koningin kan bij haar maaltijd ook een kleinere beschikbare hoeveelheid eten.
- Gehaald, gekocht of geproduceerd voedsel moet naar huis/voorraad worden gebracht voordat het beschikbaar is voor een maaltijd. Voedsel dat precies om 18:00 aankomt, telt nog mee voor het avondeten.
- Een huishouden kan samen in een restaurant eten als er plaats is en het genoeg geld heeft. Een maaltijd kost 50 munten per persoon; restaurantmedewerkers eten die avond gratis.
- Gewoon voedsel bederft niet in v1.

- Geld wordt als **huishoudbudget** gedeeld. Kinderen kunnen niet op de markt kopen.
- Startgeld, koninklijke aankopen en schatkisten zijn de bronnen van huishoudgeld.
- Werkers verdienen munten door goederen op markten te verkopen. Kopers betalen de prijs aan het huishouden van de verkoper.
- **Woningbelasting:** 1 munt per volwassene per dag, om 00:00, betaald aan de koningin. Bij tekort betaalt het huishouden wat het kan en ontstaat schuld (geen uitzetting, geen rente). Schuld hoort bij het huis en wordt kwijtgescholden als een leeg huis instort.
- Alleen **leraren en bouwers** krijgen een vaste voedsel-loon: 15 voedsel per werker per dag, normaal betaald door de koningin (in extreem-strikte modus via andere huishoudens volgens de regels). Loon wordt om 18:00 direct aan het huishouden toegevoegd, vóór het avondeten.
- Bij verhuizing neemt een bewoner geen geld, voedsel of materialen mee.

### Werk, vaardigheden en productie

- Het dorp is in v1 autonoom: bewoners kiezen zelf werk op basis van behoeften, tenzij de koningin op een strengere instelling ingrijpt.
- Bewoners kiezen hun gewone werk voor de dag. Na werk of school kunnen ze ook in een restaurant werken als ze aan de vereisten voldoen. Reizen en etenstijden spelen mee.
- Prioriteit is grofweg: eerst overleven, dan huishouden, dan dorpsbehoeften (zoals onderwijs). Bij strengere koningin-instellingen neemt de koningin meer beslissingen over.

**Vaardigheden en werktypes (voorbeelden uit de regels):**

- Verzamelen: hout, steen, ijzer en jacht/voedsel verzamelen. Verzamelaars kunnen ook ontdekkingen doen (nieuwe objecten/grondstoffen in de buurt).
- Ambachten: houtbewerking, steenbewerking, ijzerbewerking (en aanverwante producten).
- Boerderijwerk: gewassen/dieren verzorgen op boerderijen.
- Bouwen: gebouwen/uitbreidingen.
- Onderwijs: lesgeven/leren op school.
- Koken: thuis een avondmaaltijd bereiden of, vanaf kookvaardigheid level 10, in een restaurant werken.

**Belangrijke regels:**

- Verzamelaars krijgen basisproductie per dag; ambacht/boerderij gebruiken de vastgelegde formules en inputregels (o.a. 10 input per ambachtswerker per dag wanneer beschikbaar).
- Een ambachtswerker zonder benodigde input moet iets anders doen (leren/verzamelen).
- Een bouwer werkt aan één gebouw per dag.
- Werk dat te ver weg is om op tijd te doen, leidt tot een andere keuze (ander werk, dichterbij in hetzelfde vak, of verhuizen — als dat kan).
- Skill groeit door het daadwerkelijke werk/les; een skill kan stijgen na echte uitvoering.

### Gebouwen

Gebouwtypes in het spel zijn onder andere: hoofgebouw, huizen, school, verzamelkantoren, ambachtelijke werkplekken, markten, boerderijen, restaurants, kippenhokken en het kasteel.

- **Hoofgebouw:** stort nooit in. Level geeft een dorpsbrede bonus van 1% per level boven 1 op boerderij- en hout/steen/ijzer-ambachtsoutput.
- **Huizen:** residentie (geen werkplek). Capaciteit hangt af van level (1–2: 2 bewoners, oplopend tot 6 op level 10). Maximaal huislevel is 10. Een huis stort alleen in als het 2 dagen leeg staat (niemand woont er). Een huis met alleen een kind telt niet als leeg.
- **School:** bestaat vanaf start en stort niet in door gebrek aan gebruik.
- **Markt:** verhandelen gebeurt via markten. De laatst overgebleven markt stort niet in door gebrek aan gebruik; extra markten kunnen na 2 ongebruikte dagen instorten. Een markt heeft maximaal 10 verkoopplaatsen.
- **Restaurant:** kan worden gebouwd zodra een bewoner kookvaardigheid level 10 bereikt. Het is normaal open van 16:00 tot 22:00 en biedt ruimte aan huishoudens die samen uit eten gaan.
- **Werkplekken/markten:** tellen als gebruikt op dagen dat er echt gewerkt wordt. Na 2 dagen zonder echt werk kunnen ze (met de bekende uitzonderingen) instorten.
- **Kippenhokken:** worden niet door werkers verzorgd en vallen niet onder de normale leeg/ongebruikt-instortregels.

Nieuwe bouwwerken/upgrades volgen de bouwregels uit de specs (kosten in materialen/geld, bouwtijd, beschikbare werkerplaatsen, beperkingen). Niet-gebouwde gebouwen worden niet op de kaart getoond.

### Markt en economie

- De markt is de plek voor kopen en verkopen.
- Bewoners kunnen kopen tot 10 minuten voor sluitingstijd van de markt.
- De koningin koopt alleen op markten, na de werkers. Ze verschijnt tegen het einde van de marktdag en kan onverkopen goederen kopen (met de vastgelegde kans/volgorde-regels). Ze wil veel uitgeven, heeft onbeperkt geld en geen boodschappenlijstje.
- Voedsel krijgt prioriteit als de koningin te weinig voedsel heeft voor haar eigen behoeften/verplichtingen.
- Er zijn geen aparte markt-kosten voor kopers/verkopers in v1 (wel de normale koopprijs).

### School en kinderen

- School loopt van zonsopgang tot **14:15**.
- Na schooltijd mogen schoolkinderen spelen; spelen leert geen skill.
- Elk kind is school-leeftijd. Toewijzing/leren volgt de autonome regels en eventuele koningin-invloed.
- Koken is een van de vaardigheden die kinderen op school kunnen leren.
- Als er behoefte is aan een eerste leraar, kan een geschikte vrijwilliger dit doen; anders wijst de koningin iemand aan.

### De koningin en striktheid

De koningin woont in het hoofgebouw en is een belangrijk deel van de economie en (optioneel) sturing.

- Ze kan niet sterven.
- Ze slaapt van 22:00 tot 07:00, ontbijt 07:00–07:30, en eet ’s avonds 18:00–18:30 in de eetzaal.
- Overdag beweegt ze autonoom door het kasteel (troonzaal, balkon, schatkamer, andere kamers, ook de kerker kan).
- Ze haalt haar eigen voedsel (v1: geen personeel), en gekochte goederen komen pas in de hoofgebouw-voorraad als ze fysiek zijn thuisgebracht.
- Ze kan gebouwen bezoeken (met kans/voorwaarden), maar dat heeft geen extra gameplay-effect.

**Koningin-striktheid** (standaard: *vriendelijk*) bepaalt hoeveel de koningin ingrijpt. Hoe strenger, hoe meer ze kan overrulen:

- **Friendly (standaard):** bewoners beslissen zelf.
- **Less easy:** kan baankeuzes en leerkeuzes van volwassenen overrulen.
- **Medium:** kan bouwbeslissingen overrulen en de kinderwens van een vrouw verhogen.
- **More strict:** geen extra kind in een huis met al twee kinderen; kan basis-aankopen sturen.
- **Strict:** beslist wat kinderen leren.
- **Very strict:** bij meer dan twee kinderen in een huis kan ze kinderen verplaatsen naar geschikt huis; kan luxe-aankopen sturen.
- **Extremely strict:** kan in het uiterste geval een kind verwijderen volgens de regels en kosten bij huishouden in rekening brengen; kan ook geboorte forceren binnen de vastgelegde voorwaarden. Tevens kan ze voedsel-lonen via andere huishoudens afdwingen.

Hogere striktheid omvat de macht van lagere niveaus. Bij conflicten wint de strengere regel/instelling.

## Wat jij als speler kunt doen

Versie 1 is vooral een simulatie om naar te kijken en te begeleiden. Je bestuurt niet elke dorpsbewoner rechtstreeks via een bestuurlijk "god-game" paneel; wel heb je kijk-, tijd-, instellingen- en bezoekacties.

### Kaart en overzicht

- De dorpskaart bekijken in **3D** (SceneKit), met overzichts- en straatbeeld.
- Inzoomen/uitzoomen met één zoomregeling.
- Pannen/bewegen over de kaart (ook met toetsenbord).
- Een gebouw of bewoner aanklikken om de bijbehorende popup/selectie te openen.
- Tabellen, instellingen en info-popups gebruiken SwiftUI.
- Dag/nacht, seizoen en weer zijn zichtbaar op de kaart.
- De kaart toont alleen gebouwen die al gebouwd zijn.

### Tijd bedienen

- Pauzeren en hervatten.
- Snelheid aanpassen (1×–60×).
- In Walk-modus wordt de simulatiesnelheid op 1× gezet (Walk-modus zelf verandert verder geen sim-regels).

### Spellen/opslag beheren

- **Nieuw spel** starten (met bevestiging). Het bestaande spel blijft apart bewaard.
- **Opgeslagen spellen** openen en hervatten.
- Spel verwijderen (met bevestiging; verwijdert alleen dat spel en zijn eigen backups).
- Bij starten van een nieuw spel worden instellingen naar defaults teruggezet, behalve **taal**.
- Het spel slaat automatisch op na elke voltooide dag. Bij normaal stoppen of wisselen van spel wordt de exacte huidige staat opgeslagen.
- Bij een crash wordt de laatst succesvolle save hersteld. Game-over wordt ook direct opgeslagen.
- Er zijn herstelbackups (tot 5 per spel, plus game-over-backup volgens regels). Herstellen maakt een nieuwe onafhankelijke save.

### Instellingen en aanpassingen

- **Taal** kiezen: Nederlands of Engels.
- **Koningin-striktheid** instellen.
- **Namen** wijzigen (optioneel): dorpsbewoner- en diernamen mogen aangepast worden (max. 20 tekens, niet leeg/alleen spaties).
- **Risico-instellingen** aanpassen (algemeen en per huishouden, volgens de risico-regels).
- **Event-instellingen** aanpassen: per type severity, filters en welke meldingen als zij-notificatie verschijnen.
- **Speurtocht** aan/uit zetten (standaard uit).
- **Visuele stijl** kiezen: low-poly (standaard), realistic of cartoon.
- **Kaartindeling** kiezen (map layout).
- **Gebouwuiterlijk** aanpassen: muur-/dakkleur en (waar van toepassing) huis-skins via de gebouwpopup.

### Walk-around modus (bezoeker)

In Walk-modus bestuur je een aparte **bezoeker** (geen dorpsbewoner). De bezoeker heeft per spel eigen naam/geslacht/uiterlijk.

Wat je als bezoeker kunt doen:

- Rondlopen over de kaart op bewoner-loopsnelheid; gebouwen en water blokkeren beweging.
- Gebouwen binnengaan en fysiek door interieurs bewegen (deuren/trappen; geen teleport naar kamers).
- Tijdens pauze rondlopen en gebouwen ingaan; sim-werk dat spel-tijd nodig heeft wacht wel op hervatten.
- Op een stoel/bank/stoel-meubel gaan zitten (waar ondersteund). Met Spatie sta je op van een bank of spring je (afhankelijk van context).
- Op de geparkeerde koets klikken om in te stappen en mee te rijden met de koningin; uitstappen kan via de popup als de koets stilstaat.
- Bij een bushalte de route en aankomsttijd bekijken, een bestemming kiezen en op de bus wachten. Wie wegloopt voordat de bus komt, stapt niet in.
- In een weiland een paard aaien, borstelen of berijden. Tijdens het rijden kun je geen gebouwen ingaan; na het afstappen wacht het paard even en loopt het terug naar zijn weiland.

**Speurtocht (optioneel, Walk-modus):**

- Als Speurtocht aanstaat, verschijnt in Walk-modus een knop boven de rugzak met het aantal open opdrachten.
- Overdag krijg je 5 dagelijkse opdrachten (elke dag nieuw; niet opgelost neem je niet mee naar de volgende dag). 's Nachts is zoeken niet mogelijk.
- Opdrachttypes: iets verzamelen (bestaande actie), iets doen (bestaande actie, zoals iemand iets geven/een kip aanklikken/opdracht geven), of een verborgen voorwerp zoeken op de kaart/in een gebouw.
- Zoekvoorwerpen zijn ook in normale modus zichtbaar, maar kunnen alleen in Walk-modus worden aangeklikt/verzameld.
- Bij voltooiing krijg je een beloning (extra verzamelde items, een random waardevol voorwerp met gelijke kans, of 100 voedsel, afhankelijk van type) die direct in de rugzak komt.

**Verzamelen en maken (als bezoeker):**

- Een echte boom, ijzerafzetting, steen of plant aanklikken om te verzamelen: 15 seconden interactie, oplevert 10 bijpassende grondstoffen/voedsel. Als iemand anders het object eerst pakt, is het niet meer beschikbaar.
- Bij een hout/steen/ijzer-werkbank een product kiezen en craften (met backpack-input en de vastgelegde formules). Craften gebruikt spel-tijd/werkvooruitgang volgens de regels.

**Praten en beïnvloeden:**

- Met bewoners praten: een gesprek pauzeert de simulatie en eindigt na 5 uitwisselingen of "Bye". Na afloop wordt de vorige tijdstatus hersteld.
- Lokale gesprekstekst geeft geen directe game-actie; alleen een gekozen instructie wordt na het gesprek naar de engine gestuurd.
- Cadeaus geven tijdens een gesprek: geselecteerde items uit je rugzak worden direct overgedragen.
- Een bewoner kan om iets vragen dat zijn huishouden mist en jij bij je draagt.
- Een **goddelijke werkopdracht** geven (binnen de regels): bijvoorbeeld een werksoort/location kiezen. De opdracht kan lopende activiteit onderbreken en volgt de vastgelegde eind-/verwerkingsregels (o.a. 18:00-cutoff, reizen telt, materiaaltekort stopt de opdracht).

**Markt en spullen:**

- Als bezoeker op de markt kopen, maar alleen vóór dezelfde cutoff als bewoners (tot 10 minuten voor marktsluiting).
- In een huis kun je via koelkast (voedsel) en kist (overige spullen) items overzetten tussen huishouden en rugzak via een interface (pauzeert tijdens de interface volgens spec).

**Schoolbel:**

- De schoolbel rinkelen. Als er een leraar binnen is, reageert die boos/onderbroken en gaat daarna terug naar les/taak. Als er geen leraar is, verandert er niets.

### Dieren, seizoen en weer

- **Kippen/kippenhok:** kippen leveren eieren volgens de kippenregels. Kippen kunnen niet sterven en eieren bederven niet. Kippenhokken hebben geen werker en vallen niet onder de normale leeg/ongebruikt-instortregel.
- **Muizen:** ’s nachts zoekt een muis een huis met genoeg voedsel en eet daar voedsel. Na twee gemiste nachten op rij sterft een muis.
- **Katten:** katten zijn onderdeel van het dorpsleven (met eigen gedrag rond muizen/huishouden volgens specs).
- **Paarden:** in weilanden met stallen leven paarden die losstaan van de paarden van de koningin en de boerderijdieren.
- **Wilde dieren/vis:** wilde dieren en vissen bestaan in de wereldregels; vissen zijn decoratief en worden niet bejaagd door werkers.
- **Seizoenen en weer:** seizoenen duren 20 dagen (start in zomer). Weer wisselt in blokken en beïnvloedt sfeer/visuals (temperatuur, regen, sneeuw, hittegolf; sneeuw alleen in winter, hittegolf alleen in zomer). Seizoens/weer-effecten zijn zichtbaar op de kaart.
- **Seizoensfeest:** op de laatste dag van elk seizoen is er een feest met versieringen, muziek en kraampjes met eten en spullen op het plein en zo nodig in de straten. Gewone werkplekken en restaurants zijn gesloten en de bus rijdt niet; de mensen achter de feestkraampjes werken wel. Bewoners kunnen bij een eetkraam eten of thuis.

### Kasteel en gebouwen aanpassen

- Het kasteel heeft meerdere kamers (o.a. troonzaal, slaapkamer, eetzaal, keuken, schatkamer, balkon, toilet, kerker) en wordt in 3D getoond.
- Gebouwen kunnen eigen muur-/dakkleuren hebben; huizen hebben ook huis-skin keuzes.

### Gebeurtenissen en meldingen

- Het spel houdt een lokale event-geschiedenis bij.
- Je kunt event-types filteren/instellen en zij-notificaties aan/uit zetten per type/severity.
- Meldingen worden niet opnieuw afgespeeld alleen omdat je een spel opnieuw opent.

## Belangrijke grenzen van v1

- De simulatie is **autonoom**: bewoners maken normaal zelf keuzes.
- Er is geen winconditie; het spel loopt door tot game over of totdat je stopt.
- Er is geen gezondheid/ziekte-systeem in v1.
- Geen netwerk, geen multiplayer, geen cloud-sync.
- Spelersacties zijn vooral observeren, tijd/saves/settings beheren, en (via Walk-modus) bezoeker-interacties/opdrachten binnen de regels.

## Bronnen

Deze beschrijving is samengevat uit de specs in `roles/specs/` en de beslissingen in `roles/01-game-designer.md` (met name rond tijd/dagritme, bevolking, economie, koningin, gebouwen, walk-around, opslag en instellingen). Bij twijfel zijn de decision log en `roles/shared/data-contract.md` leidend.

# Specificatiebenchmark

Meting op 19 december 2026 van de toenmalige werkboom, inclusief niet-gecommitte
wijzigingen. Een regel is een fysieke Markdown-regel, inclusief lege regels,
koppen, tabellen en toelichting. Het zijn dus geen aantallen afzonderlijke
eisen of beslissingen.

## Gameplay-specificaties

Alle `.md`-bestanden direct onder `roles/specs/`, inclusief de index:

| Bestand | Regels |
|---|---:|
| README.md | 59 |
| animals-wildlife.md | 33 |
| balance.md | 99 |
| building-customization.md | 120 |
| buildings.md | 69 |
| castle-court.md | 253 |
| cats-and-mice.md | 117 |
| chickens.md | 134 |
| construction-upgrades.md | 109 |
| crafted-goods.md | 111 |
| day-night-schedule.md | 45 |
| economy-money.md | 146 |
| events-log.md | 116 |
| farms.md | 91 |
| gathering-discovery.md | 132 |
| houses.md | 80 |
| jobs-assignment-ai.md | 99 |
| map-3d.md | 27 |
| market.md | 147 |
| needs-food-health.md | 94 |
| population-lifecycle.md | 154 |
| production-rates.md | 96 |
| professions.md | 42 |
| queen.md | 162 |
| resources-items.md | 57 |
| risk-level.md | 85 |
| save-time-controls.md | 95 |
| scavenger-hunt.md | 274 |
| school-playground.md | 109 |
| seasons.md | 175 |
| shared-entities.md | 60 |
| skills.md | 131 |
| travel-distances.md | 105 |
| walk-around.md | 221 |
| world-map-layout.md | 84 |
| **Totaal** | **3.931** |

## Overige specificatie- en projectdocumenten

Deze categorieën overlappen niet met de gameplay-specificaties hierboven.
Ze bevatten naast regels ook instructies, status en toelichting.

| Onderdeel | Bestanden | Regels |
|---|---:|---:|
| Ontwerp en beslislog: `roles/01-game-designer.md` | 1 | 1.085 |
| Overige rolbeschrijvingen en rollenindex: `roles/*.md` | 5 | 1.947 |
| Datacontract: `roles/shared/data-contract.md` | 1 | 883 |
| Overige gedeelde documenten: `roles/shared/*.md` | 5 | 1.703 |
| **Alle bovenstaande `roles/`-documenten inclusief gameplay** | **47** | **9.549** |
| Oorspronkelijke opdracht: `first-draft.md` | 1 | 188 |
| Releasebeschrijving: `releases/v1.0.0/README.md` | 1 | 267 |

Het ontwerpdossier en het datacontract bevatten leidende regels en
interfaceafspraken. Samen met de gameplay-specificaties zijn dit **5.899
regels** (3.931 + 1.085 + 883), maar ook daarin staat toelichting.

Deze benchmark zelf bestond nog niet bij de meting en is dus niet meegeteld.
De `roles/shared/v1-build-plan.md` is na de meting aangevuld met een verwijzing
naar dit bestand; de aantallen beschrijven de situatie direct vóór die wijziging.
Root-README, `AGENTS.md`, mockups en documenten buiten de genoemde paden zijn
niet meegeteld.

## Naleving van specificaties — voorlopige inventarisatie

Stand 19 december 2026, inclusief niet-gecommitte wijzigingen. Deze aanvulling
vervangt de historische regeltelling hierboven niet. Een **eisgroep** hieronder
is één afzonderlijk, met een beslisnummer afgebakend onderwerp; één eisgroep
kan meerdere afzonderlijke eisen bevatten. Dit is dus geen aantal regels,
bestanden, tests of losse zinnen.

| Status | Aantal eisgroepen |
|---|---:|
| Aantoonbaar niet volledig uitgevoerd in deze inventarisatie | **3** |
| Daarvan nog geblokkeerd door open ontwerpdetails | 0 |
| Daarvan waarvoor implementatie, integratie of verificatie resteert | 3 |
| Totaal aantal niet-uitgevoerde eisen in het hele project | **onbekend** |

### Aantoonbare afwijkingen

1. **D-522 — zwangerschap.** De ontwerpkeuzes zijn vastgelegd in D-646–D-650,
   D-657, D-677–D-684. Contract- en enginewijzigingen zijn gedeeltelijk
   aanwezig in v49, maar
   integratie en verificatie zijn nog open. Bronnen: [D-522](../01-game-designer.md),
   [voortgang](v1-build-plan.md), [levenscyclus](../specs/population-lifecycle.md)
   en [contract v49](data-contract.md).
2. **D-509 — legbezoek en zichtbaar eieren verzamelen.** Timing, broeden,
   nestbezetting, nieuwe hennen en groepsgedrag zijn in GameCore aangesloten.
   Contract v49 levert de werkelijke nesttoewijzing en broedeieren per hen;
   actuele verzameling wordt met de echte bewoner uit het gebeurtenisoverzicht
   getoond. Interactieve verificatie blijft open. Bronnen:
   [D-509](../01-game-designer.md), [kippen](../specs/chickens.md)
   en [voortgang](v1-build-plan.md).
3. **D-511 — voorrang van een leggende hen als groepsleider.** De
   prioriteitsregels en tie-break zijn vastgelegd in D-655. Aansluiting op
   de    nestbezoeken, contract en weergave zijn aangesloten; interactieve
   verificatie blijft open. Bronnen: [D-511](../01-game-designer.md),
   [kippen](../specs/chickens.md) en [contract v49](data-contract.md).

Dit is een momentopname van drie aantoonbare groepen, geen volledige
eis-voor-eis-audit. De eerdere claim dat twee groepen nog door open
ontwerpdetails waren geblokkeerd is achterhaald; de huidige voortgang staat in
het [bouwplan](v1-build-plan.md).

De specificatie-index noemt de speurtocht nog volledig ongebouwd, hoewel
onderdelen bestaan; die achterhaalde status is evenmin als ontbrekende
functionaliteit geteld.

**Beperking:** dit is nog geen volledige eis-voor-eis-audit van de 34
gameplaydocumenten, het beslislog en het datacontract. Ook zijn onderdelen
die alleen niet visueel of interactief zijn geverifieerd niet automatisch
als ontbrekend geteld. De drie groepen vormen een ondergrens, geen antwoord
op hoeveel eisen er projectbreed ontbreken. Testfouten zijn signalen voor
onderzoek, geen bewijs dat een eis ontbreekt zonder afzonderlijke analyse.

Voor een volledige telling moet iedere geldende eis een eigen identificatie,
bron, toepasselijke latere besluiten, implementatieverwijzing en status
krijgen: uitgevoerd en gecontroleerd, uitgevoerd maar niet gecontroleerd,
gedeeltelijk/niet uitgevoerd, geblokkeerd of nog niet onderzocht. Tel
vervangen besluiten niet opnieuw als geldende eisen.

## Opnieuw meten

Tel dezelfde paden en dezelfde soorten bestanden; sluit dit benchmarkbestand
uit als de historische scope van de gedeelde documenten wordt vergeleken.
Een lager aantal regels is geen doel op zichzelf: behoud besluiten,
traceerbaarheid en leesbare specificaties.

```sh
find roles/specs -maxdepth 1 -name '*.md' -print0 | xargs -0 wc -l
find roles -maxdepth 1 -name '*.md' -print0 | xargs -0 wc -l
find roles/shared -maxdepth 1 -name '*.md' ! -name 'specification-baseline.md' -print0 | xargs -0 wc -l
wc -l first-draft.md releases/v1.0.0/README.md
```

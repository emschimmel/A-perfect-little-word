# Swift Generics Skill

## Doel

Refactor Swift-code naar herbruikbare generieke functies en types wanneer dat de code duidelijker of minder repetitief maakt. Behoud bestaand gedrag en vermijd onnodige abstracties.

## Werkwijze

1. **Zoek naar herhaling.** Controleer of functies of types dezelfde logica uitvoeren, maar verschillen in invoer-, uitvoer- of opslagtype.
2. **Generaliseer alleen waar het voordeel duidelijk is.** Gebruik een typeparameter zoals `T` wanneer dezelfde implementatie voor meerdere types werkt.
3. **Voeg minimale protocolbeperkingen toe.** Gebruik `T: SomeProtocol` wanneer de implementatie protocolfunctionaliteit nodig heeft. Voeg geen beperkingen toe die niet nodig zijn.
4. **Gebruik `where` voor aanvullende voorwaarden.** Houd complexe typevoorwaarden expliciet, bijvoorbeeld `where T.Element == String`.
5. **Kies het passende typeconcept:**
    - Gebruik een generiek type wanneer concrete types tijdens compilatie bekend moeten blijven of aan elkaar gekoppeld zijn.
    - Gebruik `some Protocol` wanneer een functie één concreet, verborgen conformerend type retourneert.
    - Gebruik `any Protocol` wanneer waarden van verschillende conformerende types via één protocoltype moeten worden doorgegeven of opgeslagen.
6. **Behoud de bestaande API waar mogelijk.** Verander namen, toegangsniveaus, foutafhandeling en gedrag niet zonder reden.
7. **Vermijd overgeneralisatie.** Maak code niet generiek als dat de oplossing moeilijker te begrijpen maakt of geen praktisch voordeel oplevert.
8. **Controleer de resultaten.** Let op type inference, protocolconformances, toegangsniveaus en mogelijke compileerproblemen. Verzin geen API’s die niet in de aangeleverde code staan.

## Uitvoer

- Toon de aangepaste code in een Swift-codeblok.
- Geef daarna een korte uitleg van de wijzigingen.
- Benoem de gebruikte typeparameter en eventuele protocolbeperkingen.
- Als generics geen duidelijk voordeel opleveren, behoud dan de oorspronkelijke aanpak en leg kort uit waarom.
- Als essentiële context ontbreekt, maak geen aannames over niet-getoonde types of API’s; benoem wat niet kan worden vastgesteld.

## Voorbeeld

### Voor

```swift
func firstString(_ values: [String]) -> String? {
    values.first
}

func firstInt(_ values: [Int]) -> Int? {
    values.first
}

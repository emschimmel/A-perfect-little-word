import SwiftUI

extension Preferences {
    var walkInteractionAppearance: WalkInteractionAppearance {
        let skin: String
        switch visitorSkin {
        case .light: skin = "#f2c9a2"
        case .medium: skin = "#c98e65"
        case .dark: skin = "#704535"
        }
        let clothes: String
        switch visitorClothes {
        case .blue: clothes = "#66819e"
        case .green: clothes = "#668678"
        case .red: clothes = "#b84f56"
        case .purple: clothes = "#9772bf"
        case .brown: clothes = "#9d7657"
        }
        return WalkInteractionAppearance(skin: Palette.color(skin), clothes: Palette.color(clothes))
    }
}

extension Preferences.VisitorHair {
    var hex: String {
        switch self {
        case .blond: "#e0c070"
        case .brown: "#6b4426"
        case .black: "#222020"
        case .red: "#b4502c"
        case .grey: "#a8a8a8"
        }
    }
}

struct WalkVisitorSettings: View {
    @EnvironmentObject private var preferences: Preferences
    @State private var draftName = ""
    @State private var invalidName = false

    private func local(_ nl: String, _ en: String) -> String {
        preferences.language == .nl ? nl : en
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(local("Wandelbezoeker", "Walk-around visitor")).font(.headline)
            HStack {
                TextField(local("Naam (maximaal 20 tekens)", "Name (maximum 20 characters)"), text: $draftName)
                    .frame(maxWidth: 240)
                Button(local("Bewaar naam", "Save name")) {
                    invalidName = !preferences.setVisitorName(draftName)
                }
            }
            if invalidName {
                Text(local("De naam mag niet leeg zijn en mag maximaal 20 tekens bevatten.",
                           "The name cannot be empty or exceed 20 characters."))
                    .foregroundStyle(.red)
            }
            HStack(spacing: 12) {
                visitorPreview
                VStack(alignment: .leading, spacing: 3) {
                    Text(local("Voorbeeld van je bezoeker", "Visitor appearance preview"))
                        .font(.subheadline.weight(.semibold))
                    Text("\(preferences.visitorName) · \(visitorAppearanceSummary)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(8)
            .background(Color(nsColor: Palette.color("#f1f0eb")).opacity(0.65),
                        in: RoundedRectangle(cornerRadius: 10))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(local("Voorbeeldweergave bezoeker", "Visitor preview")): \(visitorAppearanceSummary)")
            HStack {
                Text(local("Perspectief", "Perspective"))
                if WalkFeatureAvailability.thirdPerson {
                    Picker(local("Perspectief", "Perspective"), selection: $preferences.walkPerspective) {
                        Text(local("Eerste persoon", "First person")).tag(WalkPerspective.firstPerson)
                        Text(local("Derde persoon (figuur zichtbaar)", "Third person (figure visible)"))
                            .tag(WalkPerspective.thirdPerson)
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                } else {
                    Text(local("Eerste persoon", "First person"))
                }
            }
            if !WalkFeatureAvailability.thirdPerson {
                Text(local("Derde persoon is geblokkeerd totdat camera en botsingen zijn gecontroleerd. De wandeling blijft eerste persoon.",
                           "Third person is blocked until camera and collision are checked. Walking remains first person."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                GridRow {
                    Text(local("Geslacht", "Sex"))
                    Picker(local("Geslacht", "Sex"), selection: $preferences.visitorSex) {
                        Text(local("Vrouw", "Female")).tag(Preferences.VisitorSex.female)
                        Text(local("Man", "Male")).tag(Preferences.VisitorSex.male)
                    }.labelsHidden()
                }
                GridRow {
                    Text(local("Huidskleur", "Skin tone"))
                    Picker(local("Huidskleur", "Skin tone"), selection: $preferences.visitorSkin) {
                        Text(local("Licht", "Light")).tag(Preferences.VisitorSkin.light)
                        Text(local("Midden", "Medium")).tag(Preferences.VisitorSkin.medium)
                        Text(local("Donker", "Dark")).tag(Preferences.VisitorSkin.dark)
                    }.labelsHidden()
                }
                GridRow {
                    Text(local("Haarkleur", "Hair colour"))
                    Picker(local("Haarkleur", "Hair colour"), selection: $preferences.visitorHair) {
                        Text(local("Blond", "Blond")).tag(Preferences.VisitorHair.blond)
                        Text(local("Bruin", "Brown")).tag(Preferences.VisitorHair.brown)
                        Text(local("Zwart", "Black")).tag(Preferences.VisitorHair.black)
                        Text(local("Rood", "Red")).tag(Preferences.VisitorHair.red)
                        Text(local("Grijs", "Grey")).tag(Preferences.VisitorHair.grey)
                    }.labelsHidden()
                }
                GridRow {
                    Text(local("Kledingkleur", "Clothing colour"))
                    Picker(local("Kledingkleur", "Clothing colour"), selection: $preferences.visitorClothes) {
                        Text(local("Blauw", "Blue")).tag(Preferences.VisitorClothes.blue)
                        Text(local("Groen", "Green")).tag(Preferences.VisitorClothes.green)
                        Text(local("Rood", "Red")).tag(Preferences.VisitorClothes.red)
                        Text(local("Paars", "Purple")).tag(Preferences.VisitorClothes.purple)
                        Text(local("Bruin", "Brown")).tag(Preferences.VisitorClothes.brown)
                    }.labelsHidden()
                }
            }
        }
        .onAppear { draftName = preferences.visitorName }
        .onChange(of: preferences.visitorName) { _, value in draftName = value }
    }

    private var visitorAppearanceSummary: String {
        let sex = preferences.visitorSex == .female
            ? local("vrouw", "female") : local("man", "male")
        let dutchHairNames = ["blond": "blond", "brown": "bruin", "black": "zwart",
                              "red": "rood", "grey": "grijs"]
        let englishHairNames = ["blond": "blond", "brown": "brown", "black": "black",
                                "red": "red", "grey": "grey"]
        let hair = local(dutchHairNames[preferences.visitorHair.rawValue] ?? "bruin",
                         englishHairNames[preferences.visitorHair.rawValue] ?? "brown")
        return "\(sex), \(hair)"
    }

    private var visitorPreview: some View {
        let appearance = preferences.walkInteractionAppearance
        let skin = Color(nsColor: appearance.skin)
        let clothes = Color(nsColor: appearance.clothes)
        let hair = Color(nsColor: Palette.color(preferences.visitorHair.hex))
        let longHair = preferences.visitorSex == .female
        return ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: Palette.color("#e8e4dc")))
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    if longHair {
                        RoundedRectangle(cornerRadius: 12).fill(hair)
                            .frame(width: 31, height: 36)
                            .offset(y: 2)
                    }
                    Circle().fill(skin).frame(width: 25, height: 25).padding(.top, 5)
                    Capsule().fill(hair).frame(width: 26, height: 9).padding(.top, 3)
                }
                .frame(height: 37)
                RoundedRectangle(cornerRadius: 8).fill(clothes)
                    .frame(width: 39, height: 35)
                HStack(spacing: 4) {
                    Capsule().fill(Color(nsColor: Palette.color("#554d4c")))
                        .frame(width: 8, height: 14)
                    Capsule().fill(Color(nsColor: Palette.color("#554d4c")))
                        .frame(width: 8, height: 14)
                }
                .padding(.top, 2)
            }
            .padding(.top, 5)
        }
        .frame(width: 62, height: 82)
        .accessibilityHidden(true)
    }
}

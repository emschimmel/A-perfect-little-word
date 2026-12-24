import SwiftUI
import AppKit
import GameCore
import Persistence

/// A visitor colour is either a named preset (kept for saves written before the colour
/// pickers) or a custom `#RRGGBB`. Both are stored as text in the existing profile columns.
protocol VisitorPresetColor: RawRepresentable, Hashable, CaseIterable where RawValue == String {
    static var presets: [(name: String, hex: String)] { get }
    static func labelKey(_ name: String) -> String
    init(validRawValue: String)
}

extension VisitorPresetColor {
    init?(rawValue: String) {
        if Self.presets.contains(where: { $0.name == rawValue }) {
            self.init(validRawValue: rawValue)
        } else if let hex = VisitorColorHex.normalized(rawValue) {
            self.init(validRawValue: hex)
        } else {
            return nil
        }
    }

    static var allCases: [Self] { presets.map { Self(validRawValue: $0.name) } }

    var hex: String {
        Self.presets.first { $0.name == rawValue }?.hex ?? rawValue
    }

    var isCustom: Bool { rawValue.hasPrefix("#") }

    init(hex: String) {
        self = Self(rawValue: hex) ?? Self.allCases[0]
    }

    func label(_ language: Preferences.Language) -> String {
        isCustom ? rawValue : AppLocalization.string(Self.labelKey(rawValue), language: language)
    }

}

enum VisitorColorHex {
    /// Returns `#RRGGBB` (upper case) or nil when `value` is not a six-digit hex colour.
    static func normalized(_ value: String) -> String? {
        guard value.count == 7, value.hasPrefix("#"),
              value.dropFirst().allSatisfy(\.isHexDigit) else { return nil }
        return value.uppercased()
    }

    static func hex(from color: Color) -> String? {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        return String(format: "#%02X%02X%02X", Int((rgb.redComponent * 255).rounded()),
                      Int((rgb.greenComponent * 255).rounded()), Int((rgb.blueComponent * 255).rounded()))
    }
}

extension Preferences {
    struct VisitorHair: VisitorPresetColor {
        let rawValue: String
        init(validRawValue: String) { rawValue = validRawValue }
        static var presets: [(name: String, hex: String)] {
            [("blond", "#e0c070"), ("brown", "#6b4426"), ("black", "#222020"),
             ("red", "#b4502c"), ("grey", "#a8a8a8")]
        }
        static func labelKey(_ name: String) -> String {
            switch name {
            case "blond": "visitor.hair.blond"
            case "brown": "visitor.hair.brown"
            case "black": "visitor.hair.black"
            case "red": "visitor.hair.red"
            case "grey": "visitor.hair.grey"
            default: name
            }
        }
        static let blond = VisitorHair(validRawValue: "blond")
        static let brown = VisitorHair(validRawValue: "brown")
        static let black = VisitorHair(validRawValue: "black")
        static let red = VisitorHair(validRawValue: "red")
        static let grey = VisitorHair(validRawValue: "grey")
    }

    struct VisitorClothes: VisitorPresetColor {
        let rawValue: String
        init(validRawValue: String) { rawValue = validRawValue }
        static var presets: [(name: String, hex: String)] {
            [("blue", "#66819e"), ("green", "#668678"), ("red", "#b84f56"),
             ("purple", "#9772bf"), ("brown", "#9d7657")]
        }
        static func labelKey(_ name: String) -> String {
            switch name {
            case "blue": "visitor.clothes.blue"
            case "green": "visitor.clothes.green"
            case "red": "visitor.clothes.red"
            case "purple": "visitor.clothes.purple"
            case "brown": "visitor.clothes.brown"
            default: name
            }
        }
        static let blue = VisitorClothes(validRawValue: "blue")
        static let green = VisitorClothes(validRawValue: "green")
        static let red = VisitorClothes(validRawValue: "red")
        static let purple = VisitorClothes(validRawValue: "purple")
        static let brown = VisitorClothes(validRawValue: "brown")
    }

    /// Default names for a new game: the default visitor is a woman, so her name is female.
    /// A sex change never renames the visitor: a typed name cannot be told from a proposed one.
    static func defaultVisitorName(for sex: VisitorSex) -> String {
        sex == .female ? "Mia" : "Max"
    }

    static var newGameVisitorProfile: Persistence.VisitorProfile {
        var profile = Persistence.VisitorProfile.defaults
        profile.name = defaultVisitorName(for: .female)
        return profile
    }

    var walkInteractionAppearance: WalkInteractionAppearance {
        let skin: String
        switch visitorSkin {
        case .light: skin = "#f2c9a2"
        case .medium: skin = "#c98e65"
        case .dark: skin = "#704535"
        }
        return WalkInteractionAppearance(skin: Palette.color(skin), clothes: Palette.color(visitorClothes.hex))
    }
}

extension Preferences.VisitorSex {
    /// The saved profile has no separate hair-length setting. Match the
    /// existing visitor portrait's presentation of the saved sex.
    var portraitHasLongHair: Bool { self == .female }

    func label(_ language: Preferences.Language) -> String {
        switch self {
        case .female: AppLocalization.string("visitor.sex.female", language: language)
        case .male: AppLocalization.string("visitor.sex.male", language: language)
        }
    }
}

extension Preferences.VisitorSkin {
    func label(_ language: Preferences.Language) -> String {
        switch self {
        case .light: AppLocalization.string("visitor.skin.light", language: language)
        case .medium: AppLocalization.string("visitor.skin.medium", language: language)
        case .dark: AppLocalization.string("visitor.skin.dark", language: language)
        }
    }
}

/// Player settings: controls on the left, a live preview on the right. Every change is
/// saved immediately through `Preferences` (name like renaming a building, no save button).
struct WalkVisitorSettings: View {
    @EnvironmentObject private var preferences: Preferences
    let visitorSkills: [GameCore.VisitorSkillView]

    private func text(_ key: String) -> String {
        AppLocalization.string(key, language: preferences.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text("visitor.settings.title")).font(.headline)
            HStack(alignment: .top, spacing: 24) {
                controls.frame(maxWidth: .infinity, alignment: .leading)
                preview
            }
            if !visitorSkills.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(text("visitor.skills.title")).font(.subheadline.weight(.semibold))
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading),
                                        GridItem(.flexible(), alignment: .leading)],
                              alignment: .leading, spacing: 8) {
                        ForEach(visitorSkills) { skill in
                            visitorSkillRow(skill)
                        }
                    }
                }
            }
            if let error = preferences.visitorProfileSaveError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                GridRow {
                    Text(text("visitor.profile.name"))
                    EditableTableName(name: preferences.visitorName, enabled: true, singleLine: true,
                                      saveOnOutsideClick: true) { draft in
                        preferences.setVisitorName(draft)
                            ? nil : "Voer een naam met niet-lege tekst in (maximaal 20 tekens)."
                    }
                    .font(.title3.bold())
                }
                GridRow {
                    Text(text("visitor.profile.sex"))
                    Picker(text("visitor.profile.sex"), selection: $preferences.visitorSex) {
                        ForEach(Preferences.VisitorSex.allCases, id: \.self) { choice in
                            Text(choice.label(preferences.language)).tag(choice)
                        }
                    }.labelsHidden().frame(width: 160, alignment: .leading)
                }
                GridRow {
                    Text(text("visitor.settings.skin"))
                    Picker(text("visitor.settings.skin"), selection: $preferences.visitorSkin) {
                        ForEach(Preferences.VisitorSkin.allCases, id: \.self) { choice in
                            Text(choice.label(preferences.language)).tag(choice)
                        }
                    }.labelsHidden().frame(width: 160, alignment: .leading)
                }
                GridRow {
                    Text(text("visitor.settings.hair"))
                    ColorPicker(text("visitor.settings.hair"), selection: colorBinding(
                        get: { preferences.visitorHair.hex },
                        set: { preferences.visitorHair = Preferences.VisitorHair(hex: $0) }),
                                supportsOpacity: false)
                        .labelsHidden().help(text("visitor.settings.hair"))
                }
                GridRow {
                    Text(text("visitor.settings.clothes"))
                    ColorPicker(text("visitor.settings.clothes"), selection: colorBinding(
                        get: { preferences.visitorClothes.hex },
                        set: { preferences.visitorClothes = Preferences.VisitorClothes(hex: $0) }),
                                supportsOpacity: false)
                        .labelsHidden().help(text("visitor.settings.clothes"))
                }
                GridRow {
                    Text(text("visitor.settings.view"))
                    if WalkFeatureAvailability.thirdPerson {
                        Picker(text("visitor.settings.view"), selection: $preferences.walkPerspective) {
                            Text(text("visitor.perspective.first")).tag(WalkPerspective.firstPerson)
                            Text(text("visitor.perspective.third")).tag(WalkPerspective.thirdPerson)
                        }
                        .labelsHidden().frame(width: 260, alignment: .leading)
                    } else {
                        Text(text("visitor.perspective.first"))
                    }
                }
            }
            if !WalkFeatureAvailability.thirdPerson {
                Text(text("Derde persoon is geblokkeerd totdat camera en botsingen zijn gecontroleerd. De wandeling blijft eerste persoon."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func colorBinding(get: @escaping () -> String, set: @escaping (String) -> Void) -> Binding<Color> {
        Binding(get: { Color(nsColor: Palette.color(get())) }, set: { color in
            if let hex = VisitorColorHex.hex(from: color) { set(hex) }
        })
    }

    private func visitorSkillRow(_ skill: GameCore.VisitorSkillView) -> some View {
        let isCapped = skill.nextLevelXP == nil
        let nextLevelXP = max(1, skill.nextLevelXP ?? 1)
        let progress = SkillProgressPresentation.fraction(
            currentXP: Double(skill.currentXP),
            nextLevelXP: skill.nextLevelXP
        )
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Text(text(AppLocalization.PresentationKeys.skill(skill.skill)))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 2)
                Text("\(text("visitor.skill.level")) \(skill.level)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            ProgressView(value: progress)
                .controlSize(.small)
            if !isCapped {
                Text("\(skill.currentXP.formatted(.number.precision(.fractionLength(0...2)))) / \(nextLevelXP) XP")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var preview: some View {
        let appearance = preferences.walkInteractionAppearance
        return VStack(spacing: 8) {
            Text(text("visitor.settings.preview")).font(.subheadline.weight(.semibold))
            FacePortrait(skin: Color(nsColor: appearance.skin),
                         hair: Color(nsColor: Palette.color(preferences.visitorHair.hex)),
                         clothes: Color(nsColor: appearance.clothes),
                         longHair: preferences.visitorSex.portraitHasLongHair, width: 170)
            Text("\(preferences.visitorName) · \(preferences.visitorSex.label(preferences.language))")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
        .background(Color(nsColor: Palette.color("#f1f0eb")).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(text("visitor.preview.access")): \(preferences.visitorName), \(preferences.visitorSex.label(preferences.language))")
    }
}

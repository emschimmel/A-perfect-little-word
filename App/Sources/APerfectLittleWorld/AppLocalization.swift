import Foundation

enum AppLocalization {
    static var availableLanguages: [Preferences.Language] {
        Bundle.module.localizations
            .filter { $0 != "Base" }
            .filter { Bundle.module.path(forResource: $0, ofType: "lproj") != nil }
            .map(Preferences.Language.init)
            .sorted { $0.rawValue.localizedStandardCompare($1.rawValue) == .orderedAscending }
    }

    static func string(_ key: String, language: Preferences.Language) -> String {
        let fallback = Bundle.module.localizedString(forKey: key, value: key, table: nil)
        if let localizationPath = Bundle.module.path(
            forResource: language.rawValue, ofType: "lproj"
        ), let localizationBundle = Bundle(path: localizationPath) {
            return localizationBundle.localizedString(forKey: key, value: fallback, table: nil)
        }
        return fallback
    }

    static func pair(_ dutchKey: String, englishFallback: String,
                     language: Preferences.Language) -> String {
        let localized = string(dutchKey, language: language)
        // Dutch keys are the Dutch text: an unchanged value is correct for Dutch.
        if language.isDutch { return localized }
        return localized == dutchKey ? englishFallback : localized
    }

    static func format(_ key: String, language: Preferences.Language, _ arguments: CVarArg...) -> String {
        let format = string(key, language: language)
        return String(
            format: format,
            locale: Locale(identifier: language.rawValue),
            arguments: arguments
        )
    }
}

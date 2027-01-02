import Foundation
import Combine
import GameCore
import Persistence
import Shared

@MainActor
final class Preferences: ObservableObject {
    struct Language: Hashable, Identifiable {
        let rawValue: String
        var id: String { rawValue }

        static var allCases: [Language] { AppLocalization.availableLanguages }

        /// Default language for code paths without an explicit language; derived from bundled locales.
        static var defaultLanguage: Language {
            allCases.first { $0.rawValue == "en" } ?? allCases.first ?? Language("en")
        }

        init(_ rawValue: String) {
            self.rawValue = rawValue
        }

        var displayName: String {
            let value = AppLocalization.string("language.name", language: self)
            return value == "language.name" ? rawValue : value
        }

    }
    enum VisitorSex: String, CaseIterable { case female, male }
    enum VisitorSkin: String, CaseIterable { case light, medium, dark }
    // VisitorHair and VisitorClothes are in WalkVisitorSettings.swift: a named preset or a custom #RRGGBB.
    private let defaults: UserDefaults
    @Published var language: Language { didSet { defaults.set(language.rawValue, forKey: "language") } }
    let audio = GameAudio()
    @Published var soundsEnabled: Bool {
        didSet {
            defaults.set(soundsEnabled, forKey: "soundsEnabled")
            audio.setEnabled(soundsEnabled)
        }
    }
    @Published private(set) var visitorName: String
    @Published var visitorSex: VisitorSex { didSet { persistVisitorProfileChange() } }
    @Published var visitorSkin: VisitorSkin { didSet { persistVisitorProfileChange() } }
    @Published var visitorHair: VisitorHair { didSet { persistVisitorProfileChange() } }
    @Published var visitorClothes: VisitorClothes { didSet { persistVisitorProfileChange() } }
    @Published var walkPerspective: WalkPerspective {
        didSet {
            guard oldValue != walkPerspective else { return }
            defaults.set(walkPerspective.rawValue, forKey: WalkPerspectiveStore.key)
            NotificationCenter.default.post(name: .walkPerspectiveChanged, object: defaults)
        }
    }
    private var perspectiveObserver: NSObjectProtocol?
    private var visitorGameID: String?
    @Published private(set) var favoriteHorseID: ID?
    private var loadingVisitorProfile = false
    var onVisitorProfileChange: ((Persistence.VisitorProfile) -> Bool)?
    @Published private(set) var visitorProfileSaveError: String?
    @Published var localDialogueEnabled: Bool {
        didSet { defaults.set(localDialogueEnabled, forKey: "localDialogueEnabled") }
    }
    @Published var localDialogueRuntime: String {
        didSet { defaults.set(localDialogueRuntime, forKey: "localDialogueRuntime") }
    }
    @Published var localDialogueModel: String {
        didSet { defaults.set(localDialogueModel, forKey: "localDialogueModel") }
    }
    @Published var localDialogueDiagnostic = ""
    /// Generated-name vocabulary comes from the locale file (D-426), not a language check.
    var nameLanguage: NameLanguage {
        let value = AppLocalization.string("names.generation.language", language: language)
        return value == "dutch" ? .dutch : .english
    }
    var visitorProfile: Persistence.VisitorProfile {
        Persistence.VisitorProfile(name: visitorName, sex: visitorSex.rawValue,
                                   skin: visitorSkin.rawValue, hair: visitorHair.rawValue,
                                   clothes: visitorClothes.rawValue)
    }
    @Published private(set) var disabled: Set<String>
    @Published private(set) var overrides: [String: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
        let availableLanguages = Language.allCases
        let savedLanguage = defaults.string(forKey: "language")
            .flatMap { saved in availableLanguages.first { $0.rawValue == saved } }
        let preferredLanguage = preferred.split(separator: "-").first.map(String.init)
            .flatMap { code in availableLanguages.first { $0.rawValue == code } }
        language = savedLanguage ?? preferredLanguage
            ?? availableLanguages.first { $0.rawValue == "en" }
            ?? availableLanguages.first
            ?? Language("en")
        soundsEnabled = defaults.object(forKey: "soundsEnabled") as? Bool ?? true
        let configVisitor = (try? GameConfig.loadBundled())?.global.visitorDefaults
        let defaultSex = VisitorSex(rawValue: configVisitor?.sex ?? "") ?? .female
        let savedVisitorSex = VisitorSex(rawValue: defaults.string(forKey: "visitorSex") ?? "") ?? defaultSex
        let savedVisitorName = defaults.string(forKey: "visitorName") ?? ""
        visitorName = !savedVisitorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && savedVisitorName.count <= 20
            ? savedVisitorName : (configVisitor?.name ?? Self.defaultVisitorName(for: savedVisitorSex))
        visitorSex = savedVisitorSex
        visitorSkin = VisitorSkin(rawValue: defaults.string(forKey: "visitorSkin") ?? "") ?? VisitorSkin(rawValue: configVisitor?.skin ?? "") ?? .light
        visitorHair = VisitorHair(rawValue: defaults.string(forKey: "visitorHair") ?? "") ?? VisitorHair(rawValue: configVisitor?.hair ?? "") ?? .brown
        visitorClothes = VisitorClothes(rawValue: defaults.string(forKey: "visitorClothes") ?? "") ?? VisitorClothes(rawValue: configVisitor?.clothes ?? "") ?? .blue
        walkPerspective = WalkPerspectiveStore.load(defaults)
        localDialogueEnabled = defaults.bool(forKey: "localDialogueEnabled")
        localDialogueRuntime = defaults.string(forKey: "localDialogueRuntime") ?? ""
        localDialogueModel = defaults.string(forKey: "localDialogueModel") ?? ""
        disabled = Set(defaults.stringArray(forKey: "eventDisabled") ?? [])
        overrides = defaults.dictionary(forKey: "eventSeverity") as? [String: String] ?? [:]
        audio.setEnabled(soundsEnabled)
        // Keeps the settings picker in step when the walk controls or V key switch perspective.
        perspectiveObserver = NotificationCenter.default.addObserver(
            forName: .walkPerspectiveChanged, object: defaults, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let stored = WalkPerspectiveStore.load(self.defaults)
                if stored != self.walkPerspective { self.walkPerspective = stored }
            }
        }
    }
    deinit {
        if let perspectiveObserver { NotificationCenter.default.removeObserver(perspectiveObserver) }
    }

    func autoDetectLocalDialogueRuntime() {
        let candidates = [
            "/opt/homebrew/bin/llama-completion",
            "/usr/local/bin/llama-completion",
            "/opt/homebrew/bin/llama-cli",
            "/usr/local/bin/llama-cli"
        ]
        if let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            localDialogueRuntime = found
            localDialogueDiagnostic = "Selection changed; check locally before use."
        }
    }

    func localDialogueProvider() -> WalkAroundDialogueProvider? {
        guard localDialogueEnabled else { return nil }
        if localDialogueRuntime.isEmpty { autoDetectLocalDialogueRuntime() }
        guard !localDialogueRuntime.isEmpty, !localDialogueModel.isEmpty else {
            return nil
        }
        let runtime = localDialogueRuntime
        let model = localDialogueModel
        let adapter = LocalLlamaDialogue(
            configuration: .init(executable: URL(fileURLWithPath: runtime),
                                 model: URL(fileURLWithPath: model)),
            diagnostic: { [weak self] message in
                guard let self, self.localDialogueEnabled,
                      self.localDialogueRuntime == runtime, self.localDialogueModel == model else { return }
                self.localDialogueDiagnostic = message
                // Auto-fallback/disable on memory pressure or unavailable runtime/model.
                if message.contains("memory pressure") || message.contains("not enough memory") || message.contains("at least 8 GiB") {
                    self.localDialogueEnabled = false
                    self.localDialogueDiagnostic = "Local model disabled; using examples."
                }
            })
        return adapter.provider
    }
    var localDialogueStatus: String {
        guard localDialogueEnabled else { return "Local model disabled; using examples." }
        guard !localDialogueRuntime.isEmpty, !localDialogueModel.isEmpty else {
            return "Select both a trusted runtime and a local GGUF; using examples."
        }
        return localDialogueDiagnostic.isEmpty
            ? "Local model selected; compatibility is checked when generating."
            : localDialogueDiagnostic
    }
    /// The status in the app language. The engine-independent adapter reports fixed English
    /// sentences; they are translated here and unknown text is shown unchanged.
    var localizedLocalDialogueStatus: String { localizedDialogueDiagnostic(localDialogueStatus) }

    var simpleLocalDialogueStatus: String {
        if !localDialogueEnabled {
            return language.rawValue == "nl" ? "Uit. De gewone praatjes worden gebruikt." : "Off. The normal chat is used."
        }
        if localDialogueModel.isEmpty {
            return language.rawValue == "nl" ? "Er is nog geen AI-bestand gekozen. Tot dan gebruiken we gewone praatjes." : "No AI file chosen yet. Until then we use normal chat."
        }
        if localDialogueRuntime.isEmpty {
            return language.rawValue == "nl" ? "Er is nog geen AI-programma gevonden. Tot dan gebruiken we gewone praatjes." : "No AI program found yet. Until then we use normal chat."
        }
        if localDialogueDiagnostic.contains("memory pressure") || localDialogueDiagnostic.contains("not enough memory") || localDialogueDiagnostic.contains("at least 8 GiB") {
            return language.rawValue == "nl" ? "Deze computer heeft te weinig geheugen voor AI. We gebruiken gewone praatjes." : "This computer does not have enough memory for AI. We use normal chat."
        }
        if localDialogueDiagnostic.contains("unavailable") || localDialogueDiagnostic.contains("invalid") {
            return language.rawValue == "nl" ? "AI werkt nu niet. We gebruiken gewone praatjes." : "AI is not working now. We use normal chat."
        }
        if localDialogueDiagnostic.contains("generated") || localDialogueDiagnostic.contains("checks passed") || localDialogueDiagnostic.contains("selected") {
            return language.rawValue == "nl" ? "AI staat aan. Als het niet lukt, gebruiken we gewone praatjes." : "AI is on. If it does not work, we use normal chat."
        }
        return language.rawValue == "nl" ? "AI staat aan. Als het niet lukt, gebruiken we gewone praatjes." : "AI is on. If it does not work, we use normal chat."
    }

    func localizedDialogueDiagnostic(_ message: String) -> String {
        let keys = [
            "Local model disabled; using examples.": "chat.status.disabled",
            "Select both a trusted runtime and a local GGUF; using examples.": "chat.status.missingFiles",
            "Local model selected; compatibility is checked when generating.": "chat.status.selected",
            "Selection changed; check locally before use.": "chat.status.selection",
            "Local checks passed. Runtime and model compatibility is checked when generating.": "chat.status.checked",
            "Local dialogue is already running; using examples.": "chat.status.busy",
            "Local model returned invalid dialogue; using examples.": "chat.status.invalid",
            "Local model generated this exchange.": "chat.status.generated"
        ]
        if let key = keys[message] {
            return AppLocalization.string(key, language: language)
        }
        let exact = AppLocalization.string(message, language: language)
        if exact != message || language.rawValue == "en" { return exact }
        for (prefix, suffix, key) in [
            ("Local model unavailable: ", "; using examples.", "chat.error.model"),
            ("Local dialogue unavailable: ", "; using examples.", "chat.error.dialogue")
        ]
        where message.hasPrefix(prefix) && message.hasSuffix(suffix) {
            let detail = String(message.dropFirst(prefix.count).dropLast(suffix.count))
            return AppLocalization.format(key, language: language, detail)
        }
        return message
    }
    func checkLocalDialogueConfiguration() {
        guard !localDialogueRuntime.isEmpty, !localDialogueModel.isEmpty else {
            localDialogueDiagnostic = "Select both a trusted runtime and a local GGUF; using examples."
            return
        }
        let adapter = LocalLlamaDialogue(
            configuration: .init(executable: URL(fileURLWithPath: localDialogueRuntime),
                                 model: URL(fileURLWithPath: localDialogueModel)),
            diagnostic: { _ in })
        localDialogueDiagnostic = adapter.configurationDiagnostic()
    }
    func setVisitorName(_ name: String) -> Bool {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name.count <= 20 else { return false }
        visitorName = name
        persistVisitorProfileChange()
        return true
    }

    /// Applies the canonical profile loaded from this game's SQLite store.
    /// Loading must not write it back through the change callback.
    func applyVisitorProfile(_ profile: Persistence.VisitorProfile, gameID: String) {
        loadingVisitorProfile = true
        visitorGameID = gameID
        loadFavoriteHorse(forGameID: gameID)
        visitorName = profile.name
        visitorSex = VisitorSex(rawValue: profile.sex) ?? .female
        visitorSkin = VisitorSkin(rawValue: profile.skin) ?? .light
        visitorHair = VisitorHair(rawValue: profile.hair) ?? .brown
        visitorClothes = VisitorClothes(rawValue: profile.clothes) ?? .blue
        loadingVisitorProfile = false
        visitorProfileSaveError = nil
        mirrorVisitorLookForWalkMode()
    }

    /// WalkMode reads the figure's hair and sex from UserDefaults. Keep those two keys
    /// current in every persistence mode; they are not the saved profile and do not
    /// take part in the legacy name-based import.
    private func mirrorVisitorLookForWalkMode() {
        defaults.set(visitorSex.rawValue, forKey: "visitorSex")
        defaults.set(visitorHair.rawValue, forKey: "visitorHair")
    }

    /// Reads, but does not remove or rewrite, a profile left by the former
    /// UserDefaults implementation. SQLite remains authoritative after the
    /// caller completes and marks this one-time import.
    func legacyVisitorProfile(forGameID id: String) -> Persistence.VisitorProfile? {
        let nameKey = visitorKey("name", gameID: id)
        if defaults.object(forKey: nameKey) != nil {
            return Persistence.VisitorProfile(
                name: defaults.string(forKey: nameKey) ?? Persistence.VisitorProfile.defaults.name,
                sex: defaults.string(forKey: visitorKey("sex", gameID: id)) ?? Persistence.VisitorProfile.defaults.sex,
                skin: defaults.string(forKey: visitorKey("skin", gameID: id)) ?? Persistence.VisitorProfile.defaults.skin,
                hair: defaults.string(forKey: visitorKey("hair", gameID: id)) ?? Persistence.VisitorProfile.defaults.hair,
                clothes: defaults.string(forKey: visitorKey("clothes", gameID: id)) ?? Persistence.VisitorProfile.defaults.clothes)
        }
        guard !defaults.bool(forKey: "visitorProfilesMigrated"),
              defaults.object(forKey: "visitorName") != nil else { return nil }
        return Persistence.VisitorProfile(
            name: defaults.string(forKey: "visitorName") ?? Persistence.VisitorProfile.defaults.name,
            sex: defaults.string(forKey: "visitorSex") ?? Persistence.VisitorProfile.defaults.sex,
            skin: defaults.string(forKey: "visitorSkin") ?? Persistence.VisitorProfile.defaults.skin,
            hair: defaults.string(forKey: "visitorHair") ?? Persistence.VisitorProfile.defaults.hair,
            clothes: defaults.string(forKey: "visitorClothes") ?? Persistence.VisitorProfile.defaults.clothes)
    }

    func visitorProfileMigrationComplete(forGameID id: String) -> Bool {
        defaults.bool(forKey: "visitorProfilePersistenceMigrated.\(id)")
    }

    func markVisitorProfileMigrationComplete(forGameID id: String) {
        defaults.set(true, forKey: "visitorProfilePersistenceMigrated.\(id)")
    }

    func visitorProfileSaveDidSucceed() {
        visitorProfileSaveError = nil
    }

    func selectVisitorGame(_ id: String, isNewGame: Bool = false) {
        visitorGameID = id
        if isNewGame { defaults.removeObject(forKey: favoriteHorseKey(id)) }
        loadFavoriteHorse(forGameID: id)
        let nameKey = visitorKey("name", gameID: id)
        if isNewGame {
            setVisitorDefaults()
        } else if defaults.object(forKey: nameKey) != nil {
            loadingVisitorProfile = true
            let storedName = defaults.string(forKey: nameKey) ?? ""
            let storedSex = VisitorSex(rawValue: defaults.string(forKey: visitorKey("sex", gameID: id)) ?? "") ?? .female
            visitorName = validVisitorName(storedName) ? storedName : Self.defaultVisitorName(for: storedSex)
            visitorSex = storedSex
            let configVisitor = (try? GameConfig.loadBundled())?.global.visitorDefaults
            visitorSkin = VisitorSkin(rawValue: defaults.string(forKey: visitorKey("skin", gameID: id)) ?? "") ?? VisitorSkin(rawValue: configVisitor?.skin ?? "") ?? .light
            visitorHair = VisitorHair(rawValue: defaults.string(forKey: visitorKey("hair", gameID: id)) ?? "") ?? .brown
            visitorClothes = VisitorClothes(rawValue: defaults.string(forKey: visitorKey("clothes", gameID: id)) ?? "") ?? .blue
            loadingVisitorProfile = false
        } else if !defaults.bool(forKey: "visitorProfilesMigrated") {
            persistVisitorProfileChange()
        } else {
            setVisitorDefaults()
        }
        persistVisitorProfileChange()
        defaults.set(true, forKey: "visitorProfilesMigrated")
    }

    private func visitorKey(_ field: String, gameID: String) -> String {
        "visitorProfile.\(gameID).\(field)"
    }

    private func favoriteHorseKey(_ gameID: String) -> String {
        "favoriteHorse.\(gameID)"
    }

    private func loadFavoriteHorse(forGameID gameID: String) {
        favoriteHorseID = (defaults.object(forKey: favoriteHorseKey(gameID)) as? NSNumber)?.int64Value
    }

    func toggleFavoriteHorse(_ id: ID) {
        guard let visitorGameID else { return }
        favoriteHorseID = favoriteHorseID == id ? nil : id
        if let favoriteHorseID {
            defaults.set(NSNumber(value: favoriteHorseID), forKey: favoriteHorseKey(visitorGameID))
        } else {
            defaults.removeObject(forKey: favoriteHorseKey(visitorGameID))
        }
    }

    func removeFavoriteHorse(forGameID gameID: String) {
        defaults.removeObject(forKey: favoriteHorseKey(gameID))
        if visitorGameID == gameID {
            visitorGameID = nil
            favoriteHorseID = nil
        }
    }

    private func validVisitorName(_ name: String) -> Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 20
    }

    private func persistVisitorProfileChange() {
        guard !loadingVisitorProfile else { return }
        mirrorVisitorLookForWalkMode()
        if let onVisitorProfileChange {
            let saved = onVisitorProfileChange(visitorProfile)
            visitorProfileSaveError = saved ? nil :
                (AppLocalization.string("Bezoekersprofiel opslaan mislukt.", language: language))
            return
        }
        writeLegacyVisitorProfile()
        visitorProfileSaveError = nil
    }

    private func writeLegacyVisitorProfile() {
        if let visitorGameID {
            defaults.set(visitorName, forKey: visitorKey("name", gameID: visitorGameID))
            defaults.set(visitorSex.rawValue, forKey: visitorKey("sex", gameID: visitorGameID))
            defaults.set(visitorSkin.rawValue, forKey: visitorKey("skin", gameID: visitorGameID))
            defaults.set(visitorHair.rawValue, forKey: visitorKey("hair", gameID: visitorGameID))
            defaults.set(visitorClothes.rawValue, forKey: visitorKey("clothes", gameID: visitorGameID))
        }
        defaults.set(visitorName, forKey: "visitorName")
        defaults.set(visitorSex.rawValue, forKey: "visitorSex")
        defaults.set(visitorSkin.rawValue, forKey: "visitorSkin")
        defaults.set(visitorHair.rawValue, forKey: "visitorHair")
        defaults.set(visitorClothes.rawValue, forKey: "visitorClothes")
    }

    private func setVisitorDefaults() {
        loadingVisitorProfile = true
        visitorName = Self.defaultVisitorName(for: .female)
        visitorSex = .female
        visitorSkin = .medium
        visitorHair = .brown
        visitorClothes = .blue
        loadingVisitorProfile = false
    }
    func subscribed(_ kind: EventKind) -> Bool { !disabled.contains(kind.rawValue) }
    func setSubscribed(_ value: Bool, for kind: EventKind) {
        if value { disabled.remove(kind.rawValue) } else { disabled.insert(kind.rawValue) }
        defaults.set(Array(disabled), forKey: "eventDisabled")
    }
    func severity(_ event: GameEventView) -> EventSeverity {
        overrides[event.kind.rawValue].flatMap(EventSeverity.init(rawValue:)) ?? defaultSeverity(event.kind)
    }
    func defaultSeverity(_ kind: EventKind) -> EventSeverity {
        switch kind {
        case .gameOver, .villagerDeath: return .critical
        case .queenIntervention, .starvationWarning, .childAtRisk, .buildingCollapse, .homelessness: return .high
        case .birth, .pregnancyStarted, .adulthood, .adoption, .move,
             .starvationRecovery, .skillLevelUp, .buildingCompleted, .buildingUpgradeCompleted,
             .constructionAbandoned, .marketOpened, .feastStarted,
             .immigrationArrival, .busInstructionFailed, .busJourneyFailed,
             .gatheringChest, .mouseFoodLoss, .slippedOnIce: return .normal
        default: return .low
        }
    }
    func setSeverity(_ severity: EventSeverity?, for kind: EventKind) {
        overrides[kind.rawValue] = severity?.rawValue
        defaults.set(overrides, forKey: "eventSeverity")
    }
    func resetGameSettings(resetVisitorProfile: Bool = true) {
        disabled = []; overrides = [:]
        defaults.removeObject(forKey: "eventDisabled"); defaults.removeObject(forKey: "eventSeverity")
        if resetVisitorProfile { setVisitorDefaults() }
        walkPerspective = .firstPerson
        localDialogueEnabled = false
        localDialogueRuntime = ""
        localDialogueModel = ""
        localDialogueDiagnostic = ""
        for key in [WalkPerspectiveStore.key, "localDialogueEnabled", "localDialogueRuntime", "localDialogueModel"] {
            defaults.removeObject(forKey: key)
        }
        if resetVisitorProfile { persistVisitorProfileChange() }
    }
    func text(_ key: String) -> String {
        let localized = AppLocalization.string(key, language: language)
        // Dutch phrases are their own keys; only identifier-like keys are humanised.
        if localized == key, key.contains(where: \.isWhitespace) { return key }
        return localized == key ? humanize(key) : localized
    }

}

private func humanize(_ value: String) -> String {
    value.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression).capitalized
}

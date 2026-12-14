import Foundation
import Combine
import GameCore
import Persistence

@MainActor
final class Preferences: ObservableObject {
    enum Language: String, CaseIterable { case nl, en }
    enum VisitorSex: String, CaseIterable { case female, male }
    enum VisitorSkin: String, CaseIterable { case light, medium, dark }
    enum VisitorHair: String, CaseIterable { case blond, brown, black, red, grey }
    enum VisitorClothes: String, CaseIterable { case blue, green, red, purple, brown }
    private let defaults: UserDefaults
    @Published var language: Language { didSet { defaults.set(language.rawValue, forKey: "language") } }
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
    var nameLanguage: NameLanguage { language == .nl ? .dutch : .english }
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
        language = Language(rawValue: defaults.string(forKey: "language") ?? "") ?? (preferred.hasPrefix("nl") ? .nl : .en)
        let savedVisitorName = defaults.string(forKey: "visitorName") ?? ""
        visitorName = !savedVisitorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && savedVisitorName.count <= 20
            ? savedVisitorName : "Alex"
        visitorSex = VisitorSex(rawValue: defaults.string(forKey: "visitorSex") ?? "") ?? .female
        visitorSkin = VisitorSkin(rawValue: defaults.string(forKey: "visitorSkin") ?? "") ?? .medium
        visitorHair = VisitorHair(rawValue: defaults.string(forKey: "visitorHair") ?? "") ?? .brown
        visitorClothes = VisitorClothes(rawValue: defaults.string(forKey: "visitorClothes") ?? "") ?? .blue
        walkPerspective = WalkPerspectiveStore.load(defaults)
        localDialogueEnabled = defaults.bool(forKey: "localDialogueEnabled")
        localDialogueRuntime = defaults.string(forKey: "localDialogueRuntime") ?? ""
        localDialogueModel = defaults.string(forKey: "localDialogueModel") ?? ""
        disabled = Set(defaults.stringArray(forKey: "eventDisabled") ?? [])
        overrides = defaults.dictionary(forKey: "eventSeverity") as? [String: String] ?? [:]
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

    func localDialogueProvider() -> WalkAroundDialogueProvider? {
        guard localDialogueEnabled else { return nil }
        guard !localDialogueRuntime.isEmpty, !localDialogueModel.isEmpty else {
            return nil
        }
        let adapter = LocalLlamaDialogue(
            configuration: .init(executable: URL(fileURLWithPath: localDialogueRuntime),
                                 model: URL(fileURLWithPath: localDialogueModel)),
            diagnostic: { [weak self] message in self?.localDialogueDiagnostic = message })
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
        visitorName = profile.name
        visitorSex = VisitorSex(rawValue: profile.sex) ?? .female
        visitorSkin = VisitorSkin(rawValue: profile.skin) ?? .medium
        visitorHair = VisitorHair(rawValue: profile.hair) ?? .brown
        visitorClothes = VisitorClothes(rawValue: profile.clothes) ?? .blue
        loadingVisitorProfile = false
        visitorProfileSaveError = nil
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
        let nameKey = visitorKey("name", gameID: id)
        if isNewGame {
            setVisitorDefaults()
        } else if defaults.object(forKey: nameKey) != nil {
            loadingVisitorProfile = true
            let storedName = defaults.string(forKey: nameKey) ?? ""
            visitorName = validVisitorName(storedName) ? storedName : "Alex"
            visitorSex = VisitorSex(rawValue: defaults.string(forKey: visitorKey("sex", gameID: id)) ?? "") ?? .female
            visitorSkin = VisitorSkin(rawValue: defaults.string(forKey: visitorKey("skin", gameID: id)) ?? "") ?? .medium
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

    private func validVisitorName(_ name: String) -> Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 20
    }

    private func persistVisitorProfileChange() {
        guard !loadingVisitorProfile else { return }
        if let onVisitorProfileChange {
            let saved = onVisitorProfileChange(visitorProfile)
            visitorProfileSaveError = saved ? nil :
                (language == .nl ? "Bezoekersprofiel opslaan mislukt." : "Saving the visitor profile failed.")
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
        visitorName = "Alex"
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
        case .birth, .adulthood, .adoption, .move, .starvationRecovery, .skillLevelUp,
             .buildingCompleted, .buildingUpgradeCompleted, .constructionAbandoned, .marketOpened,
             .immigrationArrival,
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
        let values = translations[key]
        return language == .nl ? (values?.0 ?? key) : (values?.1 ?? humanize(key))
    }
}

private func humanize(_ value: String) -> String {
    value.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression).capitalized
}

private let translations: [String: (String, String)] = [
    "Kaart": ("Kaart", "Map"), "Werkers": ("Werkers", "Workers"), "Huizen": ("Huizen", "Houses"), "Gebouwen": ("Gebouwen", "Buildings"), "Boerderijen": ("Boerderijen", "Farms"), "Kippenhokken": ("Kippenhokken", "Chicken coops"), "Grondstoffen": ("Grondstoffen", "Resources"), "Gebeurtenissen": ("Gebeurtenissen", "Events"),
    "Dag": ("Dag", "Day"), "Tijd": ("Tijd", "Time"), "Ernst": ("Ernst", "Severity"), "Gebeurtenis": ("Gebeurtenis", "Event"), "Details": ("Details", "Details"), "Alle": ("Alle", "All"), "Naam": ("Naam", "Name"), "Geslacht": ("Geslacht", "Sex"), "Leeftijd": ("Leeftijd", "Age"), "Soort": ("Soort", "Kind"), "Activiteit": ("Activiteit", "Activity"), "Vaardigheden": ("Vaardigheden", "Skills"), "Woont in": ("Woont in", "Lives in"), "Werkt in": ("Werkt in", "Works in"),
    "Plek": ("Plek", "Capacity"), "Voorraad": ("Voorraad", "Stock"), "Budget": ("Budget", "Budget"), "Bewoners": ("Bewoners", "Residents"), "Katten": ("Katten", "Cats"), "Type": ("Type", "Type"), "Level": ("Level", "Level"), "Duur": ("Duur", "Duration"), "Status": ("Status", "Status"), "Grondstof": ("Grondstof", "Resource"), "Totale voorraad": ("Totale voorraad", "Total stock"), "Kasteel": ("Kasteel", "Castle"), "Uitgegeven": ("Uitgegeven", "Spent"), "Verdiend": ("Verdiend", "Earned"), "Eten koningin": ("Eten koningin", "Queen's food"), "munten": ("munten", "coins"),
    "Opbrengst vandaag": ("Opbrengst vandaag", "Today's yield"), "Productie vandaag": ("Productie vandaag", "Produced today"),
    "Instellingen": ("Instellingen", "Settings"), "Beeldstijl": ("Beeldstijl", "Visual style"), "Taal": ("Taal", "Language"), "Strengheid": ("Strengheid van de koningin", "Queen strictness"), "Gereed": ("Gereed", "Done"), "Verder": ("Verder", "Resume"), "Pauze": ("Pauze", "Pause"), "Snelheid": ("Snelheid", "Speed"), "Weergave": ("Weergave", "View"), "Stop": ("Stop", "Stop"), "Volgt": ("Volgt", "Following"), "voorbeelddata": ("voorbeelddata", "mock data"), "simulatie": ("simulatie", "simulation"), "Spel afgelopen": ("Spel afgelopen", "Game over"),
    "Immigration": ("Immigratie", "Immigration"),
    "Immigration brings a family every 30–45 in-game days.": ("Immigratie brengt elke 30–45 speldagen een gezin.", "Immigration brings a family every 30–45 in-game days."),
    "immigrationArrival": ("Immigranten aangekomen", "Immigrant family arrived"),
    "residents": ("Bewoners", "Residents"),
    "Algemene instellingen": ("Algemene instellingen", "General settings"), "Spelinstellingen": ("Spelinstellingen", "Game settings"), "Speler": ("Speler", "Player"), "Meldingsinstellingen": ("Meldingsinstellingen", "Notification settings"),
    "Nieuw spel": ("Nieuw spel", "New game"), "Nieuw spel…": ("Nieuw spel…", "New game…"), "Nieuw spel beginnen?": ("Nieuw spel beginnen?", "Start a new game?"), "Annuleer": ("Annuleer", "Cancel"), "Het huidige spel wordt bewaard als een apart spel.": ("Het huidige spel wordt bewaard als een apart spel.", "The current game will be saved separately."),
    "Sluit": ("Sluit", "Close"), "Naam (maximaal 20 tekens)": ("Naam (maximaal 20 tekens)", "Name (maximum 20 characters)"), "Bewaar naam": ("Bewaar naam", "Save name"), "Muurkleur": ("Muurkleur", "Wall colour"), "Dakkleur": ("Dakkleur", "Roof colour"), "Thuis": ("Thuis", "Home"), "Werkplek": ("Werkplek", "Workplace"), "Volg op kaart": ("Volg op kaart", "Follow on map"),
    "Dit object is niet meer beschikbaar.": ("Dit object is niet meer beschikbaar.", "This object is no longer available."), "Aanpassen is niet beschikbaar voor voorbeelddata.": ("Aanpassen is niet beschikbaar voor voorbeelddata.", "Editing is unavailable for mock data."), "— = niet beschikbaar in de huidige snapshot.": ("— = niet beschikbaar in de huidige snapshot.", "— = unavailable in the current snapshot."),
    "Minimum ernst": ("Minimum ernst", "Minimum severity"), "Event type": ("Gebeurtenistype", "Event type"), "Notifications": ("Meldingen", "Notifications"), "Default": ("Standaard", "Default"), "No events": ("Geen gebeurtenissen", "No events"),
    "low": ("Laag", "Low"), "normal": ("Normaal", "Normal"), "high": ("Hoog", "High"), "critical": ("Kritiek", "Critical"), "friendly": ("Vriendelijk", "Friendly"), "lessEasy": ("Minder makkelijk", "Less easy"), "medium": ("Gemiddeld", "Medium"), "moreStrict": ("Strenger", "More strict"), "strict": ("Streng", "Strict"), "veryStrict": ("Heel streng", "Very strict"), "extremelyStrict": ("Extreem streng", "Extremely strict"),
    "summer": ("Zomer", "Summer"), "autumn": ("Herfst", "Autumn"), "winter": ("Winter", "Winter"), "spring": ("Lente", "Spring"),
    "sunny": ("Zonnig", "Sunny"), "rain": ("Regen", "Rain"), "storm": ("Storm", "Storm"), "snow": ("Sneeuw", "Snow"), "heatwave": ("Hittegolf", "Heatwave"),
    "male": ("Man", "Male"), "female": ("Vrouw", "Female"), "adult": ("Volwassene", "Adult"), "child": ("Kind", "Child"),
    "gameOver": ("Spel afgelopen", "Game over"), "villagerDeath": ("Overlijden", "Villager death"), "queenIntervention": ("Ingrijpen koningin", "Queen intervention"), "starvationWarning": ("Hongerwaarschuwing", "Starvation warning"), "childAtRisk": ("Kind in gevaar", "Child at risk"), "buildingCollapse": ("Instorting gebouw", "Building collapse"), "homelessness": ("Dakloosheid", "Homelessness"), "birth": ("Geboorte", "Birth"), "adulthood": ("Volwassen geworden", "Adulthood"), "adoption": ("Adoptie", "Adoption"), "move": ("Verhuizing", "Move"), "starvationRecovery": ("Herstel van honger", "Starvation recovery"), "skillLevelUp": ("Vaardigheid verbeterd", "Skill level up"), "buildingCompleted": ("Gebouw voltooid", "Building completed"), "buildingUpgradeCompleted": ("Verbetering voltooid", "Upgrade completed"), "constructionAbandoned": ("Bouw afgebroken", "Construction abandoned"), "marketOpened": ("Markt geopend", "Market opened"), "gatheringChest": ("Schat gevonden", "Chest found"), "mouseFoodLoss": ("Muis eet voedsel", "Mouse food loss"), "catCatchesMouse": ("Kat vangt muis", "Cat catches mouse"), "mouseAppearsOrDies": ("Muis verschenen of gestorven", "Mouse appeared or died"), "buildingWorkStarted": ("Bouw begonnen", "Building work started"), "marketTrade": ("Markthandel", "Market trade"), "jobOrStudyAssignment": ("Werk of studie toegewezen", "Work or study assigned"), "catAssignedOrRehomed": ("Kat toegewezen of verhuisd", "Cat assigned or rehomed"), "coopLifecycle": ("Kippenhok", "Coop lifecycle"), "slippedOnIce": ("Uitgegleden", "Slipped on ice"),
    "De naam mag niet leeg zijn.": ("De naam mag niet leeg zijn.", "The name cannot be empty."), "De naam mag maximaal 20 tekens bevatten.": ("De naam mag maximaal 20 tekens bevatten.", "The name cannot exceed 20 characters."), "Aanpassen is niet beschikbaar.": ("Aanpassen is niet beschikbaar.", "Editing is unavailable."), "De wijziging is niet geaccepteerd.": ("De wijziging is niet geaccepteerd.", "The change was rejected."),
    "Troonzaal": ("Troonzaal", "Throne room"), "Keuken": ("Keuken", "Kitchen"), "Eetzaal": ("Eetzaal", "Dining hall"), "Balkon": ("Balkon", "Balcony"), "Kerker": ("Kerker", "Dungeon"), "Schatkamer": ("Schatkamer", "Treasury"), "Slaapkamer": ("Slaapkamer", "Bedroom"), "Personeelsruimte": ("Personeelsruimte", "Staff quarters"), "Trap": ("Trap", "Stairs"), "Deur": ("Deur", "Door"), "Klik op een deur of trap, of kies hieronder:": ("Klik op een deur of trap, of kies hieronder:", "Click a door or stairs, or choose below:"),
    "Schatkisten": ("Schatkisten", "Treasure chests"), "Totale inkomsten": ("Totale inkomsten", "Total earnings"),
    "Realistisch": ("Realistisch", "Realistic"), "Deze kleur kan niet worden gebruikt.": ("Deze kleur kan niet worden gebruikt.", "This colour cannot be used."), "Dit gebouw is niet meer beschikbaar.": ("Dit gebouw is niet meer beschikbaar.", "This building is no longer available."),
    "gatheringWood": ("Hout verzamelen", "Gathering wood"), "gatheringIron": ("IJzer verzamelen", "Gathering iron"), "gatheringStone": ("Steen verzamelen", "Gathering stone"), "craftingWood": ("Hout bewerken", "Crafting wood"), "craftingIron": ("IJzer bewerken", "Crafting iron"), "craftingStone": ("Steen bewerken", "Crafting stone"), "building": ("Bouwen", "Building"), "upgrading": ("Verbeteren", "Upgrading"), "studying": ("Studeren", "Studying"), "teaching": ("Lesgeven", "Teaching"), "playing": ("Spelen", "Playing"), "trading": ("Handelen", "Trading"), "hunting": ("Jagen", "Hunting"), "farming": ("Boeren", "Farming"), "collectingEggs": ("Eieren verzamelen", "Collecting eggs"), "buyingFood": ("Voedsel kopen", "Buying food"), "sleeping": ("Slapen", "Sleeping"), "idle": ("Rust", "Idle"), "dead": ("Overleden", "Dead"), "active": ("Actief", "Active"), "underConstruction": ("In aanbouw", "Under construction"),
    "wood": ("Hout", "Wood"), "iron": ("IJzer", "Iron"), "stone": ("Steen", "Stone"), "food": ("Voedsel", "Food"), "luxury": ("Luxe", "Luxury"), "woodWorking": ("Houtbewerking", "Woodworking"), "ironWorking": ("IJzerbewerking", "Ironworking"), "stoneWorking": ("Steenbewerking", "Stoneworking"), "buildingEfficiency": ("Bouwen", "Building"), "woodGathering": ("Hout verzamelen", "Wood gathering"), "ironGathering": ("IJzer verzamelen", "Iron gathering"), "stoneGathering": ("Steen verzamelen", "Stone gathering"),
    "main": ("Kasteel", "Castle"), "school": ("School", "School"), "forge": ("Smidse", "Forge"), "stoneMasonry": ("Steenhouwerij", "Stone masonry"), "woodWorker": ("Houtbewerker", "Woodworker"), "farmPlants": ("Akker", "Plant farm"), "farmAnimals": ("Veeboerderij", "Animal farm"), "chickenCoop": ("Kippenhok", "Chicken coop"), "woodGathererOffice": ("Houtkantoor", "Wood gathering office"), "ironGathererOffice": ("IJzerkantoor", "Iron gathering office"), "stoneGathererOffice": ("Steenkantoor", "Stone gathering office"), "huntingOffice": ("Jachtkantoor", "Hunting office"), "market": ("Markt", "Market"), "starvation": ("Honger", "Starvation"), "parentless": ("Ouderloos", "Parentless"), "queen intervention": ("Ingrijpen koningin", "Queen intervention"),
    "Hofnar": ("Hofnar", "Jester"), "At home": ("Thuis", "At home"), "At market": ("Op de markt", "At market"), "Visiting": ("Op bezoek", "Visiting"), "Travelling": ("Onderweg", "Travelling"), "Sleeping": ("Slaapt", "Sleeping"), "Eating": ("Eet", "Eating"), "Sitting on the throne": ("Zit op de troon", "Sitting on the throne"), "seller": ("Verkoper", "Seller"), "buyer": ("Koper", "Buyer"), "item": ("Product", "Item"), "quantity": ("Aantal", "Quantity"), "price": ("Prijs", "Price"), "workplace": ("Werkplek", "Workplace"), "activity": ("Activiteit", "Activity"), "queen": ("Koningin", "Queen"),
    "Population": ("Inwoners", "Population"),
    "Continue": ("Verder spelen", "Continue"), "View village": ("Bekijk dorp", "View village"),
    "No saved games": ("Geen opgeslagen spellen", "No saved games"),
    "Active game": ("Actief spel", "Active game"), "In progress": ("Bezig", "In progress"),
    "Severity filter": ("Ernstfilter", "Severity filter"),
    "More events may match": ("Laad meer gebeurtenissen om verder te zoeken.", "Load more events to search further."),
    "house": ("Huis", "House"), "animal": ("Dier", "Animal"), "cat": ("Kat", "Cat"), "mouse": ("Muis", "Mouse"),
    "egg": ("Ei", "Egg"), "mother": ("Moeder", "Mother"), "recipient": ("Ontvanger", "Recipient"),
    "action": ("Actie", "Action"), "from": ("Van", "From"), "to": ("Naar", "To"), "fee": ("Kosten", "Fee"),
    "buildingType": ("Gebouwtype", "Building type"),
    "targetLevel": ("Doelniveau", "Target level"), "temperature": ("Temperatuur", "Temperature"),
    "delayMinutes": ("Vertraging in minuten", "Delay in minutes"), "locationX": ("Locatie X", "Location X"),
    "locationY": ("Locatie Y", "Location Y"), "x": ("X", "X"), "y": ("Y", "Y"),
    "no adult": ("Geen volwassene", "No adult"),
    "appeared": ("Verschenen", "Appeared"), "starved": ("Van honger gestorven", "Starved"),
    "hatched": ("Uitgekomen", "Hatched"), "incubated": ("Uitgebroed", "Incubated"),
    "added": ("Toegevoegd", "Added"), "removed": ("Verwijderd", "Removed"),
    "laid": ("Gelegd", "Laid"), "collected": ("Opgehaald", "Collected"),
    "forcedBirth": ("Geboorte afgedwongen", "Forced birth"), "protectFamilyTransfer": ("Gezin overgeplaatst", "Family transferred"),
    "relocation": ("Verhuizing", "Relocation"), "death": ("Overlijden", "Death"), "study": ("Studie", "Study"),
    "shovel": ("Schep", "Shovel"), "pencil": ("Potlood", "Pencil"), "pickaxe": ("Pikhouweel", "Pickaxe"), "gun": ("Geweer", "Gun"),
    "fence": ("Hek", "Fence"), "grindingStone": ("Maalsteen", "Grinding stone"),
    "plant": ("Planten verzamelen", "Gathering plants"), "farm": ("Boeren", "Farming"),
    "craftWood": ("Hout bewerken", "Crafting wood"), "craftIron": ("IJzer bewerken", "Crafting iron"),
    "craftStone": ("Steen bewerken", "Crafting stone"), "teacher": ("Leraar", "Teacher"),
    "student": ("Leerling", "Student"), "builder": ("Bouwer", "Builder"), "errand": ("Boodschap", "Errand"),
    "Saved games": ("Opgeslagen spellen", "Saved games"), "Load more": ("Meer laden", "Load more"), "Open": ("Open", "Open"), "Delete": ("Verwijder", "Delete"), "Recover": ("Herstel kopie", "Recover copy"), "Delete game?": ("Spel verwijderen?", "Delete game?"), "Recover game?": ("Spel herstellen?", "Recover game?"), "Recovery makes a new game from the latest valid backup; the original is preserved.": ("Herstel maakt een nieuw spel uit de nieuwste geldige backup; het origineel blijft behouden.", "Recovery makes a new game from the latest valid backup; the original is preserved."), "Created": ("Gemaakt", "Created"), "Last played": ("Laatst gespeeld", "Last played"),
    "General risk": ("Algemeen risiconiveau", "General risk level"), "Household risk": ("Risico huishouden", "Household risk"), "Effective risk": ("Effectief risico", "Effective risk"), "Risk weights depend on queen strictness.": ("De weging hangt af van de strengheid van de koningin.", "The weights depend on the queen's strictness."),
    "Speeltuin": ("Speeltuin", "Playground"), "Tuin": ("Tuin", "Garden"), "Kamer onbekend": ("Kamer onbekend", "Room unknown"), "Niet binnen": ("Niet binnen", "Away"),
    "Leeshoek": ("Stille leeshoek", "Quiet reading corner"),
    "Personen binnen worden op de begane grond getoond.": ("Personen binnen worden op de begane grond getoond.", "People inside are shown on the ground floor."),
    "Bekijk interieur": ("Bekijk interieur", "View interior"),
    "Begane grond": ("Begane grond", "Ground floor"), "Verdieping": ("Verdieping", "Floor"),
    "Binnen": ("Binnen", "Inside"), "Niemand binnen": ("Niemand binnen", "No one inside"),
    "Kamers en posities zijn illustratief; exacte kamerindeling is niet beschikbaar.": ("Kamers en posities zijn illustratief; exacte kamerindeling is niet beschikbaar.", "Rooms and positions are illustrative; exact room locations are unavailable."),
    "subject": ("Persoon", "Person"), "cause": ("Oorzaak", "Cause"), "skill": ("Vaardigheid", "Skill"), "level": ("Niveau", "Level"), "amount": ("Aantal", "Amount"), "missedMeals": ("Gemiste maaltijden", "Missed meals")
]

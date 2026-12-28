import Foundation

/// Language-neutral event data supplied by the engine adapter; no GameCore types cross this API.
public struct StoredEvent: Equatable {
    public var id: Int64
    public var day: Int
    public var minuteOfDay: Int
    public var type: String
    public var severity: String
    public var text: String
    public var subjectIDs: [Int64]
    /// Encoded structured facts. The persistence layer stores these bytes without localization.
    public var facts: Data
    public var createdAt: Date

    public init(id: Int64 = 0, day: Int, minuteOfDay: Int, type: String, severity: String,
                text: String = "", subjectIDs: [Int64] = [], facts: Data = Data("[]".utf8),
                createdAt: Date = Date()) {
        self.id = id
        self.day = day
        self.minuteOfDay = minuteOfDay
        self.type = type
        self.severity = severity
        self.text = text
        self.subjectIDs = subjectIDs
        self.facts = facts
        self.createdAt = createdAt
    }
}

public struct EventCursor: Equatable {
    public let day: Int
    public let minuteOfDay: Int
    public let id: Int64
    public init(day: Int, minuteOfDay: Int, id: Int64) {
        self.day = day
        self.minuteOfDay = minuteOfDay
        self.id = id
    }
}

public struct EventQuery: Equatable {
    public var type: String?
    public var severity: String?
    public var subjectID: Int64?
    public var pageSize: Int
    public var cursor: EventCursor?
    public init(type: String? = nil, severity: String? = nil, subjectID: Int64? = nil,
                pageSize: Int = 50, cursor: EventCursor? = nil) {
        self.type = type
        self.severity = severity
        self.subjectID = subjectID
        self.pageSize = pageSize
        self.cursor = cursor
    }
}

public struct EventPage: Equatable {
    public let events: [StoredEvent]
    public let nextCursor: EventCursor?
    public init(events: [StoredEvent], nextCursor: EventCursor?) {
        self.events = events
        self.nextCursor = nextCursor
    }
}

/// Lightweight index fields supplied by App on every completed/exact save.
public struct GameSummaryData: Equatable {
    public var villageName: String
    public var population: Int
    public var season: String
    public var isGameOver: Bool
    public var difficulty: String
    public init(villageName: String, population: Int, season: String, isGameOver: Bool = false, difficulty: String = "moeilijk") {
        self.villageName = villageName
        self.population = population
        self.season = season
        self.isGameOver = isGameOver
        self.difficulty = difficulty
    }
}

public struct GameSummary: Equatable {
    public let id: String
    /// Existing name property retained for source compatibility; this is the village name.
    public let name: String
    public var villageName: String { name }
    public let createdAt: Date
    public let lastPlayedAt: Date
    public let day: Int
    public let population: Int
    public let season: String
    public let isGameOver: Bool
    public let difficulty: String
    public init(id: String, name: String, createdAt: Date, lastPlayedAt: Date, day: Int,
                population: Int = 0, season: String = "", isGameOver: Bool = false, difficulty: String = "moeilijk") {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.lastPlayedAt = lastPlayedAt
        self.day = day
        self.population = population
        self.season = season
        self.isGameOver = isGameOver
        self.difficulty = difficulty
    }
}

/// Walk-around visitor identity and appearance are settings of a saved game,
/// not machine-local preferences. Values remain strings so Persistence does
/// not depend on App or GameCore enums.
public struct VisitorProfile: Equatable {
    public var name: String
    public var sex: String
    public var skin: String
    public var hair: String
    public var clothes: String

    public init(name: String, sex: String, skin: String, hair: String, clothes: String) {
        self.name = name
        self.sex = sex
        self.skin = skin
        self.hair = hair
        self.clothes = clothes
    }

    /// Matches the visitor defaults used when a new game is created.
    public static let defaults = VisitorProfile(
        name: "Alex", sex: "female", skin: "light", hair: "brown", clothes: "blue"
    )
}

public struct RecoveryResult: Equatable {
    public let quarantinedURL: URL?
    public let restoredBackupURL: URL?
    public let didRestore: Bool
    public let failureReason: String?
    public init(quarantinedURL: URL?, restoredBackupURL: URL?, didRestore: Bool, failureReason: String? = nil) {
        self.quarantinedURL = quarantinedURL
        self.restoredBackupURL = restoredBackupURL
        self.didRestore = didRestore
        self.failureReason = failureReason
    }
}

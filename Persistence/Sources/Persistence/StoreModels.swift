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

public struct GameSummary: Equatable {
    public let id: String
    public let name: String
    public let createdAt: Date
    public let lastPlayedAt: Date
    public let day: Int
    public init(id: String, name: String, createdAt: Date, lastPlayedAt: Date, day: Int) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.lastPlayedAt = lastPlayedAt
        self.day = day
    }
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

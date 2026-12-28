import Foundation

public struct CastleAndCourtCastleHorseKeeperWorkHoursConfig: Codable, Sendable, Equatable {
    public var startMinute: Int
    public var endMinute: Int

    public init(startMinute: Int = 420, endMinute: Int = 1140) {
        self.startMinute = startMinute
        self.endMinute = endMinute
    }
    public static let defaults = CastleAndCourtCastleHorseKeeperWorkHoursConfig()
}

public struct CastleAndCourtConfig: Codable, Sendable, Equatable {
    public var stableHorseCount: Int
    public var castleHorseKeeperWorkHours: CastleAndCourtCastleHorseKeeperWorkHoursConfig
    public var jesterPerformanceMinutes: Int
    public var jesterRestMinutes: Int

    public init(stableHorseCount: Int = 3, castleHorseKeeperWorkHours: CastleAndCourtCastleHorseKeeperWorkHoursConfig = .defaults, jesterPerformanceMinutes: Int = 15, jesterRestMinutes: Int = 30) {
        self.stableHorseCount = stableHorseCount
        self.castleHorseKeeperWorkHours = castleHorseKeeperWorkHours
        self.jesterPerformanceMinutes = jesterPerformanceMinutes
        self.jesterRestMinutes = jesterRestMinutes
    }
    public static let defaults = CastleAndCourtConfig()
}

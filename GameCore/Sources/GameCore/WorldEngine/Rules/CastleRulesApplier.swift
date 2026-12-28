import Shared

enum CastleRulesApplier {
    static func apply(_ config: CastleAndCourtConfig) {
        Balance.stableHorseCount = config.stableHorseCount
        Balance.jesterPerformanceMinutes = config.jesterPerformanceMinutes
        Balance.jesterRestMinutes = config.jesterRestMinutes
        Balance.castleHorseKeeperWorkHours = (startMinute: config.castleHorseKeeperWorkHours.startMinute, endMinute: config.castleHorseKeeperWorkHours.endMinute)
    }
}

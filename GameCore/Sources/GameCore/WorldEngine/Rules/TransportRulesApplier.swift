import Shared

enum TransportRulesApplier {
    static func apply(_ config: TransportAndMovementConfig) {
        Balance.carriageHorseCount = config.carriageHorseCount
        Balance.movementSlowdownFactor = config.movementSlowdownFactor
        Balance.busSpeedRelativeToWalking = config.busSpeedRelativeToWalking
        Balance.busStopWaitMinutes = config.busStopWaitMinutes
        Balance.legacyBusStopWaitMinutes = config.legacyBusStopWaitMinutes
    }
}

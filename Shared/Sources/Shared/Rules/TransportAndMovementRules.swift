import Foundation

public struct TransportAndMovementConfig: Codable, Sendable, Equatable {
    public var carriageHorseCount: Int
    public var movementSlowdownFactor: Double
    public var busSpeedRelativeToWalking: Double
    public var busStopWaitMinutes: Int
    public var legacyBusStopWaitMinutes: Int

    public init(carriageHorseCount: Int = 2, movementSlowdownFactor: Double = 0.5, busSpeedRelativeToWalking: Double = 2.0, busStopWaitMinutes: Int = 8, legacyBusStopWaitMinutes: Int = 24) {
        self.carriageHorseCount = carriageHorseCount
        self.movementSlowdownFactor = movementSlowdownFactor
        self.busSpeedRelativeToWalking = busSpeedRelativeToWalking
        self.busStopWaitMinutes = busStopWaitMinutes
        self.legacyBusStopWaitMinutes = legacyBusStopWaitMinutes
    }
    public static let defaults = TransportAndMovementConfig()
}

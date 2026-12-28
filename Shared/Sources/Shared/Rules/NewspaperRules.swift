import Foundation

public struct NewspaperConfig: Codable, Sendable, Equatable {
    public var newspaperIntervalDays: Int
    public var newspaperPublicationMinute: Int
    public var newspaperGiftMinimumChance: Double
    public var newspaperDeliveryDirectionChance: Double

    public init(newspaperIntervalDays: Int = 7, newspaperPublicationMinute: Int = 330, newspaperGiftMinimumChance: Double = 0.125, newspaperDeliveryDirectionChance: Double = 0.5) {
        self.newspaperIntervalDays = newspaperIntervalDays
        self.newspaperPublicationMinute = newspaperPublicationMinute
        self.newspaperGiftMinimumChance = newspaperGiftMinimumChance
        self.newspaperDeliveryDirectionChance = newspaperDeliveryDirectionChance
    }
    public static let defaults = NewspaperConfig()
}

import Foundation

public struct CatCatsConfig: Codable, Sendable, Equatable {
    public var catCatchRadius: Double
    public var catRoamRadius: Int
    public var catPauseMinutes: Int

    public init(catCatchRadius: Double = 1.0, catRoamRadius: Int = 3, catPauseMinutes: Int = 10) {
        self.catCatchRadius = catCatchRadius
        self.catRoamRadius = catRoamRadius
        self.catPauseMinutes = catPauseMinutes
    }
    public static let defaults = CatCatsConfig()
}

public struct CatMiceConfig: Codable, Sendable, Equatable {
    public var mouseAppearanceChance: Double
    public var mouseFatalMissedNights: Int
    public var mouseSpeedFactor: Double

    public init(mouseAppearanceChance: Double = 0.02, mouseFatalMissedNights: Int = 2, mouseSpeedFactor: Double = 2.0) {
        self.mouseAppearanceChance = mouseAppearanceChance
        self.mouseFatalMissedNights = mouseFatalMissedNights
        self.mouseSpeedFactor = mouseSpeedFactor
    }
    public static let defaults = CatMiceConfig()
}

public struct CatConfig: Codable, Sendable, Equatable {
    public var cats: CatCatsConfig
    public var mice: CatMiceConfig

    public init(cats: CatCatsConfig = .defaults, mice: CatMiceConfig = .defaults) {
        self.cats = cats
        self.mice = mice
    }
    public static let defaults = CatConfig()
}

import Shared

enum CatRulesApplier {
    static func apply(_ config: CatConfig) {
        Balance.catCatchRadius = config.cats.catCatchRadius
        Balance.catRoamRadius = config.cats.catRoamRadius
        Balance.catPauseMinutes = config.cats.catPauseMinutes
        Balance.mouseAppearanceChance = config.mice.mouseAppearanceChance
        Balance.mouseFatalMissedNights = config.mice.mouseFatalMissedNights
        Balance.mouseSpeedFactor = config.mice.mouseSpeedFactor
    }
}

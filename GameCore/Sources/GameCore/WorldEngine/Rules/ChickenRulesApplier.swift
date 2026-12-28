import Shared

enum ChickenRulesApplier {
    static func apply(_ config: ChickenConfig) {
        Balance.coopStarterHens = config.coop.coopStarterHens
        Balance.extraCoopStarterHens = config.coop.extraCoopStarterHens
        Balance.maximumChickenCoopCount = config.coop.maximumChickenCoopCount
        Balance.coopAnimalCapacity = config.coop.coopAnimalCapacity
        Balance.chickenNestVisitMinutes = config.coop.chickenNestVisitMinutes
        Balance.chickenNestBoxes = config.coop.chickenNestBoxes
        Balance.chickenGroupMaximum = config.chickens.chickenGroupMaximum
        Balance.chickenFamilyProximity = config.chickens.chickenFamilyProximity
        Balance.chickenMoveMaxInterval = config.chickens.chickenMoveMaxInterval
        Balance.chickenForageRadius = config.chickens.chickenForageRadius
        Balance.chickMaturityDays = config.chickens.chickMaturityDays
        Balance.eggLayChance = config.eggs.eggLayChance
        Balance.broodyChance = config.eggs.broodyChance
        Balance.broodDays = config.eggs.broodDays
        Balance.eggsPerCollection = config.eggs.eggsPerCollection
    }
}

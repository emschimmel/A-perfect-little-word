import Foundation

struct ChickenNestRouteKey: Hashable {
    let start: GridPoint
    let end: GridPoint
}

/// A manual addition specifies a mother only for a chick.
public enum CoopAnimalAddition: Equatable, Sendable {
    case rooster
    case hen
    case chick(motherID: ID)
}

public enum CoopAnimalActionError: Error, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case coopNotFound
    case animalNotFound
    case invalidName
    case coopFull
    case roosterAlreadyPresent
    case motherNotFound
    case idExhausted
    case nameUnavailable
}

/// Reasons a D-499 player-requested coop could not be added.
public enum ChickenCoopActionError: Error, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case noSpace
    case maximumCoopsReached
    case starterCoopCannotBeRemoved
    case coopNotFound
    case idExhausted
    case nameUnavailable
}

extension World {
    struct Chicken: Codable, Sendable {
        enum Kind: String, Codable, Sendable { case rooster, hen, chick }
        var id: ID
        var name: String
        var kind: Kind
        var motherID: ID? = nil
        var birthDay: Int? = nil
        var birthMinute: Int? = nil
        var layRollThroughDay: Int? = nil
        var broodyNestBox: Int? = nil
    }
    struct Egg: Codable, Sendable {
        var id: ID
        var motherID: ID
        var broodyHenID: ID? = nil
        var hatchDay: Int? = nil
        var blockedByHenID: ID? = nil
    }
    struct ChickenGroup: Codable, Sendable {
        var animalIDs: [ID]
        var position: GridPoint
        var movedFrom: GridPoint? = nil   // D-428: derived walking display of the latest one-cell move
        var movedAtMinute: Int? = nil
        /// D-595 display pace of the latest move; absent for moves saved before D-595 (D-392 pace).
        var movedPace: Double? = nil
        var leaderID: ID? = nil
        var nestJourney: AnimalJourney? = nil
        var nestTargetHenID: ID? = nil
        var nestTargetDueMinute: Int? = nil
    }
    struct Coop: Codable, Sendable {
        var buildingID: ID
        var animals: [Chicken]
        var eggs: [Egg] = []
        var laySchedule: [ChickenSchedule] = []
        var collections: [ChickenSchedule] = []
        var foragingGroups: [ChickenGroup]? = nil
        var nextForagingMoveMinute: Int? = nil
        // A newly added coop may already be scheduled before the first tick.
        // Optional for compatibility with existing saved worlds.
        var manuallyScheduledDay: Int? = nil
        var foodStock: Int? = nil
        var foodInventory: FoodInventory? = nil
        var layingPlans: [ChickenLayingPlan]? = nil
        var insideLayingGroups: [ChickenGroup]? = nil

        var broodingFamilyIDs: Set<ID> {
            let hens = Set(eggs.compactMap(\.broodyHenID))
            return hens.union(animals.filter {
                $0.kind == .chick && $0.motherID.map(hens.contains) == true
            }.map(\.id))
        }
    }
    struct ChickenSchedule: Codable, Sendable {
        var id: ID
        var minute: Int
    }
    struct ChickenLayingPlan: Codable, Sendable {
        var henID: ID
        var dueMinute: Int
        var visitStart: Int? = nil
        var nestBox: Int? = nil
    }
}


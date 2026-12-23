import Foundation

/// Decided arithmetic and ordering shared by the eventual work-day scheduler.
/// These helpers do not themselves schedule work or move inventory.
enum WorkRules {
    enum ObjectKind: String, Codable, CaseIterable {
        case tree, iron, stone, wildAnimal, plant

        var resource: ResourceKind {
            switch self {
            case .tree: return .wood
            case .iron: return .iron
            case .stone: return .stone
            case .wildAnimal, .plant: return .food
            }
        }

        var skill: Skill {
            switch self {
            case .tree: return .woodGathering
            case .iron: return .ironGathering
            case .stone: return .stoneGathering
            case .wildAnimal: return .hunting
            case .plant: return .farming
            }
        }

        /// D-40/D-62/D-74/D-153: yield for exactly two objects.
        var fullDayYield: Int {
            switch self {
            case .tree, .iron, .stone: return Balance.gathererDailyYield
            case .wildAnimal: return Balance.huntedAnimalFood * Balance.objectsPerWorkday
            case .plant: return Balance.gatheredPlantFood * Balance.objectsPerWorkday
            }
        }
    }

    enum Need { case survival, household, village }

    static func score(_ need: Need, queenIntervenes: Bool) -> Int {
        switch (need, queenIntervenes) {
        case (.survival, false): return Balance.workerSurvivalScore
        case (.household, false): return Balance.workerHouseholdScore
        case (.village, false): return Balance.workerVillageScore
        case (.survival, true): return Balance.queenSurvivalScore
        case (.household, true): return Balance.queenHouseholdScore
        case (.village, true): return Balance.queenVillageScore
        }
    }

    static func sightRadius(effectiveSkill: Int) -> Double? {
        guard (Balance.minimumWorkSkill...Balance.maximumWorkSkill).contains(effectiveSkill) else { return nil }
        return Balance.sightBase + Double(effectiveSkill - Balance.minimumWorkSkill) / Balance.sightSkillDivisor
    }

    /// Returns additions, not total objects. Only an uncollected kind consumes RNG.
    static func replenishment(existing: Int, collected: Bool, rng: inout SplitMix64) -> Int? {
        guard (0...Balance.maximumObjectsPerKind).contains(existing) else { return nil }
        let addition = collected ? Balance.collectedKindReplenishment
            : Int.random(in: 0...Balance.uncollectedKindMaximumReplenishment, using: &rng)
        return min(addition, Balance.maximumObjectsPerKind - existing)
    }

    enum Production { case farm, craft }

    /// D-76/D-342/D-776: apply the main-building bonus before per-worker rounding.
    static func output(_ production: Production, effectiveSkill: Int, buildingLevel: Int,
                       mainBuildingLevel: Int) -> Int? {
        guard (Balance.minimumWorkSkill...Balance.maximumWorkSkill).contains(effectiveSkill),
              (Balance.starterLevel...Balance.maximumProductionBuildingLevel).contains(buildingLevel),
              mainBuildingLevel >= Balance.starterLevel else { return nil }
        let skill = Double(effectiveSkill - Balance.minimumWorkSkill) /
            Double(Balance.maximumWorkSkill - Balance.minimumWorkSkill)
        let building = Double(buildingLevel - Balance.starterLevel) /
            Double(Balance.maximumProductionBuildingLevel - Balance.starterLevel)
        let exponent = (skill + building) / Balance.productionFactors
        let base = production == .farm ? Balance.farmProductionBase : Balance.craftingProductionBase
        let multiplier = production == .farm ? Balance.farmProductionMultiplier : Balance.craftingProductionMultiplier
        let bonus = 1 + Double(mainBuildingLevel - Balance.starterLevel) / Balance.mainBuildingBonusDivisor
        let result = (base * pow(multiplier, exponent) * bonus).rounded()
        guard result.isFinite, result < Double(Int.max) else { return nil }
        return Int(result)
    }

    struct CraftRequest {
        let workerID: ID
        let effectiveSkill: Int
        let actualSkill: Int
        let buildingLevel: Int
        let mainBuildingLevel: Int
        let isWoodworking: Bool
    }

    struct CraftReservation: Equatable {
        let workerID: ID
        let input: Int
        let nails: Int
        let output: Int
    }

    /// Inputs belong to one household and one material. All requests must refer
    /// to that same stock; callers group by household and material first (D-396).
    static func reserveCrafts(_ requests: [CraftRequest], raw: Int, nails: Int) -> [CraftReservation] {
        guard raw >= 0, nails >= 0 else { return [] }
        var rawLeft = raw
        var nailsLeft = nails
        var reservations: [CraftReservation] = []
        for request in requests.sorted(by: { $0.workerID < $1.workerID }) {
            guard (Balance.minimumWorkSkill...Balance.maximumWorkSkill).contains(request.actualSkill),
                  let output = output(.craft, effectiveSkill: request.effectiveSkill,
                                      buildingLevel: request.buildingLevel,
                                      mainBuildingLevel: request.mainBuildingLevel) else { continue }
            let neededNails = request.isWoodworking && request.actualSkill > Balance.woodworkingNailThreshold ? output : 0
            guard rawLeft >= Balance.craftingInputPerWorker, nailsLeft >= neededNails else { continue }
            rawLeft -= Balance.craftingInputPerWorker
            nailsLeft -= neededNails
            reservations.append(CraftReservation(workerID: request.workerID,
                input: Balance.craftingInputPerWorker, nails: neededNails, output: output))
        }
        return reservations
    }
}

// D-427: skill ties use a seeded draw; the food threshold is one day and
// gathering takes zero minutes per object (Q19/Q27). Other task durations and
// demand thresholds still need review against D-387/D-392.

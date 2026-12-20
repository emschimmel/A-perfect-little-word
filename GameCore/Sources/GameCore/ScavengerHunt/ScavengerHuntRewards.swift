/// Failure to inspect the skill-eligible D-635 find-reward catalog.
public enum ScavengerHuntRewardCatalogError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidSkillProgress
}

public enum ScavengerHuntRewardQuantityError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidSkillProgress
    case itemNotSkillEligible, invalidProductionRate, arithmeticOverflow
}

/// Calculations that do not require a generated quest or a reward draw.
public enum ScavengerHuntRewardRules {
    /// D-626/D-627: four source objects. Gathering skill affects sight rather
    /// than the visitor's per-object yield (D-271/D-538); plants have no
    /// visitor gathering skill. Returns nil for crafted products.
    public static func gatheredFindRewardQuantity(for item: VisitorItemKind) -> Int? {
        switch item {
        case .food, .wood, .iron, .stone:
            return Balance.scavengerGatheredRewardSources * Balance.visitorGatheringYield
        default:
            return nil
        }
    }
}

extension VisitorItemKind {
    /// Gathered resources have no crafting requirement. Crafting requirements
    /// use the D-79 catalog; this does not assert a workbench is available.
    fileprivate var scavengerCraftRequirement: (skill: Skill, level: Int)? {
        switch self {
        case .food, .wood, .iron, .stone, .wool: return nil
        case .bricks: return (.stoneWorking, Balance.brickCraftMinimumSkill)
        case .nails: return (.ironWorking, Balance.nailsMinimumSkill)
        case .shovel, .pencil: return (.ironWorking, Balance.shovelPencilMinimumSkill)
        case .pickaxe: return (.ironWorking, Balance.pickaxeMinimumSkill)
        case .gun: return (.ironWorking, Balance.gunMinimumSkill)
        case .fence: return (.woodWorking, Balance.fenceCraftMinimumSkill)
        case .grindingStone: return (.stoneWorking, Balance.grindingStoneCraftMinimumSkill)
        case .furniture: return (.woodWorking, Balance.furnitureMinimumSkill)
        case .woodDecoration: return (.woodWorking, Balance.minimumWorkSkill)
        case .ironDecoration: return (.ironWorking, Balance.minimumWorkSkill)
        case .stoneDecoration: return (.stoneWorking, Balance.minimumWorkSkill)
        }
    }
}

extension GameEngine {
    private func validatedScavengerVisitorProgress() -> VisitorSkillProgress? {
        var progress = world.visitorSkillProgress ?? VisitorSkillProgress()
        // Zero items validate the complete saved state without mutating World.
        for skill in VisitorSkillProgress.skills {
            guard progress.award(skill: skill, items: 0,
                                 xpPerItem: Balance.visitorGatheringXPPerItem) else { return nil }
        }
        return progress
    }

    /// Skill-eligible valuable IDs in VisitorItemKind.allCases order (D-635).
    /// This read-only preview does not draw randomness, calculate a quantity,
    /// create a quest or grant a reward. Eligibility is recalculated per call.
    public func scavengerHuntEligibleFindRewards()
        -> Result<[VisitorItemKind], ScavengerHuntRewardCatalogError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let progress = validatedScavengerVisitorProgress() else { return .failure(.invalidSkillProgress) }
        return .success(VisitorItemKind.allCases.filter { item in
            guard item != .wool else { return false }
            guard let requirement = item.scavengerCraftRequirement else { return true }
            return progress.level(requirement.skill) >= requirement.level
        })
    }

    /// Preview a find reward at the visitor's current skill. This does not
    /// draw RNG, start work, require materials or grant inventory.
    public func scavengerHuntFindRewardQuantity(for item: VisitorItemKind)
        -> Result<Int, ScavengerHuntRewardQuantityError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let progress = validatedScavengerVisitorProgress() else { return .failure(.invalidSkillProgress) }
        if let quantity = ScavengerHuntRewardRules.gatheredFindRewardQuantity(for: item) {
            return .success(quantity)
        }
        guard let requirement = item.scavengerCraftRequirement else { return .failure(.invalidProductionRate) }
        let level = progress.level(requirement.skill)
        guard level >= requirement.level else { return .failure(.itemNotSkillEligible) }
        guard let batchOutput = WorkRules.output(.craft, effectiveSkill: level,
                    buildingLevel: Balance.scavengerReferenceWorkbenchLevel,
                    mainBuildingLevel: Balance.scavengerReferenceCastleLevel) else {
            return .failure(.invalidProductionRate)
        }
        let (numerator, overflow) = batchOutput.multipliedReportingOverflow(by: Balance.scavengerCraftRewardMinutes)
        guard !overflow else { return .failure(.arithmeticOverflow) }
        // D-627: exactly four hours, prorated against the D-578
        // 660-minute visitor batch with the existing integer-floor rule.
        return .success(numerator / Balance.visitorCraftingBatchMinutes)
    }
}

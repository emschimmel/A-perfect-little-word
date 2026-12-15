extension GameEngine {
    /// D-250/D-261: only actual crafting or building skill gains count.
    func recordBuildingSkillGain(buildingID: ID) {
        if world.firstMarketProject?.building.id == buildingID {
            world.firstMarketProject!.skillGains += 1
            if world.firstMarketProject!.skillGains >= Balance.automaticUpgradeGains {
                world.firstMarketProject!.skillGains = 0
                world.firstMarketProject!.workUnits = Balance.firstMarketWorkUnits
            }
            return
        }
        if world.constructionProject?.building.id == buildingID {
            world.constructionProject!.skillGains += 1
            if world.constructionProject!.skillGains >= Balance.automaticUpgradeGains {
                world.constructionProject!.skillGains = 0
                world.constructionProject!.workUnits = min(world.constructionProject!.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits
            }
            return
        }
        guard let i = world.buildings.firstIndex(where: { $0.id == buildingID }),
              [.woodWorker, .forge, .stoneMasonry].contains(world.buildings[i].type),
              world.buildings[i].level < Balance.maximumProductionBuildingLevel else { return }
        world.buildings[i].craftSkillGains += 1
        if world.buildings[i].craftSkillGains >= Balance.automaticUpgradeGains {
            world.buildings[i].level += 1
            world.buildings[i].craftSkillGains = 0
            emit(.buildingUpgradeCompleted, severity: .normal, details: buildingFacts(world.buildings[i]))
        }
    }
}

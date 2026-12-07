import Foundation

extension World {
    struct ConstructionProject: Codable, Sendable {
        var building: Building
        var isNew: Bool
        var targetLevel: Int
        var payerHouseID: ID?
        var wood: Int
        var iron: Int
        var masonry: Int
        var workUnits = 0
        var idleDays = 0
        var needsRestartPayment = false
        var skillGains = 0
    }
}

extension GameEngine {
    private func projectMaterials(level: Int, skill: Int) -> (Int, Int, Int) {
        let multiplier = Balance.constructionDiscountScale - (min(Balance.maximumWorkSkill, max(Balance.minimumWorkSkill, skill)) - 1)
        func amount(_ base: Int) -> Int { (base * level * multiplier + Balance.constructionDiscountScale - 1) / Balance.constructionDiscountScale }
        return (amount(Balance.constructionWoodPerLevel), amount(Balance.constructionIronPerLevel), amount(Balance.constructionMasonryPerLevel))
    }

    private func payProject(_ project: World.ConstructionProject) -> Bool {
        let coins = project.targetLevel * Balance.constructionCoinsPerLevel
        if let id = project.payerHouseID {
            guard let h = world.houses.firstIndex(where: { $0.id == id }), world.houses[h].budget >= coins,
                  world.houses[h].wood >= project.wood, world.houses[h].iron >= project.iron,
                  world.houses[h].bricks >= project.masonry else { return false }
            world.houses[h].budget -= coins; world.queenEarned += coins
            world.houses[h].wood -= project.wood; world.houses[h].iron -= project.iron; world.houses[h].bricks -= project.masonry
        } else {
            let isFarmUpgrade = !project.isNew && [.farmPlants, .farmAnimals].contains(project.building.type)
            let fences = isFarmUpgrade && project.targetLevel >= Balance.farmFenceUpgradeLevel ? Balance.farmSpecialItemsPerUpgrade : 0
            let stones = isFarmUpgrade && project.targetLevel >= Balance.farmGrindingStoneUpgradeLevel ? Balance.farmSpecialItemsPerUpgrade : 0
            guard world.queenFences >= fences, world.queenGrindingStones >= stones,
                  world.queenWood >= project.wood, world.queenIron >= project.iron,
                  (project.isNew ? world.queenStone : world.queenBricks) >= project.masonry else { return false }
            world.queenWood -= project.wood; world.queenIron -= project.iron
            world.queenFences -= fences; world.queenGrindingStones -= stones
            if project.isNew { world.queenStone -= project.masonry } else { world.queenBricks -= project.masonry }
            world.queenSpent += coins; world.queenSpentToday += coins
        }
        return true
    }

    // TODO(design): Should full households trigger house upgrades before new housing,
    // and which workplace needs an upgrade? Use the lowest ID among eligible targets.
    func prepareConstruction(for worker: World.Person) -> World.ConstructionProject? {
        guard world.firstMarketProject == nil, let home = world.houses.first(where: { $0.id == worker.homeID }) else { return nil }
        func reachable(_ position: GridPoint) -> Bool {
            guard let outward = route(home.position, position), let back = route(position, home.position) else { return false }
            return outward.minutes <= Double(Balance.workStartMinute - Balance.departureMinute) &&
                Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
        }
        if let project = world.constructionProject {
            guard reachable(project.building.position) else { return nil }
            if project.needsRestartPayment {
                guard payProject(project) else { return nil }
                world.constructionProject?.needsRestartPayment = false
                world.constructionProject?.idleDays = 0
            }
            return world.constructionProject
        }
        let level = skill(worker, .buildingEfficiency)
        guard level >= Balance.minimumWorkSkill else { return nil }
        // TODO(design): prioritize restoring the only market over other new
        // projects so that households can resume trading (D-33/D-386).
        if world.firstMarketBuilt, !world.buildings.contains(where: { $0.type == .market }),
           let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateChildName() {
                let building = World.Building(id: world.nextID, name: name, type: .market, position: position)
                let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                if payProject(project) { world.nextID += 1; world.constructionProject = project; emit(.buildingWorkStarted, severity: .normal); return project }
            }
        }
        let occupants = world.people.filter { !$0.isDead && $0.homeID == home.id }.count
        if occupants >= Balance.houseCapacity(level: home.level), home.level < Balance.maximumHouseLevel {
            let target = home.level + 1, costs = projectMaterials(level: target, skill: level)
            let building = World.Building(id: home.id, name: home.name, type: .house, position: home.position, level: home.level)
            let project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: home.id, wood: costs.0, iron: costs.1, masonry: costs.2)
            if payProject(project) { world.constructionProject = project; emit(.buildingWorkStarted, severity: .normal); return project }
        }
        let full = !world.houses.isEmpty && world.houses.allSatisfy { house in
            world.people.filter { !$0.isDead && $0.homeID == house.id }.count >= Balance.houseCapacity(level: house.level)
        }
        if full, let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            let building = World.Building(id: world.nextID, name: "", type: .house, position: position)
            var project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2, let name = generateChildName() {
                project.building.name = name
                if payProject(project) { world.nextID += 1; world.constructionProject = project; emit(.buildingWorkStarted, severity: .normal); return project }
            }
        }
        // TODO(design): Which workplaces should the village build first and
        // when does each become necessary? Use a seed-rotated fixed order.
        let types: [BuildingType] = [.stoneMasonry, .forge, .woodWorker, .farmPlants, .farmAnimals]
        let offset = Int(world.seed % UInt64(types.count))
        let ordered = Array(types[offset...] + types[..<offset])
        if let position = world.newBuildingPosition(), reachable(position),
           let type = ordered.first(where: { type in !world.buildings.contains(where: { $0.type == type }) }) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateChildName() {
                let building = World.Building(id: world.nextID, name: name, type: type, position: position)
                let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                if payProject(project) { world.nextID += 1; world.constructionProject = project; emit(.buildingWorkStarted, severity: .normal); return project }
            }
        }
        // TODO(design): project demand/ordering for workplace upgrades is not
        // specified. Select the lowest-ID affordable workplace.
        for building in world.buildings.sorted(by: { $0.id < $1.id }) where [.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice, .woodWorker, .forge, .stoneMasonry, .farmPlants, .farmAnimals].contains(building.type) && building.level < Balance.maximumProductionBuildingLevel {
            guard reachable(building.position) else { continue }
            let target = building.level + 1, costs = projectMaterials(level: target, skill: level)
            var project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
            project.skillGains = building.craftSkillGains
            if payProject(project) { world.constructionProject = project; emit(.buildingWorkStarted, severity: .normal); return project }
        }
        return nil
    }

    func finishConstructionDay() {
        guard var project = world.constructionProject else { return }
        let workers = world.people.filter { !$0.isDead && $0.workedToday && $0.job?.kind == .builder && $0.job?.buildingID == project.building.id }
        if workers.isEmpty {
            project.idleDays += 1
            if project.idleDays >= Balance.constructionIdleDays && !project.needsRestartPayment {
                project.workUnits = 0; project.needsRestartPayment = true
                emit(.constructionAbandoned, severity: .normal)
            }
        } else {
            project.idleDays = 0
            project.workUnits += workers.reduce(0) { $0 + Balance.builderBaseWorkUnits + max(0, ($1.job?.skill ?? 1) - 1) }
        }
        guard project.workUnits >= min(project.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits else { world.constructionProject = project; return }
        if project.isNew && project.building.type == .house {
            world.houses.append(.init(id: project.building.id, name: project.building.name, position: project.building.position, food: 0, budget: 0))
        } else if project.isNew {
            world.buildings.append(project.building)
        } else if let i = world.houses.firstIndex(where: { $0.id == project.building.id }) {
            world.houses[i].level = project.targetLevel
        } else if let i = world.buildings.firstIndex(where: { $0.id == project.building.id }) {
            world.buildings[i].level = project.targetLevel
            world.buildings[i].craftSkillGains = project.skillGains
        }
        world.constructionProject = nil
        emit(project.isNew ? .buildingCompleted : .buildingUpgradeCompleted, severity: .normal)
    }
}

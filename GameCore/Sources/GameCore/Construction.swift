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
    func builderWorkUnits(_ person: World.Person) -> Int {
        guard let job = person.job else { return 0 }
        return Balance.builderBaseWorkUnits + max(0, job.skill - 1)
    }

    func projectMaterials(level: Int, skill: Int) -> (Int, Int, Int) {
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

    // D-418/D-421: estimate work plus material acquisition, not just ready
    // projects. Future supply and seller availability are only projections.
    // TODO(design): confirm supply-rate and market lead-time estimates.
    func housingPriority(for house: World.House) -> Double {
        world.riskEffect(for: house) / Balance.riskEffectReference
    }

    func housingDemand() -> Bool {
        world.houses.contains { house in
            housingPriority(for: house) >= Balance.housingPriorityFraction &&
            householdWantsUpgrade(house) &&
            world.people.contains { !$0.isDead && $0.homeID == house.id && $0.kind == .adult }
        }
    }

    // An empty house only creates usable capacity if a resident can actually
    // move into it before the D-36 vacancy collapse. A full parental couple
    // alone cannot use it to create a birth slot without splitting up.
    func newHouseCanFreeSlot() -> Bool {
        world.people.contains { person in
            guard !person.isDead, person.kind == .adult, person.wantsOwnHome == true,
                  let home = world.houses.first(where: { $0.id == person.homeID }) else { return false }
            let remaining = world.people.filter { !$0.isDead && $0.homeID == home.id && $0.id != person.id }
            guard !remaining.contains(where: { $0.kind == .child }) || remaining.contains(where: { $0.kind == .adult }) else { return false }
            // A slot only helps a birth when the original house still has the
            // eligible parent(s). Extreme strictness permits a lone woman.
            let canHaveChildren = remaining.contains { $0.kind == .adult && $0.sex == .female } &&
                (world.strictness == .extremelyStrict || remaining.contains { $0.kind == .adult && $0.sex == .male })
            guard canHaveChildren else { return false }
            let reserve = remaining.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) }
            let available = home.food - reserve
            guard available >= 0 else { return false }
            let allowance = Balance.movingFoodDays * Balance.adultFoodPerDay
            let food = min(available, allowance), shortfall = allowance - food
            let minimum = Int(ceil(Double(allowance) * max(0, 1 - world.riskEffect(for: home) * Balance.riskMoveFoodTolerancePerLevel)))
            guard food >= minimum, shortfall == 0 || world.lastFoodPrice != nil else { return false }
            return home.budget >= shortfall * (world.lastFoodPrice ?? 0)
        }
    }

    // D-421: reserve only what is needed for the next new house; gathering
    // and ordinary market trades remain the sources of those materials.
    func newHouseMaterialShortfall() -> (wood: Int, iron: Int, stone: Int)? {
        guard housingDemand(), newHouseCanFreeSlot(), world.houses.allSatisfy({ house in
            world.people.filter { !$0.isDead && $0.homeID == house.id }.count >= Balance.houseCapacity(level: house.level)
        }) else { return nil }
        let best = world.people.filter { !$0.isDead && $0.kind == .adult }.map { skill($0, .buildingEfficiency) }.max() ?? 0
        guard best >= Balance.minimumWorkSkill else { return nil }
        let costs = projectMaterials(level: Balance.starterLevel, skill: best)
        return (max(0, costs.0 - world.queenWood), max(0, costs.1 - world.queenIron), max(0, costs.2 - world.queenStone))
    }

    func maximumHousingPriority() -> Bool {
        world.houses.contains { house in
            housingPriority(for: house) >= Balance.housingMaximumPriorityFraction && householdWantsUpgrade(house)
        }
    }

    private func estimatedSupplyDays(_ missing: Int, resource: ResourceKind, excluding houseID: ID?) -> Double {
        guard missing > 0 else { return 0 }
        guard world.buildings.contains(where: { $0.type == .market }) else { return .infinity }
        let householdStock = world.houses.filter { $0.id != houseID }.reduce(0) { total, house in
            switch resource {
            case .wood: return total + house.wood
            case .iron: return total + house.iron
            case .stone: return total + house.stone
            case .luxury: return total + house.bricks
            default: return total
            }
        }
        let offered = (world.marketDay?.offers ?? []).filter { offer in
            offer.houseID != houseID && offer.resource == resource &&
                (resource != .luxury || (offer.tool == nil && offer.farmItem == nil))
        }.reduce(0) { $0 + $1.remaining }
        let stock = householdStock + offered
        let remaining = max(0, missing - stock)
        if remaining == 0 { return Double(Balance.housingMarketLeadDays) }
        let producingSkill: Skill
        switch resource {
        case .wood: producingSkill = .woodGathering
        case .iron: producingSkill = .ironGathering
        case .stone: producingSkill = .stoneGathering
        case .luxury: producingSkill = .stoneWorking
        default: return .infinity
        }
        let required = resource == .luxury ? Balance.brickCraftMinimumSkill : Balance.minimumWorkSkill
        let producers = world.people.filter { !$0.isDead && $0.kind == .adult && skill($0, producingSkill) >= required }
        guard !producers.isEmpty else { return .infinity }
        let dailyYield: Int
        if resource == .luxury {
            guard let building = world.buildings.filter({ $0.type == .stoneMasonry }).max(by: { $0.level < $1.level }),
                  let best = producers.map({ skill($0, .stoneWorking) }).max(),
                  let output = WorkRules.output(.craft, effectiveSkill: best, buildingLevel: building.level, mainBuildingLevel: world.mainLevel) else { return .infinity }
            dailyYield = output
        } else {
            let neededType: BuildingType = resource == .wood ? .woodGathererOffice : (resource == .iron ? .ironGathererOffice : .stoneGathererOffice)
            guard world.buildings.contains(where: { $0.type == neededType }) else { return .infinity }
            dailyYield = Balance.gathererDailyYield
        }
        return Double(Balance.housingMarketLeadDays) + ceil(Double(remaining) / Double(dailyYield))
    }

    func housingCompletionEstimates(home: World.House, builder: World.Person) -> (newHouse: Double, upgrade: Double) {
        let level = skill(builder, .buildingEfficiency)
        guard level >= Balance.minimumWorkSkill else { return (.infinity, .infinity) }
        let rate = Double(Balance.builderBaseWorkUnits + max(0, level - 1))
        let costs = projectMaterials(level: Balance.starterLevel, skill: level)
        var newTime = Double.infinity
        if newHouseCanFreeSlot(), let position = world.newBuildingPosition(),
           let outward = route(home.position, position), let back = route(position, home.position),
           outward.minutes <= Double(Balance.workStartMinute - departureMinute),
           Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute {
            let wait = max(estimatedSupplyDays(max(0, costs.0 - world.queenWood), resource: .wood, excluding: nil),
                           estimatedSupplyDays(max(0, costs.1 - world.queenIron), resource: .iron, excluding: nil),
                           estimatedSupplyDays(max(0, costs.2 - world.queenStone), resource: .stone, excluding: nil))
            newTime = wait + ceil(Double(Balance.builderBaseWorkUnits) / rate)
        }
        var upgradeTime = Double.infinity
        if home.level < Balance.maximumHouseLevel {
            var target = home.level + 1, totalWood = 0, totalIron = 0, totalBricks = 0, totalCoins = 0
            var workDays = 0.0
            while target <= Balance.maximumHouseLevel {
                let c = projectMaterials(level: target, skill: level)
                totalWood += c.0; totalIron += c.1; totalBricks += c.2
                totalCoins += target * Balance.constructionCoinsPerLevel
                workDays += ceil(Double(min(target, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits) / rate)
                if Balance.houseCapacity(level: target) > Balance.houseCapacity(level: home.level) { break }
                target += 1
            }
            if home.budget >= totalCoins {
                let wait = max(estimatedSupplyDays(max(0, totalWood - home.wood), resource: .wood, excluding: home.id),
                               estimatedSupplyDays(max(0, totalIron - home.iron), resource: .iron, excluding: home.id),
                               estimatedSupplyDays(max(0, totalBricks - home.bricks), resource: .luxury, excluding: home.id))
                upgradeTime = wait + workDays
            }
        }
        return (newTime, upgradeTime)
    }

    // TODO(design): Should full households trigger house upgrades before new housing,
    // and which workplace needs an upgrade? Use the lowest ID among eligible targets.
    func prepareConstruction(for worker: World.Person, housingOnly: Bool = false) -> World.ConstructionProject? {
        guard let home = world.houses.first(where: { $0.id == worker.homeID }),
              world.firstMarketProject == nil || housingPriority(for: home) >= Balance.housingMaximumPriorityFraction else { return nil }
        func reachable(_ position: GridPoint) -> Bool {
            guard let outward = route(home.position, position), let back = route(position, home.position) else { return false }
            return outward.minutes <= Double(Balance.workStartMinute - departureMinute) &&
                Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
        }
        if let project = world.constructionProject {
            guard project.building.type == .house || (project.isNew && project.building.type == .stoneMasonry) || !housingDemand() || !newHouseCanFreeSlot() else { return nil }
            guard reachable(project.building.position) else { return nil }
            if project.needsRestartPayment {
                guard payProject(project) else { return nil }
                world.constructionProject?.needsRestartPayment = false
                world.constructionProject?.idleDays = 0
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
            }
            return world.constructionProject
        }
        let level = skill(worker, .buildingEfficiency)
        guard level >= Balance.minimumWorkSkill else { return nil }
        // D-418: compare time to an actual extra slot, including estimated
        // acquisition of missing materials. Equal times favor upgrading.
        if world.riskEffect(for: home) > 0,
           world.houses.allSatisfy({ house in
               world.people.filter { !$0.isDead && $0.homeID == house.id }.count >= Balance.houseCapacity(level: house.level)
           }) {
            let estimates = housingCompletionEstimates(home: home, builder: worker)
            if estimates.newHouse < estimates.upgrade {
                let costs = projectMaterials(level: Balance.starterLevel, skill: level)
                if let position = world.newBuildingPosition(), reachable(position),
                   world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
                   let name = generateBuildingName(.house) {
                    let building = World.Building(id: world.nextID, name: name, type: .house, position: position)
                    let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                    if payProject(project) {
                        world.nextID += 1; world.constructionProject = project
                        emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
                        return project
                    }
                }
                // Do not spend scarce housing materials on a slower project.
                if housingPriority(for: home) >= Balance.housingPriorityFraction { return nil }
            }
        }
        // D-415: an affordable household upgrade comes before new village projects.
        if householdWantsUpgrade(home), home.level < Balance.maximumHouseLevel {
            let target = home.level + 1, costs = projectMaterials(level: target, skill: level)
            let building = World.Building(id: home.id, name: home.name, type: .house, position: home.position, level: home.level)
            let project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: home.id, wood: costs.0, iron: costs.1, masonry: costs.2)
            if payProject(project) { world.constructionProject = project; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
        }
        if housingOnly { return nil }
        // D-423/D-425: prerequisites remain eligible; reserve other projects
        // only when a new house can create a usable slot.
        if world.firstMarketProject != nil { return nil }
        // TODO(design): prioritize restoring the only market over other new
        // projects so that households can resume trading (D-33/D-386).
        if (!housingDemand() || !newHouseCanFreeSlot()), world.firstMarketBuilt, !world.buildings.contains(where: { $0.type == .market }),
           let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateBuildingName(.market) {
                let building = World.Building(id: world.nextID, name: name, type: .market, position: position)
                let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                if payProject(project) { world.nextID += 1; world.constructionProject = project; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
            }
        }
        // D-412: a brickmaker needs a masonry workplace before they can work.
        if !world.buildings.contains(where: { $0.type == .stoneMasonry }),
           world.people.contains(where: { person in !person.isDead && skill(person, .stoneWorking) >= Balance.brickCraftMinimumSkill && world.houses.contains { $0.id == person.homeID && (upgradeShortfall($0)?.bricks ?? 0) > 0 } }),
           let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateBuildingName(.stoneMasonry) {
                let building = World.Building(id: world.nextID, name: name, type: .stoneMasonry, position: position)
                let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                if payProject(project) { world.nextID += 1; world.constructionProject = project; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
            }
        }
        let full = !world.houses.isEmpty && world.houses.allSatisfy { house in
            world.people.filter { !$0.isDead && $0.homeID == house.id }.count >= Balance.houseCapacity(level: house.level)
        }
        if full, (!housingDemand() || newHouseCanFreeSlot()), let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            let building = World.Building(id: world.nextID, name: "", type: .house, position: position)
            var project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2, let name = generateBuildingName(.house) {
                project.building.name = name
                if payProject(project) { world.nextID += 1; world.constructionProject = project; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
            }
        }
        // D-425: keep inputs for housing when a new house can free a slot.
        if housingDemand() && newHouseCanFreeSlot() { return nil }
        // TODO(design): Which workplaces should the village build first and
        // when does each become necessary? Use a seed-rotated fixed order.
        let types: [BuildingType] = [.stoneMasonry, .forge, .woodWorker, .farmPlants, .farmAnimals]
        let offset = Int(world.seed % UInt64(types.count))
        let ordered = Array(types[offset...] + types[..<offset])
        if let position = world.newBuildingPosition(), reachable(position),
           let type = ordered.first(where: { type in !world.buildings.contains(where: { $0.type == type }) }) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateBuildingName(type) {
                let building = World.Building(id: world.nextID, name: name, type: type, position: position)
                let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                if payProject(project) { world.nextID += 1; world.constructionProject = project; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
            }
        }
        // TODO(design): project demand/ordering for workplace upgrades is not
        // specified. Select the lowest-ID affordable workplace.
        for building in world.buildings.sorted(by: { $0.id < $1.id }) where [.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice, .woodWorker, .forge, .stoneMasonry, .farmPlants, .farmAnimals].contains(building.type) && building.level < Balance.maximumProductionBuildingLevel {
            guard reachable(building.position) else { continue }
            let target = building.level + 1, costs = projectMaterials(level: target, skill: level)
            var project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
            project.skillGains = building.craftSkillGains
            if payProject(project) { world.constructionProject = project; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
        }
        return nil
    }

    func finishConstructionDay() {
        if var deferred = world.deferredConstructionProject {
            // D-322 still applies to a paused project; it is not cancelled.
            deferred.idleDays += 1
            if deferred.idleDays >= Balance.constructionIdleDays && !deferred.needsRestartPayment {
                deferred.workUnits = 0
                deferred.needsRestartPayment = true
                emit(.constructionAbandoned, severity: .normal, details: buildingFacts(deferred.building))
            }
            world.deferredConstructionProject = deferred
        }
        guard var project = world.constructionProject else { return }
        let workers = world.people.filter { !$0.isDead && $0.workedToday && $0.job?.kind == .builder && $0.job?.buildingID == project.building.id }
        if workers.isEmpty {
            project.idleDays += 1
            if project.idleDays >= Balance.constructionIdleDays && !project.needsRestartPayment {
                project.workUnits = 0; project.needsRestartPayment = true
                emit(.constructionAbandoned, severity: .normal, details: buildingFacts(project.building))
            }
        } else {
            project.idleDays = 0
            project.workUnits += workers.reduce(0) { $0 + builderWorkUnits($1) }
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
        world.constructionProject = world.deferredConstructionProject
        world.deferredConstructionProject = nil
        emit(project.isNew ? .buildingCompleted : .buildingUpgradeCompleted, severity: .normal, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
    }
}

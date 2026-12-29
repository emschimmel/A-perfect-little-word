/// Reasons a D-546 family could not be added without changing the saved world.
enum ImmigrantFamilyCreationError: Error, Equatable {
    case gameOver, simulationFailed, noBuildingSite, idExhausted, invalidClock
    case nameUnavailable, invalidConstructionCost, notScheduledForToday, languageUnavailable
}

struct ImmigrantSite {
    var position: GridPoint
    var roads: Set<GridPoint>
}

private struct ImmigrantMarketPurchase {
    var offer: World.MarketOffer
    var market: World.Building
    var quantity: Int
    var paid: Int
}

extension World {
    func immigrantSite(seed: UInt64, roads: Set<GridPoint>, occupied: Set<GridPoint>,
                       roadBlocked: Set<GridPoint>) -> ImmigrantSite? {
        let blocked = occupied.union(StarterLayout.waterCells).union(fairSiteClearance)
        if let position = StarterLayout.buildingPosition(seed: seed, roads: roads, occupied: blocked) {
            return ImmigrantSite(position: position, roads: roads)
        }

        let directions = [(0, -1), (-1, 0), (1, 0), (0, 1)]
        func adjacent(to point: GridPoint) -> [GridPoint] {
            StarterLayout.sorted(Set(directions.compactMap { dx, dy in
                let (x, xOverflow) = point.x.addingReportingOverflow(dx)
                let (y, yOverflow) = point.y.addingReportingOverflow(dy)
                guard !xOverflow, !yOverflow else { return nil }
                return GridPoint(x: x, y: y)
            }))
        }

        let initialRoads = StarterLayout.sorted(roads)
        guard !initialRoads.isEmpty else { return nil }
        var queue = initialRoads
        var cursor = 0
        let impassable = roadBlocked.union(StarterLayout.waterCells).union(fairSiteClearance)
        var visited = roads.union(impassable)
        var previous: [GridPoint: GridPoint] = [:]
        while cursor < queue.count {
            let road = queue[cursor]
            cursor += 1

            if let position = adjacent(to: road).first(where: {
                !visited.contains($0) && !blocked.contains($0)
            }) {
                var extensionCells: [GridPoint] = []
                var current = road
                while !roads.contains(current) {
                    extensionCells.append(current)
                    guard let predecessor = previous[current] else { return nil }
                    current = predecessor
                }
                var extendedRoads = roads
                let added = Set(extensionCells)
                guard !RoadWideningLayout.addsPavedBlock(roads: roads, added: added) else { continue }
                extendedRoads.formUnion(added)
                return ImmigrantSite(position: position, roads: extendedRoads)
            }

            for next in adjacent(to: road) where !visited.contains(next) {
                visited.insert(next)
                previous[next] = road
                queue.append(next)
            }
        }
        return nil
    }
}

extension GameEngine {
    /// Complete a caller-selected due-day arrival and schedule the next one.
    /// A failed attempt leaves both the schedule and random state unchanged.
    func completeScheduledImmigrationArrival() -> Result<ID, ImmigrantFamilyCreationError> {
        guard world.immigrationNextArrivalDay == world.day else {
            return .failure(.notScheduledForToday)
        }
        guard world.day > 0, world.day <= Int.max - Balance.immigrationIntervalDays.upperBound else {
            return .failure(.invalidClock)
        }
        switch createImmigrantFamily() {
        case .failure(let error):
            return .failure(error)
        case .success(let houseID):
            world.immigrationNextArrivalDay =
                world.day + Int.random(in: Balance.immigrationIntervalDays, using: &world.rng)
            return .success(houseID)
        }
    }

    /// Add the decided family and any immediately funded workplaces atomically.
    func createImmigrantFamily() -> Result<ID, ImmigrantFamilyCreationError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.day > 0, (0..<Balance.minutesPerDay).contains(world.minute) else {
            return .failure(.invalidClock)
        }
        let (dayMinutes, dayOverflow) = (world.day - 1).multipliedReportingOverflow(by: Balance.minutesPerDay)
        let (now, minuteOverflow) = dayMinutes.addingReportingOverflow(world.minute)
        guard !dayOverflow, !minuteOverflow else { return .failure(.invalidClock) }

        let family: [(sex: Sex, kind: WorkerKind)] = [
            (.male, .adult), (.female, .adult), (.male, .child), (.female, .child)
        ]
        guard world.nextID > 0, world.nextID <= ID.max - ID(family.count + 1) else {
            return .failure(.idExhausted)
        }
        guard let level = (Balance.starterLevel...Balance.maximumHouseLevel)
            .first(where: { Balance.houseCapacity(level: $0) >= family.count }) else {
            return .failure(.simulationFailed)
        }

        var rng = world.rng
        guard let immigrationLanguage = randomImmigrantLanguage(using: &rng) else {
            return .failure(.languageUnavailable)
        }
        var used = usedNames()
        guard let houseName = BuildingNames.pick(type: .house, language: world.language ?? .english,
                                                 used: used, rng: &rng) else {
            return .failure(.nameUnavailable)
        }
        used.insert(houseName.lowercased())

        var names: [String] = []
        var people: [World.Person] = []
        // Keep the existing immigrant skill draw unchanged; cooking currently
        // has no corresponding immigrant workplace.
        let skills = Skill.allCases.filter { $0 != .cooking }
        let houseID = world.nextID
        for (index, member) in family.enumerated() {
            guard let name = PersonNames.pick(sex: member.sex, used: used, rng: &rng) else {
                return .failure(.nameUnavailable)
            }
            names.append(name)
            used.insert(name.lowercased())
            let personSkills: [SkillLevel]
            if member.kind == .adult {
                let skill = skills[Int.random(in: skills.indices, using: &rng)]
                personSkills = [SkillLevel(skill: skill, level: Balance.immigrantAdultSkillLevel)]
            } else {
                personSkills = []
            }
            var person = World.Person(id: houseID + ID(index + 1), name: name,
                                      sex: member.sex, kind: member.kind,
                                      homeID: houseID, skills: personSkills)
            person.immigrantLanguage = immigrationLanguage
            person.immigrationDay = world.day
            people.append(person)
        }
        let childIndices = people.indices.filter { people[$0].kind == .child }
        let first = childIndices[0], second = childIndices[1]
        for index in childIndices {
            people[index].familyParentIDs = [people[0].id, people[1].id]
        }
        people[first].immigrantSibling = .init(siblingID: people[second].id, familyHomeID: houseID)
        people[second].immigrantSibling = .init(siblingID: people[first].id, familyHomeID: houseID)

        let requiredWorkplaces = Set(people.prefix(2).compactMap { person in
            person.skills.first.flatMap { immigrantWorkplace(for: $0.skill) }
        })
        let existingWorkplaces = Set(world.buildings.map(\.type))
        let hasFarm = world.buildings.contains { $0.type == .farmPlants || $0.type == .farmAnimals }
        let workplaceTypes = BuildingType.allCases.filter { type in
            requiredWorkplaces.contains(type) && !existingWorkplaces.contains(type) &&
                !(type == .farmPlants && hasFarm)
        }

        var house = World.House(id: houseID, name: houseName, position: .init(x: 0, y: 0),
                                food: Balance.immigrantHouseFood, budget: Balance.immigrantHouseCoins)
        house.immigrantLanguage = immigrationLanguage
        house.immigrationDay = world.day
        house.level = level
        house.wood = Balance.immigrantHouseMaterial
        house.stone = Balance.immigrantHouseMaterial
        house.iron = Balance.immigrantHouseMaterial
        house.occupiedSince = now
        // Same composition as load normalization (migrateFoodInventories), so
        // a saved and reloaded immigrant house continues identically.
        house.foodInventory = .distributed(house.food, offset: Int(truncatingIfNeeded: houseID))

        var roads = Set(world.roads)
        var occupied = StarterLayout.waterCells.union(
            [world.main.position] + world.houses.map(\.position) + world.buildings.map(\.position) +
                world.gatherables.map(\.position))
        if let station = world.trainStation { occupied.insert(station.position) }
        var roadBlocked = occupied
        occupied.formUnion(world.squareCells)
        occupied.formUnion(world.squareFootpaths ?? [])
        roadBlocked.formUnion(world.squareCells)
        roadBlocked.formUnion(world.squareFootpaths ?? [])
        if world.squareFootpaths != nil {
            occupied.formUnion(StarterLayout.castleBuffer(around: world.main.position))
        }
        if let service = world.busService {
            occupied.formUnion(service.stationFootprint)
            roadBlocked.formUnion(service.stationFootprint)
        }
        if let hotel = world.hotel {
            occupied.insert(hotel.position)
            roadBlocked.insert(hotel.position)
        }
        if let project = world.firstMarketProject {
            occupied.insert(project.building.position)
            roadBlocked.insert(project.building.position)
        }
        for project in world.allConstructionProjects where project.isNew {
            occupied.insert(project.building.position)
            roadBlocked.insert(project.building.position)
        }
        guard let homeSite = world.immigrantSite(seed: world.seed, roads: roads,
                                                  occupied: occupied, roadBlocked: roadBlocked) else {
            return .failure(.noBuildingSite)
        }
        house.position = homeSite.position
        roads = homeSite.roads
        occupied.insert(homeSite.position)
        roadBlocked.insert(homeSite.position)

        let workplaceCost = projectMaterials(level: Balance.starterLevel, skill: Balance.minimumWorkSkill)
        let workplaceCoins = Balance.starterLevel * Balance.constructionCoinsPerLevel
        var workplaces: [World.Building] = []
        for type in workplaceTypes {
            guard house.budget >= workplaceCoins, house.wood >= workplaceCost.0,
                  house.iron >= workplaceCost.1, house.stone >= workplaceCost.2 else { continue }
            guard let site = world.immigrantSite(seed: world.seed, roads: roads,
                                                  occupied: occupied, roadBlocked: roadBlocked),
                  let name = BuildingNames.pick(type: type, language: world.language ?? .english,
                                                used: used, rng: &rng) else {
                return .failure(.noBuildingSite)
            }
            used.insert(name.lowercased())
            let (buildingID, idOverflow) = houseID.addingReportingOverflow(
                ID(family.count + workplaces.count + 1)
            )
            guard !idOverflow else { return .failure(.idExhausted) }
            var building = World.Building(id: buildingID,
                                          name: name, type: type, position: site.position)
            if type == .farmPlants {
                building.farmType = .grain
                building.farmStock = 0
                building.farmFoodInventory = FoodInventory()
            }
            house.budget -= workplaceCoins
            house.wood -= workplaceCost.0
            house.iron -= workplaceCost.1
            house.stone -= workplaceCost.2
            roads = site.roads
            occupied.insert(site.position)
            roadBlocked.insert(site.position)
            workplaces.append(building)
        }

        var stagedMarketDays = world.marketDays ?? []
        var marketPurchases: [ImmigrantMarketPurchase] = []
        var queenWoodUsed = 0, queenIronUsed = 0, queenStoneUsed = 0
        let houseConstruction = projectMaterials(level: level, skill: Balance.minimumWorkSkill)
        for (resource, required) in [
            (ResourceKind.wood, houseConstruction.0),
            (.iron, houseConstruction.1),
            (.stone, houseConstruction.2),
        ] {
            let stock: Int
            switch resource {
            case .wood: stock = world.queenWood
            case .iron: stock = world.queenIron
            case .stone: stock = world.queenStone
            default: return .failure(.invalidConstructionCost)
            }
            let used = min(stock, required)
            switch resource {
            case .wood: queenWoodUsed = used
            case .iron: queenIronUsed = used
            case .stone: queenStoneUsed = used
            default: break
            }
            var missing = required - used
            for dayIndex in stagedMarketDays.indices.sorted(by: {
                stagedMarketDays[$0].buildingID < stagedMarketDays[$1].buildingID
            }) where missing > 0 {
                guard let market = world.buildings.first(where: {
                    $0.id == stagedMarketDays[dayIndex].buildingID && $0.type == .market
                }) else { continue }
                for offerIndex in stagedMarketDays[dayIndex].offers.indices.sorted(by: {
                    stagedMarketDays[dayIndex].offers[$0].sellerID <
                        stagedMarketDays[dayIndex].offers[$1].sellerID
                }) where missing > 0 {
                    var offer = stagedMarketDays[dayIndex].offers[offerIndex]
                    guard offer.resource == resource, offer.remaining > 0, offer.price >= 0 else { continue }
                    let quantity = min(missing, offer.remaining)
                    let (paid, overflow) = quantity.multipliedReportingOverflow(by: offer.price)
                    guard !overflow, paid >= 0 else { return .failure(.invalidConstructionCost) }
                    offer.remaining -= quantity
                    offer.sold += quantity
                    offer.proceeds += paid
                    stagedMarketDays[dayIndex].offers[offerIndex] = offer
                    marketPurchases.append(.init(offer: offer, market: market, quantity: quantity, paid: paid))
                    missing -= quantity
                }
            }
        }

        let entityCount = 5 + workplaces.count
        let eventCount = marketPurchases.count + workplaces.count + 1
        let requiredIDs = ID(entityCount + eventCount)
        guard world.nextID > 0, world.nextID <= ID.max - requiredIDs else {
            return .failure(.idExhausted)
        }

        world.houses.append(house)
        world.registerQueenMoodBoost(durationMinutes: 360) // D-822: new house added
        world.people.append(contentsOf: people)
        world.buildings.append(contentsOf: workplaces)
        world.roads = StarterLayout.sorted(roads)
        world.nextID += ID(entityCount)
        world.rng = rng
        world.queenWood -= queenWoodUsed
        world.queenIron -= queenIronUsed
        world.queenStone -= queenStoneUsed
        world.marketDays = stagedMarketDays.isEmpty ? nil : stagedMarketDays
        for purchase in marketPurchases {
            recordSellerEarnings(sellerID: purchase.offer.sellerID, amount: purchase.paid)
            world.queenSpent += purchase.paid
            world.queenSpentToday += purchase.paid
            emitTrade(purchase.offer, quantity: purchase.quantity, buyer: nil, market: purchase.market)
        }
        world.queenEarned += workplaceCoins * workplaces.count
        for building in workplaces {
            emit(.buildingCompleted, severity: .normal, details: buildingFacts(building))
        }
        emit(.immigrationArrival, severity: .normal, details: [
            EventFact(key: "house", text: house.name, number: nil, entityID: house.id),
            EventFact(key: "residents", text: nil, number: family.count, entityID: nil),
        ])
        return .success(houseID)
    }

    private func immigrantWorkplace(for skill: Skill) -> BuildingType? {
        switch skill {
        case .woodWorking: return .woodWorker
        case .ironWorking: return .forge
        case .stoneWorking: return .stoneMasonry
        case .woodGathering: return .woodGathererOffice
        case .ironGathering: return .ironGathererOffice
        case .stoneGathering: return .stoneGathererOffice
        case .hunting: return .huntingOffice
        case .farming: return .farmPlants
        case .trading: return .market
        case .teaching: return .school
        case .buildingEfficiency, .cooking: return nil
        }
    }
}

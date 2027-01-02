import Foundation

extension GameEngine {
    func endWorkDay() {
        // D-632: XP is awarded at the actual work or lesson settlement.
        // Keep this entry point for older internal clients; there is no roll.
    }

    func recordDailyProduction(for personIndex: Int, resource: ResourceKind, amount: Int) {
        guard amount > 0 else { return }
        if resource == .food, let homeID = world.people[personIndex].homeID,
           let homeIndex = world.houses.firstIndex(where: { $0.id == homeID }),
           world.houses[homeIndex].foodProductionTrackingDay == world.day,
           let current = world.houses[homeIndex].foodProductionToday {
            let (total, overflow) = current.addingReportingOverflow(amount)
            guard !overflow else {
                world.simulationError = "Household food production overflow."
                return
            }
            world.houses[homeIndex].foodProductionToday = total
        }
        guard world.dailyDataDay == world.day,
              var production = world.people[personIndex].productionToday else { return }
        if let index = production.firstIndex(where: { $0.resource == resource }) {
            production[index].amount += amount
        } else {
            production.append(ResourceAmount(resource: resource, amount: amount))
            production.sort {
                (ResourceKind.allCases.firstIndex(of: $0.resource) ?? 0) <
                    (ResourceKind.allCases.firstIndex(of: $1.resource) ?? 0)
            }
        }
        world.people[personIndex].productionToday = production
    }

    func finishHouseholdFoodProductionDay() {
        for index in world.houses.indices {
            world.houses[index].foodProductionYesterday =
                world.houses[index].foodProductionTrackingDay == world.day
                ? world.houses[index].foodProductionToday : nil
            world.houses[index].foodProductionToday = 0
            world.houses[index].foodProductionTrackingDay = world.day + 1
        }
    }

    func finishBuildingUseDay() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for index in world.buildings.indices where world.buildings[index].type != .chickenCoop {
            let building = world.buildings[index]
            let used = (building.type == .farmPlants || building.type == .farmAnimals) ? building.farmWorkedDay == world.day : world.people.contains { person in
                guard !person.isDead else { return false }
                if person.hasGatheringErrandCredit(at: building.id, on: world.day) { return true }
                guard person.job?.buildingID == building.id else { return false }
                if building.type == .market { return person.job?.kind == .market && person.workedToday }
                if let gathered = person.afterSchoolGatheringWorked(day: world.day) { return gathered }
                return person.workedToday || (person.schoolAttendedToday ?? false)
            } || (building.type == .market && marketWasWorkedToday(building.id))
            if used {
                world.buildings[index].consecutiveActiveDays = (building.consecutiveActiveDays ?? 0) + 1
                world.buildings[index].consecutiveIdleDays = 0
            } else {
                world.buildings[index].consecutiveActiveDays = 0
                world.buildings[index].consecutiveIdleDays = (building.consecutiveIdleDays ?? 0) + 1
            }
        }
    }

    func replenishObjects() {
        var occupied = blockedCells.union(world.roads).union(world.gatherables.map(\.position))
        occupied.formUnion(world.squareCells)
        occupied.formUnion(world.squareFootpaths ?? [])
        occupied.formUnion(world.fairSiteClearance)
        if world.squareFootpaths != nil {
            occupied.formUnion(StarterLayout.castleBuffer(around: world.main.position))
        }
        if let service = world.busService { occupied.formUnion(service.stationFootprint) }
        for project in world.allConstructionProjects where project.isNew { occupied.insert(project.building.position) }
        for kind in WorkRules.ObjectKind.allCases {
            let count = world.gatherables.filter { $0.kind == kind }.count
            let additions = WorkRules.replenishment(existing: count, collected: world.collectedKinds.contains(kind), rng: &world.rng) ?? 0
            for _ in 0..<additions {
                var position: GridPoint
                repeat {
                    position = StarterLayout.resourcePosition(ordinal: world.resourceOrdinal, rng: &world.rng)
                    world.resourceOrdinal += 1
                } while occupied.contains(position)
                occupied.insert(position)
                let tree = kind == .tree ? drawFruitTree() : nil
                world.gatherables.append(World.Gatherable(id: world.nextID, kind: kind, position: position, fruitTree: tree))
                world.nextID += 1
            }
        }
        world.collectedKinds = []
    }

    func retryUnpaidFoodWagesIfFundable() {
        let unpaid = world.people.filter {
            hasPayableFoodWage($0)
        }
        guard !unpaid.isEmpty else { return }
        if world.strictness != .extremelyStrict {
            guard world.queenFood >= Balance.foodWage else { return }
        } else {
            let credits = world.foodWageCredits ?? []
            guard unpaid.contains(where: { person in
                guard let homeID = person.homeID,
                      world.houses.contains(where: { $0.id == homeID }) else { return false }
                return world.houses.filter { $0.id != homeID }.reduce(0) { total, house in
                    let credited = credits.first(where: { $0.houseID == house.id })?.amount ?? 0
                    return total + min(Balance.foodWage - total, max(0, house.food - credited))
                } >= Balance.foodWage
            }) else { return }
        }
        payWagesAndQueenDinner()
    }

    func payWagesAndQueenDinner() {
        if !(world.divineBuilderWageClaims ?? []).isEmpty {
            payWagesWithDivineBuilderClaims()
            return
        }
        let queenFirst = world.strictness == .veryStrict || world.strictness == .extremelyStrict
        func feedQueen() {
            if WorldCalendar.isFeastDay(day: world.day),
               purchaseFeastMeal(buyerID: world.main.id, buyerHouseID: nil,
                                 meal: .dinner, foodPoints: Balance.queenFoodPerDay,
                                 queenBuyer: true) {
                return
            }
            withdrawQueenFood(Balance.queenFoodPerDay / Balance.mealsPerDay, for: .dinner)
        }
        if world.queenDinnerPaidDay != world.day && queenFirst { feedQueen() }
        var recipients = world.people.indices.filter { index in
            let person = world.people[index]
            return !person.isDead && person.workedToday &&
                (person.job?.kind == .teacher || person.job?.kind == .builder) &&
                !(world.foodWagePaidIDs ?? []).contains(person.id)
        }
        recipients = wagePriorityOrder(recipients)
        for i in recipients {
            guard let home = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { continue }
            guard transferFoodWage(toHouse: home) != nil else {
                if world.failure != nil { return }
                continue
            }
            var paidIDs = world.foodWagePaidIDs ?? []
            paidIDs.append(world.people[i].id)
            world.foodWagePaidIDs = paidIDs
            collectDeferredWageTax(for: world.people[i].id)
        }
        if world.queenDinnerPaidDay != world.day {
            if !queenFirst { feedQueen() }
            world.queenDinnerPaidDay = world.day
        }
        var prohibitions = world.foodWageProhibitions ?? []
        recordFoodWageProhibitions(&prohibitions, choicesFinalized: true)
        world.foodWageProhibitions = prohibitions
    }
}

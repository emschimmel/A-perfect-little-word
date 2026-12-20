/// Saved accounting for an interrupted divine farm order.
struct ResidentFarmSettlement: Codable, Sendable {
    /// Food already collected from a farm and still travelling with the
    /// resident. Food remaining in farm stock is not included.
    var carriedFood: Int

    var carriedFoodInventory: FoodInventory? = nil

    /// Calendar day to which `skillWork` applies, independent of food transit.
    var skillWorkDay: Int

    /// First-work order within this resident's day. A skill can have begun
    /// work without yet qualifying for a day-end roll (for example, before
    /// a gatherer collects an object).
    var skillWork: [SkillWork]

    /// Gathered materials retained across later, differently typed work orders.
    /// Missing in saves written before gathering interruptions were supported.
    var carriedResources: [ResourceAmount]? = nil

    /// Legacy optional fields from earlier market interruption accounting.
    /// D-364 settles carried proceeds to the carrier's household on delivery.
    var carriedMarketProceeds: Int? = nil
    var marketProceedsHouseID: ID? = nil

    struct SkillWork: Codable, Sendable {
        var skill: Skill
        var qualifiesForRoll: Bool
        /// Most recent workplace at which this skill was worked. Nil denotes
        /// that the skill has not been worked at a workplace.
        var lastWorkplaceID: ID?
        /// Identifies the kind of work at that workplace for the existing
        /// crafting-building gain counter.
        var lastWorkplaceKind: World.WorkKind?
    }
}

    extension ResidentFarmSettlement {
        /// D-594: retain first-work ordering and replace only the last workplace.
        mutating func recordWork(
            day: Int, skill: Skill, qualifies: Bool,
            workplaceID: ID?, kind: World.WorkKind
        ) {
            if skillWorkDay != day {
                skillWorkDay = day
                skillWork = []
            }
            if let index = skillWork.firstIndex(where: { $0.skill == skill }) {
                skillWork[index].qualifiesForRoll = skillWork[index].qualifiesForRoll || qualifies
                if let workplaceID {
                    skillWork[index].lastWorkplaceID = workplaceID
                    skillWork[index].lastWorkplaceKind = kind
                }
            } else {
                skillWork.append(.init(
                    skill: skill, qualifiesForRoll: qualifies,
                    lastWorkplaceID: workplaceID,
                    lastWorkplaceKind: workplaceID == nil ? nil : kind
                ))
            }
        }
    }

    extension GameEngine {
        /// Preserve a gatherer's earned resources and skill history
        /// before validating a replacement order on the same isolated engine.
        func stageGatheringInterruption(residentID: ID, allowIndependentCargo: Bool = false) -> Bool {
            guard let i = world.people.firstIndex(where: { $0.id == residentID }),
                  let job = world.people[i].job, !job.finished,
                  let kind = job.kind.objectKind,
                  let home = world.houses.first(where: { $0.id == world.people[i].homeID })
            else { return false }
            let person = world.people[i]
            let order = job.divineGathering
            guard order != nil || (person.workedToday && person.collectedToday > 0) else { return false }
            guard !person.isDead, person.carriedAmount >= 0,
                  (person.carriedAmount == 0 && person.carriedResource == nil) ||
                    (person.carriedAmount > 0 && person.carriedResource == kind.resource),
                  person.collectedToday >= 0,
                  person.collectedToday == 0 || person.collectedKind == kind,
                  person.schoolAttendedToday != true,
                  person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
                  (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
                  (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
                  allowIndependentCargo || (person.carriedTools.isEmpty &&
                    person.carriedBricks == 0 && (person.carriedUpgradeWood ?? 0) == 0 &&
                    (person.carriedUpgradeIron ?? 0) == 0 && (person.carriedCraftStone ?? 0) == 0 &&
                    (person.carriedFarmItems ?? []).isEmpty && (person.carriedProducts ?? []).isEmpty &&
                    (person.carriedVisitorGifts ?? []).isEmpty),
                  person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
                  person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
                  !world.allMarketOffers.contains(where: { $0.sellerID == residentID })
            else { return false }
            if let journey = person.journey {
                guard [.workplace, .target, .exploration, .home].contains(journey.purpose),
                      journey.next >= 1, journey.next < journey.points.count,
                      journey.points[journey.next - 1] == person.position,
                      journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                      let duration = world.routeTimes(journey).steps.first, duration.isFinite,
                      duration > 0, journey.remainingOnEdge <= duration else { return false }
            } else if person.position == nil && order?.workStarted == true {
                return false
            }

            var settlement = person.residentFarmSettlement ??
                ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
            guard settlement.carriedFood >= 0 else { return false }
            var resources = settlement.carriedResources ?? []
            guard resources.allSatisfy({ $0.amount > 0 && [.wood, .iron, .stone].contains($0.resource) }),
                  Set(resources.map(\.resource)).count == resources.count else { return false }
            if person.carriedAmount > 0 {
                if kind.resource == .food {
                    let (amount, overflow) = settlement.carriedFood.addingReportingOverflow(person.carriedAmount)
                    guard !overflow else { return false }
                    settlement.carriedFood = amount
                    var foods = (settlement.carriedFoodInventory ?? .distributed(amount - person.carriedAmount))
                        .reconciled(to: amount - person.carriedAmount)
                    guard let carried = carriedFoodInventory(for: i), foods?.add(carried) == true else {
                        return false
                    }
                    foods = foods?.reconciled(to: amount)
                    guard let foods else { return false }
                    settlement.carriedFoodInventory = foods
                } else if let index = resources.firstIndex(where: { $0.resource == kind.resource }) {
                    let (amount, overflow) = resources[index].amount.addingReportingOverflow(person.carriedAmount)
                    guard !overflow else { return false }
                    resources[index].amount = amount
                } else {
                    guard [.wood, .iron, .stone].contains(kind.resource) else { return false }
                    resources.append(.init(resource: kind.resource, amount: person.carriedAmount))
                }
            }
            settlement.carriedResources = resources
            if (order?.workStarted == true || person.collectedToday > 0) &&
                (person.workedToday || person.collectedToday > 0) {
                settlement.recordWork(day: world.day, skill: job.kind.skill,
                                      qualifies: person.collectedToday > 0,
                                      workplaceID: job.buildingID, kind: job.kind)
            }
            world.people[i].residentFarmSettlement = settlement
            world.people[i].carriedResource = nil
            world.people[i].carriedAmount = 0
            world.people[i].carriedFoodInventory = nil
            world.people[i].workedToday = false
            world.people[i].collectedToday = 0
            world.people[i].collectedKind = nil
            world.people[i].position = person.position ?? home.position
            world.people[i].journey?.purpose = .workplace
            world.people[i].job?.divineGathering = nil
            return true
        }

        /// Normalize a divine farm job on an isolated engine. The caller must
        /// commit this world only after the replacement order succeeds.
        func stageFarmInterruption(residentID: ID, allowIndependentCargo: Bool = false) -> Bool {
            guard let i = world.people.firstIndex(where: { $0.id == residentID }),
                  let job = world.people[i].job, let order = job.divineFarm, job.kind == .farm,
                  let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return false }
            let person = world.people[i]
            guard !person.isDead, person.collectedToday == 0, person.schoolAttendedToday != true,
                  person.carriedAmount >= 0,
                  (person.carriedAmount == 0 && person.carriedResource == nil) ||
                    (person.carriedAmount > 0 && person.carriedResource == .food),
                  person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
                  (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
                  (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
                  person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
                  allowIndependentCargo || (person.carriedTools.isEmpty && person.carriedBricks == 0 &&
                    (person.carriedUpgradeWood ?? 0) == 0 && (person.carriedUpgradeIron ?? 0) == 0 &&
                    (person.carriedCraftStone ?? 0) == 0 && (person.carriedFarmItems ?? []).isEmpty &&
                    (person.carriedProducts ?? []).isEmpty && (person.carriedVisitorGifts ?? []).isEmpty),
                  person.visitorDeferredDinnerDay == nil,
                  !world.allMarketOffers.contains(where: { $0.sellerID == residentID }) else { return false }
            if order.lastWorkDay == nil && person.workedToday && world.workStateDay != world.day { return false }
            var settlement = person.residentFarmSettlement ??
                ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
            guard settlement.carriedFood >= 0 else { return false }
            let (food, overflow) = settlement.carriedFood.addingReportingOverflow(person.carriedAmount)
            guard !overflow else { return false }
            var foods = (settlement.carriedFoodInventory ?? .distributed(settlement.carriedFood))
                .reconciled(to: settlement.carriedFood)
            guard let carried = carriedFoodInventory(for: i), foods?.add(carried) == true else {
                return false
            }
            foods = foods?.reconciled(to: food)
            guard let foods else { return false }
            settlement.carriedFood = food
            settlement.carriedFoodInventory = foods
            if order.lastWorkDay == world.day ||
                (order.lastWorkDay == nil && world.workStateDay == world.day && person.workedToday) {
                settlement.recordWork(day: world.day, skill: .farming, qualifies: true,
                                      workplaceID: job.buildingID, kind: .farm)
            } else if settlement.skillWorkDay != world.day {
                settlement.skillWorkDay = world.day
                settlement.skillWork = []
            }
            if let journey = person.journey {
                guard person.position != nil,
                      journey.purpose == (job.finished ? .home : .workplace),
                      journey.next >= 1, journey.next < journey.points.count,
                      journey.points[journey.next - 1] == person.position,
                      journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                      let duration = world.routeTimes(journey).steps.first, duration.isFinite,
                      duration > 0, journey.remainingOnEdge <= duration else { return false }
                world.people[i].journey?.purpose = .workplace
            } else if job.finished {
                return false
            }
            world.people[i].residentFarmSettlement = settlement
            world.people[i].carriedResource = nil
            world.people[i].carriedAmount = 0
            world.people[i].carriedFoodInventory = nil
            world.people[i].workedToday = false
            world.people[i].visitorReturningHome = nil
            world.people[i].divineSleeping = nil
            world.people[i].position = person.position ?? home.position
            world.people[i].job = World.Job(kind: .farm, buildingID: job.buildingID, skill: job.skill)
            return true
        }

        /// No-op for residents outside farm-interruption accounting.
        func recordFarmSettlementWork(_ i: Int, job: World.Job, qualifies: Bool) {
            guard var settlement = world.people[i].residentFarmSettlement else { return }
            settlement.recordWork(day: world.day, skill: job.kind.skill,
                                  qualifies: qualifies, workplaceID: job.buildingID, kind: job.kind)
            world.people[i].residentFarmSettlement = settlement
        }

        /// Stage a food delivery without partially changing the household.
        func canDeliverFarmSettlement(_ i: Int, houseIndex h: Int) -> Bool {
            let person = world.people[i]
            let food = person.residentFarmSettlement?.carriedFood ?? 0
            guard food >= 0 else { return false }
            let proceeds = person.residentFarmSettlement?.carriedMarketProceeds ?? 0
            guard proceeds >= 0 else { return false }
            if proceeds > 0 {
                let house = world.houses[h]
                guard house.budget >= 0, (house.housingTaxDebt ?? 0) >= 0 else { return false }
                let repayment = min(proceeds, house.housingTaxDebt ?? 0)
                guard !house.budget.addingReportingOverflow(proceeds - repayment).overflow,
                      !world.queenEarned.addingReportingOverflow(repayment).overflow else { return false }
            }
            let resources = person.residentFarmSettlement?.carriedResources ?? []
            guard resources.allSatisfy({ $0.amount > 0 && [.wood, .iron, .stone].contains($0.resource) }),
                  Set(resources.map(\.resource)).count == resources.count,
                  let house = houseByAddingVisitorGifts(person.carriedVisitorGifts ?? [], to: world.houses[h])
            else { return false }
            for kind in [ResourceKind.food, .wood, .iron, .stone] {
                let stock: Int
                switch kind {
                case .food: stock = house.food
                case .wood: stock = house.wood
                case .iron: stock = house.iron
                case .stone: stock = house.stone
                case .luxury: return false
                }
                let retained = kind == .food ? food : (resources.first { $0.resource == kind }?.amount ?? 0)
                guard stock >= 0 else { return false }
                let (subtotal, overflow) = stock.addingReportingOverflow(retained)
                guard !overflow else { return false }
                if person.carriedResource == kind {
                    guard person.carriedAmount >= 0,
                          !subtotal.addingReportingOverflow(person.carriedAmount).overflow else { return false }
                }
            }
            return true
        }

        func deliverFarmSettlement(_ i: Int, houseIndex h: Int) {
            if let proceeds = world.people[i].residentFarmSettlement?.carriedMarketProceeds,
               proceeds > 0 {
                creditHouseholdBudget(houseID: world.houses[h].id, amount: proceeds)
                world.people[i].residentFarmSettlement?.carriedMarketProceeds = nil
            }
            let amount = world.people[i].residentFarmSettlement?.carriedFood ?? 0
            let foods = (world.people[i].residentFarmSettlement?.carriedFoodInventory ??
                .distributed(amount)).reconciled(to: amount)
            guard let foods, addFood(foods, toHouse: h) else {
                world.simulationError = "Cannot deliver interrupted food to house \(world.houses[h].id)."
                return
            }
            for item in world.people[i].residentFarmSettlement?.carriedResources ?? [] {
                switch item.resource {
                case .wood: world.houses[h].wood += item.amount
                case .iron: world.houses[h].iron += item.amount
                case .stone: world.houses[h].stone += item.amount
                case .food, .luxury: break // Validated by canDeliverFarmSettlement.
                }
            }
            world.people[i].residentFarmSettlement?.carriedFood = 0
            world.people[i].residentFarmSettlement?.carriedFoodInventory = FoodInventory()
            world.people[i].residentFarmSettlement?.carriedResources = nil
            world.people[i].residentFarmSettlement?.marketProceedsHouseID = nil
        }
    }

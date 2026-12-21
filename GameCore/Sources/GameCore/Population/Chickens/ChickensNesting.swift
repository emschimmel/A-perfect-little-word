import Foundation

extension GameEngine {
    func migrateChickenNestSchedulesIfNeeded() {
        for c in world.coops.indices where world.coops[c].layingPlans == nil {
            prepareChickenLaying(c)
            for hen in world.coops[c].animals.filter({ $0.kind == .hen }).sorted(by: { $0.id < $1.id }) {
                rollChickenLaying(c, henID: hen.id, day: world.day, manual: false)
                rollChickenLaying(c, henID: hen.id, day: world.day + 1, manual: false)
            }
            advanceChickenNests(c, advanceTravel: false)
        }
    }

    func beginChickenNestVisitsAtCurrentTime() {
        for c in world.coops.indices { advanceChickenNests(c, advanceTravel: false) }
    }

    func advanceCoops() {
        for c in world.coops.indices {
            matureChicks(c)
            guard world.failure == nil else { return }
        }
        keepBroodingFamiliesInside()
        for c in world.coops.indices {
            prepareChickenLaying(c)
            for hen in world.coops[c].animals.filter({ $0.kind == .hen }).sorted(by: { $0.id < $1.id }) {
                rollChickenLaying(c, henID: hen.id, day: world.day, manual: false)
                rollChickenLaying(c, henID: hen.id, day: world.day + 1, manual: false)
            }
            advanceChickenNests(c)
        }
        if world.minute == Balance.sunriseMinute { beginChickenForaging() }
        if world.minute > Balance.sunriseMinute && world.minute < Balance.sunsetMinute {
            for c in world.coops.indices where !(world.coops[c].foragingGroups ?? []).isEmpty {
                if world.coops[c].nextForagingMoveMinute == nil { scheduleChickenMove(c) }
                if let next = world.coops[c].nextForagingMoveMinute, world.minute >= next {
                    moveForagingGroup(c)
                    scheduleChickenMove(c)
                }
            }
        }
        if world.minute == Balance.sunsetMinute {
            for c in world.coops.indices {
                world.coops[c].foragingGroups?.removeAll { $0.nestJourney == nil }
                world.coops[c].nextForagingMoveMinute = nil
            }
        }
        for c in world.coops.indices {
            let due = world.coops[c].collections.filter { $0.minute <= world.minute }
                .sorted { $0.minute == $1.minute ? $0.id < $1.id : $0.minute < $1.minute }
            for visit in due {
                guard let i = world.people.firstIndex(where: { $0.id == visit.id && !$0.isDead && $0.kind == .adult }),
                      let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                      let coop = world.buildings.first(where: { $0.id == world.coops[c].buildingID }),
                      let outward = route(home.position, coop.position), let back = route(coop.position, home.position),
                      world.minute + Int(ceil(outward.minutes)) + Int(ceil(back.minutes)) <= Balance.dinnerMinute else {
                    world.coops[c].collections.removeAll { $0.id == visit.id }
                    continue
                }
                guard world.people[i].position == nil, world.people[i].journey == nil,
                      world.people[i].job == nil || world.people[i].job?.finished == true else { continue }
                world.coops[c].collections.removeAll { $0.id == visit.id }
                world.people[i].position = home.position
                if world.people[i].job == nil {
                    var job = World.Job(kind: .errand, buildingID: nil, skill: 0)
                    job.finished = true
                    world.people[i].job = job
                }
                send(i, to: coop.position, purpose: .eggs, target: coop.id)
            }
        }
    }

    func collectEggs(_ i: Int, coopID: ID) {
        guard let c = world.coops.firstIndex(where: { $0.buildingID == coopID }),
              let home = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return }
        let eggs = world.coops[c].eggs.filter { $0.broodyHenID == nil && $0.blockedByHenID == nil }.sorted { $0.id < $1.id }.prefix(Balance.eggsPerCollection)
        let ids = Set(eggs.map(\.id))
        let coopFood = world.coops[c].foodStock ?? 0
        guard coopFood >= 0 else {
            world.simulationError = "Invalid chicken coop food stock."
            return
        }
        let taken = min(coopFood, Balance.coopFoodPerCollection)
        let (eggFood, eggOverflow) = ids.count.multipliedReportingOverflow(by: Balance.eggFood)
        let (amount, overflow) = eggFood.addingReportingOverflow(taken)
        let (newFood, houseOverflow) = world.houses[home].food.addingReportingOverflow(amount)
        let houseFoods = (world.houses[home].foodInventory ?? .distributed(world.houses[home].food))
            .reconciled(to: world.houses[home].food)
        let coopFoods = (world.coops[c].foodInventory ?? FoodInventory(amounts: coopFood > 0
            ? [FoodAmount(kind: .chickenLegs, quantity: coopFood)] : []))
            .reconciled(to: coopFood, addingMissingAs: .chickenLegs)
        guard !eggOverflow, !overflow, !houseOverflow,
              var updatedHouseFoods = houseFoods, var updatedCoopFoods = coopFoods,
              updatedCoopFoods.amounts.allSatisfy({ $0.kind == .chickenLegs }),
              updatedCoopFoods.remove(taken, of: .chickenLegs),
              updatedHouseFoods.add(taken, of: .chickenLegs),
              updatedHouseFoods.add(eggFood, of: .eggs) else {
            world.simulationError = "Chicken coop collection exceeds food capacity."
            return
        }
        world.houses[home].food = newFood
        world.houses[home].foodInventory = updatedHouseFoods
        world.coops[c].foodStock = coopFood - taken
        world.coops[c].foodInventory = updatedCoopFoods
        world.coops[c].eggs.removeAll { ids.contains($0.id) }
        for egg in eggs {
            emit(.coopLifecycle, severity: .low, person: world.people[i], details: coopFacts(c, action: "collected", eggID: egg.id))
        }
        send(i, to: world.houses[home].position, purpose: .home)
    }
}

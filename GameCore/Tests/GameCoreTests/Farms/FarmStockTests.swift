import Foundation
import Testing
@testable import GameCore

@Suite struct FarmStockTests {
    private func fixture() -> GameEngine {
        var world = World(seed: 77)
        world.minute = Balance.workStartMinute
        let id = world.nextID
        let position = GridPoint(x: world.houses[0].position.x + 3, y: world.houses[0].position.y)
        world.buildings.append(.init(id: id, name: "Farm", type: .farmPlants, position: position))
        world.nextID += 1
        for i in 0..<2 {
            world.people[i].position = position
            world.people[i].journey = nil
            world.people[i].job = .init(kind: .farm, buildingID: id, skill: 1,
                                        output: 10, returnMinute: Balance.workStartMinute + 10)
        }
        return GameEngine(world: world)
    }

    @Test func legacyTypeIsSeededWithoutConsumingRNG() throws {
        let a = fixture()
        let farm = try #require(a.world.buildings.last)
        #expect(farm.farmType?.buildingType == .farmPlants)
        let rng = a.world.rng
        var legacy = a.world
        legacy.buildings[legacy.buildings.count - 1].farmType = nil
        let b = GameEngine(world: legacy)
        #expect(b.world.rng == rng)
        #expect(b.world.buildings.last?.farmType == farm.farmType)
    }

    @Test func sheepWoolAccumulatesAcrossReloadAndFarmTypeChanges() throws {
        let engine = fixture()
        let farmID = try #require(engine.world.buildings.last?.id)
        #expect(engine.setFarmType(buildingID: farmID, type: .sheep))
        let index = try #require(engine.world.buildings.firstIndex { $0.id == farmID })
        #expect(engine.addFarmFood(7, building: index, person: 0))
        #expect(engine.world.buildings[index].farmWool == 0)
        #expect(engine.world.buildings[index].farmWoolRemainder == 7)
        #expect(engine.setFarmType(buildingID: farmID, type: .cows))
        #expect(engine.addFarmFood(15, building: index, person: 0))
        #expect(engine.world.buildings[index].farmWoolRemainder == 7)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFarmType(buildingID: farmID, type: .sheep))
        #expect(restored.addFarmFood(15, building: index, person: 0))
        #expect(restored.world.buildings[index].farmWool == 2)
        #expect(restored.world.buildings[index].farmWoolRemainder == 2)
        #expect(restored.world.buildings[index].farmStock == 37)
    }

    @Test func sheepWoolTravelsAndIsStoredExactlyOnceAfterReload() throws {
        let engine = fixture()
        let farmID = try #require(engine.world.buildings.last?.id)
        #expect(engine.setFarmType(buildingID: farmID, type: .sheep))
        for minute in 1...10 {
            engine.world.minute = Balance.workStartMinute + minute
            engine.advanceFarmWorkMinute()
        }
        #expect(engine.world.buildings.last?.farmWool == 2)
        engine.advanceWorkMinute()
        #expect(engine.world.buildings.last?.farmWool == 0)
        #expect(engine.world.people[0].carriedWool == 2)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        let houseID = try #require(restored.world.people[0].homeID)
        let houseIndex = try #require(restored.world.houses.firstIndex { $0.id == houseID })
        restored.world.people[0].position = restored.world.houses[houseIndex].position
        restored.world.people[0].journey = nil
        restored.arriveHome(0, allowErrand: false)
        #expect(restored.world.failure == nil)
        #expect(restored.world.houses[houseIndex].wool == 2)
        #expect(restored.world.people[0].carriedWool == nil)
        #expect(restored.snapshot.houses.first { $0.id == houseID }?.visitorHouseStock?.quantity(of: .wool) == 2)
        let reloaded = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(restored.world)))
        #expect(reloaded.world.houses[houseIndex].wool == 2)
    }

    @Test func woolOverflowDoesNotPartiallyProduceFood() throws {
        let engine = fixture()
        let farmID = try #require(engine.world.buildings.last?.id)
        #expect(engine.setFarmType(buildingID: farmID, type: .sheep))
        let index = try #require(engine.world.buildings.firstIndex { $0.id == farmID })
        engine.world.buildings[index].farmWool = Int.max
        engine.world.buildings[index].farmWoolRemainder = 9
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(engine.world.buildings[index])
        #expect(!engine.addFarmFood(1, building: index, person: 0))
        #expect(try encoder.encode(engine.world.buildings[index]) == before)
    }

    @Test func carriedWoolIsDeliveredOnceOnDeath() throws {
        let engine = fixture()
        let houseID = try #require(engine.world.people[0].homeID)
        let house = try #require(engine.world.houses.firstIndex { $0.id == houseID })
        engine.world.people[0].carriedWool = 3
        #expect(engine.handleDeathInventory(0))
        #expect(engine.world.houses[house].wool == 3)
        #expect(engine.world.people[0].carriedWool == nil)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.handleDeathInventory(0))
        #expect(restored.world.houses[house].wool == 3)
    }

    @Test func woolCollectionOverflowLeavesFarmAndCarrierUnchanged() throws {
        let engine = fixture()
        let farmID = try #require(engine.world.buildings.last?.id)
        let index = try #require(engine.world.buildings.firstIndex { $0.id == farmID })
        #expect(engine.setFarmType(buildingID: farmID, type: .sheep))
        #expect(engine.addFarmFood(10, building: index, person: 0))
        engine.world.people[0].carriedWool = Int.max
        #expect(!engine.collectFarmProduce(building: index, person: 0))
        #expect(engine.world.buildings[index].farmStock == 10)
        #expect(engine.world.buildings[index].farmWool == 1)
        #expect(engine.world.people[0].carriedWool == Int.max)
        #expect(engine.world.people[0].carriedAmount == 0)
    }

    @Test func simultaneousProgressSaveChangeAndCollection() throws {
        let engine = fixture()
        let farmID = try #require(engine.world.buildings.last?.id)
        let before = try #require(engine.snapshot.resourceTotals.first { $0.resource == .food }?.amount)
        for minute in 1...5 {
            engine.world.minute = Balance.workStartMinute + minute
            engine.advanceFarmWorkMinute()
        }
        #expect(engine.world.buildings.last?.farmStock == 10)
        #expect(engine.snapshot.resourceTotals.first { $0.resource == .food }?.amount == before + 10)
        #expect(engine.setFarmType(buildingID: farmID, type: .cows))
        #expect(engine.world.buildings.last?.farmStock == 10)
        #expect(engine.snapshot.buildings.first { $0.id == farmID }?.farmType == .cows)
        #expect(engine.snapshot.buildings.first { $0.id == farmID }?.type == .farmAnimals)
        #expect(!engine.setFarmType(buildingID: engine.world.main.id, type: .corn))
        let data = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: data))
        for minute in 6...10 {
            for e in [engine, restored] {
                e.world.minute = Balance.workStartMinute + minute
                e.advanceFarmWorkMinute()
            }
        }
        #expect(engine.world.buildings.last?.farmStock == 20)
        engine.advanceWorkMinute()
        restored.advanceWorkMinute()
        #expect(engine.world.buildings.last?.farmStock == 0)
        #expect(engine.world.people[0].carriedAmount == 20)
        #expect(engine.world.people[1].carriedAmount == 0)
        #expect(engine.snapshot.resourceTotals.first { $0.resource == .food }?.amount == before + 20)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
    }

    @Test func interruptionAndCollapseLoseOnlyUncollectedStock() throws {
        let engine = fixture()
        for minute in 1...5 {
            engine.world.minute = Balance.workStartMinute + minute
            engine.advanceFarmWorkMinute()
        }
        let id = try #require(engine.world.buildings.last?.id)
        engine.world.people[0].job = nil
        engine.world.people[1].job = nil
        #expect(engine.world.buildings.last?.farmStock == 10)
        engine.finishFarmCareDay()
        #expect(engine.world.buildings.last?.unusedDays == 0)
        engine.world.day += 1
        engine.finishFarmCareDay()
        #expect(engine.world.buildings.last?.unusedDays == 1)
        let before = try #require(engine.snapshot.resourceTotals.first { $0.resource == .food }?.amount)
        for day in 2..<Balance.farmUnusedDaysBeforeCollapse {
            engine.world.day += 1
            engine.finishFarmCareDay()
            #expect(engine.world.buildings.contains { $0.id == id })
            #expect(engine.world.buildings.last?.unusedDays == day)
        }
        engine.world.day += 1
        engine.finishFarmCareDay()
        #expect(!engine.world.buildings.contains { $0.id == id })
        #expect(engine.world.events.contains { event in
            event.kind == .buildingCollapse &&
            event.facts.contains { $0.key == "building" && $0.entityID == id } &&
            event.facts.contains { $0.key == "buildingType" && $0.text == BuildingType.farmPlants.rawValue }
        })
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        #expect(restored.events == engine.world.events)
        #expect(engine.snapshot.resourceTotals.first { $0.resource == .food }?.amount == before - 10)
    }

    @Test func engineAdvancementCreditsAndDelivers() throws {
        let engine = fixture()
        let id = try #require(engine.world.buildings.last?.id)
        engine.advance(minutes: 5)
        #expect(engine.snapshot.buildings.first { $0.id == id }?.farmStock == 70)
        #expect(engine.snapshot.buildings.first { $0.id == id }?.producedToday?.first?.amount == 70)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: 5)
        restored.advance(minutes: 5)
        #expect(engine.snapshot.buildings.first { $0.id == id }?.farmStock == 0)
        #expect(engine.world.people[0].carriedAmount == 140)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
    }

    @Test func interruptedStockIsCollectedByNextFinisher() throws {
        let engine = fixture()
        for minute in 1...5 {
            engine.world.minute = Balance.workStartMinute + minute
            engine.advanceFarmWorkMinute()
        }
        engine.world.people[0].job = nil
        for minute in 6...10 {
            engine.world.minute = Balance.workStartMinute + minute
            engine.advanceFarmWorkMinute()
        }
        #expect(engine.world.buildings.last?.farmStock == 15)
        engine.advanceWorkMinute()
        #expect(engine.world.people[1].carriedAmount == 15)
        #expect(engine.world.buildings.last?.farmStock == 0)
    }

    @Test func newlyBuiltFarmsChooseFromAllTypes() throws {
        var observed: Set<FarmType> = []
        for seed: UInt64 in 1...128 {
            let engine = GameEngine(seed: seed)
            engine.world.queenWood = 100
            engine.world.queenIron = 100
            engine.world.queenStone = 100
            let project = try #require(engine.prepareCapacityProject(.farm, builderLevel: 1, reachable: { _ in true }))
            let type = try #require(project.building.farmType)
            observed.insert(type)
            #expect(project.building.type == type.buildingType)
        }
        #expect(observed == Set(FarmType.allCases))
    }

    @Test func constructionAndUpgradeProjectsTrackTypeEdits() throws {
        let engine = fixture()
        let farm = try #require(engine.world.buildings.last)
        engine.world.constructionProject = .init(building: farm, isNew: false, targetLevel: 2,
                                                  payerHouseID: nil, wood: 0, iron: 0, masonry: 0)
        #expect(engine.setFarmType(buildingID: farm.id, type: .pigs))
        #expect(engine.world.constructionProject?.building.farmType == .pigs)
        #expect(engine.world.buildings.last?.farmType == .pigs)
        var newFarm = farm
        newFarm.id += 1000
        engine.world.constructionProject = .init(building: newFarm, isNew: true, targetLevel: 1,
                                                  payerHouseID: nil, wood: 0, iron: 0, masonry: 0)
        #expect(engine.setFarmType(buildingID: newFarm.id, type: .corn))
        #expect(engine.world.constructionProject?.building.farmType == .corn)
        #expect(engine.world.constructionProject?.building.type == .farmPlants)
    }

    @Test func lateRoutedFarmerProducesFullOutputAndDeliversAfterReload() throws {
        var world = World(seed: 77)
        world.minute = Balance.workStartMinute
        world.coops = []
        world.cats = []
        world.mice = []
        let home = world.houses[0].position
        let farmID = world.nextID
        let destination = GridPoint(x: home.x + 5, y: home.y + 2)
        world.buildings.append(.init(id: farmID, name: "Routed", type: .farmPlants, position: destination))
        world.nextID += 1
        for i in world.people.indices { world.people[i].job = nil }
        world.people[0].position = home
        world.people[0].journey = nil
        let engine = GameEngine(world: world)
        let outward = try #require(engine.route(home, destination))
        let back = try #require(engine.route(destination, home))
        #expect(outward.minutes > 1)
        let departure = Balance.dinnerMinute - Int(ceil(back.minutes))
        let output = try #require(WorkRules.output(.farm, effectiveSkill: 1, buildingLevel: 1, mainBuildingLevel: 1))
        engine.world.people[0].job = .init(kind: .farm, buildingID: farmID, skill: 1,
                                           output: output, returnMinute: departure)
        engine.send(0, to: destination, purpose: .workplace)
        while engine.world.people[0].journey != nil && engine.world.minute < departure {
            engine.advance(minutes: 1)
        }
        let started = try #require(engine.world.people[0].job?.farmStartMinute)
        #expect(started > Double(Balance.workStartMinute))
        #expect(started < Double(engine.world.minute))
        let halfMinute = Int((started + Double(departure)) / 2)
        engine.advance(minutes: halfMinute - engine.world.minute)
        let worked = try #require(engine.world.people[0].job?.farmElapsedMinutes)
        let expected = Int((Double(output) * worked / (Double(departure) - started)).rounded(.down))
        #expect(engine.world.buildings.last?.farmStock == expected)
        #expect(expected > 0 && expected < output)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let houseFood = engine.world.houses[0].food
        engine.advance(minutes: departure - engine.world.minute)
        restored.advance(minutes: departure - restored.world.minute)
        #expect(engine.world.people[0].carriedAmount == output)
        #expect(engine.world.buildings.last?.farmStock == 0)
        #expect(engine.world.houses[0].food == houseFood)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        restored.advance(minutes: Balance.dinnerMinute - restored.world.minute)
        #expect(engine.world.people[0].carriedAmount == 0)
        // Dinner follows the arrival, and this household has two adults.
        #expect(engine.world.houses[0].food == houseFood + output - Balance.adultFoodPerDay)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
    }

    @Test func interruptedWorkOnlyCreditsTimeAtFarm() throws {
        let engine = fixture()
        engine.world.people[1].job = nil
        engine.advance(minutes: 4)
        engine.world.people[0].position = engine.world.houses[0].position
        engine.advance(minutes: 3)
        engine.world.people[0].position = engine.world.buildings.last?.position
        engine.advance(minutes: 3)
        #expect(engine.world.people[0].carriedAmount == 49)
    }

    @Test func legacyFarmProgressPreservesExistingStock() throws {
        let engine = fixture()
        engine.world.people[1].job = nil
        engine.advance(minutes: 4)
        engine.world.people[0].job?.farmWorkMinutes = 4
        engine.world.people[0].job?.farmStartMinute = nil
        engine.world.people[0].job?.farmElapsedMinutes = nil
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.buildings.last?.farmStock == 28)
        restored.advance(minutes: 6)
        #expect(restored.world.people[0].carriedAmount == 70)
    }

    @Test func oldSaveWithoutFarmTrackingStartsOnLoad() {
        let engine = fixture()
        engine.world.people[1].job = nil
        engine.world.minute = Balance.workStartMinute + 4
        let restored = GameEngine(world: engine.world)
        #expect(restored.world.buildings.last?.farmStock == 0)
        restored.advance(minutes: 6)
        #expect(restored.world.people[0].carriedAmount == 70)
    }

    @Test func lateArrivalIsCreditedBeforeSimultaneousDeparture() throws {
        let engine = fixture()
        let farm = try #require(engine.world.buildings.last)
        engine.world.minute = Balance.workStartMinute + 9
        engine.world.people[0].job?.farmStartMinute = Double(Balance.workStartMinute)
        engine.world.people[0].job?.farmElapsedMinutes = 9
        engine.world.people[0].job?.farmCreditedOutput = 63
        engine.world.buildings[engine.world.buildings.count - 1].farmStock = 63
        let start = engine.world.houses[0].position
        engine.world.people[1].position = start
        engine.world.people[1].journey = .init(purpose: .workplace, points: [start, farm.position],
                                               remainingOnEdge: 0.5)
        engine.advance(minutes: 1)
        #expect(engine.world.people[0].carriedAmount == 140)
        #expect(engine.world.people[1].carriedAmount == 0)
        #expect(engine.world.buildings.last?.farmStock == 0)
    }

    @Test func farmerWhoDidNotWorkDoesNotCollectStock() throws {
        let engine = fixture()
        engine.world.people[1].job = nil
        engine.world.buildings[engine.world.buildings.count - 1].farmStock = 5
        engine.world.minute = Balance.workStartMinute + 9
        let farm = try #require(engine.world.buildings.last)
        let start = engine.world.houses[0].position
        engine.world.people[0].position = start
        engine.world.people[0].journey = .init(purpose: .workplace, points: [start, farm.position],
                                               remainingOnEdge: 1)
        engine.advance(minutes: 1)
        #expect(engine.world.people[0].carriedAmount == 0)
        #expect(engine.world.buildings.last?.farmStock == 5)
    }

    @Test(arguments: [true, false])
    func collapseCancelsOnlyMatchingUpgradeAndKeepsPaidMaterialsSpent(active: Bool) throws {
        let engine = fixture()
        let farmIndex = engine.world.buildings.count - 1
        engine.world.buildings[farmIndex].unusedDays = Balance.farmUnusedDaysBeforeCollapse - 1
        engine.world.buildings[farmIndex].farmStock = 9
        engine.world.queenWood = 100
        engine.world.queenIron = 100
        engine.world.queenBricks = 100
        engine.world.queenFences = 2
        engine.world.queenGrindingStones = 2
        let farm = engine.world.buildings[farmIndex]
        var upgrade = World.ConstructionProject(building: farm, isNew: false, targetLevel: 15,
                                                 payerHouseID: nil, wood: 3, iron: 4, masonry: 5)
        upgrade.workUnits = Balance.builderBaseWorkUnits
        #expect(engine.payProject(upgrade))
        let otherBuilding = try #require(engine.world.buildings.first { $0.type == .school })
        let other = World.ConstructionProject(building: otherBuilding, isNew: false, targetLevel: 2,
                                              payerHouseID: nil, wood: 0, iron: 0, masonry: 0)
        engine.world.constructionProject = active ? upgrade : other
        engine.world.deferredConstructionProject = active ? other : upgrade
        engine.finishFarmCareDay()
        #expect(!engine.world.buildings.contains { $0.id == farm.id })
        #expect(engine.world.constructionProject?.building.id == other.building.id)
        #expect(engine.world.deferredConstructionProject == nil)
        #expect(engine.world.queenWood == 97)
        #expect(engine.world.queenIron == 96)
        #expect(engine.world.queenBricks == 95)
        #expect(engine.world.queenFences == 1)
        #expect(engine.world.queenGrindingStones == 1)
        engine.finishConstructionDay()
        #expect(engine.world.constructionProject?.building.id == other.building.id)
        #expect(!engine.world.events.contains { $0.kind == .buildingUpgradeCompleted && $0.facts.contains { $0.entityID == farm.id } })
    }

    @Test func legacyFarmWithTypeButNoStockRecoversAndProducesFood() throws {
        let engine = fixture()
        let farmID = try #require(engine.world.buildings.last?.id)
        #expect(engine.setFarmType(buildingID: farmID, type: .grain))
        let index = engine.world.buildings.count - 1
        engine.world.buildings[index].farmStock = nil
        engine.world.buildings[index].farmFoodInventory = nil
        engine.world.buildings[index].farmFoodClaims = nil
        engine.world.simulationError = "Farm food inventory overflow at building \(farmID)."
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.failure == nil)
        #expect(restored.world.buildings[index].farmStock == 0)
        #expect(restored.world.buildings[index].farmFoodInventory == FoodInventory())
        for minute in 1...10 {
            restored.world.minute = Balance.workStartMinute + minute
            restored.advanceFarmWorkMinute()
        }
        #expect(restored.world.failure == nil)
        #expect(restored.world.buildings[index].farmStock == 20)
        restored.advanceWorkMinute()
        #expect(restored.world.buildings[index].farmStock == 0)
        #expect(restored.world.people[0].carriedAmount == 20)
    }

    @Test func farmInventoryFailureRecoveryKeepsGenuineInconsistency() throws {
        let engine = fixture()
        let farmID = try #require(engine.world.buildings.last?.id)
        let index = engine.world.buildings.count - 1
        let homeID = try #require(engine.world.people[0].homeID)
        engine.world.buildings[index].farmStock = 0
        engine.world.buildings[index].farmFoodInventory = FoodInventory()
        engine.world.buildings[index].farmFoodClaims = [.init(
            houseID: homeID, inventory: FoodInventory(amounts: [.init(kind: .bread, quantity: 5)]))]
        engine.world.simulationError = "Farm food inventory overflow at building \(farmID)."
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.failure == "Farm food inventory overflow at building \(farmID).")
    }

    @Test func hundredDayFarmSoak() {
        for seed: UInt64 in [1, 12, 42, 1337] {
            let engine = GameEngine(seed: seed)
            for _ in 0..<100 where !engine.world.gameOver && engine.world.failure == nil {
                engine.advance(minutes: Balance.minutesPerDay)
                #expect(engine.world.buildings.allSatisfy { ($0.farmStock ?? 0) >= 0 })
                #expect(engine.snapshot.resourceTotals.allSatisfy { $0.amount >= 0 })
            }
            print("FARM-SOAK seed=\(seed) day=\(engine.world.day) alive=\(engine.world.people.filter { !$0.isDead }.count) farms=\(engine.workplaceBuildings(.farm).count) gameOver=\(engine.world.gameOver) failure=\(engine.world.failure ?? "none")")
        }
    }
}

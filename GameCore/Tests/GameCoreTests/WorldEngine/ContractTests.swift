import Foundation
import Testing
@testable import GameCore

@Suite struct ContractTests {
    @Test func v96SouvenirStallNameIsOptionalAndValidated() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.fair?.souvenirStallName = "Souvenirs"
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: data)
        #expect(decoded.fair?.souvenirStallName == "Souvenirs")
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var fair = try #require(object["fair"] as? [String: Any])
        fair["souvenirStallName"] = "   "
        object["fair"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        }
        fair.removeValue(forKey: "souvenirStallName")
        object["fair"] = fair
        let old = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.fair?.souvenirStallName == nil)
    }

    @Test func v96FairPricesAndVisitorCountsValidateAndV95RemainsReadable() throws {
        let snapshot = MockWorldSnapshot.make()
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        var fair = try #require(object["fair"] as? [String: Any])
        #expect(fair["admissionPrice"] as? Int == Balance.fairAdmissionPrice)
        fair["parkVisitorsTotal"] = -1
        object["fair"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        }
        fair.removeValue(forKey: "parkVisitorsTotal")
        fair.removeValue(forKey: "admissionPrice")
        fair.removeValue(forKey: "admissionPriceMinimum")
        fair.removeValue(forKey: "admissionPriceMaximum")
        object["fair"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        }
        object["schemaVersion"] = 95
        let old = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.fair?.admissionPrice == nil)
        #expect(old.fair?.parkVisitorsTotal == nil)
    }

    @Test func souvenirEditionSnapshotIsValidatedAndV93RemainsReadable() throws {
        var world = World(seed: 2)
        world.day = 61
        var fairState = FairState()
        fairState.decideEdition(startDay: 61, residentCount: 20)
        world.fairState = fairState
        let snapshot = GameEngine(world: world).snapshot
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        var fair = try #require(object["fair"] as? [String: Any])
        var sales = try #require(fair["souvenirSales"] as? [String: Any])
        #expect(snapshot.fair?.souvenirSales?.edition?.startDay == 61)

        sales["edition"] = ["startDay": 62, "balloon": 0, "cuddlyToy": 0, "partyHat": 0]
        fair["souvenirSales"] = sales
        object["fair"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        }
        sales["edition"] = ["startDay": 61, "balloon": 1, "cuddlyToy": 0, "partyHat": 0]
        fair["souvenirSales"] = sales
        object["fair"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        }
        sales.removeValue(forKey: "edition")
        fair["souvenirSales"] = sales
        object["fair"] = fair
        object["schemaVersion"] = 93
        let old = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.fair?.souvenirSales?.edition == nil)
    }

    @Test func v93FairFieldsAreRequiredAndV92RemainsReadable() throws {
        let snapshot = MockWorldSnapshot.make()
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: data)
        #expect(decoded.fair?.stallNames == snapshot.fair?.stallNames)
        #expect(decoded.fair?.souvenirSales == snapshot.fair?.souvenirSales)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var fair = try #require(object["fair"] as? [String: Any])
        fair.removeValue(forKey: "stallNames")
        fair.removeValue(forKey: "souvenirSales")
        object["fair"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        }
        object["schemaVersion"] = 92
        let old = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.fair?.stallNames == nil)
        #expect(old.fair?.souvenirSales == nil)
    }

    @Test func mockSnapshotHasCurrentSchemaVersion() {
        let snapshot = MockWorldSnapshot.make()
        #expect(snapshot.schemaVersion == 98)
        #expect(snapshot.busService?.secondBus != nil)
        #expect(snapshot.fair?.siteAvailability?.status == .outsideFairWeek)
        #expect(snapshot.fair?.siteAvailability?.site == nil)
        #expect(snapshot.fair?.statistics?.attractions.count == FairWalkAttraction.allCases.count)
        #expect(snapshot.fair?.statistics?.foodSalesAvailable == false)
        #expect(snapshot.fair?.statistics?.foodStalls.isEmpty == true)
        #expect(snapshot.fair?.attractionNames != nil)
        #expect(snapshot.riskFormula != nil)
        #expect(snapshot.queen.focus == .none)
        #expect(snapshot.fair?.stallProducts?.count == 2)
    }

    @Test func previousWorkerDelaySnapshotStillDecodes() throws {
        var old = MockWorldSnapshot.make()
        old.schemaVersion = 91
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(old))
        #expect(decoded.schemaVersion == 91)
        #expect(decoded.workers == old.workers)
    }

    @Test func workplaceSearchLocationAndEarlierHouseLocationRoundTrip() throws {
        let workplace = MockWorldSnapshot.makeWorkplaceSearchDay()
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(workplace))
        let item = try #require(decoded.scavengerHunt?.searchItems.first)
        #expect(item.buildingID == 101 && item.floor == 0 && item.position == GridPoint(x: -5, y: 3))

        var old = workplace
        old.schemaVersion = 79
        old.scavengerHunt?.searchItems[0].buildingID = try #require(old.houses.first?.id)
        let restored = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(old))
        #expect(restored.schemaVersion == 79)
        #expect(restored.scavengerHunt?.searchItems == old.scavengerHunt?.searchItems)
    }

    @Test func olderHotelSnapshotDefaultsRemoteGuestsToEmpty() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        object["schemaVersion"] = 77
        var hotel = try #require(object["hotel"] as? [String: Any])
        hotel.removeValue(forKey: "remoteGuests")
        object["hotel"] = hotel
        let decoded = try JSONDecoder().decode(
            WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded.hotel?.remoteGuests.isEmpty == true)
    }

    @Test func plantGatheringIsDistinctFromWorkingAtAFarm() throws {
        var world = World(seed: 42)
        let residentID = world.people[0].id
        world.people[0].job = .init(kind: .plant, buildingID: nil, skill: 1)

        let snapshot = world.snapshot()
        let worker = try #require(snapshot.workers.first { $0.id == residentID })
        #expect(!snapshot.buildings.contains { $0.type == .farmPlants || $0.type == .farmAnimals })
        #expect(worker.activity == .gatheringPlants)
        #expect(worker.activityText == "gatheringPlants")
        #expect(worker.workplaceID == nil)
    }

    @Test func v63FarmActivityStillDecodes() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        object["schemaVersion"] = 63
        if var bus = object["busService"] as? [String: Any] {
            bus.removeValue(forKey: "secondBus")
            object["busService"] = bus
        }
        var workers = try #require(object["workers"] as? [[String: Any]])
        workers[2]["activity"] = WorkerActivity.farming.rawValue
        workers[2]["activityText"] = WorkerActivity.farming.rawValue
        object["workers"] = workers

        let decoded = try JSONDecoder().decode(
            WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded.workers[2].activity == .farming)
        #expect(decoded.busService?.secondBus == nil)
    }

    @Test func householdMissingKindsReflectKnownStock() throws {
        var world = World(seed: 42)
        world.houses[0].food = 1
        world.houses[0].wood = 0
        world.houses[0].bricks = 1
        world.houses[0].tools = [.shovel]
        world.houses[0].farmItems = [.fence]
        world.houses[0].goods = 1
        world.houses[0].identifiedGoods = [.init(product: .furniture, quantity: 1)]
        let house = try #require(world.snapshot().houses.first { $0.id == world.houses[0].id })
        let missing = try #require(house.missingVisitorItemKinds)
        #expect(missing.contains(.wood))
        #expect(!missing.contains(.food))
        #expect(!missing.contains(.bricks))
        #expect(!missing.contains(.shovel))
        #expect(!missing.contains(.fence))
        #expect(!missing.contains(.furniture))
        #expect(missing.contains(.woodDecoration))

        world.houses[0].goods = 2
        let uncertain = try #require(world.snapshot().houses.first { $0.id == world.houses[0].id }?.missingVisitorItemKinds)
        #expect(!uncertain.contains(.woodDecoration))
        #expect(uncertain.contains(.wood))
    }

    @Test func missingHouseholdKindsAreRequiredInV35() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        var houses = try #require(object["houses"] as? [[String: Any]])
        for i in houses.indices { houses[i].removeValue(forKey: "missingVisitorItemKinds") }
        object["houses"] = houses
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        }
        object["schemaVersion"] = 34
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(legacy.houses.allSatisfy { $0.missingVisitorItemKinds == nil })
    }

    @Test(arguments: [30, 31])
    func earlierResidentOrderSnapshotsStillDecode(version: Int) throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        object["schemaVersion"] = version
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded.schemaVersion == version)
        var expectedWorkers = MockWorldSnapshot.make().workers
        for index in expectedWorkers.indices where !expectedWorkers[index].isDead && expectedWorkers[index].mood == nil {
            expectedWorkers[index].mood = .neutral
        }
        #expect(decoded.workers == expectedWorkers)
    }

    @Test func v27SnapshotDefaultsImmigrationToDisabled() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        object["schemaVersion"] = 27
        object.removeValue(forKey: "immigrationEnabled")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: legacy)
        #expect(!decoded.immigrationEnabled)
    }

    @Test func mockSnapshotRoundTripsThroughJSON() throws {
        let snapshot = MockWorldSnapshot.make()
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: data)
        #expect(decoded.fair?.siteAvailability == snapshot.fair?.siteAvailability)
        #expect(decoded.fair?.statistics?.editions == snapshot.fair?.statistics?.editions)
        #expect(decoded.fair?.statistics?.attractions == snapshot.fair?.statistics?.attractions)
        #expect(decoded.fair?.statistics?.foodSalesAvailable == false)
        #expect(decoded.fair?.attractionNames == snapshot.fair?.attractionNames)
        var preStatisticsSnapshot = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var preStatisticsFair = try #require(preStatisticsSnapshot["fair"] as? [String: Any])
        preStatisticsFair.removeValue(forKey: "statistics")
        preStatisticsSnapshot["fair"] = preStatisticsFair
        preStatisticsSnapshot["schemaVersion"] = 85
        let preStatistics = try JSONDecoder().decode(WorldSnapshot.self,
            from: JSONSerialization.data(withJSONObject: preStatisticsSnapshot))
        #expect(preStatistics.fair?.statistics == nil)
        preStatisticsSnapshot["schemaVersion"] = 86
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self,
                from: JSONSerialization.data(withJSONObject: preStatisticsSnapshot))
        }

        var oldFairSnapshot = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var oldFair = try #require(oldFairSnapshot["fair"] as? [String: Any])
        oldFair.removeValue(forKey: "statistics")
        oldFair.removeValue(forKey: "siteAvailability")
        oldFair.removeValue(forKey: "attractionNames")
        oldFairSnapshot["fair"] = oldFair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self,
                from: JSONSerialization.data(withJSONObject: oldFairSnapshot))
        }
        oldFairSnapshot["schemaVersion"] = 84
        let legacyFair = try JSONDecoder().decode(WorldSnapshot.self,
            from: JSONSerialization.data(withJSONObject: oldFairSnapshot))
        #expect(legacyFair.fair?.siteAvailability == nil)
        #expect(legacyFair.fair?.statistics == nil)
        #expect(legacyFair.fair?.attractionNames == nil)

        var missingNames = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var missingNamesFair = try #require(missingNames["fair"] as? [String: Any])
        missingNamesFair.removeValue(forKey: "attractionNames")
        missingNames["fair"] = missingNamesFair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self,
                from: JSONSerialization.data(withJSONObject: missingNames))
        }

        var reserved = snapshot
        reserved.fair?.isFairWeek = true
        let site = FairSite(origin: GridPoint(x: 0, y: 30))
        reserved.fair?.siteAvailability = FairSiteAvailability.reserved(site).view
        let reservedData = try JSONEncoder().encode(reserved)
        let restoredReserved = try JSONDecoder().decode(WorldSnapshot.self, from: reservedData)
        #expect(restoredReserved.fair?.siteAvailability == reserved.fair?.siteAvailability)
        var invalid = try #require(JSONSerialization.jsonObject(with: reservedData) as? [String: Any])
        var invalidFair = try #require(invalid["fair"] as? [String: Any])
        var invalidAvailability = try #require(invalidFair["siteAvailability"] as? [String: Any])
        invalidAvailability["status"] = "obstructed"
        invalidFair["siteAvailability"] = invalidAvailability
        invalid["fair"] = invalidFair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: invalid))
        }
        var fairWorld = World(seed: 42)
        fairWorld.day = 3 * Balance.daysPerSeason + 1
        var heldFair = FairState()
        heldFair.decideEdition(startDay: fairWorld.day, residentCount: Balance.fairMinimumResidents)
        fairWorld.fairState = heldFair
        let engine = GameEngine(world: fairWorld)
        let projected = try #require(engine.snapshot.fair?.siteAvailability)
        #expect(projected.status == .reserved)
        let projectedSite = try #require(projected.site)
        let savedWorld = try JSONEncoder().encode(engine.world)
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: savedWorld))
        #expect(reloaded.snapshot.fair?.siteAvailability == projected)
        var oldWorldJSON = try #require(JSONSerialization.jsonObject(with: savedWorld) as? [String: Any])
        var oldFairState = try #require(oldWorldJSON["fairState"] as? [String: Any])
        oldFairState.removeValue(forKey: "sitePlan")
        oldWorldJSON["fairState"] = oldFairState
        let oldWorld = try JSONDecoder().decode(World.self,
            from: JSONSerialization.data(withJSONObject: oldWorldJSON))
        #expect(GameEngine(world: oldWorld).snapshot.fair?.siteAvailability == projected)
        engine.world.roads.append(projectedSite.origin)
        #expect(engine.snapshot.fair?.siteAvailability?.status == .obstructed)
        #expect(engine.snapshot.fair?.siteAvailability?.site == nil)
        engine.world.fairState?.sitePlan = nil
        #expect(engine.snapshot.fair?.siteAvailability?.status == .unavailable)
        #expect(engine.snapshot.fair?.siteAvailability?.site == nil)
        #expect(decoded.workers == snapshot.workers)
        #expect(decoded.queen.mood == snapshot.queen.mood)
        #expect(decoded.houses[0].visitorHouseStock?.craftedAmounts ==
                snapshot.houses[0].visitorHouseStock?.craftedAmounts)
        var old = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        old["schemaVersion"] = 55
        var houses = try #require(old["houses"] as? [[String: Any]])
        for index in houses.indices {
            if var stock = houses[index]["visitorHouseStock"] as? [String: Any] {
                stock.removeValue(forKey: "craftedAmounts")
                houses[index]["visitorHouseStock"] = stock
            }
        }
        old["houses"] = houses
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(legacy.houses.allSatisfy { $0.visitorHouseStock?.craftedAmounts == nil })
        // The mock is at 10:00 during school, outside the dinner window.
        #expect(decoded.workers.allSatisfy { $0.dinnerLocation == nil })
        #expect(decoded.castle == snapshot.castle)
        #expect(decoded.castle.position == StarterLayout.main)
        #expect(decoded.workers.allSatisfy { $0.route.isEmpty })
        #expect(decoded.season == snapshot.season)
        #expect(decoded.roads == snapshot.roads)
        #expect(decoded.squareCells == snapshot.squareCells)
        #expect(decoded.gatherables == snapshot.gatherables)
        #expect(decoded.villageName == snapshot.villageName)
        #expect(decoded.queenGoodMood == snapshot.queenGoodMood)
        #expect(Set(decoded.gatherables.map(\.kind)) == Set(GatherableKind.allCases))
        #expect(decoded.buildings == snapshot.buildings)
        #expect(decoded.houses == snapshot.houses)
        #expect(decoded.animals == snapshot.animals)
        #expect(decoded.workers.allSatisfy { $0.isPregnant == false })
        #expect(decoded.houses.allSatisfy {
            $0.birthConsideration?.reservedSlots == 0 &&
                $0.birthConsideration?.eligibleWomen != nil
        })
    }

    @Test func v75SnapshotDecodesWithoutPersonMoods() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        object["schemaVersion"] = 75
        var workers = try #require(object["workers"] as? [[String: Any]])
        for index in workers.indices { workers[index].removeValue(forKey: "mood") }
        object["workers"] = workers
        var queen = try #require(object["queen"] as? [String: Any])
        queen.removeValue(forKey: "mood")
        object["queen"] = queen

        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded.workers.allSatisfy { $0.isDead ? $0.mood == nil : $0.mood == .neutral })
        #expect(decoded.queen.mood == .neutral)
    }

    @Test func v49CoopProjectionCarriesAssignedNestAndIncubationState() throws {
        var world = World(seed: 812)
        let coopIndex = 0
        let hen = try #require(world.coops[coopIndex].animals.first { $0.kind == .hen })
        let henIndex = try #require(world.coops[coopIndex].animals.firstIndex { $0.id == hen.id })
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        world.coops[coopIndex].animals[henIndex].broodyNestBox = 2
        world.coops[coopIndex].layingPlans = [
            .init(henID: hen.id, dueMinute: now + Balance.chickenNestVisitMinutes,
                  visitStart: now, nestBox: 2)
        ]
        world.coops[coopIndex].eggs = [
            .init(id: world.nextID, motherID: hen.id, broodyHenID: hen.id,
                  hatchDay: world.day + Balance.broodDays)
        ]
        let coop = try #require(world.snapshot().coops.first { $0.buildingID == world.coops[coopIndex].buildingID })
        let view = try #require(coop.animals.first { $0.id == hen.id })
        #expect(view.isLaying == true)
        #expect(view.isBroody)
        #expect(view.nestBox == 2)
        #expect(view.layingDueMinute == now + Balance.chickenNestVisitMinutes)
        #expect(view.layingVisitStartMinute == now)
        #expect(view.broodyEggCount == 1)

        let snapshot = world.snapshot()
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded.coops == snapshot.coops)
    }

    @Test func v48CoopSnapshotsDecodeWithoutV49NestDetails() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        object["schemaVersion"] = 48
        var coops = try #require(object["coops"] as? [[String: Any]])
        for coopIndex in coops.indices {
            var coop = coops[coopIndex]
            var animals = try #require(coop["animals"] as? [[String: Any]])
            for animalIndex in animals.indices {
                animals[animalIndex].removeValue(forKey: "nestBox")
                animals[animalIndex].removeValue(forKey: "layingDueMinute")
                animals[animalIndex].removeValue(forKey: "layingVisitStartMinute")
                animals[animalIndex].removeValue(forKey: "broodyEggCount")
            }
            coop["animals"] = animals
            coops[coopIndex] = coop
        }
        object["coops"] = coops
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded.coops.flatMap(\.animals).allSatisfy {
            $0.nestBox == nil && $0.layingDueMinute == nil &&
                $0.layingVisitStartMinute == nil && $0.broodyEggCount == nil
        })
    }

    @Test func dinnerLocationsRoundTripWithoutPuttingDinnerInTheMorningMock() throws {
        let mock = MockWorldSnapshot.make()
        var worker = try #require(mock.workers.first { $0.homeID != nil && $0.insideBuildingID == $0.homeID })
        for location in [DinnerLocation.garden, .diningRoom] {
            worker.dinnerLocation = location
            let decoded = try JSONDecoder().decode(WorkerView.self, from: JSONEncoder().encode(worker))
            #expect(decoded.dinnerLocation == location)
        }
        #expect(mock.workers.allSatisfy { $0.dinnerLocation == nil })
    }

    @Test func legacyAndPartialPregnancyWorldStateIsPreserved() throws {
        var world = World(seed: 42)
        let index = try #require(world.people.firstIndex { $0.kind == .adult && $0.sex == .female })
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        var oldJSON = try #require(JSONSerialization.jsonObject(with: encoder.encode(world)) as? [String: Any])
        var people = try #require(oldJSON["people"] as? [[String: Any]])
        for i in people.indices {
            people[i].removeValue(forKey: "pregnancyDueDay")
            people[i].removeValue(forKey: "pregnancyBabySex")
        }
        oldJSON["people"] = people
        let oldWorld = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: oldJSON))
        #expect(oldWorld.people.allSatisfy { $0.pregnancyDueDay == nil })
        let before = try encoder.encode(oldWorld)
        _ = oldWorld.snapshot()
        #expect(try encoder.encode(oldWorld) == before)

        // The sex is chosen at pregnancy start and survives exact saves.
        world.people[index].pregnancyDueDay = world.day + Balance.pregnancyDays
        world.people[index].pregnancyBabySex = .female
        let saved = try encoder.encode(world)
        var restored = try JSONDecoder().decode(World.self, from: saved)
        #expect(restored.people[index].pregnancyDueDay == world.people[index].pregnancyDueDay)
        let snapshot = restored.snapshot()
        #expect(snapshot.schemaVersion == 98)
        let pregnantHouse = try #require(snapshot.houses.first { $0.id == restored.people[index].homeID })
        #expect(pregnantHouse.birthConsideration?.reservedSlots == 1)
        #expect(pregnantHouse.birthConsideration?.eligibleWomen == 0)
        #expect(snapshot.workers.first { $0.id == restored.people[index].id }?.isPregnant == true)
        let snapshotData = try encoder.encode(snapshot)
        let snapshotJSON = try #require(JSONSerialization.jsonObject(with: snapshotData) as? [String: Any])
        let encodedWorkers = try #require(snapshotJSON["workers"] as? [[String: Any]])
        #expect(encodedWorkers.allSatisfy { $0["isPregnant"] != nil })
        let encodedHouses = try #require(snapshotJSON["houses"] as? [[String: Any]])
        #expect(encodedHouses.allSatisfy { house in
            guard let consideration = house["birthConsideration"] as? [String: Any] else { return false }
            return consideration["reservedSlots"] != nil && consideration["eligibleWomen"] != nil
        })
        let decodedSnapshot = try JSONDecoder().decode(WorldSnapshot.self, from: snapshotData)
        #expect(decodedSnapshot.houses == snapshot.houses)
        #expect(decodedSnapshot.workers == snapshot.workers)
        #expect(try encoder.encode(restored) == saved)

        restored.people[index].isDead = true
        let afterDeath = try #require(restored.snapshot().houses.first { $0.id == restored.people[index].homeID })
        #expect(afterDeath.birthConsideration?.reservedSlots == 0)
        #expect(afterDeath.birthConsideration?.eligibleWomen == 0)
    }

    @Test func previouslyAcceptedV25SnapshotShapeStillDecodes() throws {
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        json["schemaVersion"] = 25
        var workers = try #require(json["workers"] as? [[String: Any]])
        for i in workers.indices {
            // Structural compatibility fixture only; these values are not emitted by v24.
            workers[i]["isPregnant"] = false
        }
        json["workers"] = workers
        var houses = try #require(json["houses"] as? [[String: Any]])
        for i in houses.indices {
            var consideration = try #require(houses[i]["birthConsideration"] as? [String: Any])
            // Structural compatibility fixture only; v25 values are not inferred by v24.
            consideration["reservedSlots"] = 0
            consideration["eligibleWomen"] = 0
            houses[i]["birthConsideration"] = consideration
        }
        json["houses"] = houses
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.schemaVersion == 25)
        #expect(decoded.workers.allSatisfy { $0.isPregnant == false })
        #expect(decoded.houses.allSatisfy { $0.birthConsideration?.reservedSlots == 0 })
        #expect(decoded.houses.allSatisfy { $0.birthConsideration?.eligibleWomen == 0 })
    }

    @Test func birthConsiderationIsRequiredFromV24AndUnknownForLegacy() throws {
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        var houses = try #require(json["houses"] as? [[String: Any]])
        for i in houses.indices { houses[i].removeValue(forKey: "birthConsideration") }
        json["houses"] = houses
        json["schemaVersion"] = 23
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.houses.allSatisfy { $0.birthConsideration == nil })
        json["schemaVersion"] = 24
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        }
        var nullJSON = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        var nullHouses = try #require(nullJSON["houses"] as? [[String: Any]])
        nullHouses[0]["birthConsideration"] = NSNull()
        nullJSON["houses"] = nullHouses
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: nullJSON))
        }
    }

    @Test func legacySnapshotMayOmitChickenGroupLeader() throws {
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        var animals = try #require(json["animals"] as? [[String: Any]])
        for i in animals.indices { animals[i].removeValue(forKey: "chickenGroupLeaderID") }
        json["animals"] = animals
        json["schemaVersion"] = 20
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.animals.allSatisfy { $0.chickenGroupLeaderID == nil })
    }

    @Test func legacySnapshotMayOmitFarmFields() throws {
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        var buildings = try #require(json["buildings"] as? [[String: Any]])
        for i in buildings.indices {
            buildings[i].removeValue(forKey: "farmType")
            buildings[i].removeValue(forKey: "farmStock")
        }
        json["buildings"] = buildings
        json["schemaVersion"] = 19
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.buildings.allSatisfy { $0.farmType == nil && $0.farmStock == nil })
    }

    @Test func moodSnapshotTracksPerformanceAndDecodesLegacy() throws {
        var world = World(seed: 42)
        #expect(world.snapshot().queenGoodMood == false)
        world.minute = 435
        world.jesterState = .init(day: world.day, cycle: 0, room: .diningHall,
                                  animation: .juggling, attended: true, goodMood: true)
        let rng = world.rng
        #expect(world.snapshot().queenGoodMood == true)
        #expect(world.rng == rng)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        #expect(restored.snapshot().queenGoodMood == true)
        world.minute = 465
        #expect(world.snapshot().queenGoodMood == false)
        world.day = 2
        world.minute = 419
        world.jesterState = .init(day: 1, cycle: 19, room: .diningHall,
                                  animation: .juggling, attended: true, goodMood: true)
        #expect(world.snapshot().queenGoodMood == true)
        world.minute = 420
        #expect(world.snapshot().queenGoodMood == false)

        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        json.removeValue(forKey: "queenGoodMood")
        json["schemaVersion"] = 18
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.queenGoodMood == nil)
        json["schemaVersion"] = 19
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        }
    }

    @Test func villageNameIsEditableAndPresentInSnapshot() throws {
        let engine = GameEngine(seed: 42)
        let original = try #require(engine.snapshot.villageName)
        #expect(!engine.renameVillage(name: "  "))
        #expect(!engine.renameVillage(name: String(repeating: "x", count: 21)))
        #expect(engine.snapshot.villageName == original)
        #expect(engine.renameVillage(name: "Oepsdorp 2"))
        #expect(engine.snapshot.villageName == "Oepsdorp 2")
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        #expect(restored.snapshot().villageName == "Oepsdorp 2")
    }

    @Test func legacySnapshotMayOmitVillageNameButCurrentCannot() throws {
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        json.removeValue(forKey: "villageName")
        json["schemaVersion"] = 17
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.villageName == nil)
        json["schemaVersion"] = 18
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        }
    }

    @Test func gatherablesProjectAllWorldObjectsInIDOrderWithoutChangingWorld() throws {
        var world = World(seed: 42)
        world.gatherables = [
            .init(id: 90, kind: .plant, position: .init(x: -100, y: 200)),
            .init(id: 5, kind: .wildAnimal, position: .init(x: 4, y: -3)),
            .init(id: 30, kind: .stone, position: .init(x: 1, y: 2)),
            .init(id: 20, kind: .iron, position: .init(x: 1, y: 2)),
            .init(id: 10, kind: .tree, position: .init(x: 0, y: 0),
                  fruitTree: .init(kind: .ordinary, bearsFruit: false)),
        ]
        for i in world.people.indices { world.people[i].knownObjects = [] }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(world)
        let engine = GameEngine(world: world)
        let engineBefore = try encoder.encode(engine.world)
        let views = engine.snapshot.gatherables
        #expect(views.map(\.id) == [5, 10, 20, 30, 90])
        #expect(views.map(\.kind) == [.wildAnimal, .tree, .iron, .stone, .plant])
        #expect(views.map(\.position) == [
            .init(x: 4, y: -3), .init(x: 0, y: 0), .init(x: 1, y: 2),
            .init(x: 1, y: 2), .init(x: -100, y: 200),
        ])
        #expect(try encoder.encode(engine.world) == engineBefore)
        let restoredWorld = try JSONDecoder().decode(World.self, from: before)
        #expect(restoredWorld.snapshot().gatherables == views)
        #expect(try encoder.encode(restoredWorld) == before)
    }

    @Test func gatherablesReflectCurrentStateAndEngineAdvancement() {
        let engine = GameEngine(seed: 42)
        let original = engine.snapshot.gatherables
        #expect(original.count == engine.world.gatherables.count)
        let removedID = engine.world.gatherables.removeFirst().id
        engine.world.gatherables.append(.init(id: 999_999, kind: .iron, position: .init(x: -9, y: 7)))
        #expect(!engine.snapshot.gatherables.contains { $0.id == removedID })
        #expect(engine.snapshot.gatherables.contains { $0.id == 999_999 && $0.kind == .iron && $0.position == .init(x: -9, y: 7) })
        engine.advance(minutes: Balance.minutesPerDay)
        let current = engine.snapshot.gatherables
        #expect(current.map(\.id) == engine.world.gatherables.map(\.id).sorted())
        #expect(current.count == engine.world.gatherables.count)
        engine.world.gatherables = []
        #expect(engine.snapshot.gatherables.isEmpty)
    }

    @Test func mockSchoolParticipantsAreActuallyPresent() throws {
        let snapshot = MockWorldSnapshot.make()
        let school = try #require(snapshot.school)
        let teacher = try #require(snapshot.workers.first { school.teacherIDs.contains($0.id) })
        let pupil = try #require(snapshot.workers.first { school.pupilIDs.contains($0.id) })
        #expect(teacher.insideBuildingID == school.buildingID)
        #expect(pupil.insideBuildingID == school.buildingID)
        #expect(teacher.activity == .teaching)
        #expect(pupil.activity == .studying)
        #expect(pupil.studyingSkill == .cooking)
    }

    @Test func legacySnapshotWithoutGatherablesDecodesAsEmpty() throws {
        let snapshot = MockWorldSnapshot.make()
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        json["schemaVersion"] = 16
        json.removeValue(forKey: "gatherables")
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.schemaVersion == 16)
        #expect(decoded.gatherables.isEmpty)
        #expect(decoded.workers == snapshot.workers)
        #expect(decoded.castle == snapshot.castle)
    }

    @Test func currentAndFutureSnapshotsRequireNonNullGatherables() throws {
        let snapshot = MockWorldSnapshot.make()
        let original = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        for version in [17, 18] {
            var json = original
            json["schemaVersion"] = version
            json.removeValue(forKey: "gatherables")
            let missing = try JSONSerialization.data(withJSONObject: json)
            #expect(throws: DecodingError.self) {
                try JSONDecoder().decode(WorldSnapshot.self, from: missing)
            }
            json["gatherables"] = NSNull()
            let null = try JSONSerialization.data(withJSONObject: json)
            #expect(throws: DecodingError.self) {
                try JSONDecoder().decode(WorldSnapshot.self, from: null)
            }
            json["gatherables"] = []
            let empty = try JSONSerialization.data(withJSONObject: json)
            let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: empty)
            #expect(decoded.gatherables.isEmpty)
        }
    }

    @Test func activeRouteMatchesRemainingJourneyAndRestores() throws {
        let engine = GameEngine(seed: 91)
        engine.advance(minutes: Balance.departureMinute + 1)
        let person = try #require(engine.world.people.first { $0.journey != nil })
        let journey = try #require(person.journey)
        let view = try #require(engine.snapshot.workers.first { $0.id == person.id })
        #expect(view.route == Array(journey.points[max(0, journey.next - 1)...]))
        #expect(view.route.last == view.destination)
        #expect(engine.snapshot.castle.position == engine.world.main.position)
        let restored = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(engine.snapshot))
        #expect(restored.workers.first { $0.id == person.id }?.route == view.route)
    }

    @Test func queenJourneySnapshotAndLegacySnapshotDecode() throws {
        var world = World(seed: 91)
        let destination = GridPoint(x: world.main.position.x + 1, y: world.main.position.y)
        world.queenMarketTrip = .init(day: world.day, phase: .outbound, marketID: nil,
                                      position: world.main.position,
                                      journey: .init(purpose: .shopping, points: [world.main.position, destination],
                                                     remainingOnEdge: 0.5))
        let snapshot = world.snapshot()
        #expect(snapshot.castle.queenPosition == world.main.position)
        #expect(snapshot.castle.queenRoute == [world.main.position, destination])
        #expect(snapshot.castle.queenRouteProgress != nil)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded.castle == snapshot.castle)

        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        var castle = try #require(json["castle"] as? [String: Any])
        for key in ["queenPosition", "queenRoute", "queenRouteProgress", "queenRouteStepMinutes"] {
            castle.removeValue(forKey: key)
        }
        json["castle"] = castle
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.castle.queenPosition == nil)
    }

    @Test func severityOrdering() {
        #expect(EventSeverity.low < .critical)
    }
}

@Suite struct CastleContractTests {
    @Test func treasuryChestsReflectEarningsNotSpending() throws {
        var world = World(seed: 3)
        func chests(_ world: World) -> Int? {
            world.snapshot().castle.rooms.first { $0.room == .treasury }?.chestCount
        }
        #expect(chests(world) == 2)
        world.queenEarned = 9_999
        #expect(chests(world) == 2)
        world.queenEarned = 10_000
        world.queenSpent = 99_999
        #expect(chests(world) == 3)
        world.queenEarned = 20_000
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        #expect(chests(restored) == 4)
        #expect(restored.snapshot().queen.moneyEarnedTotal == 20_000)
    }

    @Test func castleExposesMainBuildingIdentity() {
        let engine = GameEngine(seed: 3)
        let castle = engine.snapshot.castle
        #expect(castle.id == engine.world.main.id)
        #expect(castle.name == engine.world.main.name)
        #expect(castle.level == engine.snapshot.queen.mainBuildingLevel)
        #expect(!engine.snapshot.buildings.contains { $0.id == castle.id })
        #expect(engine.snapshot.houses.allSatisfy { $0.id != castle.id })
    }
}

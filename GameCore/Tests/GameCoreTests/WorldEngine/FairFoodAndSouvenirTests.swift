import Foundation
import Testing
@testable import GameCore

struct FairFoodAndSouvenirTests {
    @Test func eachFairEditionHasAtLeastOneFoodStall() throws {
        var world = World(seed: 2)
        world.day = 61
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        for day in [61, 62, 63, 64, 65, 66, 67, 141] {
            engine.world.day = day
            engine.reconcileFairCalendar()
            #expect(engine.world.failure == nil)
            let stalls = try #require(engine.snapshot.fair?.foodStalls)
            #expect(!stalls.isEmpty)
        }
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.fair?.foodStalls?.map(\.stallID)
                == engine.snapshot.fair?.foodStalls?.map(\.stallID))
    }

    private func admittedGroup() throws -> (GameEngine, ID, ID, ID) {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.dinnerMinute - 10
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let adult = engine.world.people[0].id
        let homeID = try #require(engine.world.people[0].homeID)
        let childIndex = try #require(engine.world.people.indices.first {
            $0 != 0 && engine.world.people[$0].homeID == homeID
        })
        let child = engine.world.people[childIndex].id
        let houseIndex = try #require(engine.world.houses.firstIndex { $0.id == homeID })
        engine.world.people[childIndex].kind = .child
        engine.world.houses[houseIndex].budget = 1_000
        engine.world.houses[houseIndex].food = 1_000
        engine.world.houses[houseIndex].foodInventory =
            FoodInventory(amounts: [.init(kind: .bread, quantity: 1_000)])
        let site = try #require(engine.world.fairSiteReservation)
        let stall = try #require(site.residentStallPath(for: .west)?.last)
        for index in [0, childIndex] {
            engine.world.people[index].position = stall
            engine.world.people[index].journey = nil
            engine.world.people[index].residentBusTrip = nil
        }
        try engine.recordFairResidentArrival(adultID: adult, childIDs: [child]).get()
        return (engine, adult, child, homeID)
    }

    @Test func souvenirPurchaseChargesBuyerAndSurvivesReload() throws {
        let (engine, adult, child, homeID) = try admittedGroup()
        let house = try #require(engine.world.houses.firstIndex { $0.id == homeID })
        let beforeBudget = engine.world.houses[house].budget
        let beforeWallet = try #require(engine.world.fairState?.wallet)
        try engine.setFairSouvenirPrice(25, for: .balloon).get()
        try engine.purchaseFairResidentSouvenir(buyerID: adult, recipientID: child, kind: .balloon).get()
        #expect(engine.world.houses[house].budget == beforeBudget - 25)
        #expect(engine.world.fairState?.wallet == beforeWallet + 25)
        try engine.setFairSouvenirPrice(0, for: .cuddlyToy).get()
        try engine.purchaseFairResidentSouvenir(buyerID: adult, recipientID: adult, kind: .cuddlyToy).get()
        #expect(engine.world.houses[house].budget == beforeBudget - 25)
        #expect(engine.world.fairState?.wallet == beforeWallet + 25)
        #expect(engine.snapshot.fair?.souvenirSales?[.balloon] == 1)
        #expect(engine.snapshot.fair?.souvenirSales?[.cuddlyToy] == 1)
        #expect(engine.snapshot.fair?.souvenirSales?.allTimeKnown == true)
        #expect(engine.snapshot.fair?.souvenirSales?.edition?[.balloon] == 1)
        #expect(engine.snapshot.fair?.souvenirSales?.edition?[.cuddlyToy] == 1)
        try engine.setFairSouvenirPrice(1_000, for: .partyHat).get()
        #expect(throws: FairResidentActionError.insufficientFunds) {
            try engine.purchaseFairResidentSouvenir(buyerID: adult, recipientID: child, kind: .partyHat).get()
        }
        #expect(engine.world.houses[house].budget == beforeBudget - 25)
        #expect(engine.world.fairState?.wallet == beforeWallet + 25)
        #expect(engine.snapshot.fair?.souvenirSales?[.partyHat] == 0)
        #expect(engine.snapshot.fair?.souvenirSales?.edition?[.partyHat] == 0)

        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.fair?.souvenirSales == engine.snapshot.fair?.souvenirSales)
        #expect(restored.snapshot.workers.first { $0.id == child }?.fairSouvenir == .balloon)
        #expect(restored.snapshot.workers.first { $0.id == adult }?.fairSouvenir == .cuddlyToy)
        restored.world.day += Balance.fairSouvenirCarryDays
        #expect(restored.snapshot.workers.first { $0.id == child }?.fairSouvenir == nil)
        restored.world.day = 141
        restored.reconcileFairCalendar()
        #expect(restored.snapshot.fair?.souvenirSales?[.balloon] == 1)
        #expect(restored.snapshot.fair?.souvenirSales?.edition?.startDay == 141)
        #expect(restored.snapshot.fair?.souvenirSales?.edition?[.balloon] == 0)
    }

    @Test func legacyEditionIsUnknownUntilNextEdition() throws {
        let (engine, adult, _, _) = try admittedGroup()
        try engine.purchaseFairResidentSouvenir(buyerID: adult, recipientID: adult, kind: .balloon).get()
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        var fair = try #require(object["fairState"] as? [String: Any])
        var sales = try #require(fair["souvenirSales"] as? [String: Any])
        sales.removeValue(forKey: "edition")
        fair["souvenirSales"] = sales
        object["fairState"] = fair
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONSerialization.data(withJSONObject: object)))
        #expect(restored.snapshot.fair?.souvenirSales?[.balloon] == 1)
        #expect(restored.snapshot.fair?.souvenirSales?.edition == nil)
        try restored.purchaseFairResidentSouvenir(buyerID: adult, recipientID: adult, kind: .balloon).get()
        #expect(restored.snapshot.fair?.souvenirSales?[.balloon] == 2)
        #expect(restored.snapshot.fair?.souvenirSales?.edition == nil)
        restored.world.day = 141
        restored.reconcileFairCalendar()
        #expect(restored.snapshot.fair?.souvenirSales?.edition?[.balloon] == 0)
        #expect(restored.snapshot.fair?.souvenirSales?[.balloon] == 2)
        restored.reconcileFairSite()
        let site = try #require(restored.world.fairSiteReservation)
        let stall = try #require(site.residentStallPath(for: .west)?.last)
        let adultIndex = try #require(restored.world.people.firstIndex { $0.id == adult })
        restored.world.people[adultIndex].position = stall
        try restored.recordFairResidentArrival(adultID: adult, childIDs: []).get()
        try restored.purchaseFairResidentSouvenir(buyerID: adult, recipientID: adult, kind: .balloon).get()
        #expect(restored.snapshot.fair?.souvenirSales?.edition?[.balloon] == 1)
        #expect(restored.snapshot.fair?.souvenirSales?[.balloon] == 3)
    }

    @Test func missingLegacyFairStateDoesNotInventCurrentEditionSales() throws {
        var world = World(seed: 2)
        world.day = 62
        world.fairState = nil
        addFairEligibleResidents(&world)
        let restored = GameEngine(world: world)
        #expect(restored.snapshot.fair?.souvenirSales?.allTimeKnown == false)
        #expect(restored.snapshot.fair?.souvenirSales?.edition == nil)
        restored.world.day = 141
        restored.reconcileFairCalendar()
        #expect(restored.snapshot.fair?.souvenirSales?.edition?[.balloon] == 0)
    }

    @Test func legacySalesRemainClearlyPartialAfterNewPurchase() throws {
        let (engine, adult, _, _) = try admittedGroup()
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        var fair = try #require(object["fairState"] as? [String: Any])
        fair.removeValue(forKey: "souvenirSales")
        object["fairState"] = fair
        let world = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        let restored = GameEngine(world: world)
        #expect(restored.snapshot.fair?.souvenirSales?.allTimeKnown == false)
        try restored.purchaseFairResidentSouvenir(buyerID: adult, recipientID: adult, kind: .balloon).get()
        #expect(restored.snapshot.fair?.souvenirSales?[.balloon] == 1)
        #expect(restored.snapshot.fair?.souvenirSales?.allTimeKnown == false)
        let reloaded = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(restored.world)))
        #expect(reloaded.snapshot.fair?.souvenirSales == restored.snapshot.fair?.souvenirSales)
    }

    @Test func stallNamesAreIndependentValidatedAndSavedBeforeFirstFair() throws {
        let engine = GameEngine(seed: 2)
        try engine.setFairStallName("Poffertjes", for: .west).get()
        try engine.setFairStallName("Poffertjes", for: .east).get()
        #expect(throws: FairStallNameError.invalidName) {
            try engine.setFairStallName("  ", for: .west).get()
        }
        #expect(throws: FairStallNameError.invalidName) {
            try engine.setFairStallName(String(repeating: "A", count: 21), for: .east).get()
        }
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.fair?.stallNames?[.west] == "Poffertjes")
        #expect(restored.snapshot.fair?.stallNames?[.east] == "Poffertjes")
        try restored.setFairStallName("Snacks", for: .east).get()
        #expect(restored.snapshot.fair?.stallNames?[.west] == "Poffertjes")
        #expect(restored.snapshot.fair?.stallNames?[.east] == "Snacks")
    }

    @Test func souvenirCounterOverflowDoesNotChargePurchase() throws {
        let (engine, adult, _, _) = try admittedGroup()
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        var fair = try #require(object["fairState"] as? [String: Any])
        var sales = try #require(fair["souvenirSales"] as? [String: Any])
        sales["balloon"] = Int.max
        fair["souvenirSales"] = sales
        object["fairState"] = fair
        let world = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        let restored = GameEngine(world: world)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(restored.world)
        #expect(throws: FairResidentActionError.overflow) {
            try restored.purchaseFairResidentSouvenir(buyerID: adult, recipientID: adult, kind: .balloon).get()
        }
        #expect(try encoder.encode(restored.world) == before)
    }

    @Test func invalidSavedStallNamesAndSalesAreRejected() throws {
        let data = try JSONEncoder().encode(World(seed: 2))
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var fair = try #require(object["fairState"] as? [String: Any])
        var sales = try #require(fair["souvenirSales"] as? [String: Any])
        sales["balloon"] = -1
        fair["souvenirSales"] = sales
        object["fairState"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        }
        fair["souvenirSales"] = NSNull()
        object["fairState"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        }
        fair.removeValue(forKey: "souvenirSales")
        fair["stallNames"] = ["west": "  "]
        object["fairState"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        }
    }

    @Test func servedFoodPaysStaffAndSatisfiesDinner() throws {
        let (engine, adult, child, homeID) = try admittedGroup()
        engine.world.fairState?.wallet = 7
        let queenBefore = engine.world.queenSpent
        let stalls = try #require(engine.world.fairState?.foodStalls)
        let stall = try #require(stalls.stalls.first { $0.side == .west })

        #expect(engine.serveFairResidentFood(ids: [adult, child], side: .west))
        #expect(engine.world.fairState?.wallet == 0)
        #expect(engine.world.queenSpent == queenBefore + 13)
        #expect(engine.world.fairState?.foodStalls?.stalls.first { $0.side == .west }?.staffWages == 20)
        #expect(engine.world.fairState?.totalFoodStallSales(id: stall.id) == 2)
        #expect(engine.world.people.first { $0.id == adult }?.fairMealDay == engine.world.day)
        #expect(engine.world.people.first { $0.id == child }?.fairMealDay == engine.world.day)

        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.fairState?.totalFoodStallSales(id: stall.id) == 2)
        #expect(restored.world.people.first { $0.id == child }?.fairMealDay == engine.world.day)
        let house = try #require(restored.world.houses.firstIndex { $0.id == homeID })
        let foodBeforeDinner = restored.world.houses[house].food
        for id in [adult, child] {
            let index = try #require(restored.world.people.firstIndex { $0.id == id })
            restored.world.people[index].missedMeals = 2
        }
        restored.advance(minutes: Balance.dinnerMinute - restored.world.minute)
        #expect(restored.world.failure == nil)
        #expect(restored.world.houses[house].food == foodBeforeDinner)
        #expect(restored.world.people.first { $0.id == adult }?.missedMeals == 0)
        #expect(restored.world.people.first { $0.id == child }?.missedMeals == 0)
    }
}

import Foundation
import Testing
@testable import GameCore

struct FairFoodAndSouvenirTests {
    private func admittedGroup() throws -> (GameEngine, ID, ID, ID) {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.dinnerMinute - 10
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
        try engine.setFairSouvenirPrice(1_000, for: .partyHat).get()
        #expect(throws: FairResidentActionError.insufficientFunds) {
            try engine.purchaseFairResidentSouvenir(buyerID: adult, recipientID: child, kind: .partyHat).get()
        }
        #expect(engine.world.houses[house].budget == beforeBudget - 25)
        #expect(engine.world.fairState?.wallet == beforeWallet + 25)

        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.workers.first { $0.id == child }?.fairSouvenir == .balloon)
        #expect(restored.snapshot.workers.first { $0.id == adult }?.fairSouvenir == .cuddlyToy)
        restored.world.day += Balance.fairSouvenirCarryDays
        #expect(restored.snapshot.workers.first { $0.id == child }?.fairSouvenir == nil)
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

import Foundation
import GameCore
import Persistence
import Testing
@testable import APerfectLittleWorld

@Suite(.serialized)
@MainActor
struct WalkCommerceIntegrationTests {
    private final class Clock {
        var nanoseconds: UInt64 = 1_000_000_000
    }

    private final class ChangingMarket {
        let marketID: ID
        var checks = 0

        init(_ marketID: ID) { self.marketID = marketID }
        func current() -> ID? {
            checks += 1
            return checks == 1 ? marketID : nil
        }
    }

    private struct Fixture {
        let controller: EngineController
        let clock: Clock
        let gameID: String
        let marketID: ID
        let sellerID: ID
        let receiverID: ID
    }

    private func withMarket(legacy: Bool = false, _ body: (Fixture) throws -> Void) throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-market-\(token)")
        let suite = "walk-market-\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let clock = Clock()
        let controller = EngineController(seed: 2468, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { clock.nanoseconds })
        let gameID = try #require(controller.activeGameID)
        let store = try GameStore(folder: root.appendingPathComponent(gameID))
        var saved = try store.load()
        var json = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        var buildings = try #require(json["buildings"] as? [[String: Any]])
        let buildingIndex = try #require(buildings.firstIndex {
            ($0["type"] as? String) == BuildingType.woodGathererOffice.rawValue
        })
        let marketID = try #require(buildings[buildingIndex]["id"] as? ID)
        let position = try #require(buildings[buildingIndex]["position"])
        buildings[buildingIndex]["type"] = BuildingType.market.rawValue
        json["buildings"] = buildings
        var people = try #require(json["people"] as? [[String: Any]])
        let sellerID = try #require(people[0]["id"] as? ID)
        let homeID = try #require(people[0]["homeID"] as? ID)
        let receiverID = try #require(people[2]["id"] as? ID)
        people[0]["position"] = position
        people[0].removeValue(forKey: "journey")
        people[0]["job"] = [
            "kind": "market", "buildingID": marketID, "skill": 10,
            "output": 0, "pupils": [], "finished": false, "returnMinute": 1080
        ] as [String: Any]
        json["people"] = people
        json["minute"] = 600
        json["marketDays"] = [[
            "buildingID": marketID, "closeMinute": 900,
            "offers": [["sellerID": sellerID, "houseID": homeID, "resource": "wood",
                        "remaining": 2, "sold": 0, "proceeds": 0, "price": 11, "stall": 0]],
            "queenShoppingDone": false, "queenFood": 0, "queenWood": 0,
            "queenIron": 0, "queenStone": 0, "queenTools": [], "queenBricks": 0
        ]] as [[String: Any]]
        if legacy { json.removeValue(forKey: "visitorInventory") }
        saved.minuteOfDay = 600
        saved.worldJSON = try JSONSerialization.data(withJSONObject: json)
        try store.save(saved)
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        try body(Fixture(controller: controller, clock: clock, gameID: gameID,
                         marketID: marketID, sellerID: sellerID, receiverID: receiverID))
    }

    @Test
    func purchaseRejectsStaleOfferAndPersistsBackpack() throws {
        try withMarket { fixture in
            let controller = fixture.controller
            let generation = controller.gameGeneration
            let currentMarket = { fixture.marketID as ID? }
            let original = try #require(controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: currentMarket).get().first)
            #expect(original.sellerID == fixture.sellerID)
            #expect(original.remaining == 2)
            try controller.visitorBuy(original, marketID: fixture.marketID,
                                      expectedGeneration: generation, currentMarketID: currentMarket).get()
            guard case .failure(.engine(.offerUnavailable)) = controller.visitorBuy(
                original, marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: currentMarket) else {
                Issue.record("A stale offer was accepted")
                return
            }
            #expect(controller.visitorInventory?.count == 1)
            #expect(controller.openGame(id: fixture.gameID, saveCurrent: false))
            #expect(controller.visitorInventory?.map(\.kind) == [.wood])
            let remaining = try #require(controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: controller.gameGeneration,
                currentMarketID: currentMarket).get().first)
            #expect(remaining.remaining == 1)
            try controller.visitorBuy(remaining, marketID: fixture.marketID,
                                      expectedGeneration: controller.gameGeneration,
                                      currentMarketID: currentMarket).get()
            #expect(controller.visitorInventory?.count == 2)
            let afterSellout = controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: controller.gameGeneration,
                currentMarketID: currentMarket)
            switch afterSellout {
            case .success(let offers): #expect(offers.isEmpty)
            case .failure(.engine(.marketClosed)): break
            case .failure(let error): Issue.record("Unexpected market error: \(error)")
            }
            #expect(controller.openGame(id: fixture.gameID, saveCurrent: false))
            #expect(controller.visitorInventory?.count == 2)
            #expect(Set(controller.visitorInventory?.map(\.id) ?? []).count == 2)
        }
    }

    @Test
    func giftAndContextFailuresPersistWithoutDuplicatingItem() throws {
        try withMarket { fixture in
            let controller = fixture.controller
            let generation = controller.gameGeneration
            let offer = try #require(controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: { fixture.marketID }).get().first)
            try controller.visitorBuy(offer, marketID: fixture.marketID,
                                      expectedGeneration: generation, currentMarketID: { fixture.marketID }).get()
            let item = try #require(controller.visitorInventory?.first)
            let homeID = try #require(controller.snapshot.workers.first {
                $0.id == fixture.receiverID
            }?.homeID)
            let home = try #require(controller.snapshot.houses.first { $0.id == homeID })
            let originalWood = home.inventory.first { $0.resource == .wood }?.amount ?? 0
            guard case .failure(.contextChanged) = controller.visitorGive(
                itemID: item.id, residentID: fixture.receiverID,
                expectedGeneration: generation, currentResidentID: { nil }) else {
                Issue.record("A gift with an invalid conversation context was accepted")
                return
            }
            #expect(controller.visitorInventory == [item])
            try controller.visitorGive(itemID: item.id, residentID: fixture.receiverID,
                                       expectedGeneration: generation,
                                       currentResidentID: { fixture.receiverID }).get()
            #expect(controller.visitorInventory == [])
            #expect(controller.openGame(id: fixture.gameID, saveCurrent: false))
            #expect(controller.visitorInventory == [])
            let reloadedHome = try #require(controller.snapshot.houses.first { $0.id == homeID })
            #expect(reloadedHome.inventory.first { $0.resource == .wood }?.amount == originalWood + 1)
            guard case .failure(.contextChanged) = controller.visitorGive(
                itemID: item.id, residentID: fixture.receiverID,
                expectedGeneration: generation, currentResidentID: { fixture.receiverID }) else {
                Issue.record("A previous game generation accepted a gift")
                return
            }
        }
    }

    @Test
    func contextIsRecheckedAfterClockSynchronization() throws {
        try withMarket { fixture in
            let controller = fixture.controller
            let generation = controller.gameGeneration
            let offer = try #require(controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: { fixture.marketID }).get().first)
            fixture.clock.nanoseconds += 100_000_000
            let market = ChangingMarket(fixture.marketID)
            let result = controller.visitorBuy(
                offer, marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: market.current)
            guard case .failure(.contextChanged) = result else {
                Issue.record("Unexpected result after leaving the market: \(result), checks: \(market.checks)")
                return
            }
            #expect(market.checks == 2)
            #expect(controller.visitorInventory == [])
        }
    }

    @Test
    func switchingGamesInvalidatesThePreviousMarket() throws {
        try withMarket { fixture in
            let controller = fixture.controller
            let generation = controller.gameGeneration
            let offer = try #require(controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: { fixture.marketID }).get().first)
            #expect(controller.createGame(seed: 2469))
            #expect(controller.activeGameID != fixture.gameID)
            guard case .failure(.contextChanged) = controller.visitorBuy(
                offer, marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: { fixture.marketID }) else {
                Issue.record("An offer from the previous game was accepted")
                return
            }
            #expect(controller.visitorInventory == [])
            #expect(controller.openGame(id: fixture.gameID))
            #expect(controller.visitorInventory == [])
            #expect(try controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: controller.gameGeneration,
                currentMarketID: { fixture.marketID }).get().first?.remaining == 2)
        }
    }

    @Test
    func legacyBackpackRequiresExplicitInitialization() throws {
        try withMarket(legacy: true) { fixture in
            let controller = fixture.controller
            let generation = controller.gameGeneration
            let offer = try #require(controller.visitorMarketOffers(
                marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: { fixture.marketID }).get().first)
            #expect(controller.visitorInventory == nil)
            guard case .failure(.engine(.inventoryUnavailable)) = controller.visitorBuy(
                offer, marketID: fixture.marketID, expectedGeneration: generation,
                currentMarketID: { fixture.marketID }) else {
                Issue.record("A purchase without a backpack was accepted")
                return
            }
            try controller.initializeVisitorInventory(expectedGeneration: generation,
                                                      contextIsValid: { true }).get()
            #expect(controller.openGame(id: fixture.gameID, saveCurrent: false))
            #expect(controller.visitorInventory == [])
        }
    }
}

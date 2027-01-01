import Foundation
import Testing
@testable import GameCore
import Persistence
@testable import APerfectLittleWorldWebServer

struct WebFeatureCommandTests {
    @Test func fairProductAndQueenFocusRoundTripAndPersist() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".web-feature-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let host = GameHost(root: root)
        let game = try host.createGame(name: "Features")
        let opened = try host.openGame(id: game.id, requestedSessionID: nil)
        let product = WebCommand.setFairFoodStallProduct(side: "east", product: "iceCream")
        let focus = WebCommand.setQueenFocus(focus: "buildFarms")
        for command in [product, focus] {
            let encoded = try JSONEncoder().encode(command)
            let decoded = try JSONDecoder().decode(WebCommand.self, from: encoded)
            _ = try host.command(gameID: game.id, sessionID: opened.sessionID, command: decoded)
        }
        #expect(throws: (any Error).self) {
            try host.command(gameID: game.id, sessionID: opened.sessionID,
                             command: .setFairFoodStallProduct(side: "bad", product: "fries"))
        }
        #expect(throws: (any Error).self) {
            try host.command(gameID: game.id, sessionID: opened.sessionID,
                             command: .setQueenFocus(focus: "bad"))
        }
        let strict = try host.setStrictness(gameID: game.id, sessionID: opened.sessionID, level: "strict")
        #expect(strict.snapshot.queen.strictness == .strict)
        try host.closeGame(gameID: game.id, sessionID: opened.sessionID)
        let reloaded = try host.openGame(id: game.id, requestedSessionID: nil)
        #expect(reloaded.snapshot.fair?.stallProducts?.first { $0.side == .east }?.product == .iceCream)
        #expect(reloaded.snapshot.queen.focus == .buildFarms)
        #expect(reloaded.snapshot.queen.strictness == .strict)
        try host.closeGame(gameID: game.id, sessionID: reloaded.sessionID)
    }

    @Test func houseStockTransfersValidateAndPersist() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".web-stock-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let host = GameHost(root: root)
        let game = try host.createGame(name: "Storage")
        let opened = try host.openGame(id: game.id, requestedSessionID: nil)
        let house = try #require(opened.snapshot.houses.first)
        let food = try #require(house.visitorHouseStock?.foodInventory?.amounts.first { $0.quantity >= $0.kind.pointsPerItem })
        let take = WebCommand.visitorTakeHouseStock(houseID: house.id, kind: "food", quantity: 1, foodKind: food.kind.rawValue, craftedSubtype: nil)
        let decoded = try JSONDecoder().decode(WebCommand.self, from: JSONEncoder().encode(take))
        let taken = try host.command(gameID: game.id, sessionID: opened.sessionID, command: decoded)
        #expect(taken.visitorInventory?.filter { $0.kind == .food && $0.foodKind == food.kind }.count == 1)
        let remaining = try #require(taken.snapshot.houses.first { $0.id == house.id }?.visitorHouseStock?.foodInventory?.amounts.first { $0.kind == food.kind }?.quantity)
        #expect(remaining == food.quantity - food.kind.pointsPerItem)
        #expect(throws: (any Error).self) {
            try host.command(gameID: game.id, sessionID: opened.sessionID,
                             command: .visitorDepositHouseStock(houseID: house.id, kind: "food", quantity: 2, foodKind: food.kind.rawValue, craftedSubtype: nil))
        }
        try host.closeGame(gameID: game.id, sessionID: opened.sessionID)
        let reopened = try host.openGame(id: game.id, requestedSessionID: nil)
        #expect(reopened.visitorInventory?.count == 1)
        let deposited = try host.command(gameID: game.id, sessionID: reopened.sessionID,
            command: .visitorDepositHouseStock(houseID: house.id, kind: "food", quantity: 1, foodKind: food.kind.rawValue, craftedSubtype: nil))
        #expect(deposited.visitorInventory?.isEmpty == true)
        #expect(deposited.snapshot.workers.filter { house.residentIDs.contains($0.id) }.allSatisfy { $0.mood == .happy })
        #expect(deposited.snapshot.houses.first { $0.id == house.id }?.visitorHouseStock?.foodInventory?.amounts.first { $0.kind == food.kind }?.quantity == food.quantity)
        try host.closeGame(gameID: game.id, sessionID: reopened.sessionID)
    }

    @Test func legacyBackpackRequiresExplicitCreation() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".web-legacy-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let host = GameHost(root: root)
        let game = try host.createGame(name: "Legacy")
        let store = try GameStore(folder: root.appendingPathComponent(game.id))
        var saved = try store.load()
        var world = try JSONDecoder().decode(World.self, from: saved.worldJSON)
        world.visitorInventory = nil
        saved.worldJSON = try JSONEncoder().encode(world)
        try store.save(saved)
        let opened = try host.openGame(id: game.id, requestedSessionID: nil)
        #expect(opened.visitorInventory == nil)
        let house = try #require(opened.snapshot.houses.first)
        #expect(throws: (any Error).self) {
            try host.command(gameID: game.id, sessionID: opened.sessionID,
                command: .visitorTakeHouseStock(houseID: house.id, kind: "food", quantity: 1, foodKind: nil, craftedSubtype: nil))
        }
        let initialized = try host.command(gameID: game.id, sessionID: opened.sessionID, command: .initializeVisitorInventory)
        #expect(initialized.visitorInventory?.isEmpty == true)
        #expect(throws: (any Error).self) {
            try host.command(gameID: game.id, sessionID: opened.sessionID, command: .initializeVisitorInventory)
        }
        try host.closeGame(gameID: game.id, sessionID: opened.sessionID)
        let reopened = try host.openGame(id: game.id, requestedSessionID: nil)
        #expect(reopened.visitorInventory?.isEmpty == true)
        try host.closeGame(gameID: game.id, sessionID: reopened.sessionID)
    }
}

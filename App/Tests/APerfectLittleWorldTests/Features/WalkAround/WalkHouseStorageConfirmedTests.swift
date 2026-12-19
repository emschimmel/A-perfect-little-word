import Foundation
import GameCore
import Persistence
import SceneKit
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkHouseStorageConfirmedTests {
    @Test(arguments: [false, true])
    func houseHingesFollowStoragePresentationWhileRunningOrPaused(paused: Bool) async throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = paused
        let houseID = try #require(snapshot.houses.first?.id)
        let view = WalkBuildingSceneView()

        func apply(_ food: Bool?) {
            view.apply(snapshot: snapshot, buildingID: houseID, isHouse: true, isSchool: false,
                       floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: food == nil, language: .en, classroomTitle: { $0 },
                       commandVersion: 0, command: .forward, jumpVersion: 0,
                       storageIsFood: food)
        }

        func waitForHinges(_ fridge: SCNNode, _ chest: SCNNode, food: Bool?) async throws {
            let clock = ContinuousClock()
            let deadline = clock.now.advanced(by: .seconds(5))
            let fridgeTarget: CGFloat = food == true ? -.pi / 2 : 0
            let chestTarget: CGFloat = food == false ? -.pi / 2 : 0
            while clock.now < deadline {
                if abs(fridge.eulerAngles.y - fridgeTarget) < 0.02 &&
                    abs(chest.eulerAngles.x - chestTarget) < 0.02 { return }
                try await Task.sleep(for: .milliseconds(25))
            }
            #expect(abs(fridge.eulerAngles.y - fridgeTarget) < 0.02)
            #expect(abs(chest.eulerAngles.x - chestTarget) < 0.02)
        }

        apply(nil)
        let root = try #require(view.scene?.rootNode)
        let fridge = try #require(root.childNode(withName: "houseFridgeHinge", recursively: true))
        let chest = try #require(root.childNode(withName: "houseChestHinge", recursively: true))
        #expect(root.childNode(withName: "houseFridge", recursively: true) != nil)
        #expect(root.childNode(withName: "select:houseStorage:chest", recursively: true) != nil)

        for food in [true, false] {
            apply(food)
            try await waitForHinges(fridge, chest, food: food)
            #expect(view.scene?.rootNode === root)
            #expect(abs(fridge.eulerAngles.y - (food ? -.pi / 2 : 0)) < 0.02)
            #expect(abs(chest.eulerAngles.x - (food ? 0 : -.pi / 2)) < 0.02)
            apply(nil)
            try await waitForHinges(fridge, chest, food: nil)
            #expect(abs(fridge.eulerAngles.y) < 0.02)
            #expect(abs(chest.eulerAngles.x) < 0.02)
        }
    }

    @Test(arguments: [false, true])
    func storageSessionReleasesExactlyOnce(food: Bool) {
        var releases = 0
        let session = WalkHouseStorageSession(isFood: food) { releases += 1 }
        #expect(session.isFood == food)
        #expect(releases == 0)
        session.finish()
        session.finish()
        #expect(releases == 1)
    }

    @Test
    func foodAndMaterialTransfersPersistAcrossGameReopen() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-house-storage-\(token)")
        let defaults = try #require(UserDefaults(suiteName: "walk-house-storage-\(token)"))
        defer {
            defaults.removePersistentDomain(forName: "walk-house-storage-\(token)")
            try? FileManager.default.removeItem(at: root)
        }
        let controller = EngineController(seed: 42, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { 1_000_000_000 })
        let gameID = try #require(controller.activeGameID)
        let store = try GameStore(folder: root.appendingPathComponent(gameID))
        var saved = try store.load()
        var json = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        var houses = try #require(json["houses"] as? [[String: Any]])
        houses[0]["food"] = 3
        houses[0]["wood"] = 3
        json["houses"] = houses
        saved.worldJSON = try JSONSerialization.data(withJSONObject: json)
        try store.save(saved)
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        let houseID = try #require(controller.snapshot.houses.first?.id)

        func transfer(_ kind: VisitorItemKind, _ amount: Int, take: Bool) -> Result<Void, WalkCommerceFailure> {
            controller.visitorTransferHouseStock(houseID: houseID, kind: kind, quantity: amount,
                                                  take: take, expectedGeneration: controller.gameGeneration,
                                                  contextIsValid: { true })
        }
        func home(_ kind: VisitorItemKind) throws -> Int {
            try #require(controller.snapshot.houses.first { $0.id == houseID }?.visitorHouseStock).quantity(of: kind)
        }
        for kind in [VisitorItemKind.food, .wood] {
            #expect(try home(kind) == 3)
            try transfer(kind, 2, take: true).get()
            #expect(try home(kind) == 1)
            try transfer(kind, 1, take: false).get()
            #expect(try home(kind) == 2)
            guard case .failure(.engine(.invalidQuantity)) = transfer(kind, 3, take: true),
                  case .failure(.engine(.invalidQuantity)) = transfer(kind, 2, take: false) else {
                Issue.record("Insufficient stock was not rejected for \(kind)")
                return
            }
            #expect(try home(kind) == 2)
            #expect(controller.visitorInventory?.filter { $0.kind == kind }.count == 1)
        }
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        for kind in [VisitorItemKind.food, .wood] {
            #expect(try home(kind) == 2)
            #expect(controller.visitorInventory?.filter { $0.kind == kind }.count == 1)
            try transfer(kind, 2, take: true).get()
            #expect(try home(kind) == 0)
            guard case .failure(.engine(.invalidQuantity)) = transfer(kind, 1, take: true) else {
                Issue.record("Empty stock was not rejected for \(kind)")
                return
            }
        }
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        for kind in [VisitorItemKind.food, .wood] {
            #expect(try home(kind) == 0)
            #expect(controller.visitorInventory?.filter { $0.kind == kind }.count == 3)
        }
    }
}

import Foundation
import Testing
import GameCore
@testable import APerfectLittleWorld

struct RiskControlTests {
    @MainActor @Test func riskEditsPublishPersistAndPreserveClock() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("App/.risk-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let controller = EngineController(seed: 42, saveRoot: root)
        let houses = controller.snapshot.houses
        let first = try #require(houses.first)
        let second = try #require(houses.dropFirst().first)
        #expect(controller.snapshot.generalRiskLevel == 0)
        #expect(first.riskLevel == 0 && second.riskLevel == 0)
        controller.setSpeed(2)
        controller.togglePause()
        #expect(controller.setGeneralRisk(6))
        #expect(controller.setHouseholdRisk(houseID: first.id, 4))
        #expect(controller.snapshot.generalRiskLevel == 6)
        #expect(controller.snapshot.houses.first { $0.id == first.id }?.riskLevel == 4)
        #expect(controller.snapshot.houses.first { $0.id == second.id }?.riskLevel == 0)
        #expect(controller.snapshot.isPaused && controller.snapshot.speed == 2)
        #expect(!controller.setGeneralRisk(-1) && !controller.setGeneralRisk(7))
        #expect(!controller.setHouseholdRisk(houseID: first.id, -1))
        #expect(!controller.setHouseholdRisk(houseID: first.id, 7))
        #expect(!controller.setHouseholdRisk(houseID: -1, 3))
        controller.setQueenStrictness(.medium)
        let expected = GameEngine(seed: 42)
        #expect(expected.setGeneralRisk(6))
        #expect(expected.setHouseholdRisk(houseID: first.id, 4))
        expected.setQueenStrictness(.medium)
        #expect(controller.snapshot.houses.first { $0.id == first.id }?.effectiveRisk == expected.snapshot.houses.first { $0.id == first.id }?.effectiveRisk)
        let restored = EngineController(saveRoot: root)
        #expect(restored.persistenceError == nil)
        #expect(restored.snapshot.generalRiskLevel == 6)
        #expect(restored.snapshot.houses.first { $0.id == first.id }?.riskLevel == 4)
        #expect(restored.snapshot.houses.first { $0.id == second.id }?.riskLevel == 0)
        #expect(restored.snapshot.houses.first { $0.id == first.id }?.effectiveRisk == controller.snapshot.houses.first { $0.id == first.id }?.effectiveRisk)
        #expect(restored.snapshot.isPaused && restored.snapshot.speed == 2)
    }

    @MainActor @Test func mockRejectsRiskEdits() throws {
        let controller = EngineController(useMock: true)
        let house = try #require(controller.snapshot.houses.first)
        let before = controller.snapshot.generalRiskLevel
        #expect(!controller.canEditRisk)
        #expect(!controller.setGeneralRisk(3))
        #expect(!controller.setHouseholdRisk(houseID: house.id, 3))
        #expect(controller.snapshot.generalRiskLevel == before)
        #expect(controller.snapshot.houses.first?.riskLevel == house.riskLevel)
    }
}

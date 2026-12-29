import Foundation
import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct EntityEditTests {
    @MainActor @Test func namesValidationAndImmediateSnapshot() throws {
        let controller = EngineController(seed: 42)
        controller.togglePause()
        controller.setSpeed(5)
        let worker = try #require(controller.snapshot.workers.first)
        let house = try #require(controller.snapshot.houses.first)
        #expect(controller.rename(id: worker.id, name: " \n", isWorker: true) == .emptyName)
        #expect(controller.rename(id: worker.id, name: String(repeating: "a", count: 21), isWorker: true) == .nameTooLong)
        #expect(controller.rename(id: worker.id, name: String(repeating: "👨‍👩‍👧‍👦", count: 20), isWorker: true) == .success)
        #expect(controller.snapshot.workers.first(where: { $0.id == worker.id })?.name == String(repeating: "👨‍👩‍👧‍👦", count: 20))
        #expect(controller.rename(id: house.id, name: "Bos 9!", isWorker: false) == .success)
        #expect(controller.snapshot.houses.first(where: { $0.id == house.id })?.name == "Bos 9!")
        #expect(controller.snapshot.isPaused && controller.snapshot.speed == 5)
        #expect(controller.rename(id: -123, name: "Naam", isWorker: true) == .rejected)
    }

    @MainActor @Test func colorsMainBuildingAndScene() throws {
        let controller = EngineController(seed: 42)
        let house = try #require(controller.snapshot.houses.first)
        let main = controller.snapshot.castle
        let before = controller.snapshot
        #expect(controller.setAppearance(id: house.id, wall: "#11AA33", roof: "#3344CC") == .success)
        let appearance = try #require(controller.appearance(id: house.id))
        #expect(appearance.wallColorHex == "#11AA33" && appearance.roofColorHex == "#3344CC")
        #expect(controller.rename(id: main.id, name: "Kasteel", isWorker: false) == .success)
        #expect(controller.snapshot.castle.name == "Kasteel")
        #expect(controller.setAppearance(id: main.id, wall: "#ABCDEF", roof: "#113355") == .success)
        #expect(controller.snapshot.castle.appearance.wallColorHex == "#ABCDEF")
        for style in VisualStyle.allCases {
            let scene = SceneBuilder(snapshot: controller.snapshot, style: style).build()
            let node = try #require(scene.rootNode.childNode(withName: "select:house:\(house.id)", recursively: true))
            let previous = SceneBuilder(snapshot: before, style: style).build()
            let oldHouse = try #require(previous.rootNode.childNode(withName: "select:house:\(house.id)", recursively: true))
            #expect(node.childNodes.first?.geometry?.firstMaterial?.diffuse.contents as? NSColor != oldHouse.childNodes.first?.geometry?.firstMaterial?.diffuse.contents as? NSColor)
            if style == .lowPoly { #expect(node.childNodes.first?.geometry?.firstMaterial?.diffuse.contents as? NSColor == Palette.color("#11AA33")) }
            let castle = try #require(scene.rootNode.childNode(withName: "select:__castle__", recursively: true))
            let oldCastle = try #require(previous.rootNode.childNode(withName: "select:__castle__", recursively: true))
            let wall = try #require(castle.childNode(withName: "castleMainBody", recursively: false)?.childNodes.first?.geometry?.firstMaterial?.diffuse.contents as? NSColor)
            let oldWall = try #require(oldCastle.childNode(withName: "castleMainBody", recursively: false)?.childNodes.first?.geometry?.firstMaterial?.diffuse.contents as? NSColor)
            #expect(wall != oldWall)
            if style == .lowPoly { #expect(wall == Palette.color("#ABCDEF")) }
        }
        #expect(controller.setAppearance(id: house.id, wall: "bad", roof: nil) == .rejected)
        #expect(controller.appearance(id: house.id) == appearance)
    }

    @MainActor @Test func editsAreSavedAndRestored() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("App/.edit-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let first = EngineController(seed: 42, saveRoot: root)
        let house = try #require(first.snapshot.houses.first)
        let main = first.snapshot.castle
        #expect(first.rename(id: house.id, name: "Eigen huis", isWorker: false) == .success)
        #expect(first.setAppearance(id: house.id, wall: "#AABBCC", roof: "#123456") == .success)
        #expect(first.setAppearance(id: house.id, wall: "#AABBCC", roof: "#123456", layout: 5) == .success)
        #expect(first.setAppearance(id: house.id, wall: "#AABBCC", roof: "#123456", houseSkin: 3) == .success)
        #expect(first.rename(id: main.id, name: "Mijn kasteel", isWorker: false) == .success)
        let restored = EngineController(seed: 999, saveRoot: root)
        #expect(restored.snapshot.houses.first(where: { $0.id == house.id })?.name == "Eigen huis")
        #expect(restored.appearance(id: house.id)?.roofColorHex == "#123456")
        #expect(restored.appearance(id: house.id)?.layoutIndex == 5)
        #expect(restored.appearance(id: house.id)?.houseSkinIndex == 3)
        #expect(restored.snapshot.castle.name == "Mijn kasteel")
        #expect(restored.persistenceError == nil)
    }
}

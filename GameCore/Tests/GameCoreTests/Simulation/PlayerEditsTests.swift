import Foundation
import Testing
@testable import GameCore

@Suite struct PlayerEditsTests {
    @Test func namesValidateAndPersistAcrossSnapshotsAndSave() throws {
        let e = GameEngine(seed: 40)
        let worker = e.world.people[0].id
        let house = e.world.houses[0].id
        let workplace = e.world.buildings[0].id
        let castle = e.world.main.id
        let twenty = String(repeating: "👩🏽‍🚀", count: 20)
        #expect(e.renameWorker(id: worker, name: twenty))
        #expect(!e.renameWorker(id: worker, name: twenty + "a"))
        #expect(!e.renameWorker(id: worker, name: " \n\t"))
        #expect(!e.renameWorker(id: -1, name: "No"))
        #expect(e.renameBuilding(id: house, name: "Home 2!"))
        #expect(e.renameBuilding(id: workplace, name: "Home 2!"))
        #expect(e.renameBuilding(id: castle, name: "Castle"))
        #expect(!e.renameBuilding(id: -1, name: "No"))
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world))
        let snap = restored.snapshot()
        #expect(snap.workers.first { $0.id == worker }?.name == twenty)
        #expect(snap.workers.first { $0.id == worker }?.homeName == "Home 2!")
        #expect(snap.houses.first { $0.id == house }?.name == "Home 2!")
        #expect(snap.buildings.first { $0.id == workplace }?.name == "Home 2!")
        #expect(restored.main.name == "Castle")
    }

    @Test func buildingColoursValidateAndRoundTrip() throws {
        var w = World(seed: 5)
        let market = w.nextID
        w.buildings.append(.init(id: market, name: "Market", type: .market, position: GridPoint(x: 4, y: 1)))
        let e = GameEngine(world: w)
        let house = w.houses[0].id, office = w.buildings[0].id, castle = w.main.id
        #expect(e.setBuildingAppearance(id: house, wallColorHex: "#112233", roofColorHex: "#aBcDeF"))
        #expect(e.setBuildingAppearance(id: office, wallColorHex: "#ff0000", roofColorHex: "#000000"))
        #expect(e.setBuildingAppearance(id: castle, wallColorHex: "#123456", roofColorHex: "#789abc"))
        #expect(e.setBuildingAppearance(id: market, wallColorHex: "#ffffff", roofColorHex: nil))
        #expect(e.setBuildingAppearance(id: house, wallColorHex: "#112233", roofColorHex: "#aBcDeF", layoutIndex: 5))
        #expect(e.setBuildingAppearance(id: house, wallColorHex: "#112233", roofColorHex: "#aBcDeF", houseSkinIndex: 4))
        #expect(!e.setBuildingAppearance(id: house, wallColorHex: "#112233", roofColorHex: "#aBcDeF", layoutIndex: 6))
        #expect(!e.setBuildingAppearance(id: house, wallColorHex: "#112233", roofColorHex: "#aBcDeF", houseSkinIndex: 6))
        #expect(!e.setBuildingAppearance(id: office, wallColorHex: "#ff0000", roofColorHex: "#000000", houseSkinIndex: 2))
        #expect(!e.setBuildingAppearance(id: castle, wallColorHex: "#123456", roofColorHex: "#789abc", houseSkinIndex: 2))
        #expect(!e.setBuildingAppearance(id: market, wallColorHex: "#ffffff", roofColorHex: "#123456"))
        #expect(!e.setBuildingAppearance(id: house, wallColorHex: "#xxxxxx", roofColorHex: nil))
        #expect(!e.setBuildingAppearance(id: -1, wallColorHex: "#ffffff", roofColorHex: nil))
        let snap = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)).snapshot()
        #expect(snap.houses.first { $0.id == house }?.appearance.wallColorHex == "#112233")
        #expect(snap.houses.first { $0.id == house }?.appearance.layoutIndex == 5)
        #expect(snap.houses.first { $0.id == house }?.appearance.houseSkinIndex == 4)
        #expect(snap.buildings.first { $0.id == office }?.appearance.roofColorHex == "#000000")
        #expect(snap.buildings.first { $0.id == market }?.appearance.roofColorHex == nil)
        #expect(snap.castle.appearance.wallColorHex == "#123456")

        let legacy = Data(##"{"wallColorHex":"#112233","roofColorHex":"#445566","layoutIndex":3}"##.utf8)
        let oldAppearance = try JSONDecoder().decode(BuildingAppearance.self, from: legacy)
        #expect(oldAppearance.houseSkinIndex == nil)
        e.world.houses[0].appearance = oldAppearance
        #expect(e.setBuildingAppearance(id: house, wallColorHex: "#112233", roofColorHex: "#445566", layoutIndex: 1))
        #expect(e.snapshot.houses.first { $0.id == house }?.appearance.houseSkinIndex == 3)
        #expect(e.setBuildingAppearance(id: house, wallColorHex: "#AABBCC", roofColorHex: "#445566"))
        #expect(e.snapshot.houses.first { $0.id == house }?.appearance.layoutIndex == 1)
        #expect(e.snapshot.houses.first { $0.id == house }?.appearance.houseSkinIndex == 3)
    }
}

import SceneKit
import Testing
import GameCore
@testable import APerfectLittleWorld

struct RestaurantInteriorTests {
    private func snapshot(level: Int) -> (WorldSnapshot, ID) {
        var snapshot = MockWorldSnapshot.make()
        var building = snapshot.buildings[0]
        building.type = .restaurant
        building.level = level
        snapshot.buildings = [building]
        return (snapshot, building.id)
    }

    @Test
    func levelTenAddsTheThirdTableOnTheTerrace() throws {
        let (snapshot, id) = snapshot(level: 10)
        let root = WorkplaceInteriorBuilder(
            snapshot: snapshot, id: id, barn: false, style: .lowPoly
        ).build().rootNode

        #expect(root.childNode(withName: "restaurantDiningTable", recursively: true) != nil)
        #expect(root.childNode(withName: "restaurantTerrace", recursively: false) != nil)
        #expect(count("restaurantDiningTable", in: root) == 3)
    }

    @Test
    func levelTwentyAddsAnUpperFloorTableAndStairAccess() throws {
        let (snapshot, id) = snapshot(level: 20)
        let ground = WorkplaceInteriorBuilder(
            snapshot: snapshot, id: id, barn: false, style: .lowPoly
        ).build().rootNode
        let upperBuilder = WorkplaceInteriorBuilder(
            snapshot: snapshot, id: id, barn: false, style: .lowPoly, floorIndex: 1
        )
        let upper = upperBuilder.build().rootNode

        #expect(upperBuilder.floorCount == 2)
        #expect(count("restaurantDiningTable", in: ground) == 4)
        #expect(ground.childNode(withName: "select:floor:1", recursively: true) != nil)
        #expect(count("stair", in: ground) == 5)
        #expect(upper.childNode(withName: "restaurantUpperFloorSurface", recursively: false) != nil)
        #expect(count("restaurantDiningTable", in: upper) == 1)
        #expect(upper.childNode(withName: "select:floor:0", recursively: true) != nil)
        #expect(count("stair", in: upper) == 5)
    }

    private func count(_ name: String, in root: SCNNode) -> Int {
        var count = 0
        root.enumerateChildNodes { node, _ in
            if node.name == name { count += 1 }
        }
        return count
    }
}

import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct CoopInteriorTests {
    private func scene(_ snapshot: WorldSnapshot) -> SCNScene {
        WorkplaceInteriorBuilder(snapshot: snapshot, id: 301, barn: false, style: .lowPoly).build()
    }

    private func bird(_ id: ID, in scene: SCNScene) -> SCNNode? {
        scene.rootNode.childNode(withName: "bird:\(id)", recursively: false)
    }

    @Test
    func onlyKnownIndoorBirdsAppearAndBroodyFamiliesStayTogether() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.coops[0].animals[2].isBroody = true // 304 remains inside
        var chick = snapshot.coops[0].animals[2]
        chick.id = 307
        chick.name = "Chick"
        chick.isChick = true
        chick.isBroody = false
        chick.motherName = snapshot.coops[0].animals[2].name
        snapshot.coops[0].animals.append(chick)
        var unknown = chick
        unknown.id = nil
        snapshot.coops[0].animals.append(unknown)

        for progress in [10.0 / 24, 21.0 / 24] {
            snapshot.dayProgress = progress
            let result = scene(snapshot)
            #expect(bird(302, in: result) == nil) // snapshot says outside
            #expect(bird(303, in: result) == nil)
            #expect(result.rootNode.childNodes.filter { $0.name?.hasPrefix("bird:") == true }.count == 4)
            let hen = try #require(bird(304, in: result))
            let youngster = try #require(bird(307, in: result))
            #expect(abs(hen.position.x - youngster.position.x) < 0.6)
            #expect(hen.position.z == -3)
            #expect(abs(youngster.position.z - (-2)) < 0.2)
        }
        snapshot.schemaVersion = 10
        #expect(scene(snapshot).rootNode.childNodes.allSatisfy { $0.name?.hasPrefix("bird:") != true })
    }

    @Test
    func waterBirdDipsAndLiftsWhileFeedBirdPecks() throws {
        var snapshot = MockWorldSnapshot.make()
        // 304 and 305 are the first two known indoor birds, at feed and water.
        // Choose two clock instants at opposite phases for the water bird.
        let waterID: ID = 305
        func progress(_ angle: Double) -> Double {
            let absoluteMinute = ((180 * 2 * Double.pi + angle) / 1.8 - Double(waterID % 31)) / 0.3
            return (absoluteMinute - Double(snapshot.day) * 1440) / 1440
        }
        func headY(_ id: ID, _ snapshot: WorldSnapshot) throws -> CGFloat {
            let node = try #require(bird(id, in: scene(snapshot)))
            return try #require(node.childNode(withName: "birdHead", recursively: false)).position.y
        }

        snapshot.dayProgress = progress(.pi / 2)
        let dipped = try headY(waterID, snapshot)
        snapshot.dayProgress = progress(3 * .pi / 2)
        let lifted = try headY(waterID, snapshot)
        #expect(dipped < 0.69)
        #expect(lifted > 0.69)
        #expect(try headY(304, snapshot) <= 0.69)

        // A pause or speed change alone must not advance illustrative motion.
        let before = try headY(waterID, snapshot)
        snapshot.isPaused = true
        snapshot.speed = 60
        #expect(try headY(waterID, snapshot) == before)
    }
}

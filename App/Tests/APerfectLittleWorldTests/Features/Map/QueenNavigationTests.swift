import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct QueenNavigationTests {
    @Test func resolvesCastleAndOtherBuildingTargets() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.queenRoom = .bedroom
        #expect(QueenNavigationDestination.resolve(in: snapshot) == .castle(.bedroom))
        snapshot.castle.queenPosition = snapshot.castle.position
        #expect(QueenNavigationDestination.resolve(in: snapshot) == .outdoors)
        snapshot.castle.queenPosition = nil
        snapshot.castle.queenTargetBuildingID = snapshot.castle.id
        #expect(QueenNavigationDestination.resolve(in: snapshot) == .castle(.bedroom))

        snapshot.castle.queenTargetBuildingID = snapshot.houses[0].id
        #expect(QueenNavigationDestination.resolve(in: snapshot) == .house(snapshot.houses[0].id))
        snapshot.castle.queenTargetBuildingID = snapshot.buildings[1].id
        #expect(QueenNavigationDestination.resolve(in: snapshot) == .school(snapshot.buildings[1].id))
        snapshot.castle.queenTargetBuildingID = snapshot.buildings[0].id
        #expect(QueenNavigationDestination.resolve(in: snapshot) == .workplace(snapshot.buildings[0].id))
        snapshot.buildings[0].type = .market
        #expect(QueenNavigationDestination.resolve(in: snapshot) == .market(snapshot.buildings[0].id))
        snapshot.buildings.removeFirst()
        #expect(QueenNavigationDestination.resolve(in: snapshot) == nil)
    }

    @Test func interiorsUseActualLocationInsteadOfTargetAlone() {
        var snapshot = MockWorldSnapshot.make()
        let houseID = snapshot.houses[0].id
        let schoolID = snapshot.buildings[1].id
        let workplaceID = snapshot.buildings[0].id
        snapshot.buildings[0].type = .woodGathererOffice
        for (id, school) in [(houseID, false), (schoolID, true)] {
            snapshot.castle.queenTargetBuildingID = id
            for floor in -1...1 {
                let scene = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: school, floor: floor, style: .lowPoly).build()
                #expect((scene.rootNode.childNode(withName: "queen", recursively: true) != nil) == (floor == 0))
            }
            snapshot.castle.queenPosition = snapshot.castle.position
            let travelling = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: school, floor: 0, style: .lowPoly).build()
            #expect(travelling.rootNode.childNode(withName: "queen", recursively: true) == nil)
            snapshot.castle.queenPosition = nil
        }
        snapshot.castle.queenTargetBuildingID = workplaceID
        let workplace = WorkplaceInteriorBuilder(snapshot: snapshot, id: workplaceID, barn: false, style: .lowPoly).build()
        #expect(workplace.rootNode.childNode(withName: "queen", recursively: true) != nil)
        snapshot.castle.queenPosition = snapshot.castle.position
        let travelling = WorkplaceInteriorBuilder(snapshot: snapshot, id: workplaceID, barn: false, style: .lowPoly).build()
        #expect(travelling.rootNode.childNode(withName: "queen", recursively: true) == nil)
        snapshot.buildings[0].type = .market
        let market = MarketInteriorBuilder(snapshot: snapshot, id: workplaceID, style: .lowPoly).build()
        #expect(market.rootNode.childNode(withName: "queen", recursively: true) == nil)
        snapshot.castle.queenPosition = nil
        let present = MarketInteriorBuilder(snapshot: snapshot, id: workplaceID, style: .lowPoly).build()
        #expect(present.rootNode.childNodes.filter { $0.name == "queen" }.count == 1)
        let castle = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: snapshot.castle.queenRoom).build()
        #expect(castle.rootNode.childNode(withName: "queen", recursively: true) == nil)
    }

    @MainActor @Test func followingTracksInterpolatedQueenAndIndoorTransitions() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var snapshot = MockWorldSnapshot.make()
        var start = snapshot.castle.position
        start.x = 0; start.y = 0
        var end = start; end.x = 2
        snapshot.castle.queenPosition = start
        snapshot.castle.queenRoute = [start, end]
        snapshot.castle.queenRouteProgress = 0.25
        snapshot.castle.queenRouteStepMinutes = [12]
        snapshot.isPaused = false
        view.update(snapshot: snapshot, style: .lowPoly)
        #expect(view.scene?.rootNode.childNode(withName: "select:__queen__", recursively: true) != nil)
        view.setQueenFollow(true, snapshot: snapshot)
        let camera = try #require(view.pointOfView)
        #expect(abs(camera.position.x - 18.5) < 0.001)
        view.renderer(view, updateAtTime: 100)
        view.renderer(view, updateAtTime: 100.625)
        #expect(abs(camera.position.x - (18 + 2.0 / 3.0)) < 0.001)
        view.setQueenFollow(false, snapshot: snapshot)
        let stopped = camera.position.x
        view.renderer(view, updateAtTime: 101)
        #expect(camera.position.x == stopped)

        snapshot.castle.queenPosition = nil
        snapshot.castle.queenTargetBuildingID = snapshot.houses[0].id
        snapshot.castle.carriagePosition = nil
        view.update(snapshot: snapshot, style: .lowPoly)
        view.setQueenFollow(true, snapshot: snapshot)
        let indoorCamera = try #require(view.pointOfView)
        #expect(indoorCamera.position.x == CGFloat(snapshot.houses[0].position.x) + 18)
        #expect(indoorCamera.position.z == CGFloat(snapshot.houses[0].position.y) + 25)
        #expect(view.scene?.rootNode.childNode(withName: "queen", recursively: false) == nil)
        snapshot.castle.queenTargetBuildingID = nil
        view.update(snapshot: snapshot, style: .lowPoly)
        view.setQueenFollow(true, snapshot: snapshot)
        #expect(view.pointOfView?.position.x == CGFloat(snapshot.castle.position.x) + 18)
    }
}

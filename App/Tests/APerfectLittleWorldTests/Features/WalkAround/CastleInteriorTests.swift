import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct CastleInteriorTests {
    @Test func engineSnapshotsPutQueenAndJesterInTheirScheduledBeds() throws {
        let engine = GameEngine(seed: 812)
        for advance in [0, 419, 1, 900] {
            if advance > 0 { engine.advance(minutes: advance) }
            let snapshot = engine.snapshot
            let sleeping = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 22.0 / 24
            let bedroom = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .bedroom).build()
            let queen = bedroom.rootNode.childNode(withName: "queen", recursively: false)
            #expect((queen != nil) == sleeping)
            if sleeping { #expect(try #require(queen).eulerAngles.x < -1) }
            if sleeping {
                let quarters = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .staffQuarters).build()
                let jester = try #require(quarters.rootNode.childNode(withName: "jester", recursively: false))
                #expect(jester.eulerAngles.x < -1)
            }
        }
    }

    @Test func bedsAndSleepPosesFollowScheduleAndRoom() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.queenRoom = .bedroom
        snapshot.castle.jester?.room = .staffQuarters
        snapshot.castle.jester?.animation = nil
        for style in VisualStyle.allCases {
            for (minute, asleep) in [(0, true), (419, true), (420, false), (1319, false), (1320, true)] {
                snapshot.dayProgress = Double(minute) / 1440
                let bedroom = CastleInteriorBuilder(snapshot: snapshot, style: style, room: .bedroom).build()
                let queen = try #require(bedroom.rootNode.childNode(withName: "queen", recursively: false))
                let queenBed = try #require(bedroom.rootNode.childNode(withName: "queenBed", recursively: false))
                #expect((queen.eulerAngles.x < -1) == asleep)
                if asleep {
                    #expect(abs(queen.position.x - queenBed.position.x) < 0.01)
                    #expect(abs(queen.position.z - queenBed.position.z) < 1)
                }
                let quarters = CastleInteriorBuilder(snapshot: snapshot, style: style, room: .staffQuarters).build()
                let beds = (0..<12).compactMap { quarters.rootNode.childNode(withName: "staffBed:\($0)", recursively: true) }
                #expect(beds.count == 12)
                #expect(Set(beds.map { $0.position.x }).count == 6)
                let jester = try #require(quarters.rootNode.childNode(withName: "jester", recursively: false))
                #expect((jester.eulerAngles.x < -1) == asleep)
                if asleep {
                    let bed = try #require(quarters.rootNode.childNode(withName: "staffBed:5", recursively: true))
                    #expect(abs(jester.position.x - bed.position.x) < 0.01)
                    #expect(abs(jester.position.z - bed.position.z) < 0.75)
                }
            }
        }
    }

    @Test func queenAndJesterOnlyAppearInTheirSnapshotRooms() {
        var snapshot = MockWorldSnapshot.make()
        snapshot.dayProgress = 0
        snapshot.castle.queenRoom = .bedroom
        snapshot.castle.jester?.room = .kitchen
        snapshot.castle.jester?.animation = nil
        for room in CastleRoom.allCases {
            let scene = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: room).build()
            #expect((scene.rootNode.childNode(withName: "queen", recursively: false) != nil) == (room == .bedroom))
            let jester = scene.rootNode.childNode(withName: "jester", recursively: false)
            #expect((jester != nil) == (room == .kitchen))
            if let jester { #expect(jester.eulerAngles.x == 0) }
        }
        for target in [snapshot.castle.id, snapshot.houses[0].id] {
            snapshot.castle.queenTargetBuildingID = target
            let scene = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .bedroom).build()
            #expect((scene.rootNode.childNode(withName: "queen", recursively: false) != nil) == (target == snapshot.castle.id))
        }
        snapshot.castle.queenTargetBuildingID = snapshot.castle.id
        snapshot.castle.queenPosition = snapshot.castle.position
        let travelling = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .bedroom).build()
        #expect(travelling.rootNode.childNode(withName: "queen", recursively: false) == nil)
        snapshot.castle.jester = nil
        let absent = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .kitchen).build()
        #expect(absent.rootNode.childNode(withName: "jester", recursively: false) == nil)
    }

    @Test func staffCountsAndPrisonerPlacementComeFromRoomData() throws {
        var snapshot = MockWorldSnapshot.make()
        let quarters = try #require(snapshot.castle.rooms.firstIndex { $0.room == .staffQuarters })
        snapshot.castle.rooms[quarters].staff[0].count = 2
        snapshot.castle.rooms[quarters].staff[1].count = 0
        let scenes = CastleRoom.allCases.map { CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: $0).build() }
        #expect(scenes.reduce(0) { $0 + $1.rootNode.childNodes.filter { $0.name == "staff:guardDuty" }.count } == 2)
        #expect(scenes.allSatisfy { $0.rootNode.childNodes.allSatisfy { $0.name != "staff:servant" } })
        let dungeon = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .dungeon).build()
        let prisoners = dungeon.rootNode.childNodes.filter { $0.name == "staff:prisoner" }
        #expect(prisoners.count == 2)
        #expect(prisoners.allSatisfy { abs($0.position.x) > 2 && $0.position.z < -1.5 })
        snapshot.castle.rooms.removeAll { $0.room == .staffQuarters }
        let empty = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .staffQuarters).build()
        #expect(empty.rootNode.childNodes.allSatisfy { $0.name?.hasPrefix("staff:") != true })
    }

    @Test func roomPortalsHaveLargeInvisibleClickTargets() throws {
        let snapshot = MockWorldSnapshot.make()
        let scene = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .throneRoom).build()
        let target = try #require(scene.rootNode.childNode(withName: "castlePortalHitTarget", recursively: true))
        let plane = try #require(target.geometry as? SCNPlane)
        #expect(plane.width >= 1.3)
        #expect(plane.height >= 2.0)
        #expect(target.geometry?.firstMaterial?.writesToDepthBuffer == false)
    }

    @Test func performingJesterStaysNearPresentQueenOrStaff() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.dayProgress = 0.5
        snapshot.castle.jester?.room = .kitchen
        for animation in [JesterAnimation.handstand, .juggling, .playingWithFood] {
            snapshot.castle.jester?.animation = animation
            for queenHere in [true, false] {
                snapshot.castle.queenRoom = queenHere ? .kitchen : .bedroom
                let scene = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .kitchen).build()
                let jester = try #require(scene.rootNode.childNode(withName: "jester", recursively: false))
                let companion = try #require(scene.rootNode.childNode(withName: queenHere ? "queen" : "staff:chef", recursively: false))
                #expect(abs(jester.position.x - companion.position.x) < 1.31)
                #expect(abs(jester.position.z - companion.position.z) <= 0.6)
            }
        }
        snapshot.castle.jester?.room = .dungeon
        let dungeon = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .dungeon).build()
        let jester = try #require(dungeon.rootNode.childNode(withName: "jester", recursively: false))
        let prisoner = try #require(dungeon.rootNode.childNode(withName: "staff:prisoner", recursively: false))
        #expect(abs(jester.position.x - prisoner.position.x) < 0.01)
        #expect(jester.position.z > prisoner.position.z)
        #expect(jester.position.z < 0)
    }

}

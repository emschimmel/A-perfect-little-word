import Testing
import GameCore
@testable import APerfectLittleWorld

struct WalkConversationSourceTests {
    @Test
    func sourceSpecificPresenceAndSceneContext() throws {
        var snapshot = MockWorldSnapshot.make()
        func permits(_ source: WalkConversationSource, _ id: ID, building: ID? = nil,
                     market: ID? = nil, room: CastleRoom? = nil, generation: Int = 7) -> Bool {
            source.permits(id, snapshot: snapshot, generation: generation, walking: true,
                           buildingID: building, marketID: market, castleRoom: room)
        }
        let house = WalkConversationSource.building(.init(buildingID: 1, isHouse: true,
                                                           isSchool: false, floor: 0, barn: false))
        #expect(permits(house, 1, building: 1))
        #expect(!permits(house, 1)) // cannot fall back to outdoor selection
        snapshot.workers[0].position = snapshot.houses[0].position
        #expect(!permits(house, 1, building: 1))
        let outdoor = try #require(WalkConversationSource.outdoorSelection(id: 1, snapshot: snapshot))
        #expect(permits(outdoor, 1))
        #expect(!permits(outdoor, 1, building: 1))
        snapshot.workers[0].position = snapshot.houses[1].position
        #expect(!permits(outdoor, 1))

        snapshot.workers[0].position = nil
        snapshot.workers[0].dinnerLocation = .garden
        let garden = try #require(WalkConversationSource.outdoorSelection(id: 1, snapshot: snapshot))
        #expect(permits(garden, 1))
        snapshot.workers[0].dinnerLocation = .diningRoom
        #expect(!permits(garden, 1))

        snapshot.school?.playgroundIDs = [4]
        let yard = WalkConversationSource.building(.init(buildingID: 105, isHouse: false,
                                                          isSchool: true, floor: -1, barn: false))
        #expect(permits(yard, 4, building: 105))
        snapshot.school?.playgroundIDs = []
        #expect(!permits(yard, 4, building: 105))
        snapshot.workers[3].studyingSkill = .woodGathering
        let classroom = WalkConversationSource.building(.init(buildingID: 105, isHouse: false,
                                                               isSchool: true, floor: 1, barn: false))
        #expect(permits(classroom, 4, building: 105))
        snapshot.workers[3].studyingSkill = .woodWorking
        #expect(!permits(classroom, 4, building: 105))

        let farmIndex = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
        snapshot.buildings[farmIndex].type = .farmAnimals
        snapshot.workers[0].workplaceID = 106
        snapshot.workers[0].activity = .farming
        snapshot.workers[0].position = snapshot.buildings[farmIndex].position
        snapshot.workers[0].insideBuildingID = nil
        let pasture = WalkConversationSource.building(.init(buildingID: 106, isHouse: false,
                                                             isSchool: false, floor: 0, barn: false))
        let barn = WalkConversationSource.building(.init(buildingID: 106, isHouse: false,
                                                          isSchool: false, floor: 0, barn: true))
        #expect(permits(pasture, 1, building: 106))
        #expect(!permits(barn, 1, building: 106))
        snapshot.workers[0].position = nil
        snapshot.workers[0].insideBuildingID = 106
        #expect(!permits(pasture, 1, building: 106))
        #expect(permits(barn, 1, building: 106))

        snapshot.workers[0].insideBuildingID = snapshot.castle.id
        let castle = WalkConversationSource.castle(id: snapshot.castle.id, visitorRoom: .kitchen)
        #expect(permits(castle, 1, room: .kitchen)) // worker room remains unknown
        #expect(!permits(castle, 1, room: .throneRoom))
        snapshot.workers[0].position = snapshot.houses[0].position
        #expect(!permits(castle, 1, room: .kitchen))

        let booth = try #require(TelephoneBoothLayout.positions(in: snapshot).first)
        let phone = WalkConversationSource.telephone(.init(booth: booth, gameGeneration: 7))
        #expect(permits(phone, 1))
        #expect(!permits(phone, 4)) // child
        #expect(!permits(phone, 1, generation: 8))
        #expect(!permits(phone, 1, building: 1))
        let call = TelephoneCallContext(booth: booth, gameGeneration: 7)
        snapshot.roads = []
        #expect(!call.canCall(1, in: snapshot, generation: 7))
        #expect(permits(.telephone(call), 1))
        snapshot.workers[0].isDead = true
        #expect(!permits(phone, 1))
        snapshot.isGameOver = true
        #expect(!permits(yard, 4, building: 105))
    }

    @MainActor @Test
    func pauseRechecksLatestSnapshotAndRestoresOnlyOwnedPause() {
        var snapshot = MockWorldSnapshot.make()
        var generation = 7
        var sceneCurrent = true
        var pauses = 0
        let source = WalkConversationSource.building(.init(buildingID: 1, isHouse: true,
                                                            isSchool: false, floor: 0, barn: false))
        func valid() -> Bool {
            generation == 7 && sceneCurrent && source.permits(1, snapshot: snapshot, generation: generation,
                walking: true, buildingID: 1, marketID: nil, castleRoom: nil)
        }
        func canRestore() -> Bool { generation == 7 && snapshot.isPaused && !snapshot.isGameOver }
        func pauseAndMove() {
            pauses += 1
            snapshot.isPaused.toggle()
            if pauses == 1 { snapshot.workers[0].insideBuildingID = 101 }
        }
        #expect(!WalkConversationStart.begin(valid: valid, isPaused: { snapshot.isPaused },
                                              pause: pauseAndMove, canRestore: canRestore))
        #expect(pauses == 2 && !snapshot.isPaused)

        snapshot.workers[0].insideBuildingID = 1
        snapshot.isPaused = true
        pauses = 0
        #expect(WalkConversationStart.begin(valid: valid, isPaused: { snapshot.isPaused },
                                             pause: pauseAndMove, canRestore: canRestore))
        #expect(pauses == 0 && snapshot.isPaused)
        sceneCurrent = false
        #expect(!WalkConversationStart.begin(valid: valid, isPaused: { snapshot.isPaused },
                                              pause: pauseAndMove, canRestore: canRestore))
        #expect(pauses == 0 && snapshot.isPaused)

        sceneCurrent = true
        snapshot.isPaused = false
        #expect(!WalkConversationStart.begin(valid: valid, isPaused: { snapshot.isPaused }, pause: {
            pauses += 1
            snapshot.isPaused = true
            generation = 8
        }, canRestore: canRestore))
        #expect(pauses == 1 && snapshot.isPaused) // never resume a different game
    }

    @MainActor @Test
    func telephoneIsRevalidatedAfterPause() throws {
        var snapshot = MockWorldSnapshot.make()
        let booth = try #require(TelephoneBoothLayout.positions(in: snapshot).first)
        let source = WalkConversationSource.telephone(.init(booth: booth, gameGeneration: 7))
        var pauses = 0
        func valid() -> Bool {
            source.permits(1, snapshot: snapshot, generation: 7, walking: true,
                           buildingID: nil, marketID: nil, castleRoom: nil)
        }
        #expect(!WalkConversationStart.begin(valid: valid, isPaused: { snapshot.isPaused }, pause: {
            pauses += 1
            snapshot.isPaused.toggle()
            if pauses == 1 { snapshot.workers[0].isDead = true }
        }, canRestore: { snapshot.isPaused && !snapshot.isGameOver }))
        #expect(pauses == 2 && !snapshot.isPaused)
    }
}

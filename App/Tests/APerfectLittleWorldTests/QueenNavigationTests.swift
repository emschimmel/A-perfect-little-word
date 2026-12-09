import Testing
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
}

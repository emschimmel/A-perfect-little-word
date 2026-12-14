import Foundation
import Testing
@testable import APerfectLittleWorld

struct WalkMovementControlsTests {
    @MainActor @Test
    func testOnScreenPadAlignsTurnsAndMovementAndUsesWalkCommands() throws {
        let rows = WalkModeState.movementPadRows
        #expect(rows.count == 2)
        #expect(rows[0] == [.left, .forward, .right])
        #expect(rows[1] == [nil, .backward, nil])

        let suite = "WalkMovementControlsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let walk = WalkModeState(defaults: defaults)
        walk.isActive = true
        for direction in rows.flatMap({ $0.compactMap { $0 } }) {
            walk.move(direction)
            #expect(walk.command == direction)
        }
        #expect(walk.commandVersion == 4)

        walk.isActive = false
        walk.move(.forward)
        #expect(walk.commandVersion == 4)
    }
}

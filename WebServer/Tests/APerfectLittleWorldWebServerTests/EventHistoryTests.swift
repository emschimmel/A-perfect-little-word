import Foundation
import Testing
import GameCore
import Persistence
@testable import APerfectLittleWorldWebServer

struct EventHistoryTests {
    @Test func advancedEngineEventsAreStoredOnceAndSurviveReopen() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("aplweb-events-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let host = GameHost(root: root)
        let game = try host.createGame(name: "Events")
        let opened = try host.openGame(id: game.id, requestedSessionID: nil)
        _ = try host.advance(gameID: game.id, sessionID: opened.sessionID, minutes: 1440)
        let page = try host.events(gameID: game.id, sessionID: opened.sessionID, limit: 200)
        #expect(!page.events.isEmpty)
        #expect(page.events.contains { !$0.facts.isEmpty })
        // A persist without new engine events must not duplicate history.
        _ = try host.advance(gameID: game.id, sessionID: opened.sessionID, minutes: 0)
        let again = try host.events(gameID: game.id, sessionID: opened.sessionID, limit: 200)
        #expect(again.events.count == page.events.count)
        try host.closeGame(gameID: game.id, sessionID: opened.sessionID)
        let reopened = try host.openGame(id: game.id, requestedSessionID: nil)
        _ = try host.advance(gameID: game.id, sessionID: reopened.sessionID, minutes: 0)
        let afterReopen = try host.events(gameID: game.id, sessionID: reopened.sessionID, limit: 200)
        #expect(afterReopen.events.count == page.events.count)
        try host.closeGame(gameID: game.id, sessionID: reopened.sessionID)
    }
}

import Foundation
import GameCore
import Network
import Testing
@testable import APerfectLittleWorld

struct LANDiscoveryStateTests {
    @MainActor
    @Test(.enabled(if: ProcessInfo.processInfo.environment["APLW_TEST_LAN_DISCOVERY"] == "1"))
    func localHostCanBeDiscoveredByAnotherService() async throws {
        let host = LANMultiplayerService()
        let browser = LANMultiplayerService()
        let observer = LANMultiplayerService()
        defer {
            host.closeForGameChange()
            browser.closeForGameChange()
            observer.closeForGameChange()
        }
        host.updateLocalParticipantID("host", generation: 1)
        browser.updateLocalParticipantID("client", generation: 1)
        host.updateLocalSnapshot(GameEngine(seed: 42).snapshot)
        browser.updateLocalSnapshot(GameEngine(seed: 43).snapshot)
        let clock = LANClockReading(day: 1, minuteOfDay: 420, minutesPerSecond: 1, isAligning: false)
        host.onClockAlignment = { _ in .success(()) }
        browser.onClockAlignment = { _ in .success(()) }
        host.onHostClockReading = { clock }
        browser.onHostClockReading = { clock }
        host.startHosting(villageName: "Test", layout: nil)
        host.setBrowsing(true)
        browser.setBrowsing(true)
        observer.setBrowsing(true)
        for _ in 0..<100 where browser.discoveredVillages.isEmpty || observer.discoveredVillages.isEmpty {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        #expect(host.isHosting)
        #expect(host.discoveredVillages.isEmpty)
        let village = try #require(browser.discoveredVillages.first(where: { $0.name == "Test" }))
        #expect(observer.discoveredVillages.contains { $0.id == village.id })

        browser.connect(to: village, localVillageName: "Client", layout: nil)
        for _ in 0..<100 where browser.connectedHost == nil || host.connectedClients.isEmpty {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        #expect(browser.connectedHost == "Test")
        #expect(host.connectedClients.map(\.name).contains("Client"))

        browser.setBrowsing(false)
        #expect(browser.discoveredVillages.isEmpty)
        host.stopHosting()
        for _ in 0..<100 where observer.discoveredVillages.contains(where: { $0.id == village.id }) || browser.connectedHost != nil {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        #expect(!observer.discoveredVillages.contains { $0.id == village.id })
        #expect(browser.connectedHost == nil)
        host.startHosting(villageName: "Test again", layout: nil)
        for _ in 0..<100 where !observer.discoveredVillages.contains(where: { $0.name == "Test again" }) {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        #expect(observer.discoveredVillages.contains { $0.name == "Test again" })
        #expect(browser.discoveredVillages.isEmpty)
        browser.setBrowsing(true)
        for _ in 0..<100 where !browser.discoveredVillages.contains(where: { $0.name == "Test again" }) {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        #expect(browser.discoveredVillages.contains { $0.name == "Test again" })
    }

    @MainActor @Test
    func waitingDiscoveryReportsErrorAndClearsItWhenReady() {
        let service = LANMultiplayerService()
        service.handleBrowserState(.waiting(.posix(.EACCES)))
        #expect(service.issue?.localizationKey == "settings.multi.scanError")
        service.handleBrowserState(.ready)
        #expect(service.issue?.localizationKey == nil)

        service.closeForWalkFailure()
        service.handleBrowserState(.ready)
        #expect(service.issue?.localizationKey == "settings.multi.walkError")
    }

    @MainActor @Test
    func listenerRecoversFromWaiting() {
        let service = LANMultiplayerService()
        service.handleListenerState(.waiting(.posix(.EACCES)))
        #expect(service.issue?.localizationKey == "settings.multi.hostError")
        service.handleListenerState(.ready)
        #expect(service.issue?.localizationKey == nil)
    }

    @MainActor @Test
    func discoveryOnlyAcceptsLocalBonjourServiceEndpoints() {
        let id = UUID()
        #expect(LANMultiplayerService.discoveryID(for: .service(
            name: id.uuidString, type: "_aplworld._tcp", domain: "local.", interface: nil)) == id)
        #expect(LANMultiplayerService.discoveryID(for: .service(
            name: id.uuidString, type: "_aplworld._tcp", domain: "example.com.", interface: nil)) == nil)
        #expect(LANMultiplayerService.discoveryID(for: .service(
            name: id.uuidString, type: "_other._tcp", domain: "local.", interface: nil)) == nil)
        #expect(LANMultiplayerService.discoveryID(for: .hostPort(host: "example.com", port: 80)) == nil)
    }
}

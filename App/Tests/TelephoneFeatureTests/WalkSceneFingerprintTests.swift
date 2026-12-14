import Testing
import GameCore
@testable import APerfectLittleWorld

struct WalkSceneFingerprintTests {
    @Test
    func buildingSceneFingerprintIgnoresClockAndTravelProgress() throws {
        var snapshot = MockWorldSnapshot.make()
        let initial = WalkSceneFingerprint.building(
            snapshot: snapshot, id: 105, isHouse: false, isSchool: true,
            floor: 0, barn: false, style: .lowPoly, language: "en")

        snapshot.dayProgress = 11.0 / 24
        snapshot.isPaused.toggle()
        snapshot.speed = 2
        snapshot.latestEventID += 1
        snapshot.newEvents = []
        let teacherIndex = try #require(snapshot.workers.firstIndex { $0.id == 2 })
        snapshot.workers[teacherIndex].routeProgress = 0.6

        let updated = WalkSceneFingerprint.building(
            snapshot: snapshot, id: 105, isHouse: false, isSchool: true,
            floor: 0, barn: false, style: .lowPoly, language: "en")
        #expect(updated == initial)

        snapshot.workers[teacherIndex].insideBuildingID = nil
        snapshot.workers[teacherIndex].position = snapshot.buildings.first { $0.id == 105 }?.position
        let teacherMoved = WalkSceneFingerprint.building(
            snapshot: snapshot, id: 105, isHouse: false, isSchool: true,
            floor: 0, barn: false, style: .lowPoly, language: "en")
        #expect(teacherMoved != initial)
    }

    @Test
    func interiorFingerprintTracksNightAndMarketOffers() throws {
        var snapshot = MockWorldSnapshot.make()
        let daytime = WalkSceneFingerprint.castle(
            snapshot: snapshot, place: "room:throneRoom", title: "Throne room", style: .lowPoly)
        snapshot.dayProgress = 20.0 / 24
        let nighttime = WalkSceneFingerprint.castle(
            snapshot: snapshot, place: "room:throneRoom", title: "Throne room", style: .lowPoly)
        #expect(nighttime != daytime)

        var marketSnapshot = GameEngine(seed: 42).snapshot
        let marketIndex = try #require(marketSnapshot.markets.indices.first)
        let marketID = marketSnapshot.markets[marketIndex].buildingID
        let stallIndex = try #require(marketSnapshot.markets[marketIndex].stalls.indices.first)
        marketSnapshot.markets[marketIndex].stalls[stallIndex].price = 10
        let offer = WalkSceneFingerprint.market(
            snapshot: marketSnapshot, id: marketID, style: .lowPoly)
        marketSnapshot.markets[marketIndex].stalls[stallIndex].price = 11
        let changedOffer = WalkSceneFingerprint.market(
            snapshot: marketSnapshot, id: marketID, style: .lowPoly)
        #expect(changedOffer != offer)
    }
}

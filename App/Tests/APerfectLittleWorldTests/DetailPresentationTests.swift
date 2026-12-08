import Foundation
import Testing
import GameCore
@testable import APerfectLittleWorld

struct DetailPresentationTests {
    @Test func namesFollowAssignedOrderAndKeepUnknownIDs() {
        let snapshot = MockWorldSnapshot.make()
        #expect(DetailPresentation.workerNames([4, 1, 999], in: snapshot) == ["Lina", "Tom", "#999"])
        #expect(DetailPresentation.workerNames([], in: snapshot).isEmpty)
    }

    @MainActor @Test func resolvesWorkerHomeAndUnnamedWorkplace() throws {
        var snapshot = MockWorldSnapshot.make()
        let building = try #require(snapshot.buildings.first)
        snapshot.workers[0].homeName = nil
        snapshot.workers[0].workplaceName = nil
        snapshot.workers[0].workplaceID = building.id
        let suite = "detail-place-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.language = .en
        #expect(DetailPresentation.home(snapshot.workers[0], in: snapshot) == "Huis Eik")
        #expect(DetailPresentation.workplace(snapshot.workers[0], in: snapshot, preferences: preferences) == "Wood gathering office")
        snapshot.workers[0].workplaceID = nil
        #expect(DetailPresentation.workplace(snapshot.workers[0], in: snapshot, preferences: preferences) == nil)
    }

    @Test func durationUsesOnlyMatchingMarketUnusedDays() throws {
        var snapshot = MockWorldSnapshot.make()
        let building = try #require(snapshot.buildings.first)
        #expect(DetailPresentation.duration(building, in: snapshot) == nil)
        let json = """
        {"id":99,"buildingID":\(building.id),"prices":[],"workerIDs":[],"isOpen":false,"unusedDays":2,"stalls":[]}
        """
        snapshot.market = try JSONDecoder().decode(MarketView.self, from: Data(json.utf8))
        #expect(DetailPresentation.duration(building, in: snapshot) == 2)
        let other = try #require(snapshot.buildings.last)
        #expect(DetailPresentation.duration(other, in: snapshot) == nil)
    }

    @Test func animalTypeDistinguishesChicksRoostersAndHens() throws {
        let animals = try #require(MockWorldSnapshot.make().coops.first).animals
        var animal = try #require(animals.first)
        #expect(DetailPresentation.animalType(animal) == "Rooster")
        animal.isRooster = false
        #expect(DetailPresentation.animalType(animal) == "Hen")
        animal.isChick = true
        #expect(DetailPresentation.animalType(animal) == "Chick")
    }

    @MainActor @Test func detailLabelsSupportBothLanguages() throws {
        let suite = "detail-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.language = .nl
        #expect(detailText("Uncollected eggs", preferences) == "Niet opgehaalde eieren")
        #expect(detailText("Chick", preferences) == "Kuiken")
        preferences.language = .en
        #expect(detailText("Uncollected eggs", preferences) == "Uncollected eggs")
        #expect(detailText("Chick", preferences) == "Chick")
    }
}

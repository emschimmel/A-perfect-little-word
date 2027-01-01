import Foundation
import Testing
import GameCore
@testable import APerfectLittleWorld

struct DetailPresentationTests {
    @MainActor @Test func birthAdultCountsUseTextArgumentsInEveryLanguage() throws {
        let suite = "detail-birth-adults-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        let languages = Preferences.Language.allCases
        #expect(!languages.isEmpty)
        for language in languages {
            preferences.language = language
            for count in [0, 1, 2] {
                for hasAdultMale in [false, true] {
                    let result = DetailPresentation.birthAdults(count, hasAdultMale: hasAdultMale,
                                                                preferences: preferences)
                    #expect(result.contains(String(count)))
                    #expect(result.contains(DetailPresentation.yesNo(hasAdultMale, preferences: preferences)))
                }
            }
        }
        preferences.language = .nl
        #expect(DetailPresentation.birthAdults(1, hasAdultMale: true, preferences: preferences) ==
                "Volwassen vrouwen: 1; volwassen man: Ja")
    }

    @Test func pupilsStudyAtSchoolWhileTeachersWorkThere() throws {
        let snapshot = MockWorldSnapshot.make()
        let school = try #require(snapshot.school)
        let teacher = try #require(snapshot.workers.first { school.teacherIDs.contains($0.id) })
        let pupil = try #require(snapshot.workers.first { school.pupilIDs.contains($0.id) })
        #expect(DetailPresentation.workplaceLabelKey(pupil, in: snapshot) == "resident.school.label")
        #expect(DetailPresentation.workplaceLabelKey(teacher, in: snapshot) == "resident.workplace.label")
        for language in Preferences.Language.allCases {
            let label = AppLocalization.string("resident.school.label", language: language)
            #expect(label != "resident.school.label" && !label.isEmpty)
        }
        #expect(AppLocalization.string("resident.school.label", language: .nl) == "Studeert in")
    }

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

    @Test func durationUsesMatchingMarketAndExposesUnavailableHistory() throws {
        var snapshot = MockWorldSnapshot.make()
        var building = try #require(snapshot.buildings.first)
        building.type = .market
        building.hasWorkedToday = nil
        building.consecutiveIdleDays = nil
        building.consecutiveActiveDays = nil
        #expect(DetailPresentation.duration(building, in: snapshot) == .unavailable)
        let json = """
        {"id":99,"buildingID":\(building.id),"prices":[],"workerIDs":[],"isOpen":false,"unusedDays":2,"stalls":[]}
        """
        snapshot.markets = [try JSONDecoder().decode(MarketView.self, from: Data(json.utf8))]
        #expect(DetailPresentation.duration(building, in: snapshot) == .idle(2))
        snapshot.markets[0].unusedDays = 0
        #expect(DetailPresentation.duration(building, in: snapshot) == .idle(0))
        var other = try #require(snapshot.buildings.first)
        other.id += 1000
        other.type = .woodGathererOffice
        other.hasWorkedToday = nil
        other.consecutiveIdleDays = nil
        other.consecutiveActiveDays = nil
        #expect(DetailPresentation.duration(other, in: snapshot) == .unavailable)
    }

    @MainActor @Test func durationAndProductionPresentationDistinguishUnknownFromZero() throws {
        let suite = "detail-duration-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.language = .nl

        let empty = DetailPresentation.productionText([], preferences: preferences)
        let unknown = DetailPresentation.productionText(nil, preferences: preferences)
        let knownProduction = try JSONDecoder().decode(
            [ResourceAmount].self,
            from: Data(#"[{"resource":"wood","amount":5}]"#.utf8)
        )
        #expect(empty == "0")
        #expect(unknown == "Niet beschikbaar")
        #expect(DetailPresentation.productionText(knownProduction, preferences: preferences) == "Hout: 5")
        #expect(DetailPresentation.durationText(.occupied(3), preferences: preferences) == "3 dagen bewoond")
        preferences.language = .en
        #expect(DetailPresentation.productionText(nil, preferences: preferences) == "Not available")
        #expect(DetailPresentation.productionText(knownProduction, preferences: preferences) == "Wood: 5")
        #expect(DetailPresentation.durationText(.active(completeDays: 2, today: true), preferences: preferences) == "2 complete days in use + today")
        #expect(DetailPresentation.durationText(.notApplicable, preferences: preferences) == "Not applicable")
    }

    @Test func catNamesPreserveKnownValuesAndUnknownHomeData() throws {
        var snapshot = MockWorldSnapshot.make()
        var house = try #require(snapshot.houses.first)
        house.catNames = nil
        snapshot.animals = []
        #expect(DetailPresentation.catNames(in: house, snapshot: snapshot) == [])

        let json = """
        {"id":1,"name":"Mino","kind":"cat","position":null,"route":[],"routeProgress":0,"routeStepMinutes":[],"homeID":null}
        """
        snapshot.animals = [try JSONDecoder().decode(AnimalView.self, from: Data(json.utf8))]
        #expect(DetailPresentation.catNames(in: house, snapshot: snapshot) == nil)
        house.catNames = ["Pip"]
        #expect(DetailPresentation.catNames(in: house, snapshot: snapshot) == ["Pip"])
        house.catNames = nil
        snapshot.animals[0].homeID = house.id
        #expect(DetailPresentation.catNames(in: house, snapshot: snapshot) == ["Mino"])
    }

    @Test func catCountsDistinguishKnownZeroFromMissingHomeData() throws {
        var snapshot = MockWorldSnapshot.make()
        var house = try #require(snapshot.houses.first)
        house.catCount = nil
        house.catNames = nil
        snapshot.animals = []
        #expect(DetailPresentation.catCount(in: house, snapshot: snapshot) == 0)

        func cat(id: Int, name: String, homeID: ID?) throws -> AnimalView {
            let home = homeID.map(String.init) ?? "null"
            let json = """
            {"id":\(id),"name":"\(name)","kind":"cat","position":null,"route":[],"routeProgress":0,"routeStepMinutes":[],"homeID":\(home)}
            """
            return try JSONDecoder().decode(AnimalView.self, from: Data(json.utf8))
        }
        snapshot.animals = [
            try cat(id: 1, name: "Mino", homeID: nil),
            try cat(id: 2, name: "Pip", homeID: house.id)
        ]
        #expect(DetailPresentation.catCount(in: house, snapshot: snapshot) == nil)

        snapshot.animals[0].homeID = house.id
        #expect(DetailPresentation.catCount(in: house, snapshot: snapshot) == 2)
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

    @MainActor @Test func missingDataIsNotPresentedAsZeroAndKnownZeroIsPreserved() throws {
        let suite = "detail-values-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)

        preferences.language = .nl
        #expect(DetailPresentation.value(nil, preferences: preferences) == "Niet beschikbaar")
        #expect(DetailPresentation.value(0, preferences: preferences) == "0")
        #expect(detailText("No home", preferences) == "Geen huis")
        #expect(detailText("No workplace", preferences) == "Geen werkplek")
        #expect(preferences.text("Soort") == "Soort")
        #expect(detailText("Unavailable values", preferences).contains("—"))

        preferences.language = .en
        #expect(DetailPresentation.value(nil, preferences: preferences) == "Not available")
        #expect(DetailPresentation.value(0, preferences: preferences) == "0")
        #expect(detailText("No home", preferences) == "No home")
        #expect(detailText("No workplace", preferences) == "No workplace")
        #expect(preferences.text("Soort") == "Kind")
    }
}

import Foundation
import GameCore
import Testing
@testable import APerfectLittleWorld

struct FairTabPresentationTests {
    @Test @MainActor func attractionIconsAndDutchCarouselLabel() {
        #expect(FairAttractionPresentation.icon(.rollerCoaster) == "🎢")
        #expect(FairAttractionPresentation.icon(.carousel) == "🎠")
        #expect(AppLocalization.string(FairAttractionPresentation.typeKey(.carousel), language: .nl) == "Draaimolen")
    }

    @Test @MainActor func attractionTypeRemainsAvailableWithCustomNames() throws {
        let names = try JSONDecoder().decode(
            FairAttractionNames.self,
            from: Data(#"{"rollerCoaster":"Thunder","carousel":"Twirl"}"#.utf8)
        )
        for languageCode in ["de", "en", "es", "fr", "it", "ja", "nl"] {
            let language = Preferences.Language(languageCode)
            for (attraction, customName) in [
                (FairWalkAttraction.rollerCoaster, "Thunder"),
                (.carousel, "Twirl")
            ] {
                let type = AppLocalization.string(FairAttractionPresentation.typeKey(attraction), language: language)
                #expect(type != customName)
                #expect(FairAttractionPresentation.name(attraction, names: names, language: language) == customName)
                #expect(FairAttractionPresentation.name(attraction, names: nil, language: language) == type)
            }
        }
    }

    @Test func countsAreZeroOnlyBeforeFirstFair() {
        #expect(FairStatisticsPresentation.countBeforeFirstEdition(day: 1) == 0)
        #expect(FairStatisticsPresentation.countBeforeFirstEdition(day: 60) == 0)
        #expect(FairStatisticsPresentation.countBeforeFirstEdition(day: 61) == nil)
        #expect(FairStatisticsPresentation.countBeforeFirstEdition(day: 0) == nil)
    }

    @Test func souvenirColumnsKeepIncompleteHistoryUnknown() throws {
        let sales = try JSONDecoder().decode(FairSouvenirSales.self, from: Data("""
        {"balloon":3,"cuddlyToy":0,"partyHat":0,"allTimeKnown":true,
         "edition":{"startDay":61,"balloon":1,"cuddlyToy":0,"partyHat":0}}
        """.utf8))
        #expect(FairStatisticsPresentation.souvenirCount(
            sales, kind: .balloon, currentEdition: true, day: 61) == 1)
        #expect(FairStatisticsPresentation.souvenirCount(
            sales, kind: .balloon, currentEdition: false, day: 61) == 3)
        let incomplete = try JSONDecoder().decode(FairSouvenirSales.self, from: Data("""
        {"balloon":3,"cuddlyToy":0,"partyHat":0,"allTimeKnown":false,
         "edition":{"startDay":61,"balloon":1,"cuddlyToy":0,"partyHat":0}}
        """.utf8))
        #expect(FairStatisticsPresentation.souvenirCount(
            incomplete, kind: .balloon, currentEdition: true, day: 61) == 1)
        #expect(FairStatisticsPresentation.souvenirCount(
            incomplete, kind: .balloon, currentEdition: false, day: 61) == nil)
        #expect(FairStatisticsPresentation.souvenirCount(
            nil, kind: .balloon, currentEdition: true, day: 1) == 0)
        #expect(FairStatisticsPresentation.souvenirCount(
            nil, kind: .balloon, currentEdition: true, day: 61) == nil)
    }

    @Test func attractionEditionRowsPreserveCountsAndUnknownHistory() throws {
        let data = Data("""
        {"editions":[
          {"startDay":61,"attractions":[{"attraction":"rollerCoaster","visits":null}],"foodStalls":[]},
          {"startDay":141,"attractions":[{"attraction":"rollerCoaster","visits":0}],"foodStalls":[]}],
         "attractions":[],"foodStalls":[],"foodSalesAvailable":false}
        """.utf8)
        let statistics = try JSONDecoder().decode(FairStatisticsView.self, from: data)
        let current = FairAttractionPresentation.editionRows(
            statistics: statistics, attraction: .rollerCoaster, day: 141, isFairWeek: true
        )
        #expect(current.map(\.label) == [.current, .dated(61)])
        #expect(current[0].visits == 0)
        #expect(current[1].visits == nil)
        let last = FairAttractionPresentation.editionRows(
            statistics: statistics, attraction: .rollerCoaster, day: 148, isFairWeek: false
        )
        #expect(last.map(\.label) == [.last, .dated(61)])
        let missing = FairAttractionPresentation.editionRows(
            statistics: nil, attraction: .rollerCoaster, day: 61, isFairWeek: true
        )
        #expect(missing.count == 1)
        #expect(missing[0].label == .current)
        #expect(missing[0].visits == nil)
        let beforeFirst = FairAttractionPresentation.editionRows(
            statistics: nil, attraction: .rollerCoaster, day: 60, isFairWeek: false
        )
        #expect(beforeFirst.count == 1)
        #expect(beforeFirst[0].label == .last)
        #expect(beforeFirst[0].visits == 0)
        let missingHistory = FairAttractionPresentation.editionRows(
            statistics: nil, attraction: .rollerCoaster, day: 148, isFairWeek: false
        )
        #expect(missingHistory.count == 1)
        #expect(missingHistory[0].visits == nil)
    }

    @Test func secondStallOnlyAppearsWhenOpen() throws {
        let decoder = JSONDecoder()
        func stalls(_ open: String) throws -> [FairFoodStallView] {
            try decoder.decode([FairFoodStallView].self, from: Data("""
            [{"side":"east","stallID":4,"staffID":5,"staffWages":0,"isStaffed":false,"isOpen":\(open)}]
            """.utf8))
        }
        #expect(FairStallPresentation.visibleSides(stalls: nil) == [.west])
        #expect(FairStallPresentation.visibleSides(stalls: try stalls("null")) == [.west])
        #expect(FairStallPresentation.visibleSides(stalls: try stalls("false")) == [.west])
        #expect(FairStallPresentation.visibleSides(stalls: try stalls("true")) == [.west, .east])
    }

    @Test func stallCountsKeepUnknownHistoryDistinctFromZero() throws {
        let decoder = JSONDecoder()
        let stalls = try decoder.decode([FairFoodStallView].self, from: Data("""
        [{"side":"west","stallID":2,"staffID":3,"staffWages":0,"isStaffed":false}]
        """.utf8))
        let complete = try decoder.decode(FairStatisticsView.self, from: Data("""
        {"editions":[{"startDay":61,"attractions":[],"foodStalls":[{"stallID":2,"sales":0}]}],
         "attractions":[],"foodStalls":[{"stallID":2,"totalSales":0},{"stallID":1,"totalSales":5}],
         "foodSalesAvailable":true}
        """.utf8))
        #expect(FairStallPresentation.stallIDs(stalls: stalls, statistics: complete) == [1, 2])
        #expect(FairStallPresentation.totalSales(id: 2, statistics: complete) == 0)
        #expect(FairStallPresentation.totalSales(id: 1, statistics: complete) == nil)
        #expect(FairStallPresentation.totalSales(id: 2, statistics: nil) == nil)
    }

    @Test @MainActor func fairLayoutLabelsResolveInEveryLanguage() {
        let keys = ["fair.item.sold", "fair.visitors.title", "fair.visitors.count",
                    "fair.stalls.title", "fair.stall.portions", "fair.stall.replacement",
                    "fair.stall.notYet", "fair.stall.type", "fair.entry.price", "fair.souvenir.stall",
                    "fair.stall.planned", "fair.item.sinceTracking",
                    "fair.stats.current", "fair.stats.last", "fair.item.price", "fair.item.thisFair",
                    "fair.item.lastFair", "fair.item.totalSold", "fair.visit.thisFair",
                    "fair.visit.lastFair", "fair.visit.total"]
        for languageCode in ["de", "en", "es", "fr", "it", "ja", "nl"] {
            let language = Preferences.Language(languageCode)
            for key in keys {
                #expect(AppLocalization.resourceKey(for: key) == key)
                #expect(AppLocalization.string(key, language: language) != key)
            }
        }

    }

    @Test func stallStaffingUsesResidentNamesAndPreservesUnknowns() throws {
        let workers = GameEngine(seed: 2).snapshot.workers
        let resident = try #require(workers.first)
        let data = Data("""
        [{"side":"west","stallID":2,"staffID":3,"staffWages":0,"isStaffed":true,
          "staffing":{"residentID":\(resident.id)}},
         {"side":"east","stallID":4,"staffID":5,"staffWages":0,"isStaffed":true,"staffing":{}},
         {"side":"west","stallID":6,"staffID":7,"staffWages":0,"isStaffed":true},
         {"side":"east","stallID":8,"staffID":9,"staffWages":0,"isStaffed":false,"staffing":{}}]
        """.utf8)
        let stalls = try JSONDecoder().decode([FairFoodStallView].self, from: data)
        #expect(FairStallPresentation.staffing(stalls[0]) == .resident(resident.id))
        #expect(FairStallPresentation.residentName(id: resident.id, workers: workers) == resident.name)
        #expect(FairStallPresentation.residentName(id: -1, workers: workers) == nil)
        #expect(FairStallPresentation.staffing(stalls[1]) == .replacement)
        #expect(FairStallPresentation.staffing(stalls[2]) == .unavailable)
        #expect(FairStallPresentation.staffing(stalls[3]) == .unstaffed)
        #expect(FairStallPresentation.staffing(nil) == .unavailable)
    }

    @Test @MainActor func countdownShowsCalendarStateInEveryLanguage() {
        for languageCode in ["de", "en", "es", "fr", "it", "ja", "nl"] {
            let language = Preferences.Language(languageCode)
            #expect(FairCountdownPresentation.text(day: 1, language: language).contains("60"))
            #expect(FairCountdownPresentation.text(day: 60, language: language).contains("1"))
            #expect(FairCountdownPresentation.text(day: 61, language: language)
                    == AppLocalization.string("fair.next.thisWeek", language: language))
            #expect(FairCountdownPresentation.text(day: 67, language: language)
                    == AppLocalization.string("fair.next.thisWeek", language: language))
            #expect(FairCountdownPresentation.text(day: 68, language: language).contains("73"))
            #expect(FairCountdownPresentation.text(day: 0, language: language)
                    == AppLocalization.string("fair.stats.countUnknown", language: language))
            for key in ["fair.next.thisWeek", "fair.next.oneDay", "fair.next.days"] {
                #expect(AppLocalization.resourceKey(for: key) == key)
                #expect(AppLocalization.string(key, language: language) != key)
            }
        }
    }
}

import Foundation
import GameCore
import Testing
@testable import APerfectLittleWorld

struct AppLocalizationKeyTests {
    @Test @MainActor func farmMeadowAndHotelKeysResolveInEveryLanguage() {
        let keys = [
            "worker.action.phone",
            "fair.residents.tooFew", "fair.stall.product", "fair.stall.opensAbove", "fair.stall.open",
            "fair.visitors.now", "fair.food.popcorn", "fair.food.skewers", "fair.food.iceCream", "fair.food.fries",
            "queen.focus.title", "queen.focus.none", "queen.focus.residents", "queen.focus.farms", "queen.focus.learning",
            "risk.formula.title", "risk.formula.line", "risk.formula.caption",
            "table.title.farms", "farms.list.empty", "meadow.list.title",
            "meadow.list.empty", "meadow.list.horses", "meadow.list.names",
            "meadow.detail.title", "meadow.detail.missing", "hotel.name",
            "hotel.remote.guests", "web.field.type", "web.field.position",
            "web.farm.apply", "web.farm.updated", "web.farm.failed",
            "map.control.streetView", "web.loading", "web.game.none", "web.macOnly",
            "web.detail.empty", "web.error.action"
        ]
        for languageCode in ["de", "en", "es", "fr", "it", "ja", "nl"] {
            let language = Preferences.Language(languageCode)
            for key in keys {
                #expect(AppLocalization.resourceKey(for: key) == key)
                #expect(AppLocalization.string(key, language: language) != key)
            }
        }
        #expect(AppLocalization.string("meadow.list.title", language: .nl) == "Paardenweides")
        #expect(AppLocalization.string("hotel.name", language: .nl) == "Hotel")
        #expect(AppLocalization.string("map.control.streetView", language: .nl) == "Straatbeeld")
    }

    @Test func localeKeysAreCanonicalAndMatchAcrossLanguages() throws {
        var referenceKeys: Set<String>?

        for language in ["de", "en", "es", "fr", "it", "ja", "nl"] {
            let path = try #require(
                AppResources.bundle.path(forResource: language, ofType: "lproj")
            )
            let stringsURL = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
            let data = try Data(contentsOf: stringsURL)
            let propertyList = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            )
            let entries = try #require(propertyList as? [String: String])
            let keys = Set(entries.keys)

            let nonCanonicalKeys = keys.filter { AppLocalization.resourceKey(for: $0) != $0 }
            #expect(nonCanonicalKeys.isEmpty)
            #expect(keys.allSatisfy { $0.count <= 25 })
            #expect(keys.allSatisfy {
                $0.range(of: "^(?:[a-z0-9_]+|[a-z][a-zA-Z0-9]*(?:\\.[a-z][a-zA-Z0-9]*)+)$",
                         options: .regularExpression) != nil
            })

            if let referenceKeys {
                #expect(keys == referenceKeys)
            } else {
                referenceKeys = keys
            }
        }
    }

    @Test @MainActor func legacyLookupsResolveThroughCanonicalKeys() {
        #expect(AppLocalization.resourceKey(for: "Annuleer") == "action.cancel")
        #expect(AppLocalization.resourceKey(for: "strictness.explanation.friendly") == "strictness.info.friendly")
        #expect(AppLocalization.string("action.cancel", language: .nl) == "Annuleer")
        for languageCode in ["de", "en", "es", "fr", "it", "ja", "nl"] {
            let language = Preferences.Language(languageCode)
            for (legacy, canonical) in [
                ("Annuleer", "action.cancel"),
                ("strictness.explanation.friendly", "strictness.info.friendly"),
                ("storage.saveEventFailed", "storage.eventSaveError"),
                ("castle.carriage.detail.moving", "carriage.detail.moving"),
                ("walk.control.turnLeft.tooltip", "walk.hint.turnLeft"),
                ("notifications.stack.accessibility", "notifications.stack.label"),
                ("hunt.generationUnavailable", "hunt.generation.error"),
                ("map.bridge.openSaveFailed", "map.bridge.openSaveError"),
                ("map.gather.progressNotSaved", "map.gather.progressError"),
                ("ui.birth.childrenInHouse", "birth.house.children"),
                ("visitorOrder.scavengerRewardUnavailable", "visitor.order.rewardError"),
                ("walk.meadow.noneAvailable", "walk.meadow.horseMissing"),
                ("walk.crafting.unavailable", "walk.craft.legacyNeeds"),
                ("underConstruction", "building.status.building")
            ] {
                let translated = AppLocalization.string(canonical, language: language)
                #expect(translated != canonical)
                #expect(AppLocalization.string(legacy, language: language) == translated)
            }
            #expect(
                AppLocalization.format("notifications.stack.accessibility", language: language, "Birth", 2, "Expand")
                == AppLocalization.format("notifications.stack.label", language: language, "Birth", 2, "Expand")
            )
            #expect(
                AppLocalization.string("walk.work.noMatchingWorkplace", language: language)
                == AppLocalization.string("walk.work.noMatch", language: language)
            )
            #expect(
                AppLocalization.string("walk.work.noWorkplace", language: language)
                != AppLocalization.string("walk.work.noMatch", language: language)
            )
            for kind in EventKind.allCases {
                let key = EventPresentation.key(kind)
                #expect(key.count <= 25)
                #expect(AppLocalization.string(key, language: language) == AppLocalization.string(kind.rawValue, language: language))
            }
        }
        #expect(AppLocalization.resourceKey(for: "Active game") == "games.list.active")
        #expect(AppLocalization.string("Active game", language: .nl) == "Actief spel")
        #expect(
            AppLocalization.string(
                "De bezoekersrugzak is niet beschikbaar.",
                language: .en
            ) == "The visitor backpack is unavailable."
        )
        #expect(
            AppLocalization.resourceKey(for: "De huidige locatie is niet beschikbaar.")
                == "location.error.missing"
        )
        #expect(
            AppLocalization.string(
                "De huidige locatie is niet beschikbaar.",
                language: .en
            ) == "The current location is unavailable."
        )
    }

    @Test @MainActor func eventValuesUseTheirOwnContextAndPreserveUnknownValues() {
        #expect(EventPresentation.valueKey(for: "activity", text: "hunting") == "event.job.hunting")
        #expect(EventPresentation.valueKey(for: "action", text: "forcedBirth") == "event.action.forcedBirth")
        #expect(EventPresentation.valueKey(for: "cause", text: "no adult") == "event.cause.noAdult")
        #expect(EventPresentation.valueKey(for: "item", text: "grindingStone") == "event.item.grindingStone")
        #expect(EventPresentation.valueKey(for: "item", text: "unknownItem") == nil)
        #expect(EventPresentation.valueKey(for: "subject", text: "hunting") == nil)
        for languageCode in ["de", "en", "es", "fr", "it", "ja", "nl"] {
            let language = Preferences.Language(languageCode)
            #expect(
                AppLocalization.string("event.job.hunting", language: language)
                    == AppLocalization.string("hunting", language: language)
            )
            #expect(
                AppLocalization.string("event.item.grindingStone", language: language)
                    == AppLocalization.string("grindingStone", language: language)
            )
            #expect(
                AppLocalization.format("ui.birth.childrenInHouse", language: language, 3)
                    == AppLocalization.format("birth.house.children", language: language, 3)
            )
        }
    }
}

/// Local example conversations for walk mode (D-525).
/// This catalogue does not control conversation length, timing or game state.
enum WalkAroundDialogue {
    struct Exchange {
        let visitor: String
        let villager: String
    }

    struct Suggestion: Identifiable {
        let id: Int
        let exchange: Exchange
    }

    static func suggestions(visitorLanguage: Preferences.Language,
                            villagerLanguage: Preferences.Language) -> [Suggestion] {
        (1...10).map { index in
            Suggestion(id: index, exchange: Exchange(
                visitor: AppLocalization.string("walk.chat.\(index).question", language: visitorLanguage),
                villager: AppLocalization.string("walk.chat.\(index).reply", language: villagerLanguage)))
        }
    }

    /// Villager lines are keyed to the bundled immigrant catalogue.
    private static let exampleImmigrantReplyKeys: [[String]] = [
        ["immigrant.reply.1", "immigrant.reply.2", "immigrant.reply.3", "immigrant.reply.4", "immigrant.reply.5"],
        ["immigrant.reply.6", "immigrant.reply.7", "immigrant.reply.8", "immigrant.reply.9", "immigrant.reply.10"]
    ]

    /// The caller chooses an index; invalid indices return nil rather than wrapping.
    static var exampleCount: Int { exampleImmigrantReplyKeys.count }

    static func exchanges(at index: Int, visitorLanguage: Preferences.Language,
                          villagerLanguage: Preferences.Language) -> [Exchange]? {
        guard exampleImmigrantReplyKeys.indices.contains(index) else { return nil }
        return exampleImmigrantReplyKeys[index].enumerated().map { position, villagerKey in
            Exchange(
                visitor: AppLocalization.string("walk.example.\(index + 1).visitor.\(position + 1)", language: visitorLanguage),
                villager: AppLocalization.string(villagerKey, language: villagerLanguage))
        }
    }

    static func byeLabel(language: Preferences.Language) -> String {
        AppLocalization.string("walk.conversation.bye", language: language)
    }
}

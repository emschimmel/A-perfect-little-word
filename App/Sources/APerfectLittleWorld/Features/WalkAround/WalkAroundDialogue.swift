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
                visitor: AppLocalization.string("chat.suggest\(index).question", language: visitorLanguage),
                villager: AppLocalization.string("chat.suggest\(index).reply", language: villagerLanguage)))
        }
    }

    /// Villager lines are keyed to the bundled immigrant catalogue.
    private static let exampleImmigrantReplyKeys: [[String]] = [
        ["chat.example1.reply1", "chat.example1.reply2", "chat.example1.reply3", "chat.example1.reply4", "chat.example1.reply5"],
        ["chat.example2.reply1", "chat.example2.reply2", "chat.example2.reply3", "chat.example2.reply4", "chat.example2.reply5"]
    ]

    /// The caller chooses an index; invalid indices return nil rather than wrapping.
    static var exampleCount: Int { exampleImmigrantReplyKeys.count }

    static func exchanges(at index: Int, visitorLanguage: Preferences.Language,
                          villagerLanguage: Preferences.Language) -> [Exchange]? {
        guard exampleImmigrantReplyKeys.indices.contains(index) else { return nil }
        return exampleImmigrantReplyKeys[index].enumerated().map { position, villagerKey in
            Exchange(
                visitor: AppLocalization.string("chat.example\(index + 1).visitor\(position + 1)", language: visitorLanguage),
                villager: AppLocalization.string(villagerKey, language: villagerLanguage))
        }
    }

    static func byeLabel(language: Preferences.Language) -> String {
        AppLocalization.string("walk.conversation.bye", language: language)
    }
}

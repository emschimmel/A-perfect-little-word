/// Local example conversations for a future walk-around UI (D-525).
/// This catalogue does not control conversation length, timing or game state.
enum WalkAroundDialogue {
    struct Exchange {
        let visitor: String
        let villager: String
    }

    private struct LocalizedText {
        let dutch: String
        let english: String

        func text(language: Preferences.Language) -> String {
            AppLocalization.pair(dutch, englishFallback: english, language: language)
        }
    }

    private struct ExampleExchange {
        let visitor: LocalizedText
        let villager: LocalizedText
        let immigrantVillagerKey: String
    }

    private static let examples: [[ExampleExchange]] = [
        [
            .init(visitor: .init(dutch: "Hallo! Mag ik even een praatje maken?",
                                 english: "Hello! May I stop for a chat?"),
                  villager: .init(dutch: "Natuurlijk, gezellig!",
                                  english: "Of course, I'd like that!"),
                  immigrantVillagerKey: "immigrant.reply.1"),
            .init(visitor: .init(dutch: "Wat vind je een fijne manier om te ontspannen?",
                                 english: "What's your favourite way to unwind?"),
                  villager: .init(dutch: "Een rustig moment en een beetje dagdromen.",
                                  english: "A quiet moment and a little daydreaming."),
                  immigrantVillagerKey: "immigrant.reply.2"),
            .init(visitor: .init(dutch: "Waar droom je dan over?",
                                 english: "What do you daydream about?"),
                  villager: .init(dutch: "Over allerlei kleine avonturen.",
                                  english: "All sorts of little adventures."),
                  immigrantVillagerKey: "immigrant.reply.3"),
            .init(visitor: .init(dutch: "Dat klinkt als een goed plan.",
                                 english: "That sounds like a good plan."),
                  villager: .init(dutch: "In gedachten kan alles!",
                                  english: "Anything is possible in your imagination!"),
                  immigrantVillagerKey: "immigrant.reply.4"),
            .init(visitor: .init(dutch: "Bedankt voor het praatje.",
                                 english: "Thanks for the chat."),
                  villager: .init(dutch: "Graag gedaan, tot ziens!",
                                  english: "You're welcome, see you!"),
                  immigrantVillagerKey: "immigrant.reply.5")
        ],
        [
            .init(visitor: .init(dutch: "Hoi! Leuk om je te spreken.",
                                 english: "Hi! It's nice to meet you."),
                  villager: .init(dutch: "Hoi, wat gezellig!",
                                  english: "Hi, lovely to meet you too!"),
                  immigrantVillagerKey: "immigrant.reply.6"),
            .init(visitor: .init(dutch: "Heb je een lievelingskleur?",
                                 english: "Do you have a favourite colour?"),
                  villager: .init(dutch: "Groen, al is kiezen best lastig.",
                                  english: "Green, though it's hard to choose."),
                  immigrantVillagerKey: "immigrant.reply.7"),
            .init(visitor: .init(dutch: "Waarom juist groen?",
                                 english: "Why green?"),
                  villager: .init(dutch: "Het doet me denken aan nieuwe ideeën.",
                                  english: "It reminds me of new ideas."),
                  immigrantVillagerKey: "immigrant.reply.8"),
            .init(visitor: .init(dutch: "Wat een mooie gedachte.",
                                 english: "That's a lovely thought."),
                  villager: .init(dutch: "Misschien heeft elke kleur wel een verhaal.",
                                  english: "Maybe every colour has a story."),
                  immigrantVillagerKey: "immigrant.reply.9"),
            .init(visitor: .init(dutch: "Ik zal er eens over nadenken. Tot ziens!",
                                 english: "I'll think about that. See you!"),
                  villager: .init(dutch: "Tot ziens, en veel plezier!",
                                  english: "See you, and enjoy yourself!"),
                  immigrantVillagerKey: "immigrant.reply.10")
        ]
    ]

    /// The caller chooses an index; invalid indices return nil rather than wrapping.
    static var exampleCount: Int { examples.count }

    static func exchanges(at index: Int, visitorLanguage: Preferences.Language,
                          villagerLanguage: Preferences.Language) -> [Exchange]? {
        guard examples.indices.contains(index) else { return nil }
        return examples[index].map {
            Exchange(visitor: $0.visitor.text(language: visitorLanguage),
                     villager: visitorLanguage == villagerLanguage
                        ? $0.villager.text(language: villagerLanguage)
                        : AppLocalization.string($0.immigrantVillagerKey, language: villagerLanguage))
        }
    }

    static func byeLabel(language: Preferences.Language) -> String {
        AppLocalization.pair("Dag", englishFallback: "Bye", language: language)
    }
}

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
            language == .nl ? dutch : english
        }
    }

    private struct ExampleExchange {
        let visitor: LocalizedText
        let villager: LocalizedText
    }

    private static let examples: [[ExampleExchange]] = [
        [
            .init(visitor: .init(dutch: "Hallo! Mag ik even een praatje maken?",
                                 english: "Hello! May I stop for a chat?"),
                  villager: .init(dutch: "Natuurlijk, gezellig!",
                                  english: "Of course, I'd like that!")),
            .init(visitor: .init(dutch: "Wat vind je een fijne manier om te ontspannen?",
                                 english: "What's your favourite way to unwind?"),
                  villager: .init(dutch: "Een rustig moment en een beetje dagdromen.",
                                  english: "A quiet moment and a little daydreaming.")),
            .init(visitor: .init(dutch: "Waar droom je dan over?",
                                 english: "What do you daydream about?"),
                  villager: .init(dutch: "Over allerlei kleine avonturen.",
                                  english: "All sorts of little adventures.")),
            .init(visitor: .init(dutch: "Dat klinkt als een goed plan.",
                                 english: "That sounds like a good plan."),
                  villager: .init(dutch: "In gedachten kan alles!",
                                  english: "Anything is possible in your imagination!")),
            .init(visitor: .init(dutch: "Bedankt voor het praatje.",
                                 english: "Thanks for the chat."),
                  villager: .init(dutch: "Graag gedaan, tot ziens!",
                                  english: "You're welcome, see you!"))
        ],
        [
            .init(visitor: .init(dutch: "Hoi! Leuk om je te spreken.",
                                 english: "Hi! It's nice to meet you."),
                  villager: .init(dutch: "Hoi, wat gezellig!",
                                  english: "Hi, lovely to meet you too!")),
            .init(visitor: .init(dutch: "Heb je een lievelingskleur?",
                                 english: "Do you have a favourite colour?"),
                  villager: .init(dutch: "Groen, al is kiezen best lastig.",
                                  english: "Green, though it's hard to choose.")),
            .init(visitor: .init(dutch: "Waarom juist groen?",
                                 english: "Why green?"),
                  villager: .init(dutch: "Het doet me denken aan nieuwe ideeën.",
                                  english: "It reminds me of new ideas.")),
            .init(visitor: .init(dutch: "Wat een mooie gedachte.",
                                 english: "That's a lovely thought."),
                  villager: .init(dutch: "Misschien heeft elke kleur wel een verhaal.",
                                  english: "Maybe every colour has a story.")),
            .init(visitor: .init(dutch: "Ik zal er eens over nadenken. Tot ziens!",
                                 english: "I'll think about that. See you!"),
                  villager: .init(dutch: "Tot ziens, en veel plezier!",
                                  english: "See you, and enjoy yourself!"))
        ]
    ]

    /// The caller chooses an index; invalid indices return nil rather than wrapping.
    static var exampleCount: Int { examples.count }

    static func exchanges(at index: Int, language: Preferences.Language) -> [Exchange]? {
        guard examples.indices.contains(index) else { return nil }
        return examples[index].map {
            Exchange(visitor: $0.visitor.text(language: language),
                     villager: $0.villager.text(language: language))
        }
    }

    static func byeLabel(language: Preferences.Language) -> String {
        language == .nl ? "Dag" : "Bye"
    }
}

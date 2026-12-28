// Name content for people and adult chickens. Unsexed animals use their
// separate pool. D-219–D-223 apply to every generated name.
enum PersonNames {
    static var male = ["Bram", "Daan", "Gijs", "Hugo", "Odin", "Ravi", "Willem"]
    static var female = ["Ada", "Cora", "Eira", "Freya", "Iris", "Luna", "Lune",
                         "Mira", "Nora", "Sofie", "Tara", "Vera", "Yara", "Zora"]

    static func apply(male: [String], female: [String]) {
        if !male.isEmpty { self.male = male }
        if !female.isEmpty { self.female = female }
    }

    static func names(for sex: Sex) -> [String] {
        switch sex {
        case .male: return male
        case .female: return female
        }

    }

    /// D-221/D-223: use same-sex name parts even after the ordinary list is
    /// exhausted; return nil explicitly when these candidates are all used.
    static func pick(sex: Sex, used: Set<String>, rng: inout SplitMix64) -> String? {
        let parts = names(for: sex)
        var candidates = parts.filter { !used.contains($0.lowercased()) }
        if candidates.isEmpty {
            for first in parts {
                for second in parts {
                    let candidate = first + second
                    if candidate.count <= Balance.nameMaximumLength && !used.contains(candidate.lowercased()) {
                        candidates.append(candidate)
                    }
                }
            }
        }
        if candidates.isEmpty {
            for first in parts {
                for second in parts {
                    for third in parts {
                        let candidate = first + second + third
                        if candidate.count <= Balance.nameMaximumLength && !used.contains(candidate.lowercased()) {
                            candidates.append(candidate)
                        }
                    }
                }
            }
        }
        guard !candidates.isEmpty else { return nil }
        return candidates[Int.random(in: candidates.indices, using: &rng)]
    }
}

enum ChickenNames {
    static var roosters = [
        "Albert", "Arthur", "Baldur", "Bas", "Boris", "Casper", "Charlie", "Clovis",
        "Dirk", "Douwe", "Edgar", "Egon", "Emil", "Finn", "Floris", "Frits",
        "Gerrit", "Guus", "Hector", "Hein", "Henk", "Jasper", "Joris", "Karel",
        "Kasper", "Kees", "Leopold", "Loki", "Louis", "Marius", "Max", "Merlijn",
        "Milo", "Nestor", "Otis", "Pieter", "Ragnar", "Ramses", "Remus", "Rik",
        "Rinus", "Sam", "Sjaak", "Theo", "Thor", "Tobias", "Victor", "Wout", "Zeus"
    ]
    static var hens = [
        "Aafje", "Abby", "Alma", "Annie", "Belle", "Bep", "Betsy", "Bibi",
        "Bloem", "Bo", "Bonnie", "Cleo", "Daisy", "Dolly", "Dora", "Elsa",
        "Emma", "Fien", "Fleur", "Greet", "Hanna", "Hazel", "Hilde", "Jade",
        "Jannie", "Kaat", "Kiki", "Lies", "Lilly", "Lola", "Lotje", "Madelief",
        "Maud", "Miep", "Mimi", "Moosje", "Olivia", "Pip", "Pluis", "Roos",
        "Saartje", "Suus", "Toos", "Truus", "Vera", "Wies", "Winnie", "Zara"
    ]

    static func apply(roosters: [String], hens: [String]) {
        if !roosters.isEmpty { self.roosters = roosters }
        if !hens.isEmpty { self.hens = hens }
    }

    static func names(for sex: Sex) -> [String] {
        sex == .male ? roosters : hens
    }

    static func pickChick(used: Set<String>, rng: inout SplitMix64) -> String? {
        let candidates = (roosters + hens).filter { !used.contains($0.lowercased()) }
        guard !candidates.isEmpty else { return nil }
        return candidates[Int.random(in: candidates.indices, using: &rng)]
    }

    static func pick(sex: Sex, used: Set<String>, rng: inout SplitMix64) -> String? {
        let chickenNames = names(for: sex)
        let chickenKeys = Set(chickenNames.map { $0.lowercased() })
        let candidates = (chickenNames + PersonNames.names(for: sex).filter { !chickenKeys.contains($0.lowercased()) })
            .filter { !used.contains($0.lowercased()) }
        guard !candidates.isEmpty else {
            return PersonNames.pick(sex: sex, used: used, rng: &rng)
        }
        return candidates[Int.random(in: candidates.indices, using: &rng)]
    }
}

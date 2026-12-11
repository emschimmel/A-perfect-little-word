// Name content for people and adult chickens. Unsexed animals use their
// separate pool. D-219–D-223 apply to every generated name.
enum PersonNames {
    static let male = ["Bram", "Daan", "Gijs", "Hugo", "Odin", "Ravi", "Willem"]
    static let female = ["Ada", "Cora", "Eira", "Freya", "Iris", "Luna", "Lune",
                         "Mira", "Nora", "Sofie", "Tara", "Vera", "Yara", "Zora"]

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

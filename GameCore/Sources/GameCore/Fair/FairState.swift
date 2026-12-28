/// The fair wallet persists independently of its annual editions (D-874/D-875).
struct FairState: Codable, Sendable {
    var wallet: Int = 0
    /// Only editions actually reached by this simulation are recorded.
    var editionStartDays: [Int] = []

    init() {}

    private enum CodingKeys: String, CodingKey {
        case wallet, editionStartDays
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        wallet = try container.decode(Int.self, forKey: .wallet)
        editionStartDays = try container.decode([Int].self, forKey: .editionStartDays)
        guard wallet >= 0 else {
            throw DecodingError.dataCorruptedError(forKey: .wallet, in: container,
                debugDescription: "Fair wallet cannot be negative.")
        }
        // Historical editions retain their original days when calendar balance changes.
        guard editionStartDays.allSatisfy({ $0 > 0 }),
              zip(editionStartDays, editionStartDays.dropFirst()).allSatisfy({ $0.0 < $0.1 }) else {
            throw DecodingError.dataCorruptedError(forKey: .editionStartDays, in: container,
                debugDescription: "Fair edition start days must be positive, unique and sorted.")
        }
    }

    mutating func beginEditionIfNeeded(day: Int) {
        guard let start = WorldCalendar.fairEditionStartDay(day: day),
              !editionStartDays.contains(start) else { return }
        editionStartDays.append(start)
        editionStartDays.sort()
    }
}

extension GameEngine {
    /// Initialize old saves without fabricating past editions. Mid-fair saves
    /// acquire the current edition exactly once; their opening wallet is zero.
    func reconcileFairCalendar() {
        if world.fairState == nil { world.fairState = FairState() }
        let day = world.day
        world.fairState?.beginEditionIfNeeded(day: day)
    }
}

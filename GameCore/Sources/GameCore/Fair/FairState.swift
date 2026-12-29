import Shared

/// The initial assortment (D-885).
public enum FairSouvenirKind: String, Codable, CaseIterable, Sendable {
    case balloon, cuddlyToy, partyHat
}

public enum FairSouvenirPriceError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidPrice
}

/// Prices are saved per game and changed independently (D-886–D-891).
public struct FairSouvenirPrices: Codable, Equatable, Sendable {
    public private(set) var balloon: Int
    public private(set) var cuddlyToy: Int
    public private(set) var partyHat: Int

    init(initialPrice: Int) {
        balloon = initialPrice
        cuddlyToy = initialPrice
        partyHat = initialPrice
    }

    private enum CodingKeys: String, CodingKey { case balloon, cuddlyToy, partyHat }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        balloon = try container.decode(Int.self, forKey: .balloon)
        cuddlyToy = try container.decode(Int.self, forKey: .cuddlyToy)
        partyHat = try container.decode(Int.self, forKey: .partyHat)
        for (key, price) in [(CodingKeys.balloon, balloon), (.cuddlyToy, cuddlyToy), (.partyHat, partyHat)] {
            guard FairSouvenirPriceLimits.range.contains(price) else {
                throw DecodingError.dataCorruptedError(forKey: key, in: container,
                    debugDescription: "Fair souvenir price is outside the permitted range.")
            }
        }
    }

    public subscript(kind: FairSouvenirKind) -> Int {
        switch kind {
        case .balloon: return balloon
        case .cuddlyToy: return cuddlyToy
        case .partyHat: return partyHat
        }
    }

    mutating func set(_ price: Int, for kind: FairSouvenirKind) {
        switch kind {
        case .balloon: balloon = price
        case .cuddlyToy: cuddlyToy = price
        case .partyHat: partyHat = price
        }
    }
}

/// The fair wallet persists independently of its annual editions (D-874/D-875).
struct FairState: Codable, Sendable {
    var wallet: Int = 0
    /// Only editions actually reached by this simulation are recorded.
    var editionStartDays: [Int] = []
    var souvenirPrices = FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice)

    init() {}

    private enum CodingKeys: String, CodingKey {
        case wallet, editionStartDays, souvenirPrices
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        wallet = try container.decode(Int.self, forKey: .wallet)
        editionStartDays = try container.decode([Int].self, forKey: .editionStartDays)
        souvenirPrices = container.contains(.souvenirPrices)
            ? try container.decode(FairSouvenirPrices.self, forKey: .souvenirPrices)
            : FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice)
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
    /// Current game prices, also projected in the snapshot.
    public var fairSouvenirPrices: FairSouvenirPrices {
        world.fairState?.souvenirPrices ?? FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice)
    }

    /// Changes affect subsequent purchases only; no purchases are implemented yet.
    @discardableResult
    public func setFairSouvenirPrice(_ price: Int, for kind: FairSouvenirKind) -> Result<Void, FairSouvenirPriceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard FairSouvenirPriceLimits.range.contains(price) else { return .failure(.invalidPrice) }
        if world.fairState == nil { world.fairState = FairState() }
        world.fairState?.souvenirPrices.set(price, for: kind)
        return .success(())
    }

    /// Initialize old saves without fabricating past editions. Mid-fair saves
    /// acquire the current edition exactly once; their opening wallet is zero.
    func reconcileFairCalendar() {
        if world.fairState == nil { world.fairState = FairState() }
        let day = world.day
        world.fairState?.beginEditionIfNeeded(day: day)
    }
}

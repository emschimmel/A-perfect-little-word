import Foundation
import Shared

/// Player-selected presentational product for a fair food stall (D-933).
public enum FairFoodProduct: String, Codable, CaseIterable, Sendable {
    case popcorn, chickenSkewers, iceCream, fries
}

struct FairFoodStallProducts: Codable, Sendable {
    var west: FairFoodProduct = .popcorn
    var east: FairFoodProduct = .fries

    subscript(side: FairFoodStallSide) -> FairFoodProduct {
        get { side == .west ? west : east }
        set { if side == .west { west = newValue } else { east = newValue } }
    }
}

struct FairEditionDecision: Codable, Sendable {
    let startDay: Int
    let held: Bool
    let residentCount: Int?
}

/// The initial assortment (D-885).
public enum FairSouvenirKind: String, Codable, CaseIterable, Hashable, Sendable {
    case balloon, cuddlyToy, partyHat
}

public enum FairSouvenirPriceError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidPrice
}

public enum FairAdmissionPriceError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidPrice
}

public enum FairAttractionNameError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidName
}

public enum FairStallNameError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidName
}

public enum FairFoodProductError: Error, Equatable, Sendable {
    case gameOver, simulationFailed
}

public struct FairStallNames: Codable, Equatable, Sendable {
    public private(set) var west: String?
    public private(set) var east: String?

    public init() {}

    public subscript(side: FairFoodStallSide) -> String? {
        switch side {
        case .west: west
        case .east: east
        }
    }

    mutating func set(_ name: String, for side: FairFoodStallSide) {
        switch side {
        case .west: west = name
        case .east: east = name
        }
    }

    func isValid() -> Bool {
        [west, east].allSatisfy { name in
            guard let name else { return true }
            return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                name.count <= Balance.nameMaximumLength
        }
    }
}

public struct FairSouvenirEditionSales: Codable, Equatable, Sendable {
    public let startDay: Int
    public private(set) var balloon = 0
    public private(set) var cuddlyToy = 0
    public private(set) var partyHat = 0

    public subscript(kind: FairSouvenirKind) -> Int {
        switch kind {
        case .balloon: balloon
        case .cuddlyToy: cuddlyToy
        case .partyHat: partyHat
        }
    }

    fileprivate mutating func record(_ kind: FairSouvenirKind) -> Bool {
        let (count, overflow) = self[kind].addingReportingOverflow(1)
        guard !overflow else { return false }
        switch kind {
        case .balloon: balloon = count
        case .cuddlyToy: cuddlyToy = count
        case .partyHat: partyHat = count
        }
        return true
    }

    fileprivate var isValid: Bool {
        startDay > 0 && FairSouvenirKind.allCases.allSatisfy { self[$0] >= 0 }
    }
}

public struct FairSouvenirSales: Codable, Equatable, Sendable {
    public private(set) var balloon = 0
    public private(set) var cuddlyToy = 0
    public private(set) var partyHat = 0
    /// False when sales before tracking began cannot be reconstructed.
    public let allTimeKnown: Bool
    /// Nil before the first edition or when an older edition cannot be reconstructed.
    public private(set) var edition: FairSouvenirEditionSales?

    init(allTimeKnown: Bool) { self.allTimeKnown = allTimeKnown }

    public subscript(kind: FairSouvenirKind) -> Int {
        switch kind {
        case .balloon: balloon
        case .cuddlyToy: cuddlyToy
        case .partyHat: partyHat
        }
    }

    mutating func record(_ kind: FairSouvenirKind) -> Bool {
        let (count, overflow) = self[kind].addingReportingOverflow(1)
        guard !overflow else { return false }
        var updatedEdition = edition
        if updatedEdition != nil, updatedEdition?.record(kind) != true { return false }
        switch kind {
        case .balloon: balloon = count
        case .cuddlyToy: cuddlyToy = count
        case .partyHat: partyHat = count
        }
        edition = updatedEdition
        return true
    }

    mutating func beginEdition(startDay: Int) {
        edition = FairSouvenirEditionSales(startDay: startDay)
    }

    mutating func discardUnknownEdition() {
        edition = nil
    }

    func isValid() -> Bool {
        FairSouvenirKind.allCases.allSatisfy { self[$0] >= 0 } &&
            (edition?.isValid ?? true) &&
            FairSouvenirKind.allCases.allSatisfy { (edition?[$0] ?? 0) <= self[$0] }
    }
}

public struct FairAttractionNames: Codable, Equatable, Sendable {
    public private(set) var rollerCoaster: String?
    public private(set) var carousel: String?

    public init() {
        rollerCoaster = nil
        carousel = nil
    }

    public subscript(attraction: FairWalkAttraction) -> String? {
        switch attraction {
        case .rollerCoaster: rollerCoaster
        case .carousel: carousel
        }
    }

    mutating func set(_ name: String, for attraction: FairWalkAttraction) {
        switch attraction {
        case .rollerCoaster: rollerCoaster = name
        case .carousel: carousel = name
        }
    }

    func isValid() -> Bool {
        [rollerCoaster, carousel].allSatisfy { name in
            guard let name else { return true }
            return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                name.count <= Balance.nameMaximumLength
        }
    }
}

enum FairVisitor: Equatable {
    case local
    case remote(playerID: String, requestID: UUID, day: Int)
}

public enum FairVisitorAdmissionError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, fairClosed, invalidVisitor, staleRequest, requestConflict, walletOverflow
}

/// Outcome of recording the local Walk visitor's daily external payment.
public enum FairVisitorAdmissionResult: String, Codable, Equatable, Sendable {
    case charged, alreadyPaid
}

public enum FairLocalVisitorAdmissionError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, fairClosed, walletOverflow
}

private struct FairRemoteVisitorAdmission: Codable, Sendable {
    let playerID: String
    let day: Int
}

private struct FairRemoteAdmissionReceipt: Codable, Sendable {
    let requestID: UUID
    let playerID: String
    let day: Int
    let result: FairVisitorAdmissionResult
}

private struct FairRemoteFoodReceipt: Codable, Sendable {
    let requestID: UUID
    let playerID: String
    let day: Int
    let side: FairFoodStallSide
}

private struct FairRemoteRideReceipt: Codable, Sendable {
    let requestID: UUID
    let playerID: String
    let day: Int
    let attraction: FairWalkAttraction
    var finished: Bool? = nil
}

private struct FairRemoteRideFinishReceipt: Codable, Sendable {
    let requestID: UUID
    let playerID: String
    let day: Int
    let startID: UUID
}

struct FairRemoteRideReservation: Codable, Equatable, Sendable {
    let requestID: UUID
    let playerID: String
    let day: Int
    let attraction: FairWalkAttraction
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

/// D-939: nil denotes history that cannot be reconstructed.
struct FairParkVisitorCounts: Codable, Sendable {
    var editionStartDay: Int?
    var edition: Int?
    var total: Int? = 0

    mutating func beginEdition(_ start: Int) {
        editionStartDay = start
        edition = 0
    }

    mutating func record(_ count: Int) -> Bool {
        guard count >= 0 else { return false }
        let nextEdition = edition.map { $0.addingReportingOverflow(count) }
        let nextTotal = total.map { $0.addingReportingOverflow(count) }
        guard nextEdition?.overflow != true, nextTotal?.overflow != true else { return false }
        edition = nextEdition?.partialValue
        total = nextTotal?.partialValue
        return true
    }

    func isValid(latestEdition: Int?) -> Bool {
        (edition.map { $0 >= 0 } ?? true) && (total.map { $0 >= 0 } ?? true) &&
            ((edition == nil && editionStartDay == nil) ||
             (edition != nil && editionStartDay == latestEdition && latestEdition != nil)) &&
            (edition == nil || total == nil || edition! <= total!)
    }
}

/// The fair wallet persists independently of its annual editions (D-874/D-875).
struct FairState: Codable, Sendable {
    var wallet: Int = 0
    /// Only editions actually reached by this simulation are recorded.
    var editionStartDays: [Int] = []
    var editionStatistics: [FairEditionStatistics] = []
    var sitePlan: FairSitePlan?
    /// Assigned once from the world's global ID allocator on the first ride start.
    var attractionIDs: FairAttractionIDs?
    var foodStalls: FairFoodStalls?
    var attractionNames = FairAttractionNames()
    var stallNames = FairStallNames()
    /// A nil custom name uses the localized default (D-940).
    var souvenirStallName: String?
    var souvenirPrices = FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice)
    var admissionPrice = Balance.fairAdmissionPrice
    var parkVisitorCounts = FairParkVisitorCounts()
    var souvenirSales = FairSouvenirSales(allTimeKnown: true)
    var stallProducts = FairFoodStallProducts()
    var editionDecisions: [FairEditionDecision] = []
    var secondStallOpenedDay: Int?
    var localVisitorAdmissionDay: Int?
    private var remoteVisitorAdmissions: [FairRemoteVisitorAdmission] = []
    private var remoteAdmissionReceipts: [FairRemoteAdmissionReceipt] = []
    private var remoteFoodReceipts: [FairRemoteFoodReceipt] = []
    private var remoteRideReceipts: [FairRemoteRideReceipt] = []
    private var remoteRideFinishReceipts: [FairRemoteRideFinishReceipt] = []
    private var remoteRejectedActions: [RemoteFairActionReply] = []
    private(set) var remoteRideReservation: FairRemoteRideReservation?

    init() {}

    private enum CodingKeys: String, CodingKey {
        case wallet, editionStartDays, souvenirPrices, admissionPrice, localVisitorAdmissionDay, remoteVisitorAdmissions
        case remoteAdmissionReceipts, remoteFoodReceipts, remoteRideReceipts, remoteRideFinishReceipts
        case remoteRejectedActions, remoteRideReservation
        case editionStatistics, sitePlan, attractionIDs, attractionNames, foodStalls, stallNames, souvenirSales
        case stallProducts, editionDecisions, secondStallOpenedDay, parkVisitorCounts, souvenirStallName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        wallet = try container.decode(Int.self, forKey: .wallet)
        editionStartDays = try container.decode([Int].self, forKey: .editionStartDays)
        souvenirPrices = container.contains(.souvenirPrices)
            ? try container.decode(FairSouvenirPrices.self, forKey: .souvenirPrices)
            : FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice)
        admissionPrice = try container.decodeIfPresent(Int.self, forKey: .admissionPrice) ?? Balance.fairAdmissionPrice
        // Existing fair configuration permits any non-negative initial price.
        // Preserve such saves; player-set prices are still bounded by D-938.
        guard admissionPrice >= 0 else {
            throw DecodingError.dataCorruptedError(forKey: .admissionPrice, in: container,
                debugDescription: "Fair admission price cannot be negative.")
        }
        parkVisitorCounts = try container.decodeIfPresent(FairParkVisitorCounts.self, forKey: .parkVisitorCounts)
            ?? FairParkVisitorCounts(total: nil)
        guard parkVisitorCounts.isValid(latestEdition: editionStartDays.last) else {
            throw DecodingError.dataCorruptedError(forKey: .parkVisitorCounts, in: container,
                debugDescription: "Invalid fair park visitor counts.")
        }
        souvenirSales = container.contains(.souvenirSales)
            ? try container.decode(FairSouvenirSales.self, forKey: .souvenirSales)
            : FairSouvenirSales(allTimeKnown: false)
        guard souvenirSales.isValid() else {
            throw DecodingError.dataCorruptedError(forKey: .souvenirSales, in: container,
                debugDescription: "Fair souvenir sales cannot be negative.")
        }
        localVisitorAdmissionDay = try container.decodeIfPresent(Int.self, forKey: .localVisitorAdmissionDay)
        remoteVisitorAdmissions = try container.decodeIfPresent(
            [FairRemoteVisitorAdmission].self, forKey: .remoteVisitorAdmissions
        ) ?? []
        remoteAdmissionReceipts = try container.decodeIfPresent(
            [FairRemoteAdmissionReceipt].self, forKey: .remoteAdmissionReceipts
        ) ?? []
        remoteFoodReceipts = try container.decodeIfPresent(
            [FairRemoteFoodReceipt].self, forKey: .remoteFoodReceipts
        ) ?? []
        remoteRideReceipts = try container.decodeIfPresent(
            [FairRemoteRideReceipt].self, forKey: .remoteRideReceipts
        ) ?? []
        remoteRideFinishReceipts = try container.decodeIfPresent(
            [FairRemoteRideFinishReceipt].self, forKey: .remoteRideFinishReceipts
        ) ?? []
        remoteRejectedActions = try container.decodeIfPresent(
            [RemoteFairActionReply].self, forKey: .remoteRejectedActions
        ) ?? []
        remoteRideReservation = try container.decodeIfPresent(
            FairRemoteRideReservation.self, forKey: .remoteRideReservation
        )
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
        stallProducts = try container.decodeIfPresent(FairFoodStallProducts.self, forKey: .stallProducts) ?? FairFoodStallProducts()
        editionDecisions = try container.decodeIfPresent([FairEditionDecision].self, forKey: .editionDecisions) ?? editionStartDays.map { FairEditionDecision(startDay: $0, held: true, residentCount: nil) }
        secondStallOpenedDay = try container.decodeIfPresent(Int.self, forKey: .secondStallOpenedDay)
        guard editionDecisions.allSatisfy({ $0.startDay > 0 && ($0.residentCount.map { $0 >= 0 } ?? true) }),
              zip(editionDecisions, editionDecisions.dropFirst()).allSatisfy({ $0.startDay < $1.startDay }),
              Set(editionDecisions.filter(\.held).map(\.startDay)).isSubset(of: Set(editionStartDays)),
              secondStallOpenedDay.map({ $0 > 0 }) ?? true else {
            throw DecodingError.dataCorruptedError(forKey: .editionDecisions, in: container,
                debugDescription: "Fair edition decisions and stall opening day must be valid.")
        }
        if let edition = souvenirSales.edition, edition.startDay != editionStartDays.last {
            throw DecodingError.dataCorruptedError(forKey: .souvenirSales, in: container,
                debugDescription: "Fair souvenir edition must match the latest fair edition.")
        }
        // Earlier saves cannot contain ride starts or food sales: neither
        // action was implemented before edition statistics were introduced.
        editionStatistics = container.contains(.editionStatistics)
            ? try container.decode([FairEditionStatistics].self, forKey: .editionStatistics)
            : editionStartDays.map { FairEditionStatistics(startDay: $0) }
        guard editionStatistics.map(\.startDay) == editionStartDays,
              editionStatistics.allSatisfy({ $0.isValid() }),
              Self.statisticsTotalsAreValid(editionStatistics) else {
            throw DecodingError.dataCorruptedError(forKey: .editionStatistics, in: container,
                debugDescription: "Fair statistics must match editions and contain valid, bounded counts.")
        }
        sitePlan = try container.decodeIfPresent(FairSitePlan.self, forKey: .sitePlan)
        guard sitePlan.map({ plan in
            editionStartDays.contains(plan.editionStartDay) &&
                (plan.site.map { $0.cells != nil } ?? true)
        }) ?? true else {
            throw DecodingError.dataCorruptedError(forKey: .sitePlan, in: container,
                debugDescription: "Fair site plan must refer to a recorded edition and fit the grid.")
        }
        attractionIDs = try container.decodeIfPresent(FairAttractionIDs.self, forKey: .attractionIDs)
        guard attractionIDs?.isValid ?? true else {
            throw DecodingError.dataCorruptedError(forKey: .attractionIDs, in: container,
                debugDescription: "Fair attractions require two distinct positive IDs.")
        }
        foodStalls = try container.decodeIfPresent(FairFoodStalls.self, forKey: .foodStalls)
        guard foodStalls.map({ stalls in
            let ids = Set(stalls.stalls.flatMap { [$0.id, $0.staffID] })
            let rides = attractionIDs.map { Set([$0.rollerCoaster, $0.carousel]) } ?? []
            return stalls.isValid && editionStartDays.contains(stalls.firstEdition) &&
                ids.isDisjoint(with: rides) &&
                editionStatistics.allSatisfy { edition in
                    edition.foodStallSales.allSatisfy { count in
                        !stalls.stalls.contains { $0.staffID == count.id }
                    }
                }
        }) ?? true else {
            throw DecodingError.dataCorruptedError(forKey: .foodStalls, in: container,
                debugDescription: "Fair stalls and their attendants must have distinct valid identities.")
        }
        attractionNames = try container.decodeIfPresent(FairAttractionNames.self, forKey: .attractionNames)
            ?? FairAttractionNames()
        guard attractionNames.isValid() else {
            throw DecodingError.dataCorruptedError(forKey: .attractionNames, in: container,
                debugDescription: "Fair attraction names must be non-empty and within the name limit.")
        }
        stallNames = container.contains(.stallNames)
            ? try container.decode(FairStallNames.self, forKey: .stallNames)
            : FairStallNames()
        guard stallNames.isValid() else {
            throw DecodingError.dataCorruptedError(forKey: .stallNames, in: container,
                debugDescription: "Fair stall names must be non-empty and within the name limit.")
        }
        souvenirStallName = try container.decodeIfPresent(String.self, forKey: .souvenirStallName)
        guard souvenirStallName.map({
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                $0.count <= Balance.nameMaximumLength
        }) ?? true else {
            throw DecodingError.dataCorruptedError(forKey: .souvenirStallName, in: container,
                debugDescription: "Fair souvenir stall name must be non-empty and within the name limit.")
        }
        let playerIDs = remoteVisitorAdmissions.map(\.playerID)
        guard localVisitorAdmissionDay.map({ $0 > 0 }) ?? true,
              remoteVisitorAdmissions.allSatisfy({
                  $0.day > 0 && Self.validPlayerID($0.playerID)
              }), playerIDs == playerIDs.sorted(), Set(playerIDs).count == playerIDs.count else {
            throw DecodingError.dataCorruptedError(forKey: .remoteVisitorAdmissions, in: container,
                debugDescription: "Fair visitor admissions must have valid days and unique sorted player IDs.")
        }
        guard remoteAdmissionReceipts.allSatisfy({ $0.day > 0 && Self.validPlayerID($0.playerID) }),
              Set(remoteAdmissionReceipts.map(\.requestID)).count == remoteAdmissionReceipts.count else {
            throw DecodingError.dataCorruptedError(forKey: .remoteAdmissionReceipts, in: container,
                debugDescription: "Fair admission receipts must have valid days, player IDs and unique request IDs.")
        }
        guard remoteFoodReceipts.allSatisfy({ $0.day > 0 && Self.validPlayerID($0.playerID) }),
              Set(remoteFoodReceipts.map(\.requestID)).count == remoteFoodReceipts.count else {
            throw DecodingError.dataCorruptedError(forKey: .remoteFoodReceipts, in: container,
                debugDescription: "Fair food receipts must have valid days, player IDs and unique request IDs.")
        }
        guard remoteRideReceipts.allSatisfy({ $0.day > 0 && Self.validPlayerID($0.playerID) }),
              Set(remoteRideReceipts.map(\.requestID)).count == remoteRideReceipts.count else {
            throw DecodingError.dataCorruptedError(forKey: .remoteRideReceipts, in: container,
                debugDescription: "Fair ride receipts must have valid days, player IDs and unique request IDs.")
        }
        guard remoteRideReservation.map({ reservation in
            remoteRideReceipts.contains {
                $0.requestID == reservation.requestID && $0.playerID == reservation.playerID &&
                    $0.day == reservation.day && $0.attraction == reservation.attraction &&
                    $0.finished != true
            }
        }) ?? true else {
            throw DecodingError.dataCorruptedError(forKey: .remoteRideReservation, in: container,
                debugDescription: "A fair ride reservation must match a recorded ride start.")
        }
        guard remoteRideFinishReceipts.allSatisfy({ finish in
            finish.day > 0 && Self.validPlayerID(finish.playerID) &&
                finish.requestID != finish.startID && remoteRideReceipts.contains {
                    $0.requestID == finish.startID && $0.playerID == finish.playerID && $0.finished == true
                }
        }) else {
            throw DecodingError.dataCorruptedError(forKey: .remoteRideFinishReceipts, in: container,
                debugDescription: "Finished fair rides must match a completed ride and its owner.")
        }
        guard remoteRejectedActions.allSatisfy({
            guard $0.isValid, case .rejected = $0.outcome else { return false }
            return true
        }) else {
            throw DecodingError.dataCorruptedError(forKey: .remoteRejectedActions, in: container,
                debugDescription: "Rejected fair actions must contain valid requests and rejection outcomes.")
        }
        let requestIDs = remoteAdmissionReceipts.map(\.requestID) +
            remoteFoodReceipts.map(\.requestID) + remoteRideReceipts.map(\.requestID) +
            remoteRideFinishReceipts.map(\.requestID) +
            remoteRejectedActions.map(\.request.requestID)
        guard Set(requestIDs).count == requestIDs.count else {
            throw DecodingError.dataCorruptedError(forKey: .remoteRideReceipts, in: container,
                debugDescription: "Fair request IDs must be unique across action types.")
        }
    }

    func decision(for startDay: Int) -> FairEditionDecision? { editionDecisions.first { $0.startDay == startDay } }

    // D-931: persist the opening-week population decision once, not as a live threshold.
    mutating func decideEdition(startDay: Int, residentCount: Int) {
        guard decision(for: startDay) == nil else { return }
        let held = residentCount >= Balance.fairMinimumResidents
        editionDecisions.append(FairEditionDecision(startDay: startDay, held: held, residentCount: residentCount))
        editionDecisions.sort { $0.startDay < $1.startDay }
    }

    mutating func openSecondStall(day: Int) { secondStallOpenedDay = day }

    mutating func beginEditionIfNeeded(day: Int) {
        guard let start = WorldCalendar.fairEditionStartDay(day: day),
              !editionStartDays.contains(start) else { return }
        editionStartDays.append(start)
        editionStartDays.sort()
        editionStatistics.append(FairEditionStatistics(startDay: start))
        editionStatistics.sort { $0.startDay < $1.startDay }
        souvenirSales.beginEdition(startDay: start)
        parkVisitorCounts.beginEdition(start)
    }

    private static func statisticsTotalsAreValid(_ editions: [FairEditionStatistics]) -> Bool {
        for isFood in [false, true] {
            var totals: [ID: Int] = [:]
            for edition in editions {
                for count in (isFood ? edition.foodStallSales : edition.attractionVisits) {
                    let (total, overflow) = (totals[count.id] ?? 0).addingReportingOverflow(count.value)
                    guard !overflow else { return false }
                    totals[count.id] = total
                }
            }
        }
        return true
    }

    private static func validPlayerID(_ playerID: String) -> Bool {
        !playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && playerID.count <= 128
    }

    func replayedRejection(_ request: RemoteFairActionRequest)
        -> Result<RemoteFairActionReply, RemoteFairActionError>? {
        guard let reply = remoteRejectedActions.first(where: { $0.request.requestID == request.requestID })
        else { return nil }
        return reply.request == request ? .success(reply) : .failure(.requestConflict)
    }

    mutating func recordRejection(_ reply: RemoteFairActionReply) {
        remoteRejectedActions.append(reply)
    }

    func replayedFoodPortion(playerID: String, requestID: UUID, day: Int, side: FairFoodStallSide)
        -> Result<Void, FairRemoteFoodServiceError>? {
        guard Self.validPlayerID(playerID) else { return .failure(.invalidVisitor) }
        guard day > 0 else { return .failure(.staleRequest) }
        guard !remoteAdmissionReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRideReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRideFinishReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRejectedActions.contains(where: { $0.request.requestID == requestID }) else {
            return .failure(.requestConflict)
        }
        guard let receipt = remoteFoodReceipts.first(where: { $0.requestID == requestID }) else { return nil }
        guard receipt.playerID == playerID, receipt.day == day, receipt.side == side else {
            return .failure(.requestConflict)
        }
        return .success(())
    }

    func hasRemoteAdmission(playerID: String, day: Int) -> Bool {
        remoteVisitorAdmissions.contains { $0.playerID == playerID && $0.day == day }
    }

    mutating func recordFoodReceipt(playerID: String, requestID: UUID, day: Int, side: FairFoodStallSide) {
        remoteFoodReceipts.append(.init(requestID: requestID, playerID: playerID, day: day, side: side))
    }

    func replayedRideStart(playerID: String, requestID: UUID, day: Int, attraction: FairWalkAttraction)
        -> Result<Void, FairRemoteRideStartError>? {
        guard Self.validPlayerID(playerID) else { return .failure(.invalidVisitor) }
        guard day > 0 else { return .failure(.staleRequest) }
        guard !remoteAdmissionReceipts.contains(where: { $0.requestID == requestID }),
              !remoteFoodReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRideFinishReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRejectedActions.contains(where: { $0.request.requestID == requestID }) else {
            return .failure(.requestConflict)
        }
        guard let receipt = remoteRideReceipts.first(where: { $0.requestID == requestID }) else { return nil }
        guard receipt.playerID == playerID, receipt.day == day, receipt.attraction == attraction else {
            return .failure(.requestConflict)
        }
        return .success(())
    }

    mutating func recordRideReceipt(playerID: String, requestID: UUID, day: Int, attraction: FairWalkAttraction) {
        remoteRideReceipts.append(.init(requestID: requestID, playerID: playerID, day: day, attraction: attraction))
    }

    func replayedRideFinish(playerID: String, requestID: UUID, day: Int, startID: UUID)
        -> Result<Void, RemoteFairActionError>? {
        guard Self.validPlayerID(playerID), day > 0, requestID != startID else {
            return .failure(.invalidRequest)
        }
        guard !remoteAdmissionReceipts.contains(where: { $0.requestID == requestID }),
              !remoteFoodReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRideReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRejectedActions.contains(where: { $0.request.requestID == requestID }) else {
            return .failure(.requestConflict)
        }
        guard let receipt = remoteRideFinishReceipts.first(where: { $0.requestID == requestID }) else {
            return nil
        }
        guard receipt.playerID == playerID, receipt.day == day, receipt.startID == startID else {
            return .failure(.requestConflict)
        }
        return .success(())
    }

    mutating func recordRideFinish(playerID: String, requestID: UUID, day: Int, startID: UUID) {
        remoteRideFinishReceipts.append(.init(requestID: requestID, playerID: playerID,
                                             day: day, startID: startID))
    }

    mutating func reserveRemoteRide(playerID: String, requestID: UUID, day: Int,
                                    attraction: FairWalkAttraction) {
        remoteRideReservation = .init(requestID: requestID, playerID: playerID, day: day,
                                      attraction: attraction)
    }

    func remoteRideStatus(playerID: String, requestID: UUID) -> FairRemoteRideStatus {
        guard let receipt = remoteRideReceipts.first(where: { $0.requestID == requestID }),
              receipt.playerID == playerID else { return .unknown }
        if receipt.finished == true { return .finished }
        if remoteRideReservation?.requestID == requestID,
           remoteRideReservation?.playerID == playerID { return .active }
        return .unknown
    }

    mutating func releaseRemoteRide(playerID: String, requestID: UUID)
        -> Result<Void, FairRemoteRideFinishError> {
        guard let index = remoteRideReceipts.firstIndex(where: { $0.requestID == requestID }) else {
            return .failure(.notReserved)
        }
        guard remoteRideReceipts[index].playerID == playerID else { return .failure(.wrongOwner) }
        if remoteRideReceipts[index].finished == true { return .success(()) }
        guard let reservation = remoteRideReservation else { return .failure(.notReserved) }
        guard reservation.requestID == requestID, reservation.playerID == playerID else {
            return .failure(.notReserved)
        }
        remoteRideReceipts[index].finished = true
        remoteRideReservation = nil
        return .success(())
    }

    func replayedAdmission(_ visitor: FairVisitor)
        -> Result<FairVisitorAdmissionResult, FairVisitorAdmissionError>? {
        guard case let .remote(playerID, requestID, day) = visitor else { return nil }
        guard Self.validPlayerID(playerID) else { return .failure(.invalidVisitor) }
        guard day > 0 else { return .failure(.staleRequest) }
        guard !remoteFoodReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRideReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRideFinishReceipts.contains(where: { $0.requestID == requestID }),
              !remoteRejectedActions.contains(where: { $0.request.requestID == requestID }) else {
            return .failure(.requestConflict)
        }
        guard let receipt = remoteAdmissionReceipts.first(where: { $0.requestID == requestID }) else {
            return nil
        }
        guard receipt.playerID == playerID, receipt.day == day else { return .failure(.requestConflict) }
        return .success(receipt.result)
    }

    mutating func recordVisitorAdmission(_ visitor: FairVisitor, day: Int)
        -> Result<FairVisitorAdmissionResult, FairVisitorAdmissionError> {
        if let replay = replayedAdmission(visitor) { return replay }
        let index: Int?
        switch visitor {
        case .local:
            if localVisitorAdmissionDay == day { return .success(.alreadyPaid) }
            index = nil
        case .remote(let playerID, let requestID, let requestDay):
            guard Self.validPlayerID(playerID) else { return .failure(.invalidVisitor) }
            guard requestDay == day, day > 0 else { return .failure(.staleRequest) }
            index = remoteVisitorAdmissions.firstIndex { $0.playerID == playerID }
            if let index, remoteVisitorAdmissions[index].day == day {
                remoteAdmissionReceipts.append(.init(requestID: requestID, playerID: playerID,
                                                     day: day, result: .alreadyPaid))
                return .success(.alreadyPaid)
            }
        }
        let (newWallet, overflow) = wallet.addingReportingOverflow(admissionPrice)
        guard !overflow, parkVisitorCounts.record(1) else { return .failure(.walletOverflow) }
        wallet = newWallet
        switch visitor {
        case .local:
            localVisitorAdmissionDay = day
        case .remote(let playerID, let requestID, _):
            let admission = FairRemoteVisitorAdmission(playerID: playerID, day: day)
            if let index {
                remoteVisitorAdmissions[index] = admission
            } else {
                remoteVisitorAdmissions.append(admission)
                remoteVisitorAdmissions.sort { $0.playerID < $1.playerID }
            }
            remoteAdmissionReceipts.append(.init(requestID: requestID, playerID: playerID,
                                                 day: day, result: .charged))
        }
        return .success(.charged)
    }
}

extension GameEngine {
    /// The caller validates the authenticated visitor and entrance, then
    /// persists the resulting world before acknowledging admission. This does
    /// not authorize crossing the railway.
    public func recordRemoteFairVisitorAdmission(playerID: String, requestID: UUID, day: Int)
        -> Result<FairVisitorAdmissionResult, FairVisitorAdmissionError> {
        recordFairVisitorAdmission(.remote(playerID: playerID, requestID: requestID, day: day))
    }

    /// Records the local Walk visitor's external payment, at most once per day (D-878).
    /// This does not validate location, crossing or access. The caller must validate
    /// those separately, serialize calls with clock advancement, and atomically
    /// persist the resulting world before confirming admission.
    public func recordLocalFairVisitorAdmission()
        -> Result<FairVisitorAdmissionResult, FairLocalVisitorAdmissionError> {
        switch recordFairVisitorAdmission(.local) {
        case .success(let result):
            return .success(result)
        case .failure(let error):
            switch error {
            case .gameOver: return .failure(.gameOver)
            case .simulationFailed: return .failure(.simulationFailed)
            case .fairClosed: return .failure(.fairClosed)
            case .walletOverflow: return .failure(.walletOverflow)
            // These are remote-only errors; fail closed if that invariant changes.
            case .invalidVisitor, .staleRequest, .requestConflict: return .failure(.simulationFailed)
            }
        }
    }

    /// Call only after the visitor's entrance and, for LAN, request are validated.
    func recordFairVisitorAdmission(_ visitor: FairVisitor)
        -> Result<FairVisitorAdmissionResult, FairVisitorAdmissionError> {
        if let replay = world.fairState?.replayedAdmission(visitor) { return replay }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if case let .remote(_, _, day) = visitor, day != world.day { return .failure(.staleRequest) }
        guard world.isFairOpen else {
            return .failure(.fairClosed)
        }
        var fair = world.fairState ?? FairState()
        let result = fair.recordVisitorAdmission(visitor, day: world.day)
        if case .success = result { world.fairState = fair }
        return result
    }

    /// Current game prices, also projected in the snapshot.
    public var fairSouvenirPrices: FairSouvenirPrices {
        world.fairState?.souvenirPrices ?? FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice)
    }

    /// The saved admission price, or the configured default for an old game.
    public var fairAdmissionPrice: Int { world.fairState?.admissionPrice ?? Balance.fairAdmissionPrice }

    public var fairAdmissionPriceRange: ClosedRange<Int> {
        Balance.fairAdmissionPriceMinimum...Balance.fairAdmissionPriceMaximum
    }

    /// Affects subsequent admissions only (D-938).
    @discardableResult
    public func setFairAdmissionPrice(_ price: Int) -> Result<Void, FairAdmissionPriceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard fairAdmissionPriceRange.contains(price) else { return .failure(.invalidPrice) }
        if world.fairState == nil { world.fairState = FairState() }
        world.fairState?.admissionPrice = price
        return .success(())
    }

    public var fairSouvenirPriceRange: ClosedRange<Int> { FairSouvenirPriceLimits.range }

    /// Changes affect subsequent purchases only.
    @discardableResult
    public func setFairSouvenirPrice(_ price: Int, for kind: FairSouvenirKind) -> Result<Void, FairSouvenirPriceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard FairSouvenirPriceLimits.range.contains(price) else { return .failure(.invalidPrice) }
        if world.fairState == nil { world.fairState = FairState() }
        world.fairState?.souvenirPrices.set(price, for: kind)
        return .success(())
    }

    /// Custom names are saved with the fair state; nil names use localized defaults (D-914).
    public func setFairAttractionName(_ name: String, for attraction: FairWalkAttraction)
        -> Result<Void, FairAttractionNameError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard validName(name) else { return .failure(.invalidName) }
        if world.fairState == nil { world.fairState = FairState() }
        world.fairState?.attractionNames.set(name, for: attraction)
        return .success(())
    }

    public func setFairStallName(_ name: String, for side: FairFoodStallSide)
        -> Result<Void, FairStallNameError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard validName(name) else { return .failure(.invalidName) }
        guard world.fairState != nil else { return .failure(.simulationFailed) }
        world.fairState?.stallNames.set(name, for: side)
        return .success(())
    }

    /// The souvenir stall name is presentation only (D-940).
    public func setFairSouvenirStallName(_ name: String) -> Result<Void, FairStallNameError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard validName(name) else { return .failure(.invalidName) }
        guard world.fairState != nil else { return .failure(.simulationFailed) }
        world.fairState?.souvenirStallName = name
        return .success(())
    }

    /// Saved, presentational product choice; it does not change food behavior (D-933).
    public func setFairFoodStallProduct(side: FairFoodStallSide, product: FairFoodProduct)
        -> Result<Void, FairFoodProductError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if world.fairState == nil { world.fairState = FairState() }
        world.fairState?.stallProducts[side] = product
        return .success(())
    }

    /// Initialize old saves without fabricating past editions. Mid-fair saves
    /// acquire the current edition exactly once; their opening wallet is zero.
    func reconcileFairCalendar() {
        let missingFairState = world.fairState == nil
        if missingFairState {
            var fair = FairState()
            fair.souvenirSales = FairSouvenirSales(allTimeKnown: false)
            fair.parkVisitorCounts = FairParkVisitorCounts(total: nil)
            world.fairState = fair
        }
        let day = world.day
        if let start = WorldCalendar.fairEditionStartDay(day: day),
           world.fairState?.decision(for: start) == nil {
            let residentCount = world.livingResidentCount
            world.fairState?.decideEdition(startDay: start, residentCount: residentCount)
        }
        guard world.fairEditionStartDay != nil else { return }
        world.fairState?.beginEditionIfNeeded(day: day)
        if missingFairState, WorldCalendar.fairEditionStartDay(day: day) != nil {
            world.fairState?.souvenirSales.discardUnknownEdition()
            world.fairState?.parkVisitorCounts.edition = nil
            world.fairState?.parkVisitorCounts.editionStartDay = nil
        }
        guard let edition = WorldCalendar.fairEditionStartDay(day: day),
              var fair = world.fairState, world.failure == nil else { return }
        let next = world.nextID
        if let stalls = fair.foodStalls {
            guard stalls.isValid, stalls.stalls.allSatisfy({ $0.id < next && $0.staffID < next }) else {
                world.simulationError = "Invalid saved fair food stall and staff identifiers."
                return
            }
            return
        }
        guard next > 0, next <= ID.max - 4,
              fair.editionStatistics.allSatisfy({ edition in
                  (edition.attractionVisits + edition.foodStallSales).allSatisfy { $0.id < next }
              }),
              fair.attractionIDs.map({ $0.rollerCoaster < next && $0.carousel < next }) ?? true else {
            world.simulationError = "Cannot allocate fair food stall and staff identifiers."
            return
        }
        fair.foodStalls = FairFoodStalls(firstEdition: edition, stalls: [
            .init(side: .west, id: next, staffID: next + 1, staffWages: 0),
            .init(side: .east, id: next + 2, staffID: next + 3, staffWages: 0)
        ])
        world.nextID = next + 4
        world.fairState = fair
    }
}

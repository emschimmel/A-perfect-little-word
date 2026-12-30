import Foundation

public enum FairFoodServiceError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, fairClosed, admissionRequired, siteUnavailable
    case invalidState, overflow
}

public enum FairRemoteFoodServiceError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, fairClosed, admissionRequired, siteUnavailable
    case invalidVisitor, staleRequest, requestConflict, invalidState, overflow
}

extension GameEngine {
    /// Commits portions and replacement-attendant wages together. A served
    /// after-dinner portion is a snack, not another household dinner.
    func serveFairResidentFood(ids: [ID], side: FairFoodStallSide) -> Bool {
        guard !world.gameOver, world.failure == nil,
              WorldCalendar.isFairOpen(day: world.day, minute: world.minute),
              case let .reserved(site) = fairSiteAvailability(),
              let position = site.residentStallPath(for: side)?.last,
              !ids.isEmpty, Set(ids).count == ids.count,
              ids.allSatisfy({ id in world.people.contains {
                  $0.id == id && !$0.isDead && $0.fairVisit?.day == world.day &&
                      $0.position == position && $0.journey == nil && $0.residentBusTrip == nil
              } }) else {
            world.simulationError = "Cannot serve a fair group at an available staffed stall."
            return false
        }
        guard case .success = settleFairFoodPortions(count: ids.count, side: side) else {
            world.simulationError = "Cannot settle fair food sales or staff wages."
            return false
        }
        if world.minute <= Balance.dinnerMinute {
            for id in ids {
                guard let index = world.people.firstIndex(where: { $0.id == id }) else {
                    world.simulationError = "A served fair visitor is missing."
                    return false
                }
                world.people[index].fairMealDay = world.day
            }
        }
        return true
    }

    /// The caller validates physical counter access and persists the resulting
    /// world before confirming a served local Walk portion.
    public func recordLocalFairFoodPortion(_ side: FairFoodStallSide)
        -> Result<Void, FairFoodServiceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard WorldCalendar.isFairOpen(day: world.day, minute: world.minute) else {
            return .failure(.fairClosed)
        }
        guard world.fairState?.localVisitorAdmissionDay == world.day else {
            return .failure(.admissionRequired)
        }
        guard case .reserved = fairSiteAvailability() else { return .failure(.siteUnavailable) }
        return settleFairFoodPortions(count: 1, side: side)
    }

    /// The caller must authenticate the player, validate counter access and
    /// persist the resulting world before acknowledging the request. This
    /// operation does not authorize railway crossing or fair entry.
    public func recordRemoteFairFoodPortion(playerID: String, requestID: UUID, day: Int,
                                            side: FairFoodStallSide) -> Result<Void, FairRemoteFoodServiceError> {
        let current = world.fairState ?? FairState()
        if let replay = current.replayedFoodPortion(playerID: playerID, requestID: requestID,
                                                   day: day, side: side) { return replay }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard day == world.day else { return .failure(.staleRequest) }
        guard WorldCalendar.isFairOpen(day: world.day, minute: world.minute) else { return .failure(.fairClosed) }
        guard current.hasRemoteAdmission(playerID: playerID, day: day) else { return .failure(.admissionRequired) }
        guard case .reserved = fairSiteAvailability() else { return .failure(.siteUnavailable) }

        let staged = GameEngine(projecting: world)
        switch staged.settleFairFoodPortions(count: 1, side: side) {
        case .success: break
        case .failure(.gameOver): return .failure(.gameOver)
        case .failure(.simulationFailed): return .failure(.simulationFailed)
        case .failure(.fairClosed): return .failure(.fairClosed)
        case .failure(.admissionRequired): return .failure(.admissionRequired)
        case .failure(.siteUnavailable): return .failure(.siteUnavailable)
        case .failure(.invalidState): return .failure(.invalidState)
        case .failure(.overflow): return .failure(.overflow)
        }
        guard var fair = staged.world.fairState else { return .failure(.invalidState) }
        fair.recordFoodReceipt(playerID: playerID, requestID: requestID, day: day, side: side)
        staged.world.fairState = fair
        world = staged.world
        return .success(())
    }

    private func settleFairFoodPortions(count: Int, side: FairFoodStallSide)
        -> Result<Void, FairFoodServiceError> {
        guard count > 0, var fair = world.fairState, var stalls = fair.foodStalls,
              stalls.isValid, let stallIndex = stalls.stalls.firstIndex(where: { $0.side == side }),
              Balance.fairFoodStaffPayment >= 0, fair.wallet >= 0,
              world.queenSpent >= 0, world.queenSpentToday >= 0 else { return .failure(.invalidState) }
        let residentStaff = (world.fairResidentTrips ?? []).filter {
            $0.staffSide == side && $0.phase == .visiting
        }
        guard residentStaff.count <= 1 else { return .failure(.invalidState) }
        var staffHouseIndex: Int?
        var staffBudget = 0
        if let trip = residentStaff.first {
            guard let person = world.people.first(where: { $0.id == trip.adultID }),
                  !person.isDead, person.homeID == trip.homeID, person.journey == nil,
                  person.residentBusTrip == nil, person.position == trip.stallPoints?.last,
                  let home = world.houses.firstIndex(where: { $0.id == trip.homeID }),
                  world.houses[home].budget >= 0 else { return .failure(.invalidState) }
            staffHouseIndex = home
            staffBudget = world.houses[home].budget
        }
        var queenSpent = world.queenSpent
        var queenSpentToday = world.queenSpentToday
        for _ in 0..<count {
            let payment = Balance.fairFoodStaffPayment
            let fromFair = min(fair.wallet, payment)
            let fromQueen = payment - fromFair
            let currentWages = staffHouseIndex == nil ? stalls.stalls[stallIndex].staffWages : staffBudget
            let (wages, wagesOverflow) = currentWages.addingReportingOverflow(payment)
            let (spent, spentOverflow) = queenSpent.addingReportingOverflow(fromQueen)
            let (today, todayOverflow) = queenSpentToday.addingReportingOverflow(fromQueen)
            guard !wagesOverflow, !spentOverflow, !todayOverflow else { return .failure(.overflow) }
            switch fair.recordFoodPortion(
                stallID: stalls.stalls[stallIndex].id, day: world.day, minute: world.minute
            ) {
            case .success: break
            case .failure(.countOverflow): return .failure(.overflow)
            case .failure: return .failure(.invalidState)
            }
            fair.wallet -= fromFair
            if staffHouseIndex == nil { stalls.stalls[stallIndex].staffWages = wages }
            else { staffBudget = wages }
            queenSpent = spent
            queenSpentToday = today
        }
        fair.foodStalls = stalls
        if let staffHouseIndex { world.houses[staffHouseIndex].budget = staffBudget }
        world.fairState = fair
        world.queenSpent = queenSpent
        world.queenSpentToday = queenSpentToday
        return .success(())
    }
}

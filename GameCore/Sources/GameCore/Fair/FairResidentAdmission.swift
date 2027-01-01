import Foundation

enum FairResidentActionError: Error, Equatable {
    case gameOver, simulationFailed, fairClosed, siteUnavailable
    case invalidGroup, residentUnavailable, admissionRequired, invalidRecipient
    case insufficientFunds, invalidState, overflow
}

extension GameEngine {
    func fairHouseIndex(for homeID: ID, spending charge: Int)
        -> Result<Int, FairResidentActionError> {
        guard charge >= 0, let index = world.houses.firstIndex(where: { $0.id == homeID }),
              world.houses[index].budget >= 0, world.houses[index].food >= 0 else {
            return .failure(.invalidState)
        }
        let house = world.houses[index]
        guard house.budget >= charge else { return .failure(.insufficientFunds) }
        if charge == 0 { return .success(index) }
        // D-870/D-881: use the existing D-422 food-money reserve, not
        // the D-789 food-stock target used for mood and studying.
        let fraction = min(1, max(0, housingPriority(for: house)))
        if fraction == 1 { return .success(index) }
        let need = world.householdDailyFoodNeed(houseID: homeID)
        guard need >= 0 else { return .failure(.invalidState) }
        let missingFood = max(0, need - house.food)
        let price = max(1, world.lastFoodPrice ?? Balance.basicMarketPrice)
        let (foodCost, overflow) = missingFood.multipliedReportingOverflow(by: price)
        guard !overflow else { return .failure(.overflow) }
        let scaledReserve = ceil(Double(foodCost) * (1 - fraction))
        guard let reserve = Int(exactly: scaledReserve) else { return .failure(.overflow) }
        guard house.budget - charge >= reserve else {
            return .failure(.insufficientFunds)
        }
        return .success(index)
    }

    /// Records arrival only after the group has physically reached the fair.
    /// This does not authorize or route a crossing of the multiplayer railway.
    func recordFairResidentArrival(adultID: ID, childIDs: [ID])
        -> Result<Void, FairResidentActionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.isFairOpen else {
            return .failure(.fairClosed)
        }
        guard case let .reserved(site) = fairSiteAvailability(), let cells = site.cells,
              var fair = world.fairState else { return .failure(.siteUnavailable) }
        let ids = [adultID] + childIDs
        guard adultID > 0, childIDs.allSatisfy({ $0 > 0 }),
              Set(ids).count == ids.count else { return .failure(.invalidGroup) }
        guard let adult = world.people.firstIndex(where: { $0.id == adultID }),
              !world.people[adult].isDead, world.people[adult].kind == .adult else {
            return .failure(.residentUnavailable)
        }
        var indices = [adult]
        for id in childIDs.sorted() {
            guard let index = world.people.firstIndex(where: { $0.id == id }),
                  !world.people[index].isDead, world.people[index].kind == .child else {
                return .failure(.residentUnavailable)
            }
            indices.append(index)
        }
        guard indices.allSatisfy({
            world.people[$0].journey == nil &&
                world.people[$0].residentBusTrip == nil &&
                world.people[$0].position.map(cells.contains) == true
        }) else { return .failure(.residentUnavailable) }
        guard world.day > 0, Balance.minutesPerDay > 0,
              (0..<Balance.minutesPerDay).contains(Balance.fairMoodEndMinute),
              fair.admissionPrice >= 0 else { return .failure(.invalidState) }
        let (bonusDay, dayOverflow) = world.day.addingReportingOverflow(1)
        let (nextDayStart, minuteOverflow) = world.day.multipliedReportingOverflow(by: Balance.minutesPerDay)
        let (moodUntil, endOverflow) = nextDayStart.addingReportingOverflow(Balance.fairMoodEndMinute)
        guard !dayOverflow, !minuteOverflow, !endOverflow else { return .failure(.overflow) }

        var charges: [ID: Int] = [:]
        for index in indices where world.people[index].fairVisit?.day != world.day {
            guard let homeID = world.people[index].homeID,
                  world.houses.contains(where: { $0.id == homeID }) else {
                return .failure(.invalidState)
            }
            let (total, overflow) = (charges[homeID] ?? 0)
                .addingReportingOverflow(fair.admissionPrice)
            guard !overflow else { return .failure(.overflow) }
            charges[homeID] = total
        }
        var totalCharge = 0
        for homeID in charges.keys.sorted() {
            guard let charge = charges[homeID] else { return .failure(.invalidState) }
            if case let .failure(error) = fairHouseIndex(for: homeID, spending: charge) {
                return .failure(error)
            }
            let (sum, overflow) = totalCharge.addingReportingOverflow(charge)
            guard !overflow else { return .failure(.overflow) }
            totalCharge = sum
        }
        let (wallet, walletOverflow) = fair.wallet.addingReportingOverflow(totalCharge)
        guard !walletOverflow else { return .failure(.overflow) }
        let newVisitors = indices.filter { world.people[$0].fairVisit?.day != world.day }.count
        guard fair.parkVisitorCounts.record(newVisitors) else { return .failure(.overflow) }

        for homeID in charges.keys.sorted() {
            let index = world.houses.firstIndex(where: { $0.id == homeID })!
            world.houses[index].budget -= charges[homeID]!
        }
        fair.wallet = wallet
        world.fairState = fair
        for index in indices {
            if world.people[index].fairVisit?.day != world.day {
                let old = world.people[index].moodBoostUntilMinute ?? moodUntil
                world.people[index].moodBoostUntilMinute = max(old, moodUntil)
            }
            world.people[index].fairVisit = .init(
                day: world.day, escortID: index == adult ? nil : adultID
            )
            if index != adult {
                var days = (world.people[index].fairLearningBonusDays ?? []).filter { $0 >= world.day }
                if !days.contains(bonusDay) { days.append(bonusDay); days.sort() }
                world.people[index].fairLearningBonusDays = days
            }
        }
        if !childIDs.isEmpty {
            var days = (world.people[adult].fairWorkBonusDays ?? []).filter { $0 >= world.day }
            if !days.contains(bonusDay) { days.append(bonusDay); days.sort() }
            world.people[adult].fairWorkBonusDays = days
        }
        return .success(())
    }

    /// Settles one purchase for an admitted adult or their admitted child.
    func purchaseFairResidentSouvenir(buyerID: ID, recipientID: ID, kind: FairSouvenirKind)
        -> Result<Void, FairResidentActionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.isFairOpen else {
            return .failure(.fairClosed)
        }
        guard case let .reserved(site) = fairSiteAvailability(), let cells = site.cells,
              var fair = world.fairState else { return .failure(.siteUnavailable) }
        guard let buyer = world.people.firstIndex(where: { $0.id == buyerID }),
              let recipient = world.people.firstIndex(where: { $0.id == recipientID }),
              !world.people[buyer].isDead, world.people[buyer].kind == .adult,
              !world.people[recipient].isDead else { return .failure(.residentUnavailable) }
        guard world.people[buyer].fairVisit?.day == world.day,
              world.people[recipient].fairVisit?.day == world.day else {
            return .failure(.admissionRequired)
        }
        guard buyerID == recipientID ||
                (world.people[recipient].kind == .child &&
                 world.people[recipient].fairVisit?.escortID == buyerID) else {
            return .failure(.invalidRecipient)
        }
        guard [buyer, recipient].allSatisfy({
            world.people[$0].journey == nil &&
                world.people[$0].residentBusTrip == nil &&
                world.people[$0].position.map(cells.contains) == true
        }) else { return .failure(.residentUnavailable) }
        guard world.day > 0, Balance.minutesPerDay > 0,
              (0..<Balance.minutesPerDay).contains(world.minute),
              (0..<Balance.minutesPerDay).contains(Balance.fairMoodEndMinute),
              let homeID = world.people[buyer].homeID else { return .failure(.invalidState) }
        let price = fair.souvenirPrices[kind]
        let house: Int
        switch fairHouseIndex(for: homeID, spending: price) {
        case .success(let index): house = index
        case .failure(let error): return .failure(error)
        }
        let (wallet, walletOverflow) = fair.wallet.addingReportingOverflow(price)
        let (tomorrow, dayOverflow) = world.day.addingReportingOverflow(1)
        let (secondDayStart, minuteOverflow) = tomorrow.multipliedReportingOverflow(by: Balance.minutesPerDay)
        let (moodUntil, endOverflow) = secondDayStart.addingReportingOverflow(Balance.fairMoodEndMinute)
        let (todayStart, todayOverflow) = (world.day - 1).multipliedReportingOverflow(by: Balance.minutesPerDay)
        let (purchasedAt, purchaseOverflow) = todayStart.addingReportingOverflow(world.minute)
        let (carryMinutes, carryOverflow) =
            Balance.fairSouvenirCarryDays.multipliedReportingOverflow(by: Balance.minutesPerDay)
        guard !walletOverflow, !dayOverflow, !minuteOverflow, !endOverflow,
              !todayOverflow, !purchaseOverflow, !carryOverflow else { return .failure(.overflow) }
        let savedSouvenirs = world.people[recipient].fairSouvenirs ?? []
        guard carryMinutes > 0, savedSouvenirs.allSatisfy({
            $0.purchasedAtMinute >= 0 && $0.purchasedAtMinute <= purchasedAt
        }) else { return .failure(.invalidState) }
        let activeSouvenirs = savedSouvenirs.filter { purchasedAt - $0.purchasedAtMinute < carryMinutes }
        guard let edition = world.fairEditionStartDay,
              fair.souvenirSales.edition.map({ $0.startDay == edition }) ?? true else {
            return .failure(.invalidState)
        }
        guard fair.souvenirSales.record(kind) else { return .failure(.overflow) }
        world.houses[house].budget -= price
        fair.wallet = wallet
        world.fairState = fair
        world.people[recipient].fairSouvenirs = activeSouvenirs +
            [.init(kind: kind, purchasedAtMinute: purchasedAt)]
        let old = world.people[buyer].moodBoostUntilMinute ?? moodUntil
        world.people[buyer].moodBoostUntilMinute = max(old, moodUntil)
        return .success(())
    }
}

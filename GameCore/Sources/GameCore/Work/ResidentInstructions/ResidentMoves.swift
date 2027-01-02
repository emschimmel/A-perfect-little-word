import Foundation

extension GameEngine {
    // D-854: new households get 4 days food for first occupants (D-429 principle).
    func grantFirstOccupancyFoodIfNeeded(houseID: ID) {
        guard let h = world.houses.firstIndex(where: { $0.id == houseID }) else { return }
        guard world.houses[h].occupiedSince == nil else { return }
        // Only truly new/empty houses (never occupied, no starter stock/budget).
        guard world.houses[h].food == 0, world.houses[h].budget == 0 else {
            world.houses[h].occupiedSince = (world.day - 1) * Balance.minutesPerDay + world.minute
            return
        }
        let residents = world.people.filter { !$0.isDead && $0.homeID == houseID }
        guard !residents.isEmpty else { return }
        let need = residents.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) }
        let amount = need * 4
        guard amount > 0 else { return }
        if !addFood(FoodInventory(amounts: [FoodAmount(kind: .bread, quantity: amount)]), toHouse: h) {
            let (total, overflow) = world.houses[h].food.addingReportingOverflow(amount)
            if !overflow { world.houses[h].food = total }
        }
        world.houses[h].occupiedSince = (world.day - 1) * Balance.minutesPerDay + world.minute
    }

    /// D-418/D-389: parents transfer children at midnight into occupied homes.
    func resolveFamilyMoves() {
        var moved = Set<ID>()
        for sourceID in world.houses.map(\.id).sorted() {
            guard let source = world.houses.first(where: { $0.id == sourceID }),
                  world.riskEffect(for: source) > 0 else { continue }
            let residents = world.people.filter { !$0.isDead && $0.homeID == sourceID }
            guard freeSlots(homeID: sourceID) <= 0,
                  residents.contains(where: { $0.kind == .adult && $0.sex == .female }),
                  let child = residents.filter({ $0.kind == .child && !moved.contains($0.id) }).min(by: { $0.id < $1.id }) else { continue }
            // D-37: unlike a queen transfer, a family transfer cannot abandon a child.
            let destinations = world.houses.sorted { $0.id < $1.id }.filter { house in
                guard house.id != sourceID, house.id != child.familyTransferFromHomeID else { return false }
                let people = world.people.filter { !$0.isDead && $0.homeID == house.id }
                return freeSlots(homeID: house.id) > 0 &&
                    people.contains { $0.kind == .adult }
            }
            let enforcesLimit = world.strictness == .moreStrict || world.strictness == .strict
            let limitingDestination = destinations.first.map { house in
                world.people.filter { !$0.isDead && $0.homeID == house.id && $0.kind == .child }.count >= Balance.strictChildLimit
            } ?? false
            let decision = enforcesLimit && limitingDestination ? queenDecisionStrictness() : world.strictness
            let destination = destinations.first { house in
                !(decision == .moreStrict || decision == .strict) ||
                    world.people.filter { !$0.isDead && $0.homeID == house.id && $0.kind == .child }.count < Balance.strictChildLimit
            }
            guard let destination, let index = world.people.firstIndex(where: { $0.id == child.id }) else { continue }
            if queenProtectsFamilyTransfer(child),
               queenProtectsFamilyTransfer(child, strictness: queenDecisionStrictness()) {
                emit(.queenIntervention, severity: .normal, person: child, details: [EventFact(key: "action", text: "protectFamilyTransfer", number: nil, entityID: sourceID)])
                continue
            }
            moved.insert(child.id)
            world.people[index].homeID = destination.id
            grantFirstOccupancyFoodIfNeeded(houseID: destination.id)
            world.people[index].adultAbsentSince = nil
            world.people[index].queenTransferred = false
            world.people[index].familyTransferFromHomeID = sourceID
            emit(.move, severity: .normal, person: world.people[index], details: [
                EventFact(key: "from", text: source.name, number: nil, entityID: source.id),
                EventFact(key: "to", text: destination.name, number: nil, entityID: destination.id)])
        }
    }

    /// Resolve adult moves at midnight before adoption and child deadlines (D-385/D-389).
    func resolveAdultMoves() {
        var invitedDestinations: [ID: ID] = [:]
        var inviters: [ID: ID] = [:]
        for woman in world.people.sorted(by: { $0.id < $1.id }) {
            guard woman.childWishSinceMinute != nil, woman.wantsOwnHome != true,
                  woman.independenceMood == nil, let plan = woman.childWishPlan,
                  plan.personalInterestLeads, !plan.context.hasPartner,
                  plan.context.freeSlots > 0, woman.homeID == plan.context.homeID,
                  let man = childWishPartners(for: woman).first(where: {
                      invitedDestinations[$0.id] == nil
                  }) else { continue }
            invitedDestinations[man.id] = plan.context.homeID
            inviters[man.id] = woman.id
        }
        // Adults are processed by ID (D-397); a child-only house at risk comes first
        // (D-37), then a partner (D-427 Q11), then the lowest house ID.
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, world.people[i].kind == .adult,
                  let sourceID = world.people[i].homeID,
                  let source = world.houses.firstIndex(where: { $0.id == sourceID }) else { continue }
            let remaining = world.people.filter { !$0.isDead && $0.homeID == sourceID && $0.id != world.people[i].id }
            guard !remaining.contains(where: { $0.kind == .child }) || remaining.contains(where: { $0.kind == .adult }) else { continue }
            let personID = world.people[i].id
            let invitedHome: ID?
            if let destination = invitedDestinations[personID], let inviterID = inviters[personID],
               let inviter = world.people.first(where: {
                   $0.id == inviterID && !$0.isDead && $0.homeID == destination &&
                       $0.childWishSinceMinute != nil && $0.wantsOwnHome != true &&
                       $0.independenceMood == nil && $0.childWishPlan?.personalInterestLeads == true
               }), childWishPartners(for: inviter).contains(where: { $0.id == personID }) {
                invitedHome = destination
            } else {
                invitedHome = nil
            }
            let destinations = world.houses.indices.filter { h in
                guard world.houses[h].id != sourceID else { return false }
                guard adultMayMove(world.people[i], to: world.houses[h].id) else { return false }
                let residents = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }
                let rescue = residents.contains { $0.kind == .child && $0.queenTransferred == true } &&
                    !residents.contains { $0.kind == .adult }
                if !rescue && world.people.contains(where: {
                    !$0.isDead && $0.id != world.people[i].id &&
                        ($0.independenceMood?.plannedHouseID == world.houses[h].id ||
                         $0.queenResidentPlannedHouseID == world.houses[h].id)
                }) { return false }
                if (world.people[i].wantsOwnHome == true ||
                    world.people[i].independenceMood != nil) &&
                    !rescue && (world.houseContainsKnownParent(world.houses[h].id) ||
                                world.houseContainsKnownCouple(world.houses[h].id)) { return false }
                let personal = world.people[i].independenceMood?.plan.map {
                    $0.isPersonalInterestLeading && $0.destinationIDs.contains(world.houses[h].id)
                } == true || world.people[i].independenceMood?.plannedHouseID == world.houses[h].id
                if !rescue && invitedHome != world.houses[h].id && !personal && !residents.isEmpty &&
                    world.riskEffect(for: world.houses[source]) == 0 { return false }
                return freeSlots(homeID: world.houses[h].id) >= (world.people[i].pregnancyDueDay == nil ? 1 : 2)
            }.sorted { a, b in
                func atRisk(_ h: Int) -> Bool {
                    let residents = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }
                    return residents.contains { $0.kind == .child && $0.queenTransferred == true } && !residents.contains { $0.kind == .adult }
                }
                let aRisk = atRisk(a), bRisk = atRisk(b)
                if aRisk != bRisk { return aRisk }
                if let target = world.people[i].independenceMood?.plannedHouseID ??
                    world.people[i].queenResidentPlannedHouseID {
                    if world.houses[a].id == target { return true }
                    if world.houses[b].id == target { return false }
                }
                if let plan = world.people[i].independenceMood?.plan, plan.isPersonalInterestLeading {
                    let aPersonal = plan.destinationIDs.contains(world.houses[a].id)
                    let bPersonal = plan.destinationIDs.contains(world.houses[b].id)
                    if aPersonal != bPersonal { return aPersonal }
                }
                if let invited = invitedHome {
                    if world.houses[a].id == invited { return true }
                    if world.houses[b].id == invited { return false }
                }
                // D-427 Q11: prefer a partner, then the lowest-ID destination.
                if world.riskEffect(for: world.houses[source]) > 0 {
                    func hasPartner(_ h: Int) -> Bool {
                        let residents = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id && $0.kind == .adult }
                        return residents.contains { $0.sex != world.people[i].sex } &&
                            !residents.contains { $0.sex == world.people[i].sex }
                    }
                    let aPartner = hasPartner(a), bPartner = hasPartner(b)
                    if aPartner != bPartner { return aPartner }
                }
                return world.houses[a].id < world.houses[b].id
            }
            guard let destination = destinations.first else { continue }
            let destResidents = world.people.filter { !$0.isDead && $0.homeID == world.houses[destination].id }
            let rescue = destResidents.contains { $0.kind == .child && $0.queenTransferred == true } && !destResidents.contains { $0.kind == .adult }
            let capacity = Balance.houseCapacity(level: world.houses[source].level)
            let overCapacity = world.occupiedHouseSlots(sourceID) > capacity
            let invited = invitedHome == world.houses[destination].id
            // D-416: new adults look for a home; D-37 and D-397 still apply.
            // TODO(design): D-407 leaves other family expansion choices open.
            guard rescue || overCapacity || invited || world.people[i].wantsOwnHome == true else { continue }
            if world.people[i].wantsOwnHome == true &&
                world.people[i].independenceMood?.firstMoveCompleted != true {
                // D-781: the first move waits until the moving food is available.
                let available = world.houses[source].food - Balance.newAdultMoveMinimumRemainingFood
                guard available >= Balance.newAdultMovingFood else { continue }
                let previousWorld = world
                guard let food = consumeExactFood(Balance.newAdultMovingFood, fromHouse: source),
                      addFood(food, toHouse: destination) else {
                    world = previousWorld
                    world.simulationError = "Cannot transfer moving food for resident \(world.people[i].id)."
                    return
                }
                world.people[i].independenceMood?.firstMoveCompleted = true
            }
            world.people[i].homeID = world.houses[destination].id
            world.people[i].queenResidentPlannedHouseID = nil
            if world.people[i].queenIndependenceMoodPending == true {
                world.people[i].queenIndependenceMoodPending = nil
                world.registerQueenMoodBoost(durationMinutes: 360)
            }
            if invited, let inviterID = inviters[world.people[i].id],
               let inviter = world.people.firstIndex(where: {
                   $0.id == inviterID && !$0.isDead && $0.homeID == world.houses[destination].id
               }) {
                let moverID = world.people[i].id
                var moverPartners = Set(world.people[i].knownPartnerIDs ?? [])
                var inviterPartners = Set(world.people[inviter].knownPartnerIDs ?? [])
                moverPartners.insert(inviterID)
                inviterPartners.insert(moverID)
                world.people[i].knownPartnerIDs = moverPartners.sorted()
                world.people[inviter].knownPartnerIDs = inviterPartners.sorted()
            }
            grantFirstOccupancyFoodIfNeeded(houseID: world.houses[destination].id)
            if world.people[i].independenceMood == nil { world.people[i].wantsOwnHome = false }
            emit(.move, severity: .normal, person: world.people[i], details: [EventFact(key: "from", text: world.houses[source].name, number: nil, entityID: sourceID), EventFact(key: "to", text: world.houses[destination].name, number: nil, entityID: world.houses[destination].id)])
        }
        world.refreshIndependenceMoods()
    }

    func adultMayMove(_ person: World.Person, to destinationID: ID) -> Bool {
        guard person.kind == .adult, let link = person.immigrantSibling,
              destinationID != link.familyHomeID,
              let sibling = world.people.first(where: { $0.id == link.siblingID }),
              !sibling.isDead, sibling.kind == .adult else { return true }
        return sibling.homeID != destinationID
    }
}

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
        // Adults are processed by ID (D-397); a child-only house at risk comes first
        // (D-37), then a partner (D-427 Q11), then the lowest house ID.
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, world.people[i].kind == .adult,
                  let sourceID = world.people[i].homeID,
                  let source = world.houses.firstIndex(where: { $0.id == sourceID }) else { continue }
            let remaining = world.people.filter { !$0.isDead && $0.homeID == sourceID && $0.id != world.people[i].id }
            guard !remaining.contains(where: { $0.kind == .child }) || remaining.contains(where: { $0.kind == .adult }) else { continue }
            let destinations = world.houses.indices.filter { h in
                guard world.houses[h].id != sourceID else { return false }
                guard adultMayMove(world.people[i], to: world.houses[h].id) else { return false }
                return freeSlots(homeID: world.houses[h].id) >= (world.people[i].pregnancyDueDay == nil ? 1 : 2)
            }.sorted { a, b in
                func atRisk(_ h: Int) -> Bool {
                    let residents = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }
                    return residents.contains { $0.kind == .child && $0.queenTransferred == true } && !residents.contains { $0.kind == .adult }
                }
                let aRisk = atRisk(a), bRisk = atRisk(b)
                if aRisk != bRisk { return aRisk }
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
            // D-416: new adults look for a home; D-37 and D-397 still apply.
            // TODO(design): D-407 leaves other family expansion choices open.
            guard rescue || overCapacity || world.people[i].wantsOwnHome == true else { continue }
            // D-418: a newly adult resident may use any available occupied
            // home at positive risk; D-37 and capacity still apply.
            if !rescue && !destResidents.isEmpty && world.riskEffect(for: world.houses[source]) == 0 { continue }
            if world.people[i].wantsOwnHome == true {
                // D-781: first move-out takes exactly 5 food only when source keeps >15.
                guard world.houses[source].food > Balance.newAdultMoveMinimumRemainingFood else { continue }
                let previousWorld = world
                guard let food = consumeExactFood(Balance.newAdultMovingFood, fromHouse: source),
                      addFood(food, toHouse: destination) else {
                    world = previousWorld
                    world.simulationError = "Cannot transfer moving food for resident \(world.people[i].id)."
                    return
                }
            }
            world.people[i].homeID = world.houses[destination].id
            grantFirstOccupancyFoodIfNeeded(houseID: world.houses[destination].id)
            world.people[i].wantsOwnHome = false
            emit(.move, severity: .normal, person: world.people[i], details: [EventFact(key: "from", text: world.houses[source].name, number: nil, entityID: sourceID), EventFact(key: "to", text: world.houses[destination].name, number: nil, entityID: world.houses[destination].id)])
        }
    }

    func adultMayMove(_ person: World.Person, to destinationID: ID) -> Bool {
        guard person.kind == .adult, let link = person.immigrantSibling,
              destinationID != link.familyHomeID,
              let sibling = world.people.first(where: { $0.id == link.siblingID }),
              !sibling.isDead, sibling.kind == .adult else { return true }
        return sibling.homeID != destinationID
    }
}

import Foundation

extension GameEngine {
    /// D-418/D-389: parents transfer children at midnight into occupied homes.
    func resolveFamilyMoves() {
        var moved = Set<ID>()
        for sourceID in world.houses.map(\.id).sorted() {
            guard let source = world.houses.first(where: { $0.id == sourceID }),
                  world.riskEffect(for: source) > 0 else { continue }
            let residents = world.people.filter { !$0.isDead && $0.homeID == sourceID }
            guard residents.count >= Balance.houseCapacity(level: source.level),
                  residents.contains(where: { $0.kind == .adult && $0.sex == .female }),
                  let child = residents.filter({ $0.kind == .child && !moved.contains($0.id) }).min(by: { $0.id < $1.id }) else { continue }
            // D-37: unlike a queen transfer, a family transfer cannot abandon a child.
            let destination = world.houses.sorted { $0.id < $1.id }.first { house in
                guard house.id != sourceID, house.id != child.familyTransferFromHomeID else { return false }
                let people = world.people.filter { !$0.isDead && $0.homeID == house.id }
                return people.count < Balance.houseCapacity(level: house.level) &&
                    people.contains { $0.kind == .adult } &&
                    (!(world.strictness == .moreStrict || world.strictness == .strict) ||
                     people.filter { $0.kind == .child }.count < Balance.strictChildLimit)
            }
            guard let destination, let index = world.people.firstIndex(where: { $0.id == child.id }) else { continue }
            if queenProtectsFamilyTransfer(child) {
                emit(.queenIntervention, severity: .normal, person: child, details: [EventFact(key: "action", text: "protectFamilyTransfer", number: nil, entityID: sourceID)])
                continue
            }
            moved.insert(child.id)
            world.people[index].homeID = destination.id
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
        // TODO(design): choose the lowest-ID eligible adult and destination;
        // prioritize a child-only house, then a newly adult resident seeking a home.
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, world.people[i].kind == .adult,
                  let sourceID = world.people[i].homeID,
                  let source = world.houses.firstIndex(where: { $0.id == sourceID }) else { continue }
            let remaining = world.people.filter { !$0.isDead && $0.homeID == sourceID && $0.id != world.people[i].id }
            guard !remaining.contains(where: { $0.kind == .child }) || remaining.contains(where: { $0.kind == .adult }) else { continue }
            let destinations = world.houses.indices.filter { h in
                guard world.houses[h].id != sourceID else { return false }
                return world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.count < Balance.houseCapacity(level: world.houses[h].level)
            }.sorted { a, b in
                func atRisk(_ h: Int) -> Bool {
                    let residents = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }
                    return residents.contains { $0.kind == .child && $0.queenTransferred == true } && !residents.contains { $0.kind == .adult }
                }
                let aRisk = atRisk(a), bRisk = atRisk(b)
                if aRisk != bRisk { return aRisk }
                // D-81: a newly adult mover may prefer an opposite-gender
                // partner. TODO(design): this preference's strength is open.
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
            let overCapacity = remaining.count + 1 > capacity
            // D-416: new adults look for a home; D-37 and D-397 still apply.
            // TODO(design): D-407 leaves other family expansion choices open.
            guard rescue || overCapacity || world.people[i].wantsOwnHome == true else { continue }
            // D-418: a newly adult resident may use any available occupied
            // home at positive risk; D-37 and capacity still apply.
            if !rescue && !destResidents.isEmpty && world.riskEffect(for: world.houses[source]) == 0 { continue }
            let reserve = remaining.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) }
            let available = world.houses[source].food - reserve
            guard available >= 0 else { continue }
            let food = min(available, Balance.movingFoodDays * Balance.adultFoodPerDay)
            let shortfall = Balance.movingFoodDays * Balance.adultFoodPerDay - food
            // TODO(design): voluntary movers tolerate less actual food at higher
            // risk; cash still covers the D-119/D-127 allowance shortfall.
            let risk = world.riskEffect(for: world.houses[source])
            let minimumFood = Int(ceil(Double(Balance.movingFoodDays * Balance.adultFoodPerDay) *
                max(0, 1 - risk * Balance.riskMoveFoodTolerancePerLevel)))
            if !rescue && !overCapacity && food < minimumFood { continue }
            guard shortfall == 0 || world.lastFoodPrice != nil else { continue }
            // TODO(design): the moving-adult purchase versus transferable cash
            // wording differs between D-389(e) and D-127/D-131. Preserve the
            // allowance using the latest known market price; no debt is modelled.
            let cost = shortfall * (world.lastFoodPrice ?? 0)
            guard world.houses[source].budget >= cost else { continue }
            world.houses[source].food -= food; world.houses[source].budget -= cost
            world.houses[destination].food += food; world.houses[destination].budget += cost
            world.people[i].homeID = world.houses[destination].id
            world.people[i].wantsOwnHome = false
            emit(.move, severity: .normal, person: world.people[i], details: [EventFact(key: "from", text: world.houses[source].name, number: nil, entityID: sourceID), EventFact(key: "to", text: world.houses[destination].name, number: nil, entityID: world.houses[destination].id)])
        }
    }
}

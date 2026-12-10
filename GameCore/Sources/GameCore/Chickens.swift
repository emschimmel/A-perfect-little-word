import Foundation

extension World {
    struct Chicken: Codable, Sendable {
        enum Kind: String, Codable, Sendable { case rooster, hen, chick }
        var id: ID
        var name: String
        var kind: Kind
        var motherID: ID? = nil
    }
    struct Egg: Codable, Sendable {
        var id: ID
        var motherID: ID
        var broodyHenID: ID? = nil
        var hatchDay: Int? = nil
    }
    struct ChickenGroup: Codable, Sendable {
        var animalIDs: [ID]
        var position: GridPoint
        var movedFrom: GridPoint? = nil   // D-428: derived walking display of the latest one-cell move
        var movedAtMinute: Int? = nil
    }
    struct Coop: Codable, Sendable {
        var buildingID: ID
        var animals: [Chicken]
        var eggs: [Egg] = []
        var laySchedule: [ChickenSchedule] = []
        var collections: [ChickenSchedule] = []
        var foragingGroups: [ChickenGroup]? = nil
        var nextForagingMoveMinute: Int? = nil
    }
    struct ChickenSchedule: Codable, Sendable {
        var id: ID
        var minute: Int
    }
}

extension GameEngine {
    func coopFacts(_ c: Int, action: String, eggID: ID, animalID: ID? = nil, animalName: String? = nil) -> [EventFact] {
        var facts = [EventFact(key: "action", text: action, number: nil, entityID: nil),
                     EventFact(key: "egg", text: nil, number: nil, entityID: eggID)]
        if let building = world.buildings.first(where: { $0.id == world.coops[c].buildingID }) { facts += buildingFacts(building) }
        if let animalID { facts.append(EventFact(key: "animal", text: animalName, number: nil, entityID: animalID)) }
        return facts
    }

    func startCoopDay() {
        world.coopScheduledDay = world.day
        for c in world.coops.indices {
            let hatched = world.coops[c].eggs.filter { ($0.hatchDay ?? Int.max) <= world.day }.sorted { $0.id < $1.id }
            for egg in hatched {
                guard world.coops[c].animals.count < Balance.coopAnimalCapacity,
                      let henID = egg.broodyHenID else { continue }
                guard let name = generateChildName(animalStream: egg.id) else { world.simulationError = "No unique generated name available"; return }
                let chickID = world.nextID
                world.coops[c].animals.append(.init(id: chickID, name: name, kind: .chick, motherID: henID))
                world.nextID += 1
                world.coops[c].eggs.removeAll { $0.id == egg.id }
                emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "hatched", eggID: egg.id, animalID: chickID, animalName: name))
            }
            world.coops[c].laySchedule = []
            let hens = world.coops[c].animals.filter { $0.kind == .hen }.sorted { $0.id < $1.id }
            for hen in hens {
                var stream = animalRNG(hen.id, 7)
                if stream.nextUnit() < Balance.eggLayChance {
                    let minute = Int.random(in: 0..<Balance.minutesPerDay, using: &stream)
                    world.coops[c].laySchedule.append(.init(id: hen.id, minute: minute))
                }
                let incubating = world.coops[c].eggs.filter { $0.broodyHenID != nil }.count
                let candidates = world.coops[c].eggs.filter { $0.broodyHenID == nil && $0.motherID != hen.id }.sorted { $0.id < $1.id }
                if !world.coops[c].eggs.contains(where: { $0.broodyHenID == hen.id }),
                   world.coops[c].animals.count + incubating < Balance.coopAnimalCapacity,
                   !candidates.isEmpty, stream.nextUnit() < Balance.broodyChance {
                    let egg = candidates[Int.random(in: candidates.indices, using: &stream)]
                    if let i = world.coops[c].eggs.firstIndex(where: { $0.id == egg.id }) {
                        world.coops[c].eggs[i].broodyHenID = hen.id
                        world.coops[c].eggs[i].hatchDay = world.day + Balance.broodDays
                        emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "incubated", eggID: egg.id, animalID: hen.id, animalName: hen.name))
                    }
                }
            }
            let adults = world.people.filter { !$0.isDead && $0.kind == .adult && $0.homeID != nil }.map(\.id).sorted()
            var stream = animalRNG(world.coops[c].buildingID, 8)
            world.coops[c].collections = adults.compactMap { id in
                guard stream.nextUnit() < 0.5 else { return nil }
                return .init(id: id, minute: Int.random(in: Balance.workStartMinute..<Balance.dinnerMinute, using: &stream))
            }
            layScheduledEggs(c)
        }
    }

    /// D-59/D-395: only full coops forage; chicks stay at their mother's location.
    func beginChickenForaging() {
        guard !world.houses.isEmpty else { return }
        let houses = world.houses.sorted { $0.id < $1.id }
        for c in world.coops.indices {
            let animals = world.coops[c].animals.sorted { $0.id < $1.id }
            guard animals.count == Balance.coopAnimalCapacity else {
                world.coops[c].foragingGroups = []; world.coops[c].nextForagingMoveMinute = nil; continue
            }
            var groups: [World.ChickenGroup] = []
            var assigned = Set<ID>()
            for bird in animals where bird.kind != .chick {
                var stream = animalRNG(bird.id, 9)
                let house = houses[Int.random(in: houses.indices, using: &stream)]
                let radius = Balance.chickenForageRadius
                let candidates = (-radius...radius).flatMap { x in (-radius...radius).map { y in GridPoint(x: house.position.x + x, y: house.position.y + y) } }.filter { !blockedCells.contains($0) }
                let point = candidates.isEmpty ? house.position : candidates[Int.random(in: candidates.indices, using: &stream)]
                let chicks = animals.filter { $0.kind == .chick && $0.motherID == bird.id }
                let family = [bird.id] + chicks.map(\.id)
                assigned.formUnion(family)
                if family.count <= Balance.chickenGroupMaximum,
                   let open = groups.firstIndex(where: { $0.animalIDs.count + family.count <= Balance.chickenGroupMaximum }) {
                    groups[open].animalIDs.append(contentsOf: family)
                } else {
                    groups.append(.init(animalIDs: family, position: point))
                }
            }
            for bird in animals where !assigned.contains(bird.id) {
                // D-427 (Q25): an orphan chick stays with the nearest hen (distance from the coop; lowest group first on ties).
                let coopPosition = world.buildings.first { $0.id == world.coops[c].buildingID }?.position ?? houses[0].position
                let henGroups = groups.indices.filter { g in
                    groups[g].animalIDs.contains { id in animals.contains { $0.id == id && $0.kind == .hen } }
                }
                func distance(_ p: GridPoint) -> Int { max(abs(p.x - coopPosition.x), abs(p.y - coopPosition.y)) }
                let nearest = henGroups.min { a, b in
                    let da = distance(groups[a].position), db = distance(groups[b].position)
                    return da != db ? da < db : a < b
                }
                if bird.kind == .chick, let nearest, groups[nearest].animalIDs.count < Balance.chickenGroupMaximum {
                    groups[nearest].animalIDs.append(bird.id)
                } else {
                    // TODO(design): D-427 Q25 does not resolve how an orphan follows a
                    // full hen group, or what happens when no hen is available.
                    groups.append(.init(animalIDs: [bird.id], position: nearest.map { groups[$0].position } ?? coopPosition))
                }
            }
            world.coops[c].foragingGroups = groups
            scheduleChickenMove(c)
        }
    }

    func scheduleChickenMove(_ c: Int) {
        // D-427 Q23: uniformly distributed seeded delay from 1 to 120 minutes.
        var stream = animalRNG(world.coops[c].buildingID, 10)
        world.coops[c].nextForagingMoveMinute = world.minute + Int.random(in: 1...Balance.chickenMoveMaxInterval, using: &stream)
    }

    /// D-409: only the selected bird's group follows; other groups retain their positions.
    @discardableResult
    func moveChickenGroup(coopIndex: Int, memberID: ID, to position: GridPoint) -> Bool {
        guard var groups = world.coops[coopIndex].foragingGroups,
              let index = groups.firstIndex(where: { $0.animalIDs.contains(memberID) }),
              !blockedCells.contains(position), world.houses.contains(where: {
                  abs($0.position.x - position.x) <= Balance.chickenForageRadius && abs($0.position.y - position.y) <= Balance.chickenForageRadius
              }) else { return false }
        let animals = world.coops[coopIndex].animals
        for chick in animals where chick.kind == .chick {
            guard let mother = chick.motherID,
                  let chickGroup = groups.firstIndex(where: { $0.animalIDs.contains(chick.id) }),
                  let motherGroup = groups.firstIndex(where: { $0.animalIDs.contains(mother) }),
                  chickGroup != motherGroup else { continue }
            let a = chickGroup == index ? position : groups[chickGroup].position
            let b = motherGroup == index ? position : groups[motherGroup].position
            if max(abs(a.x - b.x), abs(a.y - b.y)) > Balance.chickenFamilyProximity { return false }
        }
        groups[index].movedFrom = groups[index].position
        groups[index].movedAtMinute = world.minute
        groups[index].position = position
        world.coops[coopIndex].foragingGroups = groups
        return true
    }

    func moveForagingGroup(_ c: Int) {
        guard let groups = world.coops[c].foragingGroups, !groups.isEmpty else { return }
        var stream = animalRNG(world.coops[c].buildingID, 12)
        let group = groups[Int.random(in: groups.indices, using: &stream)]
        guard let member = group.animalIDs.first else { return }
        var offsets = [GridPoint(x: -1, y: 0), GridPoint(x: 0, y: -1), GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 0)]
        offsets.shuffle(using: &stream)
        for offset in offsets {
            if moveChickenGroup(coopIndex: c, memberID: member, to: GridPoint(x: group.position.x + offset.x, y: group.position.y + offset.y)) { break }
        }
    }

    private func layScheduledEggs(_ c: Int) {
        let minute = world.minute
        let laying = world.coops[c].laySchedule.filter { $0.minute == minute }.sorted { $0.id < $1.id }
        world.coops[c].laySchedule.removeAll { $0.minute == minute }
        for entry in laying {
            let eggID = world.nextID
            world.coops[c].eggs.append(.init(id: eggID, motherID: entry.id))
            world.nextID += 1
            let hen = world.coops[c].animals.first { $0.id == entry.id }
            emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "laid", eggID: eggID, animalID: entry.id, animalName: hen?.name))
        }
    }

    func advanceCoops() {
        if world.minute == Balance.sunriseMinute { beginChickenForaging() }
        if world.minute > Balance.sunriseMinute && world.minute < Balance.sunsetMinute {
            for c in world.coops.indices where !(world.coops[c].foragingGroups ?? []).isEmpty {
                if world.coops[c].nextForagingMoveMinute == nil { scheduleChickenMove(c) }
                if let next = world.coops[c].nextForagingMoveMinute, world.minute >= next {
                    moveForagingGroup(c)
                    scheduleChickenMove(c)
                }
            }
        }
        if world.minute == Balance.sunsetMinute {
            for c in world.coops.indices { world.coops[c].foragingGroups = []; world.coops[c].nextForagingMoveMinute = nil }
        }
        for c in world.coops.indices {
            layScheduledEggs(c)
            let due = world.coops[c].collections.filter { $0.minute <= world.minute }
                .sorted { $0.minute == $1.minute ? $0.id < $1.id : $0.minute < $1.minute }
            for visit in due {
                guard let i = world.people.firstIndex(where: { $0.id == visit.id && !$0.isDead && $0.kind == .adult }),
                      let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                      let coop = world.buildings.first(where: { $0.id == world.coops[c].buildingID }),
                      let outward = route(home.position, coop.position), let back = route(coop.position, home.position),
                      world.minute + Int(ceil(outward.minutes)) + Int(ceil(back.minutes)) <= Balance.dinnerMinute else {
                    world.coops[c].collections.removeAll { $0.id == visit.id }
                    continue
                }
                guard world.people[i].position == nil, world.people[i].journey == nil,
                      world.people[i].job == nil || world.people[i].job?.finished == true else { continue }
                world.coops[c].collections.removeAll { $0.id == visit.id }
                world.people[i].position = home.position
                if world.people[i].job == nil {
                    var job = World.Job(kind: .errand, buildingID: nil, skill: 0)
                    job.finished = true
                    world.people[i].job = job
                }
                send(i, to: coop.position, purpose: .eggs, target: coop.id)
            }
        }
    }

    func collectEggs(_ i: Int, coopID: ID) {
        guard let c = world.coops.firstIndex(where: { $0.buildingID == coopID }),
              let home = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return }
        let eggs = world.coops[c].eggs.filter { $0.broodyHenID == nil }.sorted { $0.id < $1.id }.prefix(Balance.eggsPerCollection)
        let ids = Set(eggs.map(\.id))
        world.houses[home].food += ids.count * Balance.eggFood
        world.coops[c].eggs.removeAll { ids.contains($0.id) }
        for egg in eggs {
            emit(.coopLifecycle, severity: .low, person: world.people[i], details: coopFacts(c, action: "collected", eggID: egg.id))
        }
        send(i, to: world.houses[home].position, purpose: .home)
    }
}

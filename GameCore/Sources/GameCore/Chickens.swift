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
    }
    struct Coop: Codable, Sendable {
        var buildingID: ID
        var animals: [Chicken]
        var eggs: [Egg] = []
        var laySchedule: [ChickenSchedule] = []
        var collection: ChickenSchedule? = nil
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
                guard let name = generateChildName() else { world.simulationError = "No unique generated name available"; return }
                let chickID = world.nextID
                world.coops[c].animals.append(.init(id: chickID, name: name, kind: .chick, motherID: henID))
                world.nextID += 1
                world.coops[c].eggs.removeAll { $0.id == egg.id }
                emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "hatched", eggID: egg.id, animalID: chickID, animalName: name))
            }
            world.coops[c].laySchedule = []
            // TODO(design): choose one uniformly random daytime lay/collection
            // time; D-395 does not specify a distribution or collector frequency.
            let hens = world.coops[c].animals.filter { $0.kind == .hen }.sorted { $0.id < $1.id }
            for hen in hens {
                if world.rng.nextUnit() < Balance.eggLayChance {
                    let minute = Int.random(in: Balance.workStartMinute..<Balance.dinnerMinute, using: &world.rng)
                    world.coops[c].laySchedule.append(.init(id: hen.id, minute: minute))
                }
                let incubating = world.coops[c].eggs.filter { $0.broodyHenID != nil }.count
                let candidates = world.coops[c].eggs.filter { $0.broodyHenID == nil && $0.motherID != hen.id }.sorted { $0.id < $1.id }
                if !world.coops[c].eggs.contains(where: { $0.broodyHenID == hen.id }),
                   world.coops[c].animals.count + incubating < Balance.coopAnimalCapacity,
                   !candidates.isEmpty, world.rng.nextUnit() < Balance.broodyChance {
                    let egg = candidates[Int.random(in: candidates.indices, using: &world.rng)]
                    if let i = world.coops[c].eggs.firstIndex(where: { $0.id == egg.id }) {
                        world.coops[c].eggs[i].broodyHenID = hen.id
                        world.coops[c].eggs[i].hatchDay = world.day + Balance.broodDays
                        emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "incubated", eggID: egg.id, animalID: hen.id, animalName: hen.name))
                    }
                }
            }
            let adults = world.people.filter { !$0.isDead && $0.kind == .adult && $0.homeID != nil }.map(\.id).sorted()
            if !adults.isEmpty {
                let id = adults[Int.random(in: adults.indices, using: &world.rng)]
                let minute = Int.random(in: Balance.workStartMinute..<Balance.dinnerMinute, using: &world.rng)
                world.coops[c].collection = .init(id: id, minute: minute)
            } else { world.coops[c].collection = nil }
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
                let house = houses[Int.random(in: houses.indices, using: &world.rng)]
                let radius = Balance.chickenForageRadius
                let candidates = (-radius...radius).flatMap { x in (-radius...radius).map { y in GridPoint(x: house.position.x + x, y: house.position.y + y) } }.filter { !blockedCells.contains($0) }
                let point = candidates.isEmpty ? house.position : candidates[Int.random(in: candidates.indices, using: &world.rng)]
                let chicks = animals.filter { $0.kind == .chick && $0.motherID == bird.id }
                let family = [bird.id] + chicks.map(\.id)
                assigned.formUnion(family)
                if family.count <= Balance.chickenGroupMaximum,
                   let open = groups.firstIndex(where: { $0.animalIDs.count + family.count <= Balance.chickenGroupMaximum }) {
                    groups[open].animalIDs.append(contentsOf: family)
                } else {
                    for offset in stride(from: 0, to: family.count, by: Balance.chickenGroupMaximum) {
                        groups.append(.init(animalIDs: Array(family[offset..<min(offset + Balance.chickenGroupMaximum, family.count)]), position: point))
                    }
                }
            }
            for bird in animals where !assigned.contains(bird.id) {
                // TODO(design): if a restored orphan chick has no mother, keep it near the coop.
                let position = world.buildings.first { $0.id == world.coops[c].buildingID }?.position ?? houses[0].position
                groups.append(.init(animalIDs: [bird.id], position: position))
            }
            world.coops[c].foragingGroups = groups
            scheduleChickenMove(c)
        }
    }

    func scheduleChickenMove(_ c: Int) {
        // TODO(design): movement interval distribution; use a uniform seeded delay.
        world.coops[c].nextForagingMoveMinute = world.minute + Int.random(in: 1...Balance.chickenMoveMaxInterval, using: &world.rng)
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
        groups[index].position = position
        world.coops[coopIndex].foragingGroups = groups
        return true
    }

    func moveForagingGroup(_ c: Int) {
        guard let groups = world.coops[c].foragingGroups, !groups.isEmpty else { return }
        // TODO(design): member choice and destination distribution are unspecified.
        let group = groups[Int.random(in: groups.indices, using: &world.rng)]
        guard let member = group.animalIDs.first else { return }
        let offsets = [GridPoint(x: -1, y: 0), GridPoint(x: 0, y: -1), GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 0)]
        let offset = offsets[Int.random(in: offsets.indices, using: &world.rng)]
        _ = moveChickenGroup(coopIndex: c, memberID: member, to: GridPoint(x: group.position.x + offset.x, y: group.position.y + offset.y))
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
            let laying = world.coops[c].laySchedule.filter { $0.minute == world.minute }.sorted { $0.id < $1.id }
            for entry in laying {
                let eggID = world.nextID
                world.coops[c].eggs.append(.init(id: eggID, motherID: entry.id))
                world.nextID += 1
                let hen = world.coops[c].animals.first { $0.id == entry.id }
                emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "laid", eggID: eggID, animalID: entry.id, animalName: hen?.name))
            }
            if let visit = world.coops[c].collection, visit.minute == world.minute,
               let i = world.people.firstIndex(where: { $0.id == visit.id && !$0.isDead && $0.kind == .adult }),
               let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
               let coop = world.buildings.first(where: { $0.id == world.coops[c].buildingID }),
               world.people[i].position == nil, world.people[i].journey == nil,
               world.people[i].job == nil || world.people[i].job?.finished == true,
               let outward = route(home.position, coop.position), let back = route(coop.position, home.position),
               world.minute + Int(ceil(outward.minutes + back.minutes)) <= Balance.dinnerMinute {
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

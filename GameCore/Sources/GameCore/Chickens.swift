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
    struct Coop: Codable, Sendable {
        var buildingID: ID
        var animals: [Chicken]
        var eggs: [Egg] = []
        var laySchedule: [ChickenSchedule] = []
        var collection: ChickenSchedule? = nil
    }
    struct ChickenSchedule: Codable, Sendable {
        var id: ID
        var minute: Int
    }
}

extension GameEngine {
    func startCoopDay() {
        world.coopScheduledDay = world.day
        for c in world.coops.indices {
            let hatched = world.coops[c].eggs.filter { ($0.hatchDay ?? Int.max) <= world.day }.sorted { $0.id < $1.id }
            for egg in hatched {
                guard world.coops[c].animals.count < Balance.coopAnimalCapacity,
                      let henID = egg.broodyHenID else { continue }
                guard let name = generateChildName() else { world.simulationError = "No unique generated name available"; return }
                world.coops[c].animals.append(.init(id: world.nextID, name: name, kind: .chick, motherID: henID))
                world.nextID += 1
                world.coops[c].eggs.removeAll { $0.id == egg.id }
                emit(.coopLifecycle, severity: .normal)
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

    func advanceCoops() {
        for c in world.coops.indices {
            let laying = world.coops[c].laySchedule.filter { $0.minute == world.minute }.sorted { $0.id < $1.id }
            for entry in laying {
                world.coops[c].eggs.append(.init(id: world.nextID, motherID: entry.id))
                world.nextID += 1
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
        send(i, to: world.houses[home].position, purpose: .home)
    }
}

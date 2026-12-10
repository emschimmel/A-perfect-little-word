import Foundation

extension World {
    struct AnimalJourney: Codable, Sendable {
        var points: [GridPoint]
        var next = 1
        var remaining = 0.0
    }
    struct Cat: Codable, Sendable {
        var id: ID
        var name: String
        var homeID: ID?
        var position: GridPoint
        var journey: AnimalJourney? = nil
        var pause = 0
        var rehoming = false
    }
    struct Mouse: Codable, Sendable {
        var id: ID
        var position: GridPoint
        var targetID: ID? = nil
        var journey: AnimalJourney? = nil
        var searching = false
        var ateTonight = false
        var missedNights = 0
    }
}

extension GameEngine {
    private func animalAdvance(position: inout GridPoint, journey: inout World.AnimalJourney?, speed: Double) -> Bool {
        guard var j = journey else { return false }
        var left = 1.0
        while j.next < j.points.count && left > 0 {
            let from = j.points[j.next - 1], to = j.points[j.next]
            if j.remaining == 0 {
                let length = from.x != to.x && from.y != to.y ? sqrt(2.0) : 1.0
                // D-428: animals get no speed gain on roads.
                j.remaining = length * Balance.walkingMinutesPerHouseWidth * speed
            }
            let step = min(left, j.remaining)
            left -= step; j.remaining -= step
            if j.remaining < 1e-10 { j.remaining = 0; position = to; j.next += 1 }
        }
        if j.next >= j.points.count { journey = nil; return true }
        journey = j
        return false
    }

    /// D-428/D-474: the non-preferred zone costs 50% more for route choice, not walking speed.
    /// Cats and mice prefer cells next to buildings; other animals avoid them.
    func animalRoute(_ start: GridPoint, _ end: GridPoint, prefersHouses: Bool,
                     roamCenter: GridPoint? = nil) -> GridRoute.Route? {
        let houseCells = [world.main.position] + world.houses.map(\.position) + world.buildings.map(\.position)
        var nextToHouse = Set<GridPoint>()
        for c in houseCells { for dx in -1...1 { for dy in -1...1 { nextToHouse.insert(GridPoint(x: c.x + dx, y: c.y + dy)) } } }
        let weight = 1 + Balance.animalHouseSideWeight
        var blocked = blockedCells
        if let center = roamCenter {
            let radius = Balance.catRoamRadius
            for x in -(radius + 1)...(radius + 1) {
                for y in -(radius + 1)...(radius + 1) where hypot(Double(x), Double(y)) > Double(radius) {
                    blocked.insert(GridPoint(x: center.x + x, y: center.y + y))
                }
            }
        }
        return GridRoute.find(from: start, to: end, blocked: blocked, roads: [], cellFactor: { cell in
            nextToHouse.contains(cell) == prefersHouses ? 1 : weight
        })
    }

    private func distance(_ a: GridPoint, _ b: GridPoint) -> Double {
        hypot(Double(a.x - b.x), Double(a.y - b.y))
    }

    private func catches() {
        while true {
            var pairs: [(Double, Int, Int)] = []
            for c in world.cats.indices {
                guard !world.cats[c].rehoming, let h = world.houses.first(where: { $0.id == world.cats[c].homeID }) else { continue }
                for m in world.mice.indices {
                    let d = distance(world.cats[c].position, world.mice[m].position)
                    if d <= Balance.catCatchRadius && distance(world.mice[m].position, h.position) <= Double(Balance.catRoamRadius) {
                        pairs.append((d, c, m))
                    }
                }
            }
            guard let nearest = pairs.map(\.0).min() else { return }
            let tied = pairs.filter { $0.0 == nearest }.sorted {
                let a = world.cats[$0.1].id, b = world.cats[$1.1].id
                return a == b ? world.mice[$0.2].id < world.mice[$1.2].id : a < b
            }
            var stream = animalRNG(world.cats[tied[0].1].id, 1)
            let choice = tied[Int.random(in: tied.indices, using: &stream)]
            let cat = world.cats[choice.1]
            let mouse = world.mice.remove(at: choice.2)
            emit(.catCatchesMouse, severity: .low, details: [EventFact(key: "cat", text: cat.name, number: nil, entityID: cat.id), EventFact(key: "mouse", text: nil, number: nil, entityID: mouse.id)])
        }
    }

    private func search(_ m: Int) {
        let origin = world.mice[m].position
        let eligible = world.houses.filter { $0.food >= Balance.mouseFood }.compactMap { house -> (World.House, GridRoute.Route)? in
            guard let path = animalRoute(origin, house.position, prefersHouses: true) else { return nil }
            return (house, path)
        }.sorted { $0.0.id < $1.0.id }
        guard let best = eligible.map({ $0.1.distance }).min() else {
            world.mice[m].searching = false; world.mice[m].journey = nil; world.mice[m].targetID = nil; return
        }
        let tied = eligible.filter { $0.1.distance == best }
        var stream = animalRNG(world.mice[m].id, 2)
        let choice = tied[Int.random(in: tied.indices, using: &stream)]
        world.mice[m].targetID = choice.0.id
        world.mice[m].journey = .init(points: choice.1.points)
    }

    func assignCats(createMissing: Bool = true) {
        for c in world.cats.indices where world.cats[c].homeID != nil && !world.houses.contains(where: { $0.id == world.cats[c].homeID }) {
            world.cats[c].homeID = nil
            world.cats[c].journey = nil
            world.cats[c].rehoming = false
        }
        // D-199: repeatedly assign the nearest waiting stray to an occupied house.
        while true {
            var pairs: [(Double, Int, Int)] = []
            for c in world.cats.indices where world.cats[c].homeID == nil {
                for h in world.houses.indices where world.people.contains(where: { !$0.isDead && $0.homeID == world.houses[h].id }) && world.cats.filter({ $0.homeID == world.houses[h].id }).count < Balance.catsPerHouse {
                    pairs.append((distance(world.cats[c].position, world.houses[h].position), c, h))
                }
            }
            guard let minimum = pairs.map(\.0).min() else { break }
            let tied = pairs.filter { $0.0 == minimum }.sorted {
                let a = world.cats[$0.1].id, b = world.cats[$1.1].id
                return a == b ? world.houses[$0.2].id < world.houses[$1.2].id : a < b
            }
            var stream = animalRNG(world.cats[tied[0].1].id, 3)
            let chosen = tied[Int.random(in: tied.indices, using: &stream)]
            let h = world.houses[chosen.2]
            world.cats[chosen.1].homeID = h.id
            world.cats[chosen.1].rehoming = true
            if let path = animalRoute(world.cats[chosen.1].position, h.position, prefersHouses: true) {
                world.cats[chosen.1].journey = .init(points: path.points)
            }
            emit(.catAssignedOrRehomed, severity: .low, details: [EventFact(key: "cat", text: world.cats[chosen.1].name, number: nil, entityID: world.cats[chosen.1].id), EventFact(key: "house", text: h.name, number: nil, entityID: h.id)])
        }
        guard createMissing else { return }
        for h in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            guard world.people.contains(where: { !$0.isDead && $0.homeID == world.houses[h].id }),
                  !world.cats.contains(where: { $0.homeID == world.houses[h].id }) else { continue }
            guard let name = generateChildName(animalStream: world.houses[h].id) else { world.simulationError = "No unique generated name available"; return }
            world.cats.append(.init(id: world.nextID, name: name, homeID: world.houses[h].id, position: world.houses[h].position))
            world.nextID += 1
            emit(.catAssignedOrRehomed, severity: .low, details: [EventFact(key: "cat", text: name, number: nil, entityID: world.cats.last!.id), EventFact(key: "house", text: world.houses[h].name, number: nil, entityID: world.houses[h].id)])
        }
    }

    func advanceAnimals() {
        for c in world.cats.indices {
            guard let home = world.houses.first(where: { $0.id == world.cats[c].homeID }) else { continue }
            if world.cats[c].journey != nil {
                var position = world.cats[c].position
                var journey = world.cats[c].journey
                let arrived = animalAdvance(position: &position, journey: &journey, speed: 1)
                world.cats[c].position = position
                world.cats[c].journey = journey
                if arrived {
                    world.cats[c].pause = Balance.catPauseMinutes
                    world.cats[c].rehoming = false
                }
            } else if world.cats[c].rehoming {
                if let path = animalRoute(world.cats[c].position, home.position, prefersHouses: true) { world.cats[c].journey = .init(points: path.points) }
            } else if world.cats[c].pause > 0 { world.cats[c].pause -= 1 }
            else {
                var candidates: [GridPoint] = []
                let radius = Balance.catRoamRadius
                for x in -radius...radius { for y in -radius...radius {
                    let point = GridPoint(x: home.position.x + x, y: home.position.y + y)
                    if distance(point, home.position) <= Double(radius), !blockedCells.contains(point) || point == home.position { candidates.append(point) }
                } }
                candidates.sort { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
                var stream = animalRNG(world.cats[c].id, 4)
                candidates.shuffle(using: &stream)
                var found = false
                for target in candidates {
                    if let path = animalRoute(world.cats[c].position, target, prefersHouses: true,
                                              roamCenter: home.position) {
                        world.cats[c].journey = .init(points: path.points)
                        found = true
                        break
                    }
                }
                if !found { world.cats[c].pause = Balance.catPauseMinutes }
            }
        }
        catches()
        if world.minute == Balance.sunsetMinute {
            var appearance = animalRNG(world.nextID, 5)
            if !world.houses.isEmpty && appearance.nextUnit() < Balance.mouseAppearanceChance {
                let houses = world.houses.sorted { $0.id < $1.id }
                let house = houses[Int.random(in: houses.indices, using: &appearance)]
                world.mice.append(.init(id: world.nextID, position: house.position))
                world.nextID += 1
                emit(.mouseAppearsOrDies, severity: .low, details: [EventFact(key: "action", text: "appeared", number: nil, entityID: nil), EventFact(key: "mouse", text: nil, number: nil, entityID: world.mice.last!.id), EventFact(key: "house", text: house.name, number: nil, entityID: house.id)])
                catches()
            }
            for m in world.mice.indices.sorted(by: { world.mice[$0].id < world.mice[$1].id }) {
                world.mice[m].searching = true; world.mice[m].ateTonight = false
                search(m)
            }
        }
        if world.minute == Balance.sunriseMinute {
            for m in world.mice.indices.reversed() {
                if !world.mice[m].ateTonight { world.mice[m].missedNights += 1 }
                if world.mice[m].missedNights >= Balance.mouseFatalMissedNights {
                    let mouse = world.mice.remove(at: m)
                    emit(.mouseAppearsOrDies, severity: .low, details: [EventFact(key: "action", text: "starved", number: nil, entityID: nil), EventFact(key: "mouse", text: nil, number: nil, entityID: mouse.id)])
                } else { world.mice[m].searching = false; world.mice[m].journey = nil; world.mice[m].targetID = nil }
            }
            assignCats()
            catches()
            return
        }
        var arrivals: [ID] = []
        for m in world.mice.indices where world.mice[m].searching {
            var position = world.mice[m].position
            var journey = world.mice[m].journey
            let arrived = animalAdvance(position: &position, journey: &journey, speed: Balance.mouseSpeedFactor)
            world.mice[m].position = position
            world.mice[m].journey = journey
            if arrived { arrivals.append(world.mice[m].id) }
        }
        catches()
        let houseIDs = Set(arrivals.compactMap { id in world.mice.first(where: { $0.id == id })?.targetID }).sorted()
        for houseID in houseIDs {
            var group = arrivals.filter { id in world.mice.contains { $0.id == id && $0.targetID == houseID } }.sorted()
            var stream = animalRNG(Int64(houseID), 6)
            group.shuffle(using: &stream)
            for id in group {
                guard let m = world.mice.firstIndex(where: { $0.id == id }),
                      let h = world.houses.firstIndex(where: { $0.id == houseID }) else { continue }
                if world.houses[h].food >= Balance.mouseFood {
                    world.houses[h].food -= Balance.mouseFood
                    world.mice[m].searching = false; world.mice[m].ateTonight = true; world.mice[m].missedNights = 0
                    emit(.mouseFoodLoss, severity: .normal, details: [EventFact(key: "mouse", text: nil, number: nil, entityID: id), EventFact(key: "house", text: world.houses[h].name, number: nil, entityID: houseID), EventFact(key: "amount", text: nil, number: Balance.mouseFood, entityID: nil)])
                } else { search(m) }
            }
        }
    }
}

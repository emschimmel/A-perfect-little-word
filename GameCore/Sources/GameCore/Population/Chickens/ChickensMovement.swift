import Foundation

extension GameEngine {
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
              !blockedCells.contains(position) else { return false }
        if world.fairResidentMovementBoundary?.stopsAnimal(
            from: groups[index].position, to: position, remaining: 0, duration: 1
        ) == true { return false }
        func near(_ point: GridPoint, _ center: GridPoint) -> Bool {
            abs(center.x - point.x) <= Balance.chickenForageRadius &&
                abs(center.y - point.y) <= Balance.chickenForageRadius
        }
        let destinationNearHouse = world.houses.contains { near(position, $0.position) }
        let currentNearHouse = world.houses.contains { near(groups[index].position, $0.position) }
        let coopPosition = world.buildings.first { $0.id == world.coops[coopIndex].buildingID }?.position
        guard destinationNearHouse || (!currentNearHouse && coopPosition.map { near(position, $0) } == true) else { return false }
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
        groups[index].movedPace = Balance.walkingMinutesPerHouseWidth
        groups[index].position = position
        world.coops[coopIndex].foragingGroups = groups
        return true
    }

    func moveForagingGroup(_ c: Int) {
        guard let all = world.coops[c].foragingGroups else { return }
        let groups = all.filter { $0.nestJourney == nil }
        guard !groups.isEmpty else { return }
        var stream = animalRNG(world.coops[c].buildingID, 12)
        let group = groups[Int.random(in: groups.indices, using: &stream)]
        guard let member = group.animalIDs.first else { return }
        var offsets = [GridPoint(x: -1, y: 0), GridPoint(x: 0, y: -1), GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 0)]
        offsets.shuffle(using: &stream)
        for offset in offsets {
            if moveChickenGroup(coopIndex: c, memberID: member, to: GridPoint(x: group.position.x + offset.x, y: group.position.y + offset.y)) { break }
        }
    }

    private var chickenNow: Int {
        (world.day - 1) * Balance.minutesPerDay + world.minute
    }

    /// Migrate the already-rolled schedule without drawing a replacement roll.
    func prepareChickenLaying(_ c: Int) {
        guard world.coops[c].layingPlans == nil else { return }
        world.coops[c].layingPlans = []
        world.coops[c].insideLayingGroups = []
        if world.coopScheduledDay == world.day || world.coops[c].manuallyScheduledDay == world.day {
            for entry in world.coops[c].laySchedule where entry.minute >= world.minute {
                let due = (world.day - 1) * Balance.minutesPerDay + entry.minute
                let earliest = chickenNow + Balance.chickenNestVisitMinutes
                world.coops[c].layingPlans?.append(.init(henID: entry.id,
                    dueMinute: max(due, earliest)))
            }
            for i in world.coops[c].animals.indices where world.coops[c].animals[i].kind == .hen {
                world.coops[c].animals[i].layRollThroughDay = world.day
            }
        }
        world.coops[c].laySchedule = []
    }

    /// Roll the next day in advance, allowing its earliest visits to start today.
    func rollChickenLaying(_ c: Int, henID: ID, day: Int, manual: Bool) {
        guard let index = world.coops[c].animals.firstIndex(where: { $0.id == henID && $0.kind == .hen }),
              (world.coops[c].animals[index].layRollThroughDay ?? 0) < day else { return }
        world.coops[c].animals[index].layRollThroughDay = day
        // D-427's animal timing stream keeps chicken schedules independent of
        // unrelated resident/economy draws. Future days are keyed to midnight;
        // a current-day roll is keyed to the exact time it is first needed.
        let rollMinute = day == world.day ? world.minute : 0
        var stream = animalRNG(henID, 7, day: day, minute: rollMinute)
        guard stream.nextUnit() < Balance.eggLayChance else { return }
        let minute = Int.random(in: 0..<Balance.minutesPerDay, using: &stream)
        if manual && day == world.day && minute < world.minute { return }
        let due = (day - 1) * Balance.minutesPerDay + minute
        let earliest = chickenNow + Balance.chickenNestVisitMinutes
        world.coops[c].layingPlans?.append(.init(henID: henID,
            dueMinute: max(due, earliest)))
    }

    func ordinaryChickenLeader(_ c: Int, group: World.ChickenGroup) -> ID? {
        let birds = world.coops[c].animals.filter { group.animalIDs.contains($0.id) }.sorted { $0.id < $1.id }
        if let rooster = birds.first(where: { $0.kind == .rooster }) { return rooster.id }
        let hens = birds.filter { $0.kind == .hen }
        if !hens.isEmpty {
            var stream = animalRNG(group.animalIDs.first ?? world.coops[c].buildingID, 13)
            return hens[Int.random(in: hens.indices, using: &stream)].id
        }
        return birds.first(where: { $0.kind == .chick })?.id
    }

    /// Assign persistent boxes to broody hens. Sharing is allowed when full.
    func assignBroodyNests(_ c: Int) {
        let broodyIDs = Set(world.coops[c].eggs.compactMap(\.broodyHenID))
        for i in world.coops[c].animals.indices.sorted(by: { world.coops[c].animals[$0].id < world.coops[c].animals[$1].id }) {
            let id = world.coops[c].animals[i].id
            if !broodyIDs.contains(id) {
                world.coops[c].animals[i].broodyNestBox = nil
                continue
            }
            guard world.coops[c].animals[i].broodyNestBox == nil else { continue }
            if let box = world.coops[c].layingPlans?.first(where: { $0.henID == id && $0.visitStart != nil })?.nestBox {
                world.coops[c].animals[i].broodyNestBox = box
                continue
            }
            let used = Set(world.coops[c].animals.compactMap(\.broodyNestBox) +
                (world.coops[c].layingPlans ?? []).compactMap(\.nestBox))
            world.coops[c].animals[i].broodyNestBox =
                (0..<Balance.chickenNestBoxes).first(where: { !used.contains($0) }) ?? 0
        }
    }

    func advanceChickenNests(_ c: Int, advanceTravel: Bool = true) {
        prepareChickenLaying(c)
        assignBroodyNests(c)
        let now = chickenNow
        // A newly laid egg under a broody hen remains unavailable until she leaves.
        for i in world.coops[c].eggs.indices {
            if let hen = world.coops[c].eggs[i].blockedByHenID,
               !world.coops[c].eggs.contains(where: { $0.broodyHenID == hen }) {
                world.coops[c].eggs[i].blockedByHenID = nil
            }
        }
        var groups = world.coops[c].foragingGroups ?? []
        var inside = world.coops[c].insideLayingGroups ?? []
        var arrivals: [Int] = []
        for i in groups.indices where advanceTravel && groups[i].nestJourney != nil {
            var group = groups[i]
            var position = group.position
            var journey = group.nestJourney
            let arrived = animalAdvance(position: &position, journey: &journey, speed: 1)
            group.position = position
            group.nestJourney = journey
            groups[i] = group
            if arrived {
                arrivals.append(i)
            }
        }
        for i in arrivals.reversed() {
            let group = groups.remove(at: i)
            inside.append(group)
        }
        arrivals = []
        if let coopPosition = world.buildings.first(where: { $0.id == world.coops[c].buildingID })?.position {
            for i in groups.indices where groups[i].nestJourney == nil {
                let plans = (world.coops[c].layingPlans ?? []).filter {
                    $0.visitStart == nil && groups[i].animalIDs.contains($0.henID)
                }
                guard !plans.isEmpty else { continue }
                let blocked = blockedCells
                if chickenNestRouteBlocked != blocked {
                    chickenNestRouteBlocked = blocked
                    chickenNestRoutes.removeAll()
                    chickenNestUnreachable.removeAll()
                }
                let key = ChickenNestRouteKey(start: groups[i].position, end: coopPosition)
                let route: GridRoute.Route
                if let cached = chickenNestRoutes[key] {
                    route = cached
                } else {
                    guard !chickenNestUnreachable.contains(key) else { continue }
                    guard let found = animalRoute(key.start, key.end, prefersHouses: false) else {
                        chickenNestUnreachable.insert(key)
                        continue
                    }
                    chickenNestRoutes[key] = found
                    route = found
                }
                let due = plans.filter {
                    now + Int(ceil(route.minutes)) >= $0.dueMinute - Balance.chickenNestVisitMinutes
                }
                guard let earliest = due.map(\.dueMinute).min() else { continue }
                let tied = due.filter { $0.dueMinute == earliest }.sorted { $0.henID < $1.henID }
                var stream = animalRNG(groups[i].animalIDs.first ?? world.coops[c].buildingID, 14)
                let chosen = tied[Int.random(in: tied.indices, using: &stream)].henID
                groups[i].leaderID = chosen
                groups[i].nestTargetHenID = chosen
                groups[i].nestTargetDueMinute = earliest
                groups[i].nestJourney = .init(points: route.points)
                if route.points.count <= 1 { arrivals.append(i) }
            }
            for i in arrivals.sorted().reversed() {
                var group = groups.remove(at: i)
                group.nestJourney = nil
                inside.append(group)
            }
        }
        world.coops[c].foragingGroups = groups
        world.coops[c].insideLayingGroups = inside

        // D-682: waiting hens are served by due time, then stable hen ID.
        let planned = (world.coops[c].layingPlans ?? []).filter { $0.visitStart == nil }
            .sorted { $0.dueMinute == $1.dueMinute ? $0.henID < $1.henID : $0.dueMinute < $1.dueMinute }
        for plan in planned where now >= plan.dueMinute - Balance.chickenNestVisitMinutes {
            guard !(world.coops[c].layingPlans ?? []).contains(where: { $0.henID == plan.henID && $0.visitStart != nil }),
                  !(world.coops[c].foragingGroups ?? []).contains(where: { $0.animalIDs.contains(plan.henID) }),
                  let p = world.coops[c].layingPlans?.firstIndex(where: { $0.henID == plan.henID && $0.dueMinute == plan.dueMinute && $0.visitStart == nil }),
                  let bird = world.coops[c].animals.first(where: { $0.id == plan.henID }) else { continue }
            let used = Set(world.coops[c].animals.compactMap(\.broodyNestBox) +
                (world.coops[c].layingPlans ?? []).compactMap(\.nestBox))
            guard let box = bird.broodyNestBox ??
                (0..<Balance.chickenNestBoxes).first(where: { !used.contains($0) }) else { continue }
            world.coops[c].layingPlans?[p].nestBox = box
            world.coops[c].layingPlans?[p].visitStart = now
        }

        let completed = (world.coops[c].layingPlans ?? []).filter {
            $0.visitStart.map { now - $0 >= Balance.chickenNestVisitMinutes } == true
        }.sorted { $0.dueMinute == $1.dueMinute ? $0.henID < $1.henID : $0.dueMinute < $1.dueMinute }
        for plan in completed {
            guard let hen = world.coops[c].animals.first(where: { $0.id == plan.henID }) else { continue }
            let eggID = world.nextID
            let broody = world.coops[c].eggs.contains { $0.broodyHenID == hen.id }
            world.coops[c].eggs.append(.init(id: eggID, motherID: hen.id, blockedByHenID: broody ? hen.id : nil))
            world.nextID += 1
            world.coops[c].layingPlans?.removeAll {
                $0.henID == plan.henID && $0.dueMinute == plan.dueMinute && $0.visitStart == plan.visitStart
            }
            emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "laid", eggID: eggID, animalID: hen.id, animalName: hen.name))
        }
        // Release a daytime group only after every hen in its group has left her visit.
        var kept: [World.ChickenGroup] = []
        for var group in world.coops[c].insideLayingGroups ?? [] {
            let waiting = (world.coops[c].layingPlans ?? []).contains {
                group.animalIDs.contains($0.henID) &&
                    (now >= $0.dueMinute - Balance.chickenNestVisitMinutes ||
                     ($0.henID == group.nestTargetHenID && $0.dueMinute == group.nestTargetDueMinute))
            }
            if waiting { kept.append(group); continue }
            let stay = world.coops[c].broodingFamilyIDs
            group.animalIDs.removeAll { stay.contains($0) }
            guard !group.animalIDs.isEmpty else { continue }
            group.nestTargetHenID = nil
            group.nestTargetDueMinute = nil
            group.leaderID = ordinaryChickenLeader(c, group: group)
            if world.minute >= Balance.sunriseMinute && world.minute < Balance.sunsetMinute {
                world.coops[c].foragingGroups?.append(group)
            }
        }
        world.coops[c].insideLayingGroups = kept
    }

}

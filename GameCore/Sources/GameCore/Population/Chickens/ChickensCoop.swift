import Foundation

extension GameEngine {
    /// D-499: test the complete action without changing state or RNG.
    public func canAddChickenCoop() -> Bool {
        let previous = world
        defer { world = previous }
        return (try? addChickenCoop()) != nil
    }

    /// D-499: immediately add a free coop and return its building ID.
    /// Any rejection leaves the world, events and RNG unchanged.
    @discardableResult
    public func addChickenCoop() throws -> ID {
        guard !world.gameOver else { throw ChickenCoopActionError.gameOver }
        guard world.failure == nil else { throw ChickenCoopActionError.simulationFailed }
        guard world.coops.count < Balance.maximumChickenCoopCount else {
            throw ChickenCoopActionError.maximumCoopsReached
        }
        guard let position = world.newBuildingPosition() else { throw ChickenCoopActionError.noSpace }
        // Building, rooster, hens and the building-completed event each need an ID.
        let requiredIDs = ID(Balance.extraCoopStarterHens) + 3
        guard world.nextID >= 0, world.nextID <= ID.max - requiredIDs else {
            throw ChickenCoopActionError.idExhausted
        }
        let previous = world
        do {
            guard let name = generateBuildingName(.chickenCoop) else { throw ChickenCoopActionError.nameUnavailable }
            let id = world.nextID
            world.nextID += 1
            let building = World.Building(id: id, name: name, type: .chickenCoop, position: position)
            world.buildings.append(building)
            world.coops.append(.init(buildingID: id, animals: []))
            let c = world.coops.count - 1
            prepareChickenLaying(c)
            for index in 0...Balance.extraCoopStarterHens {
                let birdID = world.nextID
                guard let birdName = generateChickenName(sex: index == 0 ? .male : .female, animalStream: birdID) else {
                    throw ChickenCoopActionError.nameUnavailable
                }
                world.nextID += 1
                world.coops[c].animals.append(.init(id: birdID, name: birdName, kind: index == 0 ? .rooster : .hen,
                                                     birthDay: world.day, birthMinute: world.minute))
                if index != 0 { scheduleManualHen(coopIndex: c, id: birdID) }
            }
            // D-683: a new coop may receive today's visit, but only in the future.
            scheduleCoopCollections(c, futureOnly: true)
            world.coops[c].manuallyScheduledDay = world.day
            refreshManualCoopGroups(c)
            emit(.buildingCompleted, severity: .normal, details: buildingFacts(building) + [
                EventFact(key: "targetLevel", text: nil, number: building.level, entityID: nil)
            ])
            return id
        } catch {
            world = previous
            throw error
        }
    }

    public func canRemoveChickenCoop(id: ID) -> Bool {
        (try? chickenCoopRemovalIndex(id)) != nil
    }

    /// Remove an added coop together with its animals, eggs and scheduled visits.
    public func removeChickenCoop(id: ID) throws {
        let index = try chickenCoopRemovalIndex(id)
        let coop = world.coops[index]
        guard let building = world.buildings.first(where: { $0.id == id }) else {
            throw ChickenCoopActionError.coopNotFound
        }
        world.coops.remove(at: index)
        world.buildings.removeAll { $0.id == id }
        emit(.coopLifecycle, severity: .low, details: buildingFacts(building) + [
            EventFact(key: "action", text: "coopRemoved", number: nil, entityID: nil),
            EventFact(key: "animalsRemoved", text: nil, number: coop.animals.count, entityID: nil),
            EventFact(key: "eggsRemoved", text: nil, number: coop.eggs.count, entityID: nil)
        ])
        reconcileScavengerBoundary()
    }

    func chickenCoopRemovalIndex(_ id: ID) throws -> Int {
        guard !world.gameOver else { throw ChickenCoopActionError.gameOver }
        guard world.failure == nil else { throw ChickenCoopActionError.simulationFailed }
        guard let index = world.coops.firstIndex(where: { $0.buildingID == id }),
              world.buildings.contains(where: { $0.id == id && $0.type == .chickenCoop }) else {
            throw ChickenCoopActionError.coopNotFound
        }
        guard index != 0 else { throw ChickenCoopActionError.starterCoopCannotBeRemoved }
        guard world.nextID >= 0, world.nextID < ID.max else { throw ChickenCoopActionError.idExhausted }
        return index
    }

    /// D-495: the same validation used by the mutation, without side effects.
    public func canAddCoopAnimal(coopID: ID, animal: CoopAnimalAddition) -> Bool {
        (try? coopAdditionCandidate(coopID: coopID, animal: animal)) != nil
    }

    /// Eligible mothers are present hens in this coop, in stable ID order.
    public func eligibleCoopMotherIDs(coopID: ID) -> [ID] {
        guard let coop = world.coops.first(where: { $0.buildingID == coopID }) else { return [] }
        return coop.animals.filter { $0.kind == .hen }.map(\.id).sorted().filter {
            canAddCoopAnimal(coopID: coopID, animal: .chick(motherID: $0))
        }
    }

    public func canRemoveCoopAnimal(coopID: ID, animalID: ID) -> Bool {
        (try? coopRemovalCandidate(coopID: coopID, animalID: animalID)) != nil
    }

    func coopActionIndex(_ coopID: ID) throws -> Int {
        guard !world.gameOver else { throw CoopAnimalActionError.gameOver }
        guard world.failure == nil else { throw CoopAnimalActionError.simulationFailed }
        guard let index = world.coops.firstIndex(where: { $0.buildingID == coopID }),
              world.buildings.contains(where: { $0.id == coopID && $0.type == .chickenCoop }) else {
            throw CoopAnimalActionError.coopNotFound
        }
        return index
    }

    func coopAdditionCandidate(coopID: ID, animal: CoopAnimalAddition) throws -> (Int, String) {
        let c = try coopActionIndex(coopID)
        // Manual additions require an available place; natural excess is reconciled separately.
        guard world.coops[c].animals.count < Balance.coopAnimalCapacity else { throw CoopAnimalActionError.coopFull }
        switch animal {
        case .rooster:
            guard !world.coops[c].animals.contains(where: { $0.kind == .rooster }) else {
                throw CoopAnimalActionError.roosterAlreadyPresent
            }
        case .hen: break
        case .chick(let motherID):
            guard world.coops[c].animals.contains(where: { $0.id == motherID && $0.kind == .hen }) else {
                throw CoopAnimalActionError.motherNotFound
            }
        }
        // One ID for the bird and one for the lifecycle event; emit increments too.
        guard world.nextID >= 0, world.nextID <= ID.max - 2 else { throw CoopAnimalActionError.idExhausted }
        let name: String?
        switch animal {
        case .rooster: name = generateChickenName(sex: .male, animalStream: world.nextID)
        case .hen: name = generateChickenName(sex: .female, animalStream: world.nextID)
        case .chick: name = generateChickName(animalStream: world.nextID)
        }
        guard let name else { throw CoopAnimalActionError.nameUnavailable }
        return (c, name)
    }

    func coopRemovalCandidate(coopID: ID, animalID: ID) throws -> (Int, World.Chicken) {
        let c = try coopActionIndex(coopID)
        guard let bird = world.coops[c].animals.first(where: { $0.id == animalID }) else {
            throw CoopAnimalActionError.animalNotFound
        }
        guard world.nextID >= 0, world.nextID < ID.max else { throw CoopAnimalActionError.idExhausted }
        return (c, bird)
    }

    /// D-495: free manual addition, returning the new bird's stable ID.
    /// Rejected actions do not modify the world, RNG or events.
    @discardableResult
    public func addCoopAnimal(coopID: ID, animal: CoopAnimalAddition) throws -> ID {
        let (c, name) = try coopAdditionCandidate(coopID: coopID, animal: animal)
        prepareChickenLaying(c)
        let id = world.nextID
        let kind: World.Chicken.Kind
        let motherID: ID?
        switch animal {
        case .rooster: kind = .rooster; motherID = nil
        case .hen: kind = .hen; motherID = nil
        case .chick(let mother): kind = .chick; motherID = mother
        }
        world.coops[c].animals.append(.init(id: id, name: name, kind: kind, motherID: motherID,
                                             birthDay: world.day, birthMinute: world.minute))
        world.nextID += 1
        // D-497: use the existing daily roll, keeping only a future laying time.
        if kind == .hen {
            scheduleManualHen(coopIndex: c, id: id)
        }
        refreshManualCoopGroups(c)
        emitCoopAnimalAction(c, action: "added", bird: world.coops[c].animals.last!)
        return id
    }

    /// D-495: remove only the selected bird, releasing eggs it was brooding.
    public func removeCoopAnimal(coopID: ID, animalID: ID) throws {
        let (c, bird) = try coopRemovalCandidate(coopID: coopID, animalID: animalID)
        world.coops[c].animals.removeAll { $0.id == animalID }
        world.coops[c].laySchedule.removeAll { $0.id == animalID }
        world.coops[c].layingPlans?.removeAll { $0.henID == animalID }
        for i in world.coops[c].eggs.indices where world.coops[c].eggs[i].broodyHenID == animalID {
            world.coops[c].eggs[i].broodyHenID = nil
            world.coops[c].eggs[i].hatchDay = nil
        }
        refreshManualCoopGroups(c)
        emitCoopAnimalAction(c, action: "removed", bird: bird)
    }

    /// D-225: change a chicken's name without changing its identity or history.
    public func renameCoopAnimal(coopID: ID, animalID: ID, name: String) throws {
        let c = try coopActionIndex(coopID)
        guard let index = world.coops[c].animals.firstIndex(where: { $0.id == animalID }) else {
            throw CoopAnimalActionError.animalNotFound
        }
        guard validName(name) else { throw CoopAnimalActionError.invalidName }
        world.coops[c].animals[index].name = name
    }

    func emitCoopAnimalAction(_ c: Int, action: String, bird: World.Chicken) {
        var facts = [EventFact(key: "action", text: action, number: nil, entityID: nil),
                     EventFact(key: "animal", text: bird.name, number: nil, entityID: bird.id)]
        if let building = world.buildings.first(where: { $0.id == world.coops[c].buildingID }) {
            facts += buildingFacts(building)
        }
        emit(.coopLifecycle, severity: .low, details: facts)
    }

    func refreshManualCoopGroups(_ c: Int) {
        let livingIDs = Set(world.coops[c].animals.map(\.id))
        func cleaned(_ original: [World.ChickenGroup]) -> [World.ChickenGroup] {
            original.compactMap { originalGroup in
                var group = originalGroup
                group.animalIDs.removeAll { !livingIDs.contains($0) }
                guard !group.animalIDs.isEmpty else { return nil }
                if let target = group.nestTargetHenID, !livingIDs.contains(target) {
                    group.nestTargetHenID = nil
                    group.nestTargetDueMinute = nil
                    group.nestJourney = nil
                }
                if let leader = group.leaderID, !livingIDs.contains(leader) {
                    group.leaderID = group.nestTargetHenID
                }
                return group
            }
        }
        world.coops[c].insideLayingGroups = cleaned(world.coops[c].insideLayingGroups ?? [])
        world.coops[c].foragingGroups = cleaned(world.coops[c].foragingGroups ?? [])
            .filter { $0.nestJourney != nil }
        world.coops[c].nextForagingMoveMinute = nil
        if world.minute >= Balance.sunriseMinute && world.minute < Balance.sunsetMinute {
            beginChickenForaging(coopIndex: c)
        }
    }

    func migrateCoopLifecycle() {
        for c in world.coops.indices {
            for i in world.coops[c].animals.indices where world.coops[c].animals[i].kind == .chick {
                if world.coops[c].animals[i].birthDay == nil && world.coops[c].animals[i].birthMinute == nil {
                    world.coops[c].animals[i].birthDay = world.day
                    world.coops[c].animals[i].birthMinute = world.minute
                }
            }
            reconcileCoopCapacity(c)
            if world.failure != nil { return }
        }
    }

    func matureChicks(_ c: Int) {
        var changed = false
        for i in world.coops[c].animals.indices where world.coops[c].animals[i].kind == .chick {
            guard let day = world.coops[c].animals[i].birthDay,
                  let minute = world.coops[c].animals[i].birthMinute,
                  day > 0, day <= world.day, (0..<Balance.minutesPerDay).contains(minute) else {
                world.simulationError = "Invalid chick birth time."
                return
            }
            let elapsedDays = world.day - day
            if elapsedDays > Balance.chickMaturityDays ||
                (elapsedDays == Balance.chickMaturityDays && world.minute >= minute) {
                let id = world.coops[c].animals[i].id
                world.coops[c].animals[i].kind = .hen
                if world.coopScheduledDay == world.day || world.coops[c].manuallyScheduledDay == world.day {
                    scheduleManualHen(coopIndex: c, id: id)
                }
                changed = true
            }
        }
        if changed { refreshManualCoopGroups(c) }
    }

    func reconcileCoopCapacity(_ c: Int) {
        var changed = false
        while world.coops[c].animals.count > Balance.coopAnimalCapacity {
            let coop = world.coops[c]
            func older(_ left: World.Chicken, _ right: World.Chicken) -> Bool {
                let leftDay = left.birthDay ?? Int.min
                let rightDay = right.birthDay ?? Int.min
                if leftDay != rightDay { return leftDay < rightDay }
                let leftMinute = left.birthMinute ?? 0
                let rightMinute = right.birthMinute ?? 0
                return leftMinute == rightMinute ? left.id < right.id : leftMinute < rightMinute
            }
            let broody = Set(coop.eggs.compactMap(\.broodyHenID))
            let mothers = Set(coop.animals.filter { $0.kind == .chick }.compactMap(\.motherID))
            func rank(_ hen: World.Chicken) -> Int {
                if broody.contains(hen.id) { return 2 }
                return mothers.contains(hen.id) ? 1 : 0
            }
            let hens = coop.animals.filter { $0.kind == .hen }.sorted {
                rank($0) == rank($1) ? older($0, $1) : rank($0) < rank($1)
            }
            guard let hen = hens.first else {
                guard let chick = coop.animals.filter({ $0.kind == .chick }).sorted(by: older).first,
                      let index = world.coops[c].animals.firstIndex(where: { $0.id == chick.id }) else {
                    world.simulationError = "Chicken coop overflow cannot be resolved."
                    return
                }
                world.coops[c].animals[index].kind = .hen
                changed = true
                continue
            }
            let stock = coop.foodStock ?? 0
            guard stock >= 0, !stock.addingReportingOverflow(Balance.coopHenFood).overflow,
                  world.nextID > 0, world.nextID < ID.max else {
                world.simulationError = "Cannot record chicken coop food."
                return
            }
            guard addCoopFood(Balance.coopHenFood, coop: c) else {
                world.simulationError = "Cannot record chicken coop food inventory."
                return
            }
            world.coops[c].animals.removeAll { $0.id == hen.id }
            world.coops[c].laySchedule.removeAll { $0.id == hen.id }
            world.coops[c].layingPlans?.removeAll { $0.henID == hen.id }
            for i in world.coops[c].eggs.indices where world.coops[c].eggs[i].broodyHenID == hen.id {
                world.coops[c].eggs[i].broodyHenID = nil
                world.coops[c].eggs[i].hatchDay = nil
            }
            emitCoopAnimalAction(c, action: "convertedToFood", bird: hen)
            changed = true
        }
        if changed { refreshManualCoopGroups(c) }
    }

    func coopFacts(_ c: Int, action: String, eggID: ID, animalID: ID? = nil, animalName: String? = nil) -> [EventFact] {
        var facts = [EventFact(key: "action", text: action, number: nil, entityID: nil),
                     EventFact(key: "egg", text: nil, number: nil, entityID: eggID)]
        if let building = world.buildings.first(where: { $0.id == world.coops[c].buildingID }) { facts += buildingFacts(building) }
        if let animalID { facts.append(EventFact(key: "animal", text: animalName, number: nil, entityID: animalID)) }
        return facts
    }

    func startCoopDay() {
        for c in world.coops.indices { prepareChickenLaying(c) }
        world.coopScheduledDay = world.day
        for c in world.coops.indices {
            matureChicks(c)
            guard world.failure == nil else { return }
            if world.coops[c].manuallyScheduledDay == world.day { continue }
            let hatched = world.coops[c].eggs.filter { ($0.hatchDay ?? Int.max) <= world.day }.sorted { $0.id < $1.id }
            for egg in hatched {
                guard let henID = egg.broodyHenID else { continue }
                guard let name = generateChickName(animalStream: egg.id) else { world.simulationError = "No unique generated name available"; return }
                let chickID = world.nextID
                world.coops[c].animals.append(.init(id: chickID, name: name, kind: .chick, motherID: henID,
                                                     birthDay: world.day, birthMinute: world.minute))
                world.nextID += 1
                world.coops[c].eggs.removeAll { $0.id == egg.id }
                emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "hatched", eggID: egg.id, animalID: chickID, animalName: name))
            }
            reconcileCoopCapacity(c)
            guard world.failure == nil else { return }
            prepareChickenLaying(c)
            let hens = world.coops[c].animals.filter { $0.kind == .hen }.sorted { $0.id < $1.id }
            for hen in hens {
                rollChickenLaying(c, henID: hen.id, day: world.day, manual: false)
                rollChickenLaying(c, henID: hen.id, day: world.day + 1, manual: false)
                var stream = animalRNG(hen.id, 7)
                // Preserve the established brooding stream's initial laying draw.
                if stream.nextUnit() < Balance.eggLayChance {
                    _ = Int.random(in: 0..<Balance.minutesPerDay, using: &stream)
                }
                let candidates = world.coops[c].eggs.filter { $0.broodyHenID == nil && $0.blockedByHenID == nil && $0.motherID != hen.id }.sorted { $0.id < $1.id }
                if !world.coops[c].eggs.contains(where: { $0.broodyHenID == hen.id }),
                   !candidates.isEmpty, stream.nextUnit() < Balance.broodyChance {
                    let egg = candidates[Int.random(in: candidates.indices, using: &stream)]
                    if let i = world.coops[c].eggs.firstIndex(where: { $0.id == egg.id }) {
                        world.coops[c].eggs[i].broodyHenID = hen.id
                        world.coops[c].eggs[i].hatchDay = world.day + Balance.broodDays
                        emit(.coopLifecycle, severity: .low, details: coopFacts(c, action: "incubated", eggID: egg.id, animalID: hen.id, animalName: hen.name))
                    }
                }
            }
            scheduleCoopCollections(c, futureOnly: false)
        }
        keepBroodingFamiliesInside()
    }

    func keepBroodingFamiliesInside() {
        for c in world.coops.indices {
            let inside = world.coops[c].broodingFamilyIDs.union(
                (world.coops[c].insideLayingGroups ?? []).flatMap(\.animalIDs))
            guard !inside.isEmpty, var groups = world.coops[c].foragingGroups else { continue }
            for i in groups.indices {
                groups[i].animalIDs.removeAll { inside.contains($0) }
            }
            groups.removeAll { $0.animalIDs.isEmpty }
            world.coops[c].foragingGroups = groups
            if groups.isEmpty { world.coops[c].nextForagingMoveMinute = nil }
        }
    }

    func scheduleManualHen(coopIndex c: Int, id: ID) {
        prepareChickenLaying(c)
        rollChickenLaying(c, henID: id, day: world.day, manual: true)
        rollChickenLaying(c, henID: id, day: world.day + 1, manual: false)
        advanceChickenNests(c, advanceTravel: false)
    }

    func scheduleCoopCollections(_ c: Int, futureOnly: Bool) {
        // D-970: children and adults get the same independent attempt.
        let residents = world.people.filter { !$0.isDead && $0.homeID != nil }.map(\.id).sorted()
        var stream = animalRNG(world.coops[c].buildingID, 8)
        world.coops[c].collections = residents.compactMap { id in
            guard stream.nextUnit() < 0.5 else { return nil }
            let minute = Int.random(in: Balance.workStartMinute..<Balance.dinnerMinute, using: &stream)
            guard !futureOnly || minute > world.minute else { return nil }
            return .init(id: id, minute: minute)
        }
    }

    /// D-501: coops of any size forage; chicks stay at their mother's location.
    func beginChickenForaging() {
        let houses = world.houses.sorted { $0.id < $1.id }
        for c in world.coops.indices {
            beginChickenForaging(coopIndex: c, houses: houses)
        }
    }

    func beginChickenForaging(coopIndex c: Int) {
        beginChickenForaging(coopIndex: c, houses: world.houses.sorted { $0.id < $1.id })
    }

    func beginChickenForaging(coopIndex c: Int, houses: [World.House]) {
            let travelling = (world.coops[c].foragingGroups ?? []).filter { $0.nestJourney != nil }
            let inside = world.coops[c].broodingFamilyIDs.union(
                (world.coops[c].insideLayingGroups ?? []).flatMap(\.animalIDs))
                .union((world.coops[c].layingPlans ?? []).filter { $0.visitStart != nil }.map(\.henID))
                .union(travelling.flatMap(\.animalIDs))
            let animals = world.coops[c].animals.filter { !inside.contains($0.id) }.sorted { $0.id < $1.id }
            guard !animals.isEmpty else {
                world.coops[c].foragingGroups = travelling; world.coops[c].nextForagingMoveMinute = nil; return
            }
            guard let coopPosition = world.buildings.first(where: { $0.id == world.coops[c].buildingID })?.position else {
                world.coops[c].foragingGroups = []; world.coops[c].nextForagingMoveMinute = nil; return
            }
            var groups: [World.ChickenGroup] = []
            var assigned = Set<ID>()
            func foragePoint(for id: ID) -> GridPoint? {
                var stream = animalRNG(id, 9)
                let radius = Balance.chickenForageRadius
                let blocked = blockedCells
                func reachablePoint(near center: GridPoint) -> GridPoint? {
                    let candidates = (-radius...radius).flatMap { x in
                        (-radius...radius).map { y in
                            GridPoint(x: center.x + x, y: center.y + y)
                        }
                    }.filter { !blocked.contains($0) }
                    if !candidates.isEmpty {
                        let selectedPoint = candidates[Int.random(in: candidates.indices, using: &stream)]
                        func reachable(_ point: GridPoint) -> Bool {
                            animalRoute(center, point, prefersHouses: false) != nil &&
                            animalRoute(coopPosition, point, prefersHouses: false) != nil
                        }
                        if reachable(selectedPoint) {
                            return selectedPoint
                        }
                        if let reachable = candidates.first(where: reachable) {
                            return reachable
                        }
                    }
                    return nil
                }
                if !houses.isEmpty {
                    let selected = Int.random(in: houses.indices, using: &stream)
                    for index in [selected] + houses.indices.filter({ $0 != selected }) {
                        if let point = reachablePoint(near: houses[index].position) { return point }
                    }
                }
                // D-498: if no house area is reachable, use the same radius
                // around the coop; if that also fails, all birds stay inside.
                return reachablePoint(near: coopPosition)
            }
            for bird in animals where bird.kind != .chick {
                let chicks = animals.filter { $0.kind == .chick && $0.motherID == bird.id }
                let family = [bird.id] + chicks.map(\.id)
                assigned.formUnion(family)
                if family.count <= Balance.chickenGroupMaximum,
                   let open = groups.firstIndex(where: { $0.animalIDs.count + family.count <= Balance.chickenGroupMaximum }) {
                    groups[open].animalIDs.append(contentsOf: family)
                } else {
                    guard let point = foragePoint(for: bird.id) else {
                        world.coops[c].foragingGroups = []; world.coops[c].nextForagingMoveMinute = nil; return
                    }
                    groups.append(.init(animalIDs: family, position: point))
                }
            }
            for bird in animals where !assigned.contains(bird.id) {
                // D-427 Q25: distance from the coop; lowest group first on ties.
                let henGroups = groups.indices.filter { g in
                    groups[g].animalIDs.contains { id in animals.contains { $0.id == id && $0.kind == .hen } }
                }
                func distance(_ p: GridPoint) -> Int { max(abs(p.x - coopPosition.x), abs(p.y - coopPosition.y)) }
                let nearest = henGroups.min { a, b in
                    let da = distance(groups[a].position), db = distance(groups[b].position)
                    return da != db ? da < db : a < b
                }
                if bird.kind == .chick, let nearest {
                    groups[nearest].animalIDs.append(bird.id)
                } else if bird.kind == .chick,
                          let open = groups.firstIndex(where: { group in
                              group.animalIDs.count < Balance.chickenGroupMaximum &&
                              group.animalIDs.allSatisfy { id in
                                  animals.contains { $0.id == id && $0.kind == .chick }
                              }
                          }) {
                    groups[open].animalIDs.append(bird.id)
                } else {
                    guard let point = foragePoint(for: bird.id) else {
                        world.coops[c].foragingGroups = []
                        world.coops[c].nextForagingMoveMinute = nil
                        return
                    }
                    groups.append(.init(animalIDs: [bird.id], position: point))
                }
            }
            for i in groups.indices {
                groups[i].leaderID = ordinaryChickenLeader(c, group: groups[i])
            }
            world.coops[c].foragingGroups = travelling + groups
            scheduleChickenMove(c)
    }

}

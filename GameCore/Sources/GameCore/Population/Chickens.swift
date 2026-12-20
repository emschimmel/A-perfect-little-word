import Foundation

struct ChickenNestRouteKey: Hashable {
    let start: GridPoint
    let end: GridPoint
}

/// A manual addition specifies a mother only for a chick.
public enum CoopAnimalAddition: Equatable, Sendable {
    case rooster
    case hen
    case chick(motherID: ID)
}

public enum CoopAnimalActionError: Error, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case coopNotFound
    case animalNotFound
    case invalidName
    case coopFull
    case roosterAlreadyPresent
    case motherNotFound
    case idExhausted
    case nameUnavailable
}

/// Reasons a D-499 player-requested coop could not be added.
public enum ChickenCoopActionError: Error, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case noSpace
    case maximumCoopsReached
    case starterCoopCannotBeRemoved
    case coopNotFound
    case idExhausted
    case nameUnavailable
}

extension World {
    struct Chicken: Codable, Sendable {
        enum Kind: String, Codable, Sendable { case rooster, hen, chick }
        var id: ID
        var name: String
        var kind: Kind
        var motherID: ID? = nil
        var birthDay: Int? = nil
        var birthMinute: Int? = nil
        var layRollThroughDay: Int? = nil
        var broodyNestBox: Int? = nil
    }
    struct Egg: Codable, Sendable {
        var id: ID
        var motherID: ID
        var broodyHenID: ID? = nil
        var hatchDay: Int? = nil
        var blockedByHenID: ID? = nil
    }
    struct ChickenGroup: Codable, Sendable {
        var animalIDs: [ID]
        var position: GridPoint
        var movedFrom: GridPoint? = nil   // D-428: derived walking display of the latest one-cell move
        var movedAtMinute: Int? = nil
        /// D-595 display pace of the latest move; absent for moves saved before D-595 (D-392 pace).
        var movedPace: Double? = nil
        var leaderID: ID? = nil
        var nestJourney: AnimalJourney? = nil
        var nestTargetHenID: ID? = nil
        var nestTargetDueMinute: Int? = nil
    }
    struct Coop: Codable, Sendable {
        var buildingID: ID
        var animals: [Chicken]
        var eggs: [Egg] = []
        var laySchedule: [ChickenSchedule] = []
        var collections: [ChickenSchedule] = []
        var foragingGroups: [ChickenGroup]? = nil
        var nextForagingMoveMinute: Int? = nil
        // A newly added coop may already be scheduled before the first tick.
        // Optional for compatibility with existing saved worlds.
        var manuallyScheduledDay: Int? = nil
        var foodStock: Int? = nil
        var foodInventory: FoodInventory? = nil
        var layingPlans: [ChickenLayingPlan]? = nil
        var insideLayingGroups: [ChickenGroup]? = nil

        var broodingFamilyIDs: Set<ID> {
            let hens = Set(eggs.compactMap(\.broodyHenID))
            return hens.union(animals.filter {
                $0.kind == .chick && $0.motherID.map(hens.contains) == true
            }.map(\.id))
        }
    }
    struct ChickenSchedule: Codable, Sendable {
        var id: ID
        var minute: Int
    }
    struct ChickenLayingPlan: Codable, Sendable {
        var henID: ID
        var dueMinute: Int
        var visitStart: Int? = nil
        var nestBox: Int? = nil
    }
}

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

    private func chickenCoopRemovalIndex(_ id: ID) throws -> Int {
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

    private func coopActionIndex(_ coopID: ID) throws -> Int {
        guard !world.gameOver else { throw CoopAnimalActionError.gameOver }
        guard world.failure == nil else { throw CoopAnimalActionError.simulationFailed }
        guard let index = world.coops.firstIndex(where: { $0.buildingID == coopID }),
              world.buildings.contains(where: { $0.id == coopID && $0.type == .chickenCoop }) else {
            throw CoopAnimalActionError.coopNotFound
        }
        return index
    }

    private func coopAdditionCandidate(coopID: ID, animal: CoopAnimalAddition) throws -> (Int, String) {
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

    private func coopRemovalCandidate(coopID: ID, animalID: ID) throws -> (Int, World.Chicken) {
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

    private func emitCoopAnimalAction(_ c: Int, action: String, bird: World.Chicken) {
        var facts = [EventFact(key: "action", text: action, number: nil, entityID: nil),
                     EventFact(key: "animal", text: bird.name, number: nil, entityID: bird.id)]
        if let building = world.buildings.first(where: { $0.id == world.coops[c].buildingID }) {
            facts += buildingFacts(building)
        }
        emit(.coopLifecycle, severity: .low, details: facts)
    }

    private func refreshManualCoopGroups(_ c: Int) {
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

    private func matureChicks(_ c: Int) {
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

    private func reconcileCoopCapacity(_ c: Int) {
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

    private func scheduleManualHen(coopIndex c: Int, id: ID) {
        prepareChickenLaying(c)
        rollChickenLaying(c, henID: id, day: world.day, manual: true)
        rollChickenLaying(c, henID: id, day: world.day + 1, manual: false)
        advanceChickenNests(c, advanceTravel: false)
    }

    private func scheduleCoopCollections(_ c: Int, futureOnly: Bool) {
        let adults = world.people.filter { !$0.isDead && $0.kind == .adult && $0.homeID != nil }.map(\.id).sorted()
        var stream = animalRNG(world.coops[c].buildingID, 8)
        world.coops[c].collections = adults.compactMap { id in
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

    private func beginChickenForaging(coopIndex c: Int) {
        beginChickenForaging(coopIndex: c, houses: world.houses.sorted { $0.id < $1.id })
    }

    private func beginChickenForaging(coopIndex c: Int, houses: [World.House]) {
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
    private func prepareChickenLaying(_ c: Int) {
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
    private func rollChickenLaying(_ c: Int, henID: ID, day: Int, manual: Bool) {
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

    private func ordinaryChickenLeader(_ c: Int, group: World.ChickenGroup) -> ID? {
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
    private func assignBroodyNests(_ c: Int) {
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

    private func advanceChickenNests(_ c: Int, advanceTravel: Bool = true) {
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

    func migrateChickenNestSchedulesIfNeeded() {
        for c in world.coops.indices where world.coops[c].layingPlans == nil {
            prepareChickenLaying(c)
            for hen in world.coops[c].animals.filter({ $0.kind == .hen }).sorted(by: { $0.id < $1.id }) {
                rollChickenLaying(c, henID: hen.id, day: world.day, manual: false)
                rollChickenLaying(c, henID: hen.id, day: world.day + 1, manual: false)
            }
            advanceChickenNests(c, advanceTravel: false)
        }
    }

    func beginChickenNestVisitsAtCurrentTime() {
        for c in world.coops.indices { advanceChickenNests(c, advanceTravel: false) }
    }

    func advanceCoops() {
        for c in world.coops.indices {
            matureChicks(c)
            guard world.failure == nil else { return }
        }
        keepBroodingFamiliesInside()
        for c in world.coops.indices {
            prepareChickenLaying(c)
            for hen in world.coops[c].animals.filter({ $0.kind == .hen }).sorted(by: { $0.id < $1.id }) {
                rollChickenLaying(c, henID: hen.id, day: world.day, manual: false)
                rollChickenLaying(c, henID: hen.id, day: world.day + 1, manual: false)
            }
            advanceChickenNests(c)
        }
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
            for c in world.coops.indices {
                world.coops[c].foragingGroups?.removeAll { $0.nestJourney == nil }
                world.coops[c].nextForagingMoveMinute = nil
            }
        }
        for c in world.coops.indices {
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
        let eggs = world.coops[c].eggs.filter { $0.broodyHenID == nil && $0.blockedByHenID == nil }.sorted { $0.id < $1.id }.prefix(Balance.eggsPerCollection)
        let ids = Set(eggs.map(\.id))
        let coopFood = world.coops[c].foodStock ?? 0
        guard coopFood >= 0 else {
            world.simulationError = "Invalid chicken coop food stock."
            return
        }
        let taken = min(coopFood, Balance.coopFoodPerCollection)
        let (eggFood, eggOverflow) = ids.count.multipliedReportingOverflow(by: Balance.eggFood)
        let (amount, overflow) = eggFood.addingReportingOverflow(taken)
        let (newFood, houseOverflow) = world.houses[home].food.addingReportingOverflow(amount)
        let houseFoods = (world.houses[home].foodInventory ?? .distributed(world.houses[home].food))
            .reconciled(to: world.houses[home].food)
        let coopFoods = (world.coops[c].foodInventory ?? FoodInventory(amounts: coopFood > 0
            ? [FoodAmount(kind: .chickenLegs, quantity: coopFood)] : []))
            .reconciled(to: coopFood, addingMissingAs: .chickenLegs)
        guard !eggOverflow, !overflow, !houseOverflow,
              var updatedHouseFoods = houseFoods, var updatedCoopFoods = coopFoods,
              updatedCoopFoods.amounts.allSatisfy({ $0.kind == .chickenLegs }),
              updatedCoopFoods.remove(taken, of: .chickenLegs),
              updatedHouseFoods.add(taken, of: .chickenLegs),
              updatedHouseFoods.add(eggFood, of: .eggs) else {
            world.simulationError = "Chicken coop collection exceeds food capacity."
            return
        }
        world.houses[home].food = newFood
        world.houses[home].foodInventory = updatedHouseFoods
        world.coops[c].foodStock = coopFood - taken
        world.coops[c].foodInventory = updatedCoopFoods
        world.coops[c].eggs.removeAll { ids.contains($0.id) }
        for egg in eggs {
            emit(.coopLifecycle, severity: .low, person: world.people[i], details: coopFacts(c, action: "collected", eggID: egg.id))
        }
        send(i, to: world.houses[home].position, purpose: .home)
    }
}

import Foundation

/// Failures from the per-game scavenger-hunt setting.
public enum ScavengerHuntSettingError: Error, Equatable, Sendable {
    case gameOver, simulationFailed
    /// Retained for the unsupported generic action-completion API.
    case generationUnavailable
}

/// Successful settlement, suitable for the Walk-mode reward popup.
public struct ScavengerHuntSearchReward: Equatable, Sendable {
    public let questID: ID
    public let searchItemID: ID
    public let kind: VisitorItemKind
    public let quantity: Int
}

public enum ScavengerHuntSearchCompletionError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, generationUnavailable
    case disabled, notDaylight, itemUnavailable, invalidQuestState
    case placementProofUnavailable, inventoryUnavailable, invalidInventory
    case invalidReward, idExhausted
}

/// Quest categories fixed by D-625/D-627.
public enum ScavengerHuntQuestKind: String, Codable, Equatable, Sendable {
    case collect
    case doAction
    case find
}

/// Persisted quest definition and completion/reward state.
///
/// Find quests use `searchItemID`; collect quests use `itemKind` and may
/// optionally target a specific source. Action quests use `targetID`.
public struct ScavengerHuntQuestState: Codable, Equatable, Sendable, Identifiable {
    public var id: ID
    public var kind: ScavengerHuntQuestKind
    public var displayKey: String
    public var targetID: ID?
    public var targetKey: String?
    public var itemKind: VisitorItemKind?
    public var searchItemID: ID?
    public var isCompleted: Bool
    public var rewardGranted: Bool
    public var rewardKind: VisitorItemKind?
    public var rewardQuantity: Int?
}

/// Persisted hidden-object position and collection state for a hunt day.
/// `buildingID` and `floor` distinguish an interior placement. Interior
/// positions use the building scene's local x/z coordinates.
public struct ScavengerSearchItemState: Codable, Equatable, Sendable, Identifiable {
    public var id: ID
    public var kindKey: String
    public var position: GridPoint?
    public var buildingID: ID?
    public var isCollected: Bool
    public var floor: Int? = nil
}

/// Exact-save state for one daily hunt. Blocked generation is represented by
/// an empty quest/object list plus the reasons generation was refused.
public struct ScavengerHuntDayState: Codable, Equatable, Sendable {
    public var day: Int
    public var quests: [ScavengerHuntQuestState]
    public var searchItems: [ScavengerSearchItemState]
    public var generationBlockers: [ScavengerHuntBlocker]
}

public struct ScavengerHuntActionReward: Equatable, Sendable {
    public let questID: ID
    public let kind: VisitorItemKind
    public let quantity: Int
}

/// An earned reward held outside the backpack until its popup has finished.
public struct ScavengerHuntPendingReward: Codable, Equatable, Sendable {
    public let questID: ID
    public let kind: VisitorItemKind
    public let quantity: Int
    public let items: [VisitorItem]
}

/// Reasons a daily generation was blocked, including legacy values retained
/// for decoding earlier saves.
public enum ScavengerHuntBlocker: String, Codable, Equatable, Sendable {
    /// There is no integrated source of truth proving complete scene geometry
    /// and every viewport-dependent start position against the rendered map.
    case completeSceneGeometryAndWalkStartSetNotProven
    /// GameCore cannot yet construct the complete outdoor Walk geometry from
    /// the world, and the App still uses SceneKit-derived collision.
    case sharedOutdoorGeometryNotIntegrated
    /// Retained for decoding previously saved blocker records.
    case placementMapExpiresOnClockAdvance
    /// Search object appearance and visibility cannot yet be validated by
    /// the shared model or rendered/collected by the App.
    case searchObjectPresentationNotIntegrated
    /// D-627 permits interior placements, but no shared indoor placement and
    /// reachability model is installed.
    case interiorPlacementNotIntegrated
    /// A clear, reachable position alone does not establish visibility,
    /// non-confusion, object size, or Walk click/collection reach.
    case searchObjectPlacementEligibilityNotProven
    /// The current supported action families do not all expose their actual
    /// availability and success boundaries to the engine.
    case actionEligibilityAndCompletionNotIntegrated
    /// Telephone context, bell and animal interaction availability and
    /// completion are currently App-owned rather than engine-owned.
    case appOwnedActionEligibilityAndSuccess
    /// Daily quest generation, reward grant and exact-save state are not wired.
    case questLifecycleAndSettlementNotIntegrated
}

struct ScavengerLocation: Hashable {
    let position: GridPoint
    let buildingID: ID?
    let floor: Int?
}

private struct ScavengerLocationGroup: Hashable {
    let buildingID: ID?
    let floor: Int?
}

private func scavengerDailyCandidates(from shuffled: [ScavengerLocation], limit: Int) -> [ScavengerLocation] {
    guard limit > 0 else { return [] }
    var groups: Set<ScavengerLocationGroup> = []
    var selected: [ScavengerLocation] = []
    var selectedLocations: Set<ScavengerLocation> = []
    if let outdoor = shuffled.first(where: { $0.buildingID == nil }) {
        groups.insert(ScavengerLocationGroup(buildingID: nil, floor: nil))
        selectedLocations.insert(outdoor)
        selected.append(outdoor)
        if selected.count == limit { return selected }
    }
    for candidate in shuffled {
        let group = ScavengerLocationGroup(buildingID: candidate.buildingID, floor: candidate.floor)
        if groups.insert(group).inserted && selectedLocations.insert(candidate).inserted {
            selected.append(candidate)
            if selected.count == limit { return selected }
        }
    }
    for candidate in shuffled where selectedLocations.insert(candidate).inserted {
        selected.append(candidate)
        if selected.count == limit { break }
    }
    return selected
}

extension GameEngine {
    private func scavengerSupportsWorkplace(_ type: BuildingType) -> Bool {
        switch type {
        case .woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice,
             .woodWorker, .stoneMasonry, .forge:
            return true
        default:
            return false
        }
    }

    func scavengerInteriorCandidates(reachable: Set<GridPoint>) -> [ScavengerLocation] {
        func nearStart(_ position: GridPoint) -> Bool {
            (-1...1).contains { dy in
                (-1...1).contains { dx in
                    let (x, ox) = position.x.addingReportingOverflow(dx)
                    let (y, oy) = position.y.addingReportingOverflow(dy)
                    return !ox && !oy && reachable.contains(GridPoint(x: x, y: y))
                }
            }
        }
        var candidates: [ScavengerLocation] = []
        for house in world.houses.sorted(by: { $0.id < $1.id }) where nearStart(house.position) {
            let floors = Balance.houseCapacity(level: house.level) > 3 ? 3 : 2
            for floor in 0..<floors {
                for x in -3...3 {
                    candidates.append(.init(position: GridPoint(x: x, y: 2), buildingID: house.id, floor: floor))
                }
            }
        }
        for building in world.buildings.sorted(by: { $0.id < $1.id })
            where scavengerSupportsWorkplace(building.type) && nearStart(building.position) {
            for z in [0, 3] {
                candidates.append(.init(position: GridPoint(x: -5, y: z), buildingID: building.id, floor: 0))
            }
        }
        return candidates
    }

    /// The allocator must be ahead of every live ID involved in these actions.
    func scavengerAllocatorIsValid() -> Bool {
        var ids = sharedVisitorWorldIDs(world)
        ids += (world.visitorInventory ?? []).map(\.id)
        ids += (world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
        ids += (world.pendingRemoteScavengerHuntSearchSettlements ?? []).map(\.localRewardQuestID)
        if case .crafting(let action) = world.visitorAction {
            ids += action.reservedInputs.map(\.id)
        }
        if let stable = world.castleStable { ids += stable.horseIDs + [stable.keeperID] }
        ids += [world.firstMarketProject?.building.id].compactMap { $0 }
        ids += world.allConstructionProjects.map(\.building.id)
        if let day = world.scavengerHuntState {
            ids += day.quests.map(\.id) + day.searchItems.map(\.id)
        }
        return world.nextID > 0 && ids.allSatisfy { $0 > 0 && $0 < world.nextID }
    }

    /// Stable, ordered current placement blockers. No RNG or world changes.
    public var scavengerHuntBlockers: [ScavengerHuntBlocker] {
        currentScavengerPlacementProof() == nil ? [.completeSceneGeometryAndWalkStartSetNotProven] : []
    }

    /// Enabling never generates a day. The next 07:00 transition does so.
    @discardableResult
    public func setScavengerHuntEnabled(_ enabled: Bool) -> Result<Void, ScavengerHuntSettingError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if world.scavengerHuntEnabled != enabled {
            world.scavengerHuntEnabled = enabled
            world.scavengerHuntState = nil
        }
        return .success(())
    }

    private var canRetryBlockedScavengerHuntGeneration: Bool {
        world.scavengerHuntEnabled == true && !world.gameOver && world.failure == nil &&
            world.minute >= Balance.sunriseMinute && world.minute < Balance.sunsetMinute &&
            world.scavengerHuntState?.day == world.day &&
            world.scavengerHuntState?.generationBlockers == [.completeSceneGeometryAndWalkStartSetNotProven]
    }

    /// Opaque equality key for throttling App projection recovery. The App
    /// also keys on the game, day and its own presentation inputs.
    public var scavengerHuntRecoveryGeometryKey: Data? {
        guard canRetryBlockedScavengerHuntGeneration ||
                (scavengerBoundaryHasUnavailableItems && currentScavengerPlacementProof() == nil)
        else { return nil }
        return outdoorWalkPlacementWorldState(closedBridge: true)
    }

    /// Runs at 07:00 or after installation of a current recovery projection.
    /// Failure records a blocked day without consuming RNG or IDs.
    func resolveScavengerHuntSunrise() {
        guard world.scavengerHuntEnabled == true else { return }
        if let existing = world.scavengerHuntState, existing.day == world.day {
            guard canRetryBlockedScavengerHuntGeneration else { return }
        }
        func blocked(_ reason: ScavengerHuntBlocker) {
            world.scavengerHuntState = .init(day: world.day, quests: [],
                                             searchItems: [], generationBlockers: [reason])
        }
        let proof = currentScavengerPlacementProof()
        let count = Balance.scavengerDailyQuestCount
        guard scavengerAllocatorIsValid(),
              let minimumIDs = ID(exactly: count),
              world.nextID <= ID.max - minimumIDs else {
            blocked(.questLifecycleAndSettlementNotIntegrated)
            return
        }
        // Keep order previews outside the larger selection frame to limit stack use.
        let callable = proof?.telephoneAvailable == true
            ? world.people.filter { !$0.isDead && $0.kind == .adult }.map(\.id).sorted()
            : []
        let homeOrders = callable.filter {
            if case .success = visitorSendResidentHomePreview(residentID: $0) { return true }
            return false
        }
        var workOrders: [(residentID: ID, option: ResidentWorkInstructionOption)] = []
        for residentID in callable {
            guard case .success(let options) = residentWorkInstructionOptions(residentID: residentID) else { continue }
            for option in options {
                let preview = GameEngine(world: world)
                preview.world = world
                if case .success(let result) = preview.issueResidentWorkInstruction(residentID: residentID, option: option),
                   result.outcome == .ordered {
                    workOrders.append((residentID, option))
                }
            }
        }
        generateScavengerHuntDay(proof: proof, callable: callable,
                                  homeOrders: homeOrders, workOrders: workOrders)
    }

    private func generateScavengerHuntDay(
        proof: ScavengerPlacementProof?, callable initialCallable: [ID], homeOrders initialHomeOrders: [ID],
        workOrders initialWorkOrders: [(residentID: ID, option: ResidentWorkInstructionOption)]
    ) {
        func blocked(_ reason: ScavengerHuntBlocker) {
            world.scavengerHuntState = .init(day: world.day, quests: [],
                                             searchItems: [], generationBlockers: [reason])
        }
        let count = Balance.scavengerDailyQuestCount
        var callable = initialCallable
        var homeOrders = initialHomeOrders
        var workOrders = initialWorkOrders
        let idLimitedFindCount = Int(min(ID(count), ID.max - world.nextID - ID(count)))
        var rng = world.rng
        let reachable = Set(proof?.candidates ?? [])
        func nearStart(_ position: GridPoint) -> Bool {
            guard proof != nil else { return true }
            return (-1...1).contains { dy in
                (-1...1).contains { dx in
                    let (x, ox) = position.x.addingReportingOverflow(dx)
                    let (y, oy) = position.y.addingReportingOverflow(dy)
                    return !ox && !oy && reachable.contains(GridPoint(x: x, y: y))
                }
            }
        }
        let village = world.roads + world.houses.map(\.position) +
            world.buildings.map(\.position) + [world.main.position] +
            (world.trainStation.map { [$0.position] } ?? [])
        let minX = village.map(\.x).min()!, maxX = village.map(\.x).max()!
        let minY = village.map(\.y).min()!, maxY = village.map(\.y).max()!
        var candidates = (proof?.candidates ?? []).filter {
            (minX...maxX).contains($0.x) && (minY...maxY).contains($0.y)
        }.map { ScavengerLocation(position: $0, buildingID: nil, floor: nil) }
        if proof != nil { candidates += scavengerInteriorCandidates(reachable: reachable) }
        candidates.shuffle(using: &rng)
        // A uniformly shuffled prefix can contain almost exclusively outdoor
        // cells, even when several distinct interior floors are available.
        let dailyCandidates = scavengerDailyCandidates(from: candidates, limit: Balance.scavengerDailyCandidateCount)
        var chosen: [ScavengerLocation] = []
        // An interior view can also show the outdoor map through its windows.
        // One outdoor item and one per interior floor therefore bound every
        // rendered Walk view to at most two, regardless of camera angle.
        for candidate in dailyCandidates where candidate.buildingID != nil {
            guard !chosen.contains(where: {
                $0.buildingID == candidate.buildingID && $0.floor == candidate.floor
            }) else { continue }
            chosen.append(candidate)
            if chosen.count == Balance.scavengerDailyPotentialPlacementCount { break }
        }
        if !chosen.isEmpty, let outdoor = dailyCandidates.first(where: { $0.buildingID == nil }) {
            chosen.insert(outdoor, at: min(1, chosen.count))
            if chosen.count > Balance.scavengerDailyPotentialPlacementCount { chosen.removeLast() }
        }
        let maximumFindCount = count / Balance.scavengerMaximumFindDenominator *
            Balance.scavengerMaximumFindNumerator +
            count % Balance.scavengerMaximumFindDenominator * Balance.scavengerMaximumFindNumerator /
            Balance.scavengerMaximumFindDenominator
        let placementCapacity = min(chosen.count, idLimitedFindCount, maximumFindCount,
                                    proof?.presentations.count ?? 0)
        var presentations = proof?.presentations ?? []
        presentations.shuffle(using: &rng)
        let prior = world.scavengerHuntState.flatMap { world.day > 0 && $0.day == world.day - 1 ? $0 : nil }
        let priorFindLabels = Set(prior?.quests.filter { $0.kind == .find }.map(\.displayKey) ?? [])
        func repeatsFindLabels(_ size: Int) -> Bool {
            priorFindLabels == Set(presentations.prefix(size).map(\.displayKey))
        }
        var resources: [VisitorItemKind] = []
        for object in world.gatherables.sorted(by: { $0.id < $1.id }) where nearStart(object.position) {
            let kind: VisitorItemKind?
            switch object.kind {
            case .tree: kind = .wood
            case .iron: kind = .iron
            case .stone: kind = .stone
            case .plant: kind = .food
            case .wildAnimal: kind = nil
            }
            if let kind, !resources.contains(kind) { resources.append(kind) }
        }
        let schoolID = world.buildings.first(where: { $0.type == .school && nearStart($0.position) })?.id
        var animals = snapshot.animals.filter {
            $0.kind != .cat && $0.kind != .mouse && $0.position.map(nearStart) == true
        }.map(\.id).sorted()
        var farmAnimals = world.buildings.filter {
            $0.type == .farmAnimals && $0.farmType?.buildingType == .farmAnimals && nearStart($0.position)
        }.sorted { $0.id < $1.id }.flatMap { building in
            guard let type = building.farmType else { return [(buildingID: ID, type: FarmType, index: Int)]() }
            return (0..<3).map { (buildingID: building.id, type: type, index: $0) }
        }
        var gifts: [(residentID: ID, kind: VisitorItemKind, requiresCraft: Bool)] = []
        if proof?.telephoneAvailable == true, let inventory = world.visitorInventory {
            let kinds = Set(inventory.map(\.kind))
            let skills = world.visitorSkillProgress ?? VisitorSkillProgress()
            let craftable = VisitorCraftingProduct.allCases.filter { product in
                guard !kinds.contains(product.itemKind),
                      skills.level(product.visitorSkill) >= product.minimumSkill,
                      world.mainLevel >= Balance.starterLevel else { return false }
                if product.inputKind == .wood,
                   skills.level(product.visitorSkill) > Balance.woodworkingNailThreshold,
                   !kinds.contains(.nails) { return false }
                let inputCount = inventory.lazy.filter { $0.kind == product.inputKind }.count
                let daylightRemaining = Balance.sunsetMinute - world.minute
                return world.buildings.contains { building in
                    guard building.type == product.buildingType, nearStart(building.position),
                          let rate = WorkRules.output(.craft, effectiveSkill: skills.level(product.visitorSkill),
                                                      buildingLevel: building.level,
                                                      mainBuildingLevel: world.mainLevel),
                          rate > 0 else { return false }
                    let craftMinutes = (Balance.visitorCraftingBatchMinutes - 1) / rate + 1
                    let required = (Balance.craftingInputPerWorker * craftMinutes +
                                    Balance.visitorCraftingBatchMinutes - 1) / Balance.visitorCraftingBatchMinutes
                    guard inputCount >= required ||
                            (resources.contains(product.inputKind) &&
                             inputCount + Balance.visitorGatheringYield >= required) else { return false }
                    // Gathering uses real time even when paused (D-573);
                    // settlement must occur before sunset, not at sunset.
                    return craftMinutes < daylightRemaining
                }
            }
            for person in world.people.filter({ !$0.isDead && $0.kind == .adult }).sorted(by: { $0.id < $1.id }) {
                guard let house = world.houses.first(where: { $0.id == person.homeID }) else { continue }
                let missing = house.missingVisitorItemKinds
                for kind in missing where kinds.contains(kind) {
                    gifts.append((person.id, kind, false))
                }
                for product in craftable where missing.contains(product.itemKind) {
                    gifts.append((person.id, product.itemKind, true))
                }
            }
        }
        let nonFindCapacity = resources.count + (schoolID == nil ? 0 : count) +
            callable.count + Set(gifts.map(\.residentID)).count + animals.count +
            homeOrders.count + Set(workOrders.map(\.residentID)).count +
            Set(farmAnimals.map(\.buildingID)).count
        guard placementCapacity + nonFindCapacity >= count else {
            blocked(.completeSceneGeometryAndWalkStartSetNotProven)
            return
        }
        var findCount = min(Balance.scavengerMinimumFindCount, placementCapacity, count)
        var collectKinds: [VisitorItemKind] = []
        var bellCount = 0
        var calledResidents: [ID] = []
        var selectedGifts: [(residentID: ID, kind: VisitorItemKind, requiresCraft: Bool)] = []
        var selectedAnimals: [ID] = []
        var selectedHomeOrders: [ID] = []
        var selectedWorkOrders: [(residentID: ID, option: ResidentWorkInstructionOption)] = []
        var selectedFarmAnimals: [(buildingID: ID, type: FarmType, index: Int)] = []
        for index in findCount..<count {
            let remainingAfterChoice = count - index - 1
            let remainingNonFind = resources.count + (schoolID == nil ? 0 : count - bellCount) +
                callable.count + Set(gifts.map(\.residentID)).count + animals.count +
                homeOrders.count + Set(workOrders.map(\.residentID)).count +
                Set(farmAnimals.map(\.buildingID)).count
            let remainingFind = placementCapacity - findCount
            var choices: [ScavengerHuntQuestKind] = []
            if remainingFind > 0, remainingFind - 1 + remainingNonFind >= remainingAfterChoice {
                choices.append(.find)
            }
            let canUseNonFind = remainingNonFind > 0 &&
                remainingFind + remainingNonFind - 1 >= remainingAfterChoice
            if canUseNonFind && !resources.isEmpty { choices.append(.collect) }
            if canUseNonFind && (schoolID != nil || !callable.isEmpty || !gifts.isEmpty ||
                !animals.isEmpty || !homeOrders.isEmpty || !workOrders.isEmpty || !farmAnimals.isEmpty) {
                choices.append(.doAction)
            }
            var choice = choices[Int.random(in: choices.indices, using: &rng)]
            // With exactly five available presentations, an all-find repeat
            // can only be made visibly different by an eligible non-find quest.
            if choice == .find, findCount == count - 1, presentations.count == count,
               choices.count > 1, repeatsFindLabels(count) {
                choices.removeAll { $0 == .find }
                choice = choices[Int.random(in: choices.indices, using: &rng)]
            }
            switch choice {
            case .find:
                findCount += 1
            case .collect:
                collectKinds.append(resources.remove(at: Int.random(in: resources.indices, using: &rng)))
            case .doAction:
                var kinds: [String] = []
                if schoolID != nil && bellCount == 0 { kinds.append("bell") }
                if !callable.isEmpty { kinds.append("call") }
                if !gifts.isEmpty { kinds.append("gift") }
                if !animals.isEmpty { kinds.append("animal") }
                if !homeOrders.isEmpty { kinds.append("home") }
                if !workOrders.isEmpty { kinds.append("work") }
                if !farmAnimals.isEmpty { kinds.append("farmAnimal") }
                if kinds.isEmpty, schoolID != nil { kinds.append("bell") }
                switch kinds[Int.random(in: kinds.indices, using: &rng)] {
                case "bell":
                    bellCount += 1
                case "call":
                    calledResidents.append(callable.remove(at: Int.random(in: callable.indices, using: &rng)))
                case "gift":
                    let gift = gifts.remove(at: Int.random(in: gifts.indices, using: &rng))
                    selectedGifts.append(gift)
                    gifts.removeAll { $0.residentID == gift.residentID }
                case "home":
                    selectedHomeOrders.append(homeOrders.remove(at: Int.random(in: homeOrders.indices, using: &rng)))
                case "work":
                    let order = workOrders.remove(at: Int.random(in: workOrders.indices, using: &rng))
                    selectedWorkOrders.append(order)
                    workOrders.removeAll { $0.residentID == order.residentID }
                case "farmAnimal":
                    let animal = farmAnimals.remove(at: Int.random(in: farmAnimals.indices, using: &rng))
                    selectedFarmAnimals.append(animal)
                    farmAnimals.removeAll { $0.buildingID == animal.buildingID }
                default:
                    selectedAnimals.append(animals.remove(at: Int.random(in: animals.indices, using: &rng)))
                }
            }
        }
        // A different find label changes the panel even if today's non-find
        // quests also repeat. The unused presentation is seeded by the shuffle.
        if findCount > 0, findCount < presentations.count, repeatsFindLabels(findCount) {
            presentations.swapAt(findCount - 1, findCount)
        }
        if findCount > 1, let prior,
           prior.searchItems.count == findCount,
           zip(chosen.prefix(findCount), presentations.prefix(findCount)).allSatisfy({ location, presentation in
               prior.searchItems.contains {
                   $0.position == location.position && $0.buildingID == location.buildingID &&
                       $0.floor == location.floor && $0.kindKey == presentation.kindKey
               }
           }) {
            presentations.swapAt(0, 1)
        }
        var quests: [ScavengerHuntQuestState] = []
        var items: [ScavengerSearchItemState] = []
        var nextID = world.nextID
        for index in 0..<findCount {
            let questID = nextID
            let itemID = nextID + 1
            nextID += 2
            let presentation = presentations[index]
            quests.append(.init(id: questID, kind: .find, displayKey: presentation.displayKey,
                                targetID: nil, targetKey: presentation.kindKey, itemKind: nil,
                                searchItemID: itemID, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            let location = chosen[index]
            items.append(.init(id: itemID, kindKey: presentation.kindKey,
                               position: location.position, buildingID: location.buildingID,
                               isCollected: false, floor: location.floor))
        }
        for kind in collectKinds {
            quests.append(.init(id: nextID, kind: .collect, displayKey: "hunt.quest.collect",
                                targetID: nil, targetKey: nil, itemKind: kind,
                                searchItemID: nil, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            nextID += 1
        }
        if let schoolID {
            for _ in 0..<bellCount {
                quests.append(.init(id: nextID, kind: .doAction, displayKey: "hunt.quest.schoolBell",
                                    targetID: schoolID, targetKey: "schoolBell", itemKind: nil,
                                    searchItemID: nil, isCompleted: false, rewardGranted: false,
                                    rewardKind: nil, rewardQuantity: nil))
                nextID += 1
            }
        }
        for residentID in calledResidents {
            quests.append(.init(id: nextID, kind: .doAction, displayKey: "hunt.quest.call",
                                targetID: residentID, targetKey: "call", itemKind: nil,
                                searchItemID: nil, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            nextID += 1
        }
        for gift in selectedGifts {
            quests.append(.init(id: nextID, kind: .doAction,
                                displayKey: gift.requiresCraft ? "hunt.quest.makeAndGive" : "hunt.quest.give",
                                targetID: gift.residentID, targetKey: "gift", itemKind: gift.kind,
                                searchItemID: nil, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            nextID += 1
        }
        for animalID in selectedAnimals {
            quests.append(.init(id: nextID, kind: .doAction, displayKey: "hunt.quest.namedAnimal",
                                targetID: animalID, targetKey: "animal", itemKind: nil,
                                searchItemID: nil, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            nextID += 1
        }
        for residentID in selectedHomeOrders {
            quests.append(.init(id: nextID, kind: .doAction, displayKey: "hunt.quest.goHome",
                                targetID: residentID, targetKey: "goHome", itemKind: nil,
                                searchItemID: nil, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            nextID += 1
        }
        for order in selectedWorkOrders {
            quests.append(.init(id: nextID, kind: .doAction, displayKey: "hunt.quest.work",
                                targetID: order.residentID, targetKey: order.option.scavengerTargetKey,
                                itemKind: nil, searchItemID: nil, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            nextID += 1
        }
        for animal in selectedFarmAnimals {
            quests.append(.init(id: nextID, kind: .doAction, displayKey: "hunt.quest.farmAnimalAt",
                                targetID: animal.buildingID,
                                targetKey: "farmAnimal:\(animal.type.rawValue):\(animal.index)",
                                itemKind: nil, searchItemID: nil, isCompleted: false, rewardGranted: false,
                                rewardKind: nil, rewardQuantity: nil))
            nextID += 1
        }
        quests.shuffle(using: &rng)
        world.rng = rng
        world.nextID = nextID
        world.scavengerHuntState = ScavengerHuntDayState(
            day: world.day, quests: quests, searchItems: items, generationBlockers: []
        )
    }

    /// Only an already blocked daylight hunt can recover on installation.
    /// Enabling after sunrise still waits until the next sunrise (D-630).
    func retryBlockedScavengerHuntGenerationIfPossible() {
        guard canRetryBlockedScavengerHuntGeneration else { return }
        resolveScavengerHuntSunrise()
    }

    /// Called after the actual Walk bell interaction finishes ringing.
    public func completeScavengerSchoolBell(schoolID: ID)
        -> Result<ScavengerHuntActionReward?, ScavengerHuntSearchCompletionError> {
        guard world.buildings.contains(where: { $0.id == schoolID && $0.type == .school }) else {
            return .failure(.invalidQuestState)
        }
        return completeScavengerAction(targetID: schoolID, key: "schoolBell", itemKind: nil)
    }

    /// Called only after a successfully connected telephone conversation ends.
    public func completeScavengerCall(residentID: ID)
        -> Result<ScavengerHuntActionReward?, ScavengerHuntSearchCompletionError> {
        guard world.people.contains(where: { $0.id == residentID && !$0.isDead && $0.kind == .adult }) else {
            return .failure(.invalidQuestState)
        }
        return completeScavengerAction(targetID: residentID, key: "call", itemKind: nil)
    }

    /// Called after completing the outdoor Walk interaction with this chicken.
    public func completeScavengerAnimal(animalID: ID)
        -> Result<ScavengerHuntActionReward?, ScavengerHuntSearchCompletionError> {
        guard snapshot.animals.contains(where: {
            $0.id == animalID && $0.position != nil && $0.kind != .cat && $0.kind != .mouse
        }) else { return .failure(.invalidQuestState) }
        return completeScavengerAction(targetID: animalID, key: "animal", itemKind: nil)
    }

    public func completeScavengerFarmAnimal(buildingID: ID, farmType: FarmType, index: Int)
        -> Result<ScavengerHuntActionReward?, ScavengerHuntSearchCompletionError> {
        guard (0..<3).contains(index), farmType.buildingType == .farmAnimals,
              world.buildings.contains(where: {
            $0.id == buildingID && $0.type == .farmAnimals && $0.farmType == farmType
        }) else { return .failure(.invalidQuestState) }
        return completeScavengerAction(targetID: buildingID,
                                       key: "farmAnimal:\(farmType.rawValue):\(index)", itemKind: nil)
    }

    func completeScavengerAction(targetID: ID, key: String, itemKind: VisitorItemKind?)
        -> Result<ScavengerHuntActionReward?, ScavengerHuntSearchCompletionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.scavengerHuntEnabled == true,
              !WorldCalendar.isNight(minute: world.minute),
              var day = world.scavengerHuntState, day.day == world.day,
              day.generationBlockers.isEmpty else { return .success(nil) }
        let indices = day.quests.indices.filter {
            day.quests[$0].kind == .doAction && day.quests[$0].targetKey == key &&
            day.quests[$0].targetID == targetID && day.quests[$0].itemKind == itemKind &&
            !day.quests[$0].isCompleted && day.quests[$0].rewardKind == nil
        }
        guard let index = indices.first else { return .success(nil) }
        let quest = day.quests[index]
        guard !quest.rewardGranted, quest.rewardKind == nil, quest.rewardQuantity == nil,
              quest.searchItemID == nil else {
            return .failure(.invalidQuestState)
        }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        let ids = inventory.map(\.id)
        guard scavengerAllocatorIsValid(), Set(ids).count == ids.count else {
            return .failure(.invalidInventory)
        }
        let quantity = Balance.scavengerDoRewardFood
        guard let count = ID(exactly: quantity), world.nextID <= ID.max - count else {
            return .failure(.idExhausted)
        }
        let reward = (0..<quantity).map { VisitorItem(id: world.nextID + ID($0), kind: .food) }
        day.quests[index].rewardKind = .food
        day.quests[index].rewardQuantity = quantity
        world.nextID += count
        world.scavengerHuntPendingRewards = (world.scavengerHuntPendingRewards ?? []) +
            [.init(questID: quest.id, kind: .food, quantity: quantity, items: reward)]
        world.scavengerHuntState = day
        return .success(.init(questID: quest.id, kind: .food, quantity: quantity))
    }

    /// App callback only after a successful in-range Walk-mode click. The App
    /// owns Walk mode and hit testing; the engine checks the saved quest and
    /// atomically records the selected reward for later presentation.
    @discardableResult
    public func completeScavengerHuntSearchItem(id: ID)
        -> Result<ScavengerHuntSearchReward, ScavengerHuntSearchCompletionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.scavengerHuntEnabled == true else { return .failure(.disabled) }
        guard !WorldCalendar.isNight(minute: world.minute) else { return .failure(.notDaylight) }
        guard var day = world.scavengerHuntState, day.day == world.day,
              day.generationBlockers.isEmpty else { return .failure(.generationUnavailable) }
        let itemMatches = day.searchItems.indices.filter { day.searchItems[$0].id == id }
        guard itemMatches.count == 1, let itemIndex = itemMatches.first,
              !day.searchItems[itemIndex].isCollected else { return .failure(.itemUnavailable) }
        let matches = day.quests.indices.filter { day.quests[$0].searchItemID == id }
        guard matches.count == 1, let questIndex = matches.first,
              day.quests[questIndex].kind == .find, !day.quests[questIndex].isCompleted,
              !day.quests[questIndex].rewardGranted,
              day.quests[questIndex].rewardKind == nil, day.quests[questIndex].rewardQuantity == nil,
              day.searchItems[itemIndex].position != nil else { return .failure(.invalidQuestState) }
        let item = day.searchItems[itemIndex]
        if let buildingID = item.buildingID {
            guard let floor = item.floor else { return .failure(.itemUnavailable) }
            let validHouse = world.houses.contains {
                $0.id == buildingID && floor >= 0 &&
                    floor < (Balance.houseCapacity(level: $0.level) > 3 ? 3 : 2)
            }
            let validWorkplace = floor == 0 && world.buildings.contains {
                $0.id == buildingID && scavengerSupportsWorkplace($0.type)
            }
            guard validHouse || validWorkplace else {
                return .failure(.itemUnavailable)
            }
        } else if item.floor != nil {
            return .failure(.invalidQuestState)
        }
        // The Walk hit test checks the actual visible object and interaction
        // distance. A transient sunrise projection need not survive reloads
        // or later changes to the village.
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        let ids = inventory.map(\.id)
        guard scavengerAllocatorIsValid(),
              Set(ids).count == ids.count else { return .failure(.invalidInventory) }
        guard case .success(let eligible) = scavengerHuntEligibleFindRewards(), !eligible.isEmpty else {
            return .failure(.invalidReward)
        }
        var rng = world.rng
        let kind = eligible[Int.random(in: eligible.indices, using: &rng)]
        guard case .success(let quantity) = scavengerHuntFindRewardQuantity(for: kind),
              quantity > 0 else { return .failure(.invalidReward) }
        guard let count = ID(exactly: quantity), world.nextID > 0,
              world.nextID <= ID.max - count else { return .failure(.idExhausted) }
        let subtypes = CraftedProductSubtype.allCases.filter { $0.itemKind == kind }
        let subtype = subtypes.count > 1 ? subtypes[Int.random(in: subtypes.indices, using: &rng)] : subtypes.first
        let granted = (0..<quantity).map {
            VisitorItem(id: world.nextID + ID($0), kind: kind, craftedSubtype: subtype)
        }
        let questID = day.quests[questIndex].id
        day.quests[questIndex].rewardKind = kind
        day.quests[questIndex].rewardQuantity = quantity
        day.searchItems[itemIndex].isCollected = true
        world.rng = rng
        world.nextID += count
        world.scavengerHuntPendingRewards = (world.scavengerHuntPendingRewards ?? []) +
            [.init(questID: questID, kind: kind, quantity: quantity, items: granted)]
        world.scavengerHuntState = day
        reconcileScavengerBoundary()
        return .success(.init(questID: questID, searchItemID: id, kind: kind, quantity: quantity))
    }

    /// Settle only the head of the persisted queue. Repeated or stale callbacks
    /// cannot grant the same items twice, even across day or setting changes.
    @discardableResult
    public func settleScavengerHuntReward(questID: ID) -> Bool {
        guard var pending = world.scavengerHuntPendingRewards,
              let reward = pending.first, reward.questID == questID,
              (world.pendingRemoteScavengerHuntSearchSettlements ?? []).filter({
                  $0.localRewardQuestID == questID
              }).count <= 1,
              let inventory = world.visitorInventory,
              reward.quantity > 0, reward.items.count == reward.quantity,
              reward.items.allSatisfy({ $0.kind == reward.kind }),
              validVisitorItemIDs(reward.items, nextID: world.nextID),
              Set(inventory.map(\.id)).isDisjoint(with: reward.items.map(\.id)) else { return false }
        pending.removeFirst()
        if var day = world.scavengerHuntState,
           let index = day.quests.firstIndex(where: { $0.id == questID }) {
            day.quests[index].isCompleted = true
            day.quests[index].rewardGranted = true
            world.scavengerHuntState = day
        }
        world.visitorInventory!.append(contentsOf: reward.items)
        world.scavengerHuntPendingRewards = pending
        if let index = world.pendingRemoteScavengerHuntSearchSettlements?.firstIndex(where: {
            $0.localRewardQuestID == questID
        }) {
            world.pendingRemoteScavengerHuntSearchSettlements?[index].isReadyForDelivery = true
        }
        return true
    }

    /// Generic action completion is unavailable until action quests have
    /// their own successful completion boundaries.
    /// No reward is granted for an absent or merely asserted quest.
    @discardableResult
    public func completeScavengerHuntQuest(id: ID) -> Result<Void, ScavengerHuntSettingError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let state = world.scavengerHuntState,
              state.day == world.day,
              state.quests.contains(where: { $0.id == id }) else {
            return .failure(.generationUnavailable)
        }
        // A persisted or malformed state cannot cause a reward without the
        // D-637 success boundary.
        return .failure(.generationUnavailable)
    }
}

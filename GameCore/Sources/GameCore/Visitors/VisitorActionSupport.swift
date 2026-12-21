enum VisitorCommonPreconditionError: Error {
    case gameOver
    case simulationFailed
    case inventoryUnavailable

    var gatheringError: VisitorGatheringError {
        switch self {
        case .gameOver: .gameOver
        case .simulationFailed: .simulationFailed
        case .inventoryUnavailable: .inventoryUnavailable
        }
    }

    var craftingError: VisitorCraftingError {
        switch self {
        case .gameOver: .gameOver
        case .simulationFailed: .simulationFailed
        case .inventoryUnavailable: .inventoryUnavailable
        }
    }
}

func requireActiveGameAndInventory(_ world: World) -> Result<[VisitorItem], VisitorCommonPreconditionError> {
    if let issue = validateActiveGameAndInventory(world) { return .failure(issue) }
    return .success(world.visitorInventory!)
}

func validateActiveGameAndInventory(_ world: World) -> VisitorCommonPreconditionError? {
    if world.gameOver { return .gameOver }
    if world.failure != nil { return .simulationFailed }
    if world.visitorInventory == nil { return .inventoryUnavailable }
    return nil
}

func validateInventoryIDs(_ inventory: [VisitorItem], nextID: ID) -> Bool {
    let ids = inventory.map(\.id)
    return ids.allSatisfy { $0 > 0 && $0 < nextID } && Set(ids).count == ids.count
}

func validVisitorItemIDs(_ items: [VisitorItem], nextID: ID) -> Bool {
    validateInventoryIDs(items, nextID: nextID)
}

func validVisitorItemSelection(_ itemIDs: [ID]) -> Bool {
    !itemIDs.isEmpty && Set(itemIDs).count == itemIDs.count
}

func validateAllocatedIDRange(nextID: ID, count: ID) -> Bool {
    nextID > 0 && nextID <= ID.max - count
}

func visitorIDRangeAvailable(nextID: ID, count: ID) -> Bool {
    validateAllocatedIDRange(nextID: nextID, count: count)
}

func validateUniqueExistingID(_ id: ID, in ids: Set<ID>) -> Bool {
    id > 0 && !ids.contains(id)
}

enum UniqueIDIssue: Error {
    case missing, invalid
}

func validateUniqueExistingID<T>(_ id: ID, in elements: [T], label: (T) -> ID) -> Result<Int, UniqueIDIssue> {
    let matches = elements.indices.filter { label(elements[$0]) == id }
    guard !matches.isEmpty else { return .failure(.missing) }
    guard matches.count == 1, id > 0 else { return .failure(.invalid) }
    return .success(matches[0])
}

func collectExistingWorldIDs(_ world: World) -> [ID] {
    var ids = [world.main.id]
    ids += world.people.map(\.id) + world.houses.map(\.id) + world.buildings.map(\.id)
    ids += world.gatherables.map(\.id) + world.cats.map(\.id) + world.mice.map(\.id)
    ids += world.coops.flatMap { $0.animals.map(\.id) + $0.eggs.map(\.id) }
    ids += world.people.flatMap { ($0.carriedVisitorGifts ?? []).map(\.id) }
    ids += world.events.map(\.id) + world.newEvents.map(\.id)
    ids += [world.firstMarketProject?.building.id, world.constructionProject?.building.id,
            world.deferredConstructionProject?.building.id].compactMap { $0 }
    if let huntDay = world.scavengerHuntState {
        ids += huntDay.quests.map(\.id) + huntDay.searchItems.map(\.id)
    }
    ids += (world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
    return ids
}

func sharedVisitorWorldIDs(_ world: World) -> [ID] {
    var ids = [world.main.id]
    ids += world.people.map(\.id) + world.houses.map(\.id) + world.buildings.map(\.id)
    ids += world.gatherables.map(\.id) + world.cats.map(\.id) + world.mice.map(\.id)
    ids += world.coops.flatMap { $0.animals.map(\.id) + $0.eggs.map(\.id) }
    ids += world.people.flatMap { ($0.carriedVisitorGifts ?? []).map(\.id) }
    ids += world.events.map(\.id) + world.newEvents.map(\.id)
    return ids
}

func visitorGatheringExistingWorldIDs(_ world: World) -> [ID] {
    collectExistingWorldIDs(world)
}

enum VisitorInventoryWorldIDIssue {
    case invalidIDState
    case invalidInventory
}

func validateVisitorInventoryIsolation(world: World, inventory: [VisitorItem]) -> VisitorInventoryWorldIDIssue? {
    let existingIDs = collectExistingWorldIDs(world)
    guard existingIDs.allSatisfy({ $0 > 0 && $0 < world.nextID }) else { return .invalidIDState }
    guard Set(existingIDs).isDisjoint(with: inventory.map(\.id)) else { return .invalidInventory }
    return nil
}

/// Rejections of a completed D-538/D-540 visitor gathering interaction.
public enum VisitorGatheringError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, inventoryUnavailable, invalidInventory
    case unsupportedKind, objectUnavailable, invalidObjectState, idExhausted, invalidIDState
}

extension GameEngine {
    /// Complete an interaction the caller has already timed and confirmed.
    /// Calls and clock advancement must be serialized, as with visitor commerce.
    /// This does not start, time, cancel, or persist an in-progress interaction.
    @discardableResult
    public func visitorGather(objectID: ID, expectedKind: GatherableKind)
        -> Result<[VisitorItem], VisitorGatheringError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }

        let itemKind: VisitorItemKind
        switch expectedKind {
        case .tree: itemKind = .wood
        case .iron: itemKind = .iron
        case .stone: itemKind = .stone
        case .plant: itemKind = .food
        case .wildAnimal: return .failure(.unsupportedKind)
        }
        let matches = world.gatherables.indices.filter { world.gatherables[$0].id == objectID }
        guard !matches.isEmpty else { return .failure(.objectUnavailable) }
        guard matches.count == 1, objectID > 0 else { return .failure(.invalidObjectState) }
        guard world.gatherables[matches[0]].kind.rawValue == expectedKind.rawValue else {
            return .failure(.objectUnavailable)
        }
        guard world.nextID > 0,
              let count = ID(exactly: Balance.visitorGatheringYield),
              world.nextID <= ID.max - count else { return .failure(.idExhausted) }
        let inventoryIDs = inventory.map(\.id)
        guard inventoryIDs.allSatisfy({ $0 > 0 && $0 < world.nextID }),
              Set(inventoryIDs).count == inventoryIDs.count else { return .failure(.invalidInventory) }

        // The global allocator must not reuse live IDs, including carried gifts
        // and events. Removed IDs rely on the world's monotonic nextID invariant.
        var existingIDs = [world.main.id]
        existingIDs += world.people.map(\.id) + world.houses.map(\.id) + world.buildings.map(\.id)
        existingIDs += world.gatherables.map(\.id) + world.cats.map(\.id) + world.mice.map(\.id)
        existingIDs += world.coops.flatMap { $0.animals.map(\.id) + $0.eggs.map(\.id) }
        existingIDs += world.people.flatMap { ($0.carriedVisitorGifts ?? []).map(\.id) }
        existingIDs += world.events.map(\.id) + world.newEvents.map(\.id)
        existingIDs += [world.firstMarketProject?.building.id, world.constructionProject?.building.id,
                        world.deferredConstructionProject?.building.id].compactMap { $0 }
        guard existingIDs.allSatisfy({ $0 > 0 && $0 < world.nextID }) else {
            return .failure(.invalidIDState)
        }
        guard Set(existingIDs).isDisjoint(with: inventoryIDs) else {
            return .failure(.invalidInventory)
        }

        let items = (0..<Balance.visitorGatheringYield).map {
            VisitorItem(id: world.nextID + ID($0), kind: itemKind)
        }
        // D-542: visitor gathering does not roll for a chest.
        world.nextID += count
        world.visitorInventory!.append(contentsOf: items)
        removeGatherable(at: matches[0])
        return .success(items)
    }
}

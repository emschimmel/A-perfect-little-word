func validVisitorItemIDs(_ items: [VisitorItem], nextID: ID) -> Bool {
    let ids = items.map(\.id)
    return ids.allSatisfy { $0 > 0 && $0 < nextID } && Set(ids).count == ids.count
}

func validVisitorItemSelection(_ itemIDs: [ID]) -> Bool {
    !itemIDs.isEmpty && Set(itemIDs).count == itemIDs.count
}

func visitorIDRangeAvailable(nextID: ID, count: ID) -> Bool {
    nextID > 0 && nextID <= ID.max - count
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
    var ids = sharedVisitorWorldIDs(world)
    ids += [world.firstMarketProject?.building.id, world.constructionProject?.building.id,
            world.deferredConstructionProject?.building.id].compactMap { $0 }
    if let huntDay = world.scavengerHuntState {
        ids += huntDay.quests.map(\.id) + huntDay.searchItems.map(\.id)
    }
    ids += (world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
    return ids
}

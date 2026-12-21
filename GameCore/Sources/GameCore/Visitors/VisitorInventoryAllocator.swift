struct VisitorIDReservation {
    let start: ID
    let count: ID
    var end: ID { start + count }
}

/// Reserves `count` item IDs from the world's monotonic allocator.
/// Preserves the existing overflow and range guards.
func reserveVisitorItemIDs(nextID: ID, count: Int) -> VisitorIDReservation? {
    guard count >= 0,
          let countID = ID(exactly: count),
          validateAllocatedIDRange(nextID: nextID, count: countID) else { return nil }
    return VisitorIDReservation(start: nextID, count: countID)
}

func reserveVisitorItemIDCount(nextID: ID, count: Int) -> ID? {
    reserveVisitorItemIDs(nextID: nextID, count: count)?.count
}

/// Appends already-created items and advances the allocator by the reserved count.
func appendReservedVisitorItems(_ items: [VisitorItem], reservation: VisitorIDReservation,
                                inventory: inout [VisitorItem], nextID: inout ID) {
    inventory.append(contentsOf: items)
    nextID = reservation.end
}

func appendAllocatedVisitorItems(_ items: [VisitorItem], allocatedCount: ID, to world: inout World) {
    world.nextID += allocatedCount
    world.visitorInventory!.append(contentsOf: items)
}

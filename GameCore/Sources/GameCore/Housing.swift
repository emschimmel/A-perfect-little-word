extension GameEngine {
    /// A house is vacant only when nobody is assigned, not when residents travel.
    func updateVacantHouses() {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        var collapsed = false
        for i in world.houses.indices.reversed() {
            let id = world.houses[i].id
            if world.people.contains(where: { !$0.isDead && $0.homeID == id }) {
                if world.houses[i].vacantSince != nil {
                    world.houses[i].occupiedSince = now
                }
                world.houses[i].vacantSince = nil
                continue
            }
            world.houses[i].occupiedSince = nil
            if world.houses[i].vacantSince == nil { world.houses[i].vacantSince = now }
            guard let since = world.houses[i].vacantSince, now - since >= Balance.houseVacancyMinutes else { continue }
            let house = world.houses.remove(at: i)
            world.queenFood += house.food
            world.queenWood += house.wood
            world.queenIron += house.iron
            world.queenStone += house.stone
            world.queenGoods += house.goods
            world.queenNails += house.nails
            world.queenBricks += house.bricks
            world.queenFences += (house.farmItems ?? []).filter { $0 == .fence }.count
            world.queenGrindingStones += (house.farmItems ?? []).filter { $0 == .grindingStone }.count
            world.queenTools.append(contentsOf: house.tools)
            world.queenEarned += house.budget
            emit(.buildingCollapse, severity: .high, details: [EventFact(key: "building", text: house.name, number: house.level, entityID: house.id)])
            collapsed = true
        }
        if collapsed { assignCats(createMissing: false) }
    }
}

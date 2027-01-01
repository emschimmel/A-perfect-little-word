@testable import GameCore

func addFairEligibleResidents(_ world: inout World) {
    while world.people.filter({ !$0.isDead }).count < Balance.fairMinimumResidents {
        var resident = world.people[0]
        resident.id = world.nextID
        world.nextID += 1
        resident.isDead = false
        resident.homeID = nil
        resident.position = nil
        resident.journey = nil
        resident.job = nil
        world.people.append(resident)
    }
}

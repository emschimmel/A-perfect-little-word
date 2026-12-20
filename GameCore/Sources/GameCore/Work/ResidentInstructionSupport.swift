extension GameEngine {
    func residentInstructionContext(
        residentID: ID
    ) -> Result<(index: Int, person: World.Person, houseIndex: Int), ResidentGatheringInstructionError> {
        guard let index = world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let person = world.people[index]
        guard !person.isDead else { return .failure(.residentDead) }
        guard person.pregnancyDueDay == nil else { return .failure(.ineligible) }
        guard let houseIndex = world.houses.firstIndex(where: { $0.id == person.homeID }) else {
            return .failure(.householdNotFound)
        }
        return .success((index, person, houseIndex))
    }
}

extension GameEngine {
    /// Isolated copy for preview/validation. The copy owns the same world value
    /// without mutating the source engine.
    func residentInstructionPreviewCopy() -> GameEngine {
        let copy = GameEngine(world: world)
        copy.world = world
        return copy
    }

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

    func residentWorkInstructionPerson(
        residentID: ID
    ) -> Result<World.Person, ResidentWorkInstructionError> {
        guard let person = world.people.first(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        guard !person.isDead else { return .failure(.residentDead) }
        return .success(person)
    }
}

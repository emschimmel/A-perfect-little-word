extension GameEngine {
    /// Enabling starts a fresh, saved interval; disabling cancels the next arrival.
    @discardableResult
    func setImmigrationSchedulingEnabled(_ enabled: Bool) -> Bool {
        guard enabled else {
            world.immigrationNextArrivalDay = nil
            return true
        }
        guard world.immigrationNextArrivalDay == nil else { return true }
        guard world.day > 0, world.day <= Int.max - Balance.immigrationIntervalDays.upperBound else { return false }
        world.immigrationNextArrivalDay = world.day + Int.random(in: Balance.immigrationIntervalDays, using: &world.rng)
        return true
    }
}

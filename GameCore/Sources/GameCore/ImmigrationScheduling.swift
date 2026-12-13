extension GameEngine {
    /// Internal groundwork only: a due day is not an implemented arrival.
    /// Do not expose this as a player setting or connect it to the day loop yet.
    ///
    /// TODO(design): decide the arrival's time and ordering, including whether
    /// a mid-day enable counts from that exact time or a calendar-day boundary.
    /// Also decide blocked-site handling, safe road extension, and household
    /// workplace commissioning/payment before an arrival can be guaranteed.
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

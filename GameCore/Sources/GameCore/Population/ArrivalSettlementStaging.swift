extension GameEngine {
    /// Fork the transient home-arrival transaction context along with the
    /// world. D-617 arrivals produced by a staged replan must join the same
    /// minute group as arrivals produced by the live engine.
    func stagedArrivalSettlementEngine() -> GameEngine {
        let staged = GameEngine(world: world)
        staged.world = world
        staged.stagingHomeArrival = stagingHomeArrival
        staged.collectingZeroFractionArrivals = collectingZeroFractionArrivals
        staged.pendingZeroFractionArrivals = pendingZeroFractionArrivals
        staged.pendingMarketPickups = pendingMarketPickups
        staged.errandDueAfterGroup = errandDueAfterGroup
        return staged
    }

    /// Commit the world and its corresponding transient arrival state
    /// together. Call only after the staged operation has succeeded.
    func commitArrivalSettlementState(from staged: GameEngine) {
        world = staged.world
        stagingHomeArrival = staged.stagingHomeArrival
        collectingZeroFractionArrivals = staged.collectingZeroFractionArrivals
        pendingZeroFractionArrivals = staged.pendingZeroFractionArrivals
        pendingMarketPickups = staged.pendingMarketPickups
        errandDueAfterGroup = staged.errandDueAfterGroup
    }
}

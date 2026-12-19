import Foundation

extension GameEngine {
    /// Advance supported divine crafts separately from the ordinary workday:
    /// their journey and work can cross both the daily work window and midnight.
    func advanceDivineCraftMinute() {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let indices = world.people.indices.sorted { world.people[$0].id < world.people[$1].id }
        for i in indices {
            guard !world.people[i].isDead, let job = world.people[i].job,
                  var order = job.divineCraft, !job.finished else { continue }
            if var journey = world.people[i].journey {
                if delayedBySlip(world.people[i]) { continue }
                var time = 1.0
                while journey.next < journey.points.count && time > 0 {
                    let to = journey.points[journey.next]
                    if journey.remainingOnEdge == 0 {
                        journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
                    }
                    let step = min(time, journey.remainingOnEdge)
                    time -= step
                    journey.remainingOnEdge -= step
                    if journey.remainingOnEdge < 1e-10 {
                        journey.remainingOnEdge = 0
                        world.people[i].position = to
                        journey.next += 1
                    }
                }
                if journey.next < journey.points.count {
                    world.people[i].journey = journey
                    continue
                }
                world.people[i].journey = nil
                // Work starts on arrival; the first full work minute follows.
                order.minutesRemaining = Balance.residentCraftTaskMinutes
                world.people[i].job?.divineCraft = order
                continue
            }
            guard let workplace = world.buildings.first(where: { $0.id == job.buildingID }),
                  world.people[i].position == workplace.position else {
                world.simulationError = "Divine craft workplace is unavailable for resident \(world.people[i].id)."
                continue
            }
            if order.minutesRemaining == 0 {
                order.minutesRemaining = Balance.residentCraftTaskMinutes
            }
            order.minutesRemaining -= 1
            let (completedMinutes, completedOverflow) =
                order.completedUnits.multipliedReportingOverflow(by: Balance.residentCraftTaskMinutes)
            let (workedMinutes, workedOverflow) = completedMinutes.addingReportingOverflow(
                Balance.residentCraftTaskMinutes - order.minutesRemaining
            )
            guard !completedOverflow, !workedOverflow,
                  !job.output.multipliedReportingOverflow(by: workedMinutes).overflow else {
                world.simulationError = "Divine craft work-minute counter overflow for resident \(world.people[i].id)."
                continue
            }
            let outputEarned = job.output * workedMinutes / Balance.visitorCraftingBatchMinutes
            // Older active orders may not have these optional settlement
            // fields. Reconstruct the prior credit from saved work progress so
            // loading one cannot award its already-earned output again.
            let inferredPreviousCredit =
                job.output * max(0, workedMinutes - 1) / Balance.visitorCraftingBatchMinutes
            let alreadyCredited = order.workedMinutes == nil
                ? inferredPreviousCredit
                : (order.creditedOutput ?? inferredPreviousCredit)
            let newOutput = max(0, outputEarned - alreadyCredited)
            order.workedMinutes = workedMinutes
            order.creditedOutput = max(alreadyCredited, outputEarned)
            if newOutput > 0 {
                guard world.people[i].carriedResource == nil ||
                        world.people[i].carriedResource == .luxury,
                      world.people[i].carriedAmount >= 0 else {
                    world.simulationError = "Divine craft output conflicts with resident \(world.people[i].id)'s carried resource."
                    continue
                }
                let (amount, overflow) = world.people[i].carriedAmount.addingReportingOverflow(newOutput)
                guard !overflow else {
                    world.simulationError = "Divine craft output overflow for resident \(world.people[i].id)."
                    continue
                }
                world.people[i].carriedResource = .luxury
                world.people[i].carriedAmount = amount
                recordDailyProduction(for: i, resource: .luxury, amount: newOutput)
                if let xpPerItem = job.craftXPPerItem {
                    awardResidentXP(i, skill: job.kind.skill,
                        amount: Double(newOutput) * Double(xpPerItem), workplaceID: job.buildingID)
                }
            }
            world.people[i].workedToday = true
            recordFarmSettlementWork(i, job: job, qualifies: true)
            if order.minutesRemaining > 0 {
                world.people[i].job?.divineCraft = order
                continue
            }
            order.completedUnits += 1
            if now < order.cutoff {
                if reserveNextDivineCraftUnit(i, job: job, completedUnits: order.completedUnits) {
                    order.minutesRemaining = Balance.residentCraftTaskMinutes
                    world.people[i].job?.divineCraft = order
                    continue
                }
                world.people[i].divineSleeping = true
            }
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                  let position = world.people[i].position,
                  let path = route(position, home.position) else {
                world.simulationError = "Divine craft resident \(world.people[i].id) cannot return home."
                continue
            }
            world.people[i].job?.reservedCraftInput = nil
            world.people[i].job?.reservedNails = nil
            world.people[i].job?.divineCraft = nil
            world.people[i].job?.finished = true
            world.people[i].visitorReturningHome = true
            world.people[i].journey = World.Journey(purpose: .home, points: path.points)
        }
    }

    /// Reserve only the additional whole stock required by the cumulative
    /// fraction: raw rounds up, output and corresponding nails round down.
    private func reserveNextDivineCraftUnit(_ i: Int, job: World.Job, completedUnits: Int) -> Bool {
        guard let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return false }
        let minutes = (completedUnits + 1) * Balance.residentCraftTaskMinutes
        let day = Balance.visitorCraftingBatchMinutes
        let totalRaw = (Balance.craftingInputPerWorker * minutes + day - 1) / day
        let totalNails = job.kind == .craftWood && job.skill > Balance.woodworkingNailThreshold
            ? job.output * minutes / day : 0
        let raw = totalRaw - (job.reservedCraftInput ?? 0)
        let nails = totalNails - (job.reservedNails ?? 0)
        guard raw >= 0, nails >= 0, world.houses[h].nails >= nails else { return false }
        switch job.kind {
        case .craftWood:
            guard world.houses[h].wood >= raw else { return false }
            world.houses[h].wood -= raw
        case .craftIron:
            guard world.houses[h].iron >= raw else { return false }
            world.houses[h].iron -= raw
        case .craftStone:
            guard world.houses[h].stone >= raw else { return false }
            world.houses[h].stone -= raw
        default: return false
        }
        world.houses[h].nails -= nails
        world.people[i].job?.reservedCraftInput = totalRaw
        world.people[i].job?.reservedNails = totalNails
        return true
    }

    /// Death interrupts the in-flight unit. Retain the completed units and
    /// return only the unused part of the current reservation.
    func settleDivineCraftOnDeath(_ i: Int) {
        guard let job = world.people[i].job, let order = job.divineCraft,
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return }
        let minutes = resolvedDivineCraftWorkedMinutes(order)
        let day = Balance.visitorCraftingBatchMinutes
        let usedRaw = (Balance.craftingInputPerWorker * minutes + day - 1) / day
        let output = job.output * minutes / day
        let usedNails = job.kind == .craftWood && job.skill > Balance.woodworkingNailThreshold ? output : 0
        let rawRefund = max(0, (job.reservedCraftInput ?? 0) - usedRaw)
        let nailRefund = max(0, (job.reservedNails ?? 0) - usedNails)
        switch job.kind {
        case .craftWood: world.houses[h].wood += rawRefund
        case .craftIron: world.houses[h].iron += rawRefund
        case .craftStone: world.houses[h].stone += rawRefund
        default: break
        }
        world.houses[h].nails += nailRefund
        // Make death settlement idempotent across saves and repeated lifecycle
        // callbacks. Minute-by-minute credits are already in carriedAmount;
        // only restore earned output missing from that durable inventory.
        let carriedOutput = world.people[i].carriedResource == .luxury
            ? world.people[i].carriedAmount : 0
        let missingOutput = max(0, output - carriedOutput)
        if missingOutput > 0, world.people[i].carriedResource == nil {
            world.people[i].carriedResource = .luxury
        }
        if missingOutput > 0, world.people[i].carriedResource == .luxury {
            world.people[i].carriedAmount += missingOutput
        }
        world.people[i].job?.reservedCraftInput = nil
        world.people[i].job?.reservedNails = nil
        world.people[i].job?.divineCraft = nil
    }

    /// Resolve progress written by both current and older Codable states.
    /// `minutesRemaining` retains an in-flight unit's progress even when the
    /// optional cumulative counter has not yet been stored.
    private func resolvedDivineCraftWorkedMinutes(_ order: World.DivineCraft) -> Int {
        if let workedMinutes = order.workedMinutes {
            return max(0, workedMinutes)
        }
        let completed = max(0, order.completedUnits) * Balance.residentCraftTaskMinutes
        let partial = order.minutesRemaining > 0
            ? max(0, Balance.residentCraftTaskMinutes - order.minutesRemaining)
            : 0
        return completed + partial
    }
}

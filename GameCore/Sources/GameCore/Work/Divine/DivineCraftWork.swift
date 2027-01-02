import Foundation

extension GameEngine {
    /// Advance supported divine crafts separately from the ordinary workday:
    /// their journey and work can cross both the daily work window and midnight.
    func advanceDivineCraftMinute(onlyResidentID: ID? = nil, workMultiplier: Double? = nil) {
        let now = currentMinuteIndex(world)
        let indices = sortedResidentIndices(world)
        for i in indices {
            let person = world.people[i]
            guard (onlyResidentID == nil || onlyResidentID == person.id),
                  person.workErrand == nil, isResidentActiveForDivineWork(person),
                  let job = person.job,
                  var order = job.divineCraft else { continue }
            if var journey = world.people[i].journey {
                if delayedBySlip(world.people[i]) { continue }
                stepJourneyMinute(i, journey: &journey)
                if !hasArrived(journey) {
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
            guard !completedOverflow, !workedOverflow, workedMinutes > 0,
                  job.output >= 0, Balance.visitorCraftingBatchMinutes > 0,
                  !job.output.multipliedReportingOverflow(by: workedMinutes).overflow else {
                world.simulationError = "Divine craft work-minute counter overflow for resident \(world.people[i].id)."
                continue
            }
            refreshResidentWorkConditionMood(i, skill: job.kind.skill, workplaceID: workplace.id)
            let mood = workMultiplier ?? world.moodProductionMultiplier(for: world.people[i])
            let weighted = (order.moodWeightedMinutes ?? Double(max(0, workedMinutes - 1))) + mood
            let output = Double(job.output) * weighted / Double(Balance.visitorCraftingBatchMinutes)
            guard mood.isFinite, mood >= 0, weighted.isFinite, weighted >= 0,
                  output.isFinite, output >= 0, output < Double(Int.max) else {
                world.simulationError = "Invalid divine craft output for resident \(person.id)."
                continue
            }
            let moodAffected = abs(weighted - Double(workedMinutes)) > 1e-8
            let roundedOutput = workedMinutes % Balance.visitorCraftingBatchMinutes == 0 && moodAffected
                ? output.rounded() : (output + 1e-9).rounded(.down)
            guard roundedOutput < Double(Int.max) else {
                world.simulationError = "Divine craft output overflow for resident \(person.id)."
                continue
            }
            let outputEarned = Int(roundedOutput)
            // Older active orders may not have these optional settlement
            // fields. Reconstruct the prior credit from saved work progress so
            // loading one cannot award its already-earned output again.
            let inferredPreviousCredit =
                job.output * max(0, workedMinutes - 1) / Balance.visitorCraftingBatchMinutes
            let alreadyCredited = order.workedMinutes == nil
                ? inferredPreviousCredit
                : (order.creditedOutput ?? inferredPreviousCredit)
            guard alreadyCredited >= 0 else {
                world.simulationError = "Invalid divine craft credit for resident \(person.id)."
                continue
            }
            var baseOutput = max(0, outputEarned - alreadyCredited)
            guard let bonus = fairBonusForWorkMinute(
                rate: job.output, duration: Balance.visitorCraftingBatchMinutes,
                person: person, remainder: order.fairBonusRemainder, outputMultiplier: mood
            ) else { continue }
            let previousBonus = order.fairBonusOutput ?? 0
            let previousUnavailable = order.unavailableOutput ?? 0
            guard previousBonus >= 0, previousUnavailable >= 0,
                  previousUnavailable <= alreadyCredited else {
                world.simulationError = "Invalid divine craft bonus for resident \(person.id)."
                continue
            }
            var bonusOutput = bonus.units
            var nailHouse: Int?
            var extraNails = 0
            var reservedNails = job.reservedNails ?? 0
            var unavailable = previousUnavailable
            if job.kind == .craftWood, job.skill > Balance.woodworkingNailThreshold {
                let houseID = job.reservedCraftHouseID ?? person.homeID
                guard let h = world.houses.firstIndex(where: { $0.id == houseID }),
                      world.houses[h].nails >= 0, job.reservedNails != nil,
                      reservedNails >= 0 else {
                    world.simulationError = "Invalid divine craft nail reservation for resident \(person.id)."
                    continue
                }
                let (used, usedOverflow) = (alreadyCredited - previousUnavailable)
                    .addingReportingOverflow(previousBonus)
                guard !usedOverflow, used <= reservedNails else {
                    world.simulationError = "Invalid divine craft nail usage for resident \(person.id)."
                    continue
                }
                let unused = reservedNails - used
                let (available, availableOverflow) = unused.addingReportingOverflow(world.houses[h].nails)
                let (wanted, wantedOverflow) = baseOutput.addingReportingOverflow(bonusOutput)
                guard !availableOverflow, !wantedOverflow else {
                    world.simulationError = "Divine craft nail reservation overflow for resident \(person.id)."
                    continue
                }
                let granted = min(wanted, available)
                let grantedBase = min(baseOutput, granted)
                let (newUnavailable, unavailableOverflow) =
                    previousUnavailable.addingReportingOverflow(baseOutput - grantedBase)
                guard !unavailableOverflow else {
                    world.simulationError = "Divine craft unavailable output overflow for resident \(person.id)."
                    continue
                }
                unavailable = newUnavailable
                baseOutput = grantedBase
                bonusOutput = granted - grantedBase
                extraNails = max(0, granted - unused)
                let (reserved, overflow) = reservedNails.addingReportingOverflow(extraNails)
                guard !overflow else {
                    world.simulationError = "Divine craft nail reservation overflow for resident \(person.id)."
                    continue
                }
                reservedNails = reserved
                nailHouse = h
            }
            let (newOutput, outputOverflow) = baseOutput.addingReportingOverflow(bonusOutput)
            let (totalBonus, bonusOverflow) = previousBonus.addingReportingOverflow(bonusOutput)
            guard !outputOverflow, !bonusOverflow else {
                world.simulationError = "Divine craft bonus overflow for resident \(person.id)."
                continue
            }
            order.workedMinutes = workedMinutes
            order.creditedOutput = max(alreadyCredited, outputEarned)
            order.moodWeightedMinutes = weighted
            order.unavailableOutput = unavailable == 0 ? nil : unavailable
            order.fairBonusRemainder = bonus.remainder == 0 ? nil : bonus.remainder
            if totalBonus > 0 { order.fairBonusOutput = totalBonus }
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
                if let h = nailHouse {
                    world.houses[h].nails -= extraNails
                    world.people[i].job?.reservedNails = reservedNails
                }
                world.people[i].carriedResource = .luxury
                world.people[i].carriedAmount = amount
                recordDailyProduction(for: i, resource: .luxury, amount: newOutput)
            }
            awardResidentXP(i, skill: job.kind.skill,
                amount: Balance.residentWorkdayXP / Double(Balance.residentWorkdayMinutes),
                workplaceID: job.buildingID, actualWork: true)
            world.people[i].workedToday = true
            recordFarmSettlementWork(i, job: job, qualifies: true)
            if order.minutesRemaining > 0 {
                world.people[i].job?.divineCraft = order
                continue
            }
            order.completedUnits += 1
            if now < order.cutoff {
                if let currentJob = world.people[i].job,
                   reserveNextDivineCraftUnit(i, job: currentJob, completedUnits: order.completedUnits,
                                             baseOutput: max(alreadyCredited, outputEarned) - unavailable,
                                             bonusOutput: totalBonus) {
                    order.minutesRemaining = Balance.residentCraftTaskMinutes
                    world.people[i].job?.divineCraft = order
                    continue
                }
                if world.failure != nil {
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
            if job.kind == .craftWood, job.skill > Balance.woodworkingNailThreshold {
                let (actual, actualOverflow) =
                    ((order.creditedOutput ?? 0) - unavailable).addingReportingOverflow(totalBonus)
                guard !actualOverflow, actual <= reservedNails else {
                    world.simulationError = "Cannot refund divine craft nails for resident \(person.id)."
                    continue
                }
                let refund = reservedNails - actual
                let houseID = job.reservedCraftHouseID ?? person.homeID
                guard let h = world.houses.firstIndex(where: { $0.id == houseID }),
                      !world.houses[h].nails.addingReportingOverflow(refund).overflow else {
                    world.simulationError = "Cannot refund divine craft nails for resident \(person.id)."
                    continue
                }
                world.houses[h].nails += refund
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
    private func reserveNextDivineCraftUnit(
        _ i: Int, job: World.Job, completedUnits: Int, baseOutput: Int, bonusOutput: Int
    ) -> Bool {
        guard let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return false }
        let day = Balance.visitorCraftingBatchMinutes
        let (nextUnit, unitOverflow) = completedUnits.addingReportingOverflow(1)
        let (minutes, minutesOverflow) = nextUnit.multipliedReportingOverflow(by: Balance.residentCraftTaskMinutes)
        let (rawNumerator, rawOverflow) = Balance.craftingInputPerWorker.multipliedReportingOverflow(by: minutes)
        let (nailNumerator, nailOverflow) = job.output.multipliedReportingOverflow(by: minutes)
        guard completedUnits >= 0, baseOutput >= 0, bonusOutput >= 0, day > 0, minutes > 0,
              rawNumerator >= 0, nailNumerator >= 0,
              (job.reservedCraftInput ?? 0) >= 0, (job.reservedNails ?? 0) >= 0,
              !unitOverflow, !minutesOverflow, !rawOverflow, !nailOverflow else {
            world.simulationError = "Invalid divine craft reservation for resident \(world.people[i].id)."
            return false
        }
        let totalRaw = rawNumerator / day + (rawNumerator % day == 0 ? 0 : 1)
        let baseNails = job.kind == .craftWood && job.skill > Balance.woodworkingNailThreshold
            ? nailNumerator / day : 0
        let needsNails = job.kind == .craftWood && job.skill > Balance.woodworkingNailThreshold
        let (totalNails, nailsOverflow) = (needsNails ? max(baseNails, baseOutput) : 0)
            .addingReportingOverflow(needsNails ? bonusOutput : 0)
        guard !nailsOverflow else {
            world.simulationError = "Divine craft nail reservation overflow for resident \(world.people[i].id)."
            return false
        }
        let raw = totalRaw - (job.reservedCraftInput ?? 0)
        let nails = max(0, totalNails - (job.reservedNails ?? 0))
        guard raw >= 0, world.houses[h].nails >= nails else { return false }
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
        world.people[i].job?.reservedNails = max(job.reservedNails ?? 0, totalNails)
        return true
    }

    /// Death interrupts the in-flight unit. Retain the completed units and
    /// return only the unused part of the current reservation.
    func settleDivineCraftOnDeath(_ i: Int) {
        guard let job = world.people[i].job, let order = job.divineCraft,
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return }
        let minutes = resolvedDivineCraftWorkedMinutes(order)
        let day = Balance.visitorCraftingBatchMinutes
        let (outputNumerator, outputOverflow) = job.output.multipliedReportingOverflow(by: minutes)
        guard day > 0, !outputOverflow, outputNumerator >= 0,
              (order.fairBonusOutput ?? 0) >= 0 else {
            world.simulationError = "Invalid divine craft settlement for resident \(world.people[i].id)."
            return
        }
        let baseOutput = order.moodWeightedMinutes == nil
            ? max(outputNumerator / day, order.creditedOutput ?? 0)
            : (order.creditedOutput ?? 0)
        let unavailable = order.unavailableOutput ?? 0
        guard baseOutput >= 0, unavailable >= 0, unavailable <= baseOutput else {
            world.simulationError = "Invalid divine craft settlement for resident \(world.people[i].id)."
            return
        }
        let (output, bonusOverflow) =
            (baseOutput - unavailable).addingReportingOverflow(order.fairBonusOutput ?? 0)
        guard !bonusOverflow else {
            world.simulationError = "Divine craft settlement overflow for resident \(world.people[i].id)."
            return
        }
        let usedRaw = (Balance.craftingInputPerWorker * minutes + day - 1) / day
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

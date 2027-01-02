import Foundation

extension GameEngine {
    struct DivineFarmOrderPlan {
        let personIndex: Int
        let houseIndex: Int
        let building: World.Building
        let start: GridPoint
        let journey: World.Journey?
        let returnedRawInput: Int
        let returnedNails: Int
        let returnedCraftKind: World.WorkKind?
        let job: World.Job
    }

    /// Validates and prepares an order without changing the world. In
    /// particular, any existing craft reservation is checked for safe return
    /// before the order can be applied.
    func divineFarmOrderPlan(
        residentID: ID,
        workplaceID: ID
    ) -> Result<DivineFarmOrderPlan, ResidentWorkInstructionError> {
        if world.people.first(where: { $0.id == residentID })?.job?.divineFarm != nil {
            let staged = GameEngine(world: world)
            staged.world = world
            guard staged.stageFarmInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingFarmInterruption = true
            return staged.divineFarmOrderPlan(residentID: residentID, workplaceID: workplaceID)
        }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let i = world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let person = world.people[i]
        guard !person.isDead else { return .failure(.residentDead) }
        guard let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else {
            return .failure(.householdNotFound)
        }
        guard let building = world.buildings.first(where: {
            $0.id == workplaceID && ($0.type == .farmPlants || $0.type == .farmAnimals)
        }) else { return .failure(.noWorkplace) }
        guard residentInstructionWorkplaceOccupancy(workplaceID, excluding: residentID) <
                Balance.workerCapacity(level: building.level) else {
            return .failure(.workplaceFull)
        }

        guard !person.workedToday, person.collectedToday == 0,
              person.schoolAttendedToday != true, person.carriedAmount == 0,
              person.carriedResource == nil,
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              stagingSchoolInterruption || (person.carriedTools.isEmpty && person.carriedBricks == 0 &&
                (person.carriedUpgradeWood ?? 0) == 0 && (person.carriedUpgradeIron ?? 0) == 0 &&
                (person.carriedCraftStone ?? 0) == 0 && (person.carriedFarmItems ?? []).isEmpty &&
                (person.carriedProducts ?? []).isEmpty && (person.carriedVisitorGifts ?? []).isEmpty),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
              person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
              !world.allMarketOffers.contains(where: { $0.sellerID == person.id }) else {
            return .failure(.unsupportedInterruption)
        }
        if person.job?.divineCraft != nil { return .failure(.unsupportedInterruption) }
        if let old = person.job, !old.finished,
           !canInterruptUnstartedResidentWork(person, job: old) {
            return .failure(.unsupportedInterruption)
        }
        if person.journey != nil && person.position == nil {
            return .failure(.unsupportedInterruption)
        }

        var house = world.houses[h]
        var returnedRawInput = 0
        var returnedNails = 0
        var returnedCraftKind: World.WorkKind?
        if let old = person.job, !old.finished,
           [.craftWood, .craftIron, .craftStone].contains(old.kind),
           !(stagingDivineCraftInterruption && old.divineCraft == nil &&
             old.reservedCraftInput == nil && old.reservedNails == nil) {
            guard let reserved = old.reservedCraftInput, reserved >= 0,
                  old.kind != .craftWood || old.skill <= Balance.woodworkingNailThreshold ||
                    old.reservedNails != nil else {
                return .failure(.invalidReservation)
            }
            let nails = old.reservedNails ?? 0
            guard nails >= 0 else { return .failure(.invalidReservation) }
            switch old.kind {
            case .craftWood:
                guard !house.wood.addingReportingOverflow(reserved).overflow else {
                    return .failure(.invalidReservation)
                }
                house.wood += reserved
            case .craftIron:
                guard !house.iron.addingReportingOverflow(reserved).overflow else {
                    return .failure(.invalidReservation)
                }
                house.iron += reserved
            case .craftStone:
                guard !house.stone.addingReportingOverflow(reserved).overflow else {
                    return .failure(.invalidReservation)
                }
                house.stone += reserved
            default:
                return .failure(.unsupportedInterruption)
            }
            guard !house.nails.addingReportingOverflow(nails).overflow else {
                return .failure(.invalidReservation)
            }
            house.nails += nails
            returnedRawInput = reserved
            returnedNails = nails
            returnedCraftKind = old.kind
        }

        let start = person.position ?? house.position
        guard let outward = route(start, building.position) else {
            return .failure(.routeUnavailable)
        }
        let cutoff = (world.day - 1) * Balance.minutesPerDay + Balance.dinnerMinute +
            (world.minute >= Balance.dinnerMinute ? Balance.minutesPerDay : 0)
        let level = skill(person, .farming)
        // D-591 sets level 1 as the formula minimum for level-zero orders.
        guard let output = WorkRules.output(
            .farm,
            effectiveSkill: max(level, Balance.minimumWorkSkill),
            buildingLevel: building.level,
            mainBuildingLevel: world.mainLevel
        ) else { return .failure(.unsupportedTask) }

        var job = World.Job(kind: .farm, buildingID: building.id, skill: level)
        job.output = output
        job.divineFarm = .init(
            cutoff: cutoff,
            lateArrivalUnitAvailable: true
        )
        var reversePrefix: GridPoint?
        var reverseMinutes = 0.0
        if let prior = person.journey {
            guard prior.purpose == .workplace,
                  prior.next >= 1, prior.next < prior.points.count,
                  prior.points[prior.next - 1] == start,
                  prior.remainingOnEdge.isFinite, prior.remainingOnEdge >= 0,
                  let duration = world.routeTimes(prior).steps.first,
                  duration.isFinite, duration > 0,
                  prior.remainingOnEdge <= duration else {
                return .failure(.unsupportedInterruption)
            }
            if prior.remainingOnEdge > 0 {
                // D-595: turning back is a new route at the current pace.
                guard let reverse = world.currentPaceEdgeMinutes(duration - prior.remainingOnEdge,
                                                                 onCurrentEdgeOf: prior) else {
                    return .failure(.unsupportedInterruption)
                }
                reverseMinutes = reverse
                if reverseMinutes > 0 { reversePrefix = prior.points[prior.next] }
            }
        }
        if outward.points.count == 1 && reversePrefix == nil {
            job.divineFarm?.workStarted = true
        }
        var journey = outward.points.count > 1
            ? World.Journey(purpose: .workplace, points: outward.points)
            : nil
        if let reversePrefix {
            var reverse = World.Journey(purpose: .workplace, points: [reversePrefix] + outward.points)
            reverse.remainingOnEdge = reverseMinutes
            journey = reverse
        }
        return .success(.init(
            personIndex: i,
            houseIndex: h,
            building: building,
            start: start,
            journey: journey,
            returnedRawInput: returnedRawInput,
            returnedNails: returnedNails,
            returnedCraftKind: returnedCraftKind,
            job: job
        ))
    }

    @discardableResult
    func executeDivineFarmOrder(
        residentID: ID,
        workplaceID: ID
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        if let interruption = stageOrderInterruption(residentID: residentID) {
            guard case .success(let stage) = interruption else { return .failure(.unsupportedInterruption) }
            let result = stage.engine.executeDivineFarmOrder(residentID: residentID, workplaceID: workplaceID)
            guard case .success(let value) = result else { return result }
            guard stage.engine.world.failure == nil else { return .failure(.simulationFailed) }
            let (raw, rawOverflow) = value.returnedRawInput.addingReportingOverflow(stage.returnedRawInput)
            let (nails, nailsOverflow) = value.returnedNails.addingReportingOverflow(stage.returnedNails)
            guard !rawOverflow, !nailsOverflow else { return .failure(.simulationFailed) }
            world = stage.engine.world
            return .success(.init(residentID: value.residentID, task: value.task, workplaceID: value.workplaceID,
                                  outcome: value.outcome, homeState: value.homeState,
                                  returnedRawInput: raw, returnedNails: nails))
        }
        switch divineFarmOrderPlan(residentID: residentID, workplaceID: workplaceID) {
        case .failure(let error):
            return .failure(error)
        case .success(let plan):
            // Commit only after every validation, route and reservation check
            // has succeeded.
            switch plan.returnedCraftKind {
            case .craftWood: world.houses[plan.houseIndex].wood += plan.returnedRawInput
            case .craftIron: world.houses[plan.houseIndex].iron += plan.returnedRawInput
            case .craftStone: world.houses[plan.houseIndex].stone += plan.returnedRawInput
            default: break
            }
            world.houses[plan.houseIndex].nails += plan.returnedNails
            world.people[plan.personIndex].job = plan.job
            world.people[plan.personIndex].position = plan.start
            world.people[plan.personIndex].journey = plan.journey
            world.people[plan.personIndex].divineSleeping = nil
            world.people[plan.personIndex].visitorReturningHome = nil
            world.people[plan.personIndex].visitorDeferredDinnerDay = nil
            return .success(.init(
                residentID: residentID,
                task: .farm,
                workplaceID: plan.building.id,
                outcome: .ordered,
                homeState: .notReturning,
                returnedRawInput: plan.returnedRawInput,
                returnedNails: plan.returnedNails
            ))
        }
    }

    /// Advances a farm order independently of the ordinary 07:00–18:00 loop.
    /// A farm work unit is the existing full farm workday (07:00–18:00), and
    /// the ordinary D-76 per-worker output is credited proportionally.
    func advanceDivineFarmMinute(onlyResidentID: ID? = nil, workMultiplier: Double? = nil) {
        let now = currentMinuteIndex(world)
        for i in sortedResidentIndices(world) {
            guard (onlyResidentID == nil || onlyResidentID == world.people[i].id),
                  !world.people[i].isDead, world.people[i].workErrand == nil,
                  let job = world.people[i].job,
                  var order = job.divineFarm else { continue }

            if let journey = world.people[i].journey {
                guard journey.purpose == .workplace else { continue }
                guard !delayedBySlip(world.people[i]) else { continue }
                var moving = journey
                stepJourneyMinute(i, journey: &moving)
                guard hasArrived(moving) else {
                    world.people[i].journey = moving
                    continue
                }
                world.people[i].journey = nil
                guard now < order.cutoff || order.lateArrivalUnitAvailable else {
                    finishDivineFarmOrder(i)
                    continue
                }
                if now >= order.cutoff { order.lateArrivalUnitAvailable = false }
                order.workStarted = true
                world.people[i].job?.divineFarm = order
                continue
            }

            guard order.workStarted,
                  let buildingIndex = world.buildings.firstIndex(where: {
                      $0.id == job.buildingID &&
                        ($0.type == .farmPlants || $0.type == .farmAnimals) &&
                        $0.position == world.people[i].position
                  }) else {
                if !order.workStarted {
                    finishDivineFarmOrder(i)
                }
                continue
            }

            let (minutes, overflow) = order.workedMinutes.addingReportingOverflow(1)
            guard !overflow else {
                world.simulationError = "Divine farm work-minute counter overflow for resident \(world.people[i].id)."
                continue
            }
            let duration = Balance.residentWorkdayMinutes
            let moodMultiplier = workMultiplier ?? world.moodProductionMultiplier(for: world.people[i])
            let weighted = (job.farmWeightedMinutes ?? Double(order.workedMinutes)) + moodMultiplier
            let output = Double(job.output) * weighted / Double(duration)
            guard duration > 0, weighted.isFinite, weighted >= 0,
                  output.isFinite, output >= 0, output < Double(Int.max) else {
                world.simulationError = "Invalid divine farm output for resident \(world.people[i].id)."
                continue
            }
            let moodAffected = abs(weighted - Double(minutes)) > 1e-8
            let earned = Int(minutes % duration == 0 && moodAffected
                ? output.rounded() : (output + 1e-9).rounded(.down))
            let baseDelta = max(0, earned - order.creditedOutput)
            guard let bonus = fairBonusForWorkMinute(
                rate: job.output, duration: duration, person: world.people[i],
                remainder: order.fairBonusRemainder, outputMultiplier: moodMultiplier
            ) else { continue }
            let (delta, deltaOverflow) = baseDelta.addingReportingOverflow(bonus.units)
            guard !deltaOverflow else {
                world.simulationError = "Divine farm bonus overflow for resident \(world.people[i].id)."
                continue
            }
            if delta > 0 {
                let produced = world.buildings[buildingIndex].farmProductionDay == world.day
                    ? (world.buildings[buildingIndex].farmProductionAmount ?? 0) : 0
                let (newProduction, productionOverflow) = produced.addingReportingOverflow(delta)
                guard !productionOverflow else {
                    world.simulationError = "Divine farm production overflow at building \(job.buildingID ?? 0)."
                    continue
                }
                guard addFarmFood(delta, building: buildingIndex, person: i) else {
                    world.simulationError = "Divine farm stock overflow at building \(job.buildingID ?? 0)."
                    continue
                }
                world.buildings[buildingIndex].farmProductionDay = world.day
                world.buildings[buildingIndex].farmProductionAmount = newProduction
                order.creditedOutput = earned
                recordDailyProduction(for: i, resource: .food, amount: delta)
            }
            let person = world.people[i]
            let relevantSkill = person.skills.first(where: { $0.skill == .farming })?.level ?? job.skill
            world.refreshWorkConditionMood(personID: person.id, relevantSkillLevel: relevantSkill,
                                           buildingLevel: world.buildings[buildingIndex].level)
            world.refreshOverstockMood(personID: person.id, homeID: person.homeID,
                                       resource: .food, relevantSkillLevel: relevantSkill)
            order.fairBonusRemainder = bonus.remainder == 0 ? nil : bonus.remainder
            order.workedMinutes = minutes
            world.people[i].job?.farmWeightedMinutes = weighted
            awardResidentXP(i, skill: .farming,
                amount: Balance.residentWorkdayXP / Double(Balance.residentWorkdayMinutes), actualWork: true)
            world.people[i].workedToday = true
            order.lastWorkDay = world.day
            recordFarmSettlementWork(i, job: job, qualifies: true)
            world.buildings[buildingIndex].farmWorkedDay = world.day
            world.people[i].job?.divineFarm = order

            let unitComplete = minutes % duration == 0
            if unitComplete && now >= order.cutoff {
                finishDivineFarmOrder(i)
            }
        }
    }


    private func finishDivineFarmOrder(_ i: Int) {
        guard world.people.indices.contains(i),
              let job = world.people[i].job,
              let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else {
            return
        }
        let buildingIndex = world.buildings.firstIndex(where: { $0.id == job.buildingID })
        let amount: Int
        if let buildingIndex {
            guard let food = farmCollectibleFood(building: buildingIndex, houseID: home.id) else {
                world.simulationError = "Invalid farm food ownership for resident \(world.people[i].id)."
                return
            }
            amount = food.total
        } else {
            amount = 0
        }
        let start = world.people[i].position ?? home.position
        guard amount >= 0, let path = route(start, home.position) else {
            world.simulationError = "Divine farm resident \(world.people[i].id) cannot return home."
            return
        }
        let carried = world.people[i].carriedAmount
        guard carried >= 0,
              (carried == 0 && world.people[i].carriedResource == nil) ||
                world.people[i].carriedResource == .food,
              !carried.addingReportingOverflow(amount).overflow else {
            world.simulationError = "Divine farm resident \(world.people[i].id) cannot carry farm food."
            return
        }
        if path.points.count == 1, let h = world.houses.firstIndex(where: { $0.id == home.id }) {
            let gifts = world.people[i].carriedVisitorGifts ?? []
            guard let house = houseByAddingVisitorGifts(gifts, to: world.houses[h]),
                  house.food >= 0, (world.people[i].residentFarmSettlement?.carriedFood ?? 0) >= 0 else {
                world.simulationError = "Divine farm resident \(world.people[i].id) cannot deliver farm food."
                return
            }
            let (total, overflow) = house.food.addingReportingOverflow(world.people[i].residentFarmSettlement?.carriedFood ?? 0)
            guard !overflow, !total.addingReportingOverflow(carried + amount).overflow else {
                world.simulationError = "Divine farm resident \(world.people[i].id) cannot deliver farm food."
                return
            }
        }
        if let buildingIndex {
            guard collectFarmProduce(building: buildingIndex, person: i) else {
                world.simulationError = "Divine farm resident \(world.people[i].id) cannot collect farm food."
                return
            }
        }
        world.people[i].job?.finished = true
        world.people[i].visitorReturningHome = true
        if path.points.count == 1 {
            world.people[i].position = home.position
            world.people[i].journey = nil
            arriveHome(i, allowErrand: false)
        } else {
            world.people[i].journey = World.Journey(purpose: .home, points: path.points)
        }
    }
}

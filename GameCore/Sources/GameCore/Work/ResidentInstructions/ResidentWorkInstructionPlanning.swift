import Foundation

extension GameEngine {
    func stageCraftInterruptionForMarket(_ index: Int) -> (returnedRawInput: Int, returnedNails: Int)? {
        // The craft helper consumes only job-dependent cargo. Keep independent
        // possessions aside on this disposable stage while it settles the craft.
        let cargo = world.people[index]
        world.people[index].carriedTools = []
        world.people[index].carriedBricks = 0
        world.people[index].carriedUpgradeWood = nil
        world.people[index].carriedUpgradeIron = nil
        world.people[index].carriedCraftStone = nil
        world.people[index].carriedFarmItems = nil
        world.people[index].carriedProducts = nil
        world.people[index].carriedVisitorGifts = nil
        guard let settlement = interruptDivineCraft(residentIndex: index) else { return nil }
        world.people[index].carriedTools = cargo.carriedTools
        world.people[index].carriedBricks = cargo.carriedBricks
        world.people[index].carriedUpgradeWood = cargo.carriedUpgradeWood
        world.people[index].carriedUpgradeIron = cargo.carriedUpgradeIron
        world.people[index].carriedCraftStone = cargo.carriedCraftStone
        world.people[index].carriedFarmItems = cargo.carriedFarmItems
        world.people[index].carriedProducts = cargo.carriedProducts
        world.people[index].carriedVisitorGifts = cargo.carriedVisitorGifts
        return (settlement.returnedRawInput, settlement.returnedNails)
    }

    func replanResidentMarketOrder(residentID: ID, marketID: ID) -> Bool {
        guard case .success(let replanned) = stagedSameDayReplanning(afterOrderBy: residentID, at: marketID) else {
            return false
        }
        world = replanned
        return true
    }

    // Keep the large World value temporaries out of the dispatcher: a staged
    // interruption can re-enter it before the previous frame returns.
    func makeResidentWorkStage() -> GameEngine {
        let staged = GameEngine(world: world)
        staged.adoptResidentWorkStage(self)
        return staged
    }

    func adoptResidentWorkStage(_ staged: GameEngine) {
        world = staged.world
    }

    func issueNormalizedResidentOrder(
        residentID: ID, option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        switch residentWorkInstructionOptions(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let options):
            guard options.contains(option) else { return .failure(.staleOption) }
        }
        var staged = makeResidentWorkStage()
        guard let i = staged.world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let original = staged.world.people[i]
        let returning = original.journey?.purpose == .home
        guard original.visitorReturningHome != true || returning else {
            return .failure(.unsupportedInterruption)
        }
        staged.world.people[i].visitorReturningHome = nil
        staged.world.people[i].visitorDeferredDinnerDay = nil
        if returning, let job = original.job, job.finished, original.workedToday,
           job.divineFarm == nil, job.divineCraft == nil, job.divineGathering == nil,
           job.kind.objectKind != nil || job.kind == .farm ||
             [.craftWood, .craftIron, .craftStone].contains(job.kind) {
            staged.world.people[i].job?.finished = false
        }

        let priorSkillSettlement = staged.world.people[i].residentFarmSettlement
        let priorDayOrdinaryWork = returning && staged.world.workStateDay != staged.world.day &&
            staged.world.people[i].job.map {
                staged.ordinaryStartedWorkNeedsSettlement(staged.world.people[i], job: $0)
            } == true
        var raw = 0, nails = 0
        if let job = staged.world.people[i].job, job.kind == .builder {
            let ok = job.divineConstruction != nil
                ? staged.stageDivineConstructionInterruption(residentID: residentID)
                : staged.stageOrdinaryBuilderInterruption(residentID: residentID)
            guard ok else { return .failure(.unsupportedInterruption) }
        } else if staged.world.people[i].job?.kind == .market {
            let gifts = staged.world.people[i].carriedVisitorGifts
            staged.world.people[i].carriedVisitorGifts = nil
            let offers = staged.world.allMarketOffers.contains { $0.sellerID == residentID }
            if offers {
                guard staged.stageMarketWorkInterruption(residentID: residentID) else {
                    return .failure(.unsupportedInterruption)
                }
            } else {
                let job = staged.world.people[i].job
                guard !staged.world.people[i].workedToday,
                      job?.finished == true || job?.divineMarket == nil ||
                        job?.divineMarket?.phase == .collecting else {
                    return .failure(.unsupportedInterruption)
                }
                staged.world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
            }
            staged.world.people[i].carriedVisitorGifts = gifts
        } else if returning, staged.world.people[i].carriedResource == .luxury,
                  staged.world.people[i].job?.divineCraft == nil,
                  [.craftWood, .craftIron, .craftStone].contains(staged.world.people[i].job?.kind) {
            guard staged.retainReturningCompletedCraft(i) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingDivineCraftInterruption = true
        } else if let interruption = staged.stageOrderInterruption(
            residentID: residentID, allowIndependentCargo: true
        ) {
            guard case .success(let value) = interruption else {
                return .failure(.unsupportedInterruption)
            }
            staged = value.engine
            raw = value.returnedRawInput
            nails = value.returnedNails
            if priorDayOrdinaryWork {
                staged.world.people[i].residentFarmSettlement?.skillWorkDay =
                    priorSkillSettlement?.skillWorkDay ?? world.workStateDay ?? world.day
                staged.world.people[i].residentFarmSettlement?.skillWork =
                    priorSkillSettlement?.skillWork ?? []
            }
        }
        guard staged.retainSchoolResidentResources(i) else {
            return .failure(.unsupportedInterruption)
        }
        // A homeward trip retains its exact edge state. Existing destination
        // planners reverse it using current pace (D-595).
        if returning {
            staged.world.people[i].journey?.purpose = .workplace
            if staged.world.people[i].job == nil ||
                staged.world.people[i].job?.finished == true ||
                staged.world.people[i].job?.kind == .errand {
                staged.world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
            }
        }
        staged.stagingSchoolInterruption = true
        staged.stagingNormalizedResidentOrder = true
        let result = staged.issueResidentWorkInstructionDirect(residentID: residentID, option: option)
        guard case .success(let value) = result else { return result }
        guard staged.world.failure == nil else { return .failure(.simulationFailed) }
        let (totalRaw, rawOverflow) = value.returnedRawInput.addingReportingOverflow(raw)
        let (totalNails, nailsOverflow) = value.returnedNails.addingReportingOverflow(nails)
        guard !rawOverflow, !nailsOverflow else { return .failure(.simulationFailed) }
        var finalHomeState = value.homeState
        if returning, value.materialShortage, let prior = original.journey,
           prior.remainingOnEdge > 0,
           let duration = world.routeTimes(prior).steps.first,
           duration.isFinite, prior.remainingOnEdge < duration {
            // A shortage cancels the just-planned reversal: the resident was
            // already returning, so finish the original edge at its saved pace.
            guard !staged.world.people[i].isDead,
                  staged.world.people[i].journey?.purpose == .home else {
                return .failure(.unsupportedInterruption)
            }
            staged.world.people[i].journey = prior
            staged.world.people[i].visitorReturningHome = true
            finalHomeState = .travellingHome
        }
        if let dinner = original.visitorDeferredDinnerDay {
            staged.world.people[i].visitorDeferredDinnerDay = dinner
            if finalHomeState == .sleepingAtHome && !staged.world.people[i].isDead {
                staged.serveDeferredVisitorDinner(i)
                guard staged.world.failure == nil else { return .failure(.simulationFailed) }
            }
        }
        let died = staged.world.people[i].isDead
        adoptResidentWorkStage(staged)
        return .success(.init(residentID: value.residentID, task: value.task,
                              workplaceID: value.workplaceID,
                              outcome: died ? .residentDied : value.outcome,
                              homeState: died ? .notReturning : finalHomeState,
                              returnedRawInput: totalRaw, returnedNails: totalNails))
    }

    func issueResidentWorkInstructionDirect(
        residentID: ID,
        option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        let person: World.Person
        switch residentWorkInstructionPerson(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let value): person = value
        }
        guard let homeID = person.homeID,
              world.houses.contains(where: { $0.id == homeID }) else {
            return .failure(.householdNotFound)
        }

        let currentOptions: [ResidentWorkInstructionOption]
        switch residentWorkInstructionOptions(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let options): currentOptions = options
        }
        guard currentOptions.contains(option) else { return .failure(.staleOption) }

        if option.task == .farm {
            guard let workplaceID = option.workplaceID else { return .failure(.invalidOption) }
            let before = world
            let farmResult = executeDivineFarmOrder(residentID: residentID, workplaceID: workplaceID)
            return replanningAfterOrder(farmResult, residentID: residentID,
                                        workplaceID: workplaceID, before: before)
        }

        let orderBaseline = world
        let returnedRawInput: Int
        let returnedNails: Int
        let shortage: Bool
        if let gatheringTask = option.task.gatheringTask {
            switch applyDivineGatheringOrder(
                residentID: residentID,
                task: gatheringTask,
                workplaceID: option.workplaceID
            ) {
            case .failure(let error): return .failure(error)
            case .success(let plan):
                returnedRawInput = plan.returnedRawInput
                returnedNails = plan.returnedNails
                let updated = world.people.first { $0.id == residentID }
                shortage = updated?.divineSleeping == true ||
                    updated?.visitorReturningHome == true ||
                    updated?.journey?.purpose == .home
            }
        } else if let craftTask = option.task.craftTask {
            switch applyDivineCraftOrder(
                residentID: residentID,
                task: craftTask,
                workplaceID: option.workplaceID
            ) {
            case .failure(let error): return .failure(error)
            case .success(let plan):
                returnedRawInput = plan.returnedRawInput
                returnedNails = plan.returnedNails
                shortage = plan.sentHomeForMaterialShortage
            }
        } else {
            return .failure(.unsupportedTask)
        }

        if world.people.first(where: { $0.id == residentID })?.isDead == true {
            return .success(.init(residentID: residentID, task: option.task,
                                  workplaceID: option.workplaceID, outcome: .residentDied,
                                  homeState: .notReturning, returnedRawInput: returnedRawInput,
                                  returnedNails: returnedNails))
        }

        // D-592/D-593: an order that took a workplace place replans unstarted
        // ordinary residents atomically; a gap rolls the whole order back.
        if !shortage, let workplaceID = option.workplaceID {
            let probe = ResidentWorkInstructionResult(
                residentID: residentID, task: option.task, workplaceID: workplaceID,
                outcome: .ordered, homeState: .notReturning,
                returnedRawInput: returnedRawInput, returnedNails: returnedNails)
            if case .failure(let error) = replanningAfterOrder(
                .success(probe), residentID: residentID, workplaceID: workplaceID, before: orderBaseline) {
                return .failure(error)
            }
        }

        let updated = world.people.first { $0.id == residentID }
        let homeState: ResidentWorkInstructionHomeState
        if shortage {
            if updated?.divineSleeping == true,
               updated?.journey == nil, updated?.position == nil {
                homeState = .sleepingAtHome
            } else if updated?.visitorReturningHome == true ||
                        updated?.journey?.purpose == .home {
                homeState = .travellingHome
            } else {
                // A zero-length route may leave the resident already at home.
                homeState = .sleepingAtHome
            }
        } else {
            homeState = .notReturning
        }
        return .success(.init(
            residentID: residentID,
            task: option.task,
            workplaceID: option.workplaceID,
            outcome: shortage ? .sentHomeForMaterialShortage : .ordered,
            homeState: homeState,
            returnedRawInput: returnedRawInput,
            returnedNails: returnedNails
        ))
    }

    /// Commits the staged D-592/D-593 replan after a successful order, or
    /// restores the pre-order world and fails; never leaves a partial state.
    func replanningAfterOrder(
        _ result: Result<ResidentWorkInstructionResult, ResidentWorkInstructionError>,
        residentID: ID,
        workplaceID: ID?,
        before: World
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        guard case .success(let value) = result else { return result }
        guard world.failure == nil else {
            world = before
            return .failure(.simulationFailed)
        }
        guard value.outcome == .ordered, let workplaceID else { return result }
        switch stagedSameDayReplanning(afterOrderBy: residentID, at: workplaceID) {
        case .success(let replanned):
            world = replanned
            return result
        case .failure:
            world = before
            return .failure(.unsupportedTask)
        }
    }

    func applyDivineGatheringOrder(
        residentID: ID,
        task: ResidentGatheringInstruction,
        workplaceID: ID?
    ) -> Result<ResidentGatheringInstructionPlan, ResidentWorkInstructionError> {
        switch executeDivineGatheringOrder(
            residentID: residentID, task: task, workplaceID: workplaceID
        ) {
        case .failure(let error): return .failure(Self.mapResidentInstructionError(error))
        case .success(let plan): return .success(plan)
        }
    }

    func applyDivineCraftOrder(
        residentID: ID,
        task: ResidentCraftInstruction,
        workplaceID: ID?
    ) -> Result<ResidentCraftInstructionPlan, ResidentWorkInstructionError> {
        switch executeCraftOrder(
            residentID: residentID,
            kind: task.kind,
            forcedWorkplaceID: workplaceID
        ) {
        case .failure(let error): return .failure(Self.mapResidentInstructionError(error))
        case .success(let plan): return .success(plan)
        }
    }

    private static func mapResidentInstructionError(
        _ error: ResidentGatheringInstructionError
    ) -> ResidentWorkInstructionError {
        switch error {
        case .gameOver: .gameOver
        case .simulationFailed: .simulationFailed
        case .residentNotFound: .residentNotFound
        case .residentDead: .residentDead
        case .householdNotFound: .householdNotFound
        case .noWorkplace: .noWorkplace
        case .workplaceFull: .workplaceFull
        case .routeUnavailable: .routeUnavailable
        case .invalidReservation: .invalidReservation
        case .unsupportedInterruption: .unsupportedInterruption
        case .notAdult, .outsideSupportedTime, .insufficientSkill, .ineligible,
             .insufficientObjects, .alternativeNotImplemented:
            .unsupportedTask
        }
    }
}

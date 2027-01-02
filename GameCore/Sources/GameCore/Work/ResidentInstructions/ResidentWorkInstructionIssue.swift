import Foundation

extension GameEngine {
    /// Commits the order and matching hunt reward together.
    public func issueScavengerResidentWorkInstruction(
        residentID: ID, option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        executeScavengerResidentWorkInstruction(residentID: residentID, option: option, applyMoodPenalty: true)
    }

    func executeScavengerResidentWorkInstruction(
        residentID: ID, option: ResidentWorkInstructionOption, applyMoodPenalty: Bool
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        let staged = GameEngine(world: world)
        staged.world = world
        switch staged.executeResidentWorkInstruction(residentID: residentID, option: option) {
        case .failure(let error): return .failure(error)
        case .success(let result):
            if result.outcome == .ordered,
               case .failure = staged.completeScavengerAction(
                    targetID: residentID, key: option.scavengerTargetKey, itemKind: nil) {
                return .failure(.scavengerRewardUnavailable)
            }
            world = staged.world
            if applyMoodPenalty {
                world.registerMoodPenalty(personID: residentID)
            }
            return .success(result)
        }
    }

    /// Returns only work types with a free matching place. Unstarted
    /// autonomous assignments do not occupy a place (D-587). Options display
    /// current skill even when ordinary work eligibility would reject it
    /// (D-586).
    public func residentWorkInstructionOptions(
        residentID: ID
    ) -> Result<[ResidentWorkInstructionOption], ResidentWorkInstructionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !isFairResidentBusy(residentID) else { return .failure(.unsupportedInterruption) }
        let person: World.Person
        switch residentWorkInstructionPerson(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let value): person = value
        }
        guard person.newspaperFoodTrip == nil else { return .failure(.unsupportedInterruption) }
        guard person.pregnancyDueDay == nil else { return .success([]) }
        guard world.houses.contains(where: { $0.id == person.homeID }) else {
            return .failure(.householdNotFound)
        }

        var options: [ResidentWorkInstructionOption] = []
        for task in ResidentWorkInstructionTask.allCases {
            let level = skill(person, task.skill)
            if task == .teacher || task == .student {
                options.append(contentsOf: divineSchoolOptions(resident: person, task: task))
                continue
            }
            if task == .builder {
                for site in divineConstructionSites(excluding: residentID) where site.occupants < site.capacity {
                    let building = world.constructionProject(id: site.projectID)?.building ?? world.firstMarketProject.flatMap {
                        $0.building.id == site.projectID ? $0.building : nil
                    }
                    guard let building else { continue }
                    options.append(.init(task: .builder, skillLevel: level,
                                         workplaceID: site.projectID, workplaceName: building.name,
                                         workplaceType: building.type, workplacePosition: building.position))
                }
                do {
                    for house in world.houses.sorted(by: { $0.id < $1.id }) {
                        guard house.level < Balance.maximumHouseLevel,
                              world.constructionProject(id: house.id) == nil else { continue }
                        let target = house.level + 1
                        let costs = houseUpgradeMaterials(level: target, skill: max(Balance.minimumWorkSkill, level))
                        guard house.budget >= target * Balance.constructionCoinsPerLevel,
                              house.wood >= costs.0, house.iron >= costs.1,
                              house.bricks >= costs.2 else { continue }
                        options.append(.init(task: .builder, skillLevel: level,
                                             workplaceID: house.id, workplaceName: house.name,
                                             workplaceType: .house, workplacePosition: house.position))
                    }
                }
                continue
            }
            guard let buildingTypes = task.workplaceTypes else {
                options.append(.init(task: task, skillLevel: level, workplaceID: nil))
                continue
            }
            let buildings = world.buildings.filter { buildingTypes.contains($0.type) }.sorted { $0.id < $1.id }
            for building in buildings where task == .market
                ? divineMarketOccupancy(building.id, excluding: residentID) < Balance.marketOfferSlots
                : residentInstructionWorkplaceOccupancy(building.id, excluding: residentID) <
                    Balance.workerCapacity(level: building.level) {
                options.append(.init(task: task, skillLevel: level, workplaceID: building.id))
            }
        }
        return .success(options)
    }

    /// Applies a selected option immediately. The option is revalidated against
    /// current workplace capacity; unsupported interruptions fail atomically
    /// rather than silently selecting an autonomous alternative.
    @discardableResult
    public func issueResidentWorkInstruction(
        residentID: ID,
        option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        let result = executeResidentWorkInstruction(residentID: residentID, option: option)
        if case .success = result {
            world.registerMoodPenalty(personID: residentID)
        }
        return result
    }

    func executeResidentWorkInstruction(
        residentID: ID,
        option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        if !world.gameOver, world.failure == nil, isFairResidentBusy(residentID) {
            return .failure(.unsupportedInterruption)
        }
        if !world.gameOver, world.failure == nil,
           let person = world.people.first(where: { $0.id == residentID }),
           !person.isDead, person.newspaperFoodTrip != nil {
            return .failure(.unsupportedInterruption)
        }
        if let index = world.people.firstIndex(where: { $0.id == residentID }),
           let trip = world.people[index].residentBusTrip {
            if trip.phase == .riding {
                switch residentWorkInstructionOptions(residentID: residentID) {
                case .failure(let error): return .failure(error)
                case .success(let options):
                    guard options.contains(option) else { return .failure(.staleOption) }
                }
                let skipStopID = currentBusStopID(busIndex: trip.busIndex ?? 0)
                world.people[index].residentBusTrip?.pendingInstruction = .work(option)
                world.people[index].residentBusTrip?.pendingSkipStopID = skipStopID
                world.people[index].residentBusTrip?.pendingRemoteRequestID = nil
                return .success(.init(residentID: residentID, task: option.task,
                    workplaceID: option.workplaceID, outcome: .queuedUntilBusStop,
                    homeState: .notReturning, returnedRawInput: 0, returnedNails: 0))
            }
            let staged = GameEngine(projecting: world)
            staged.world.people[index].residentBusTrip = nil
            let result = staged.executeResidentWorkInstruction(residentID: residentID, option: option)
            guard case .success = result, staged.world.failure == nil else {
                if case .failure = result { return result }
                return .failure(.simulationFailed)
            }
            world = staged.world
            return result
        }
        let currentPerson = world.people.first(where: { $0.id == residentID })
        guard currentPerson?.pregnancyDueDay == nil else { return .failure(.unsupportedTask) }
        let currentJob = currentPerson?.job
        if currentPerson?.journey?.purpose == .shopping || currentPerson?.journey?.purpose == .eggs {
            let staged = makeResidentWorkStage()
            guard staged.stageOutboundErrandInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            let result = staged.executeResidentWorkInstruction(residentID: residentID, option: option)
            guard case .success = result, staged.world.failure == nil else {
                if case .failure = result { return result }
                return .failure(.simulationFailed)
            }
            adoptResidentWorkStage(staged)
            return result
        }
        if !stagingSchoolInterruption, let currentJob,
           (!currentJob.finished || currentPerson?.journey?.purpose == .home ||
            (currentJob.kind == .teacher && currentPerson?.workedToday == true)),
           currentJob.kind == .teacher || currentJob.kind == .student {
            return issueOrderInterruptingSchool(residentID: residentID, option: option, currentJob: currentJob)
        }
        if !stagingSchoolInterruption, currentPerson?.schoolAttendedToday == true {
            return issueOrderAfterSchoolAttendance(residentID: residentID, option: option)
        }
        if let person = currentPerson, let job = currentJob, job.finished,
           person.journey == nil,
           world.houses.contains(where: {
               $0.id == person.homeID && (person.position == nil || person.position == $0.position)
           }),
           person.workedToday || person.collectedToday > 0 ||
             (job.kind == .market && world.allMarketOffers.contains(where: { $0.sellerID == residentID })),
           let result = issueOrderAfterCompletedHomeWork(residentID: residentID, option: option, kind: job.kind) {
            return result
        }
        // Normalize gathering, farm and craft destinations on a disposable
        // world; only physical arrival may deliver independently typed cargo.
        if !stagingNormalizedResidentOrder,
           option.task != .teacher, option.task != .student,
           option.task != .market, option.task != .builder {
            return issueNormalizedResidentOrder(residentID: residentID, option: option)
        }
        return issueRemainingResidentOrder(residentID: residentID, option: option,
                                           currentPerson: currentPerson, currentJob: currentJob)
    }

    func issueOrderInterruptingSchool(
        residentID: ID, option: ResidentWorkInstructionOption, currentJob: World.Job
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        let staged = makeResidentWorkStage()
        guard let index = staged.world.people.firstIndex(where: { $0.id == residentID }),
              staged.stageSchoolInterruption(residentID: residentID),
              staged.retainSchoolResidentResources(index),
              staged.world.failure == nil else {
            return .failure(.unsupportedInterruption)
        }
        let attended = staged.world.people[index].schoolAttendedToday
        if staged.world.people[index].workedToday {
            if currentJob.finished && currentJob.kind == .teacher &&
                staged.world.workStateDay == staged.world.day {
                if staged.world.people[index].residentFarmSettlement == nil {
                    staged.world.people[index].residentFarmSettlement =
                        .init(carriedFood: 0, skillWorkDay: staged.world.day, skillWork: [])
                }
                staged.recordFarmSettlementWork(index, job: currentJob, qualifies: true)
                staged.recordEarnedFoodWageClaim(personID: residentID, deferredUntilNextDay: false)
            }
            guard currentJob.kind == .teacher,
                  staged.world.people[index].residentFarmSettlement?.skillWork.contains(where: {
                      $0.skill == .teaching && $0.qualifiesForRoll
                  }) == true else { return .failure(.unsupportedInterruption) }
            staged.world.people[index].workedToday = false
        }
        var deferredDinner: Int?
        if option.task == .builder {
            deferredDinner = staged.world.people[index].visitorDeferredDinnerDay
            staged.world.people[index].visitorDeferredDinnerDay = nil
            if staged.world.people[index].journey?.purpose == .home {
                staged.world.people[index].journey?.purpose = .workplace
                staged.world.people[index].job?.finished = false
                staged.world.people[index].visitorReturningHome = nil
            }
        }
        return issueOrderOnSchoolStage(staged, residentID: residentID, option: option,
                                       index: index, attended: attended, deferredDinner: deferredDinner)
    }

    func issueOrderAfterSchoolAttendance(
        residentID: ID, option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        let staged = makeResidentWorkStage()
        guard let index = staged.world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let deferredDinner: Int?
        if option.task == .builder {
            deferredDinner = staged.world.people[index].visitorDeferredDinnerDay
            staged.world.people[index].visitorDeferredDinnerDay = nil
        } else {
            deferredDinner = nil
        }
        return issueOrderOnSchoolStage(staged, residentID: residentID, option: option,
                                       index: index, attended: true, deferredDinner: deferredDinner)
    }

    func issueOrderOnSchoolStage(
        _ staged: GameEngine, residentID: ID, option: ResidentWorkInstructionOption,
        index: Int, attended: Bool?, deferredDinner: Int?
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        // Keep attendance persisted, but don't let ordinary-work validators
        // veto an explicit divine instruction because of it (D-586).
        staged.world.people[index].schoolAttendedToday = false
        staged.stagingSchoolInterruption = true
        let result = staged.executeResidentWorkInstruction(residentID: residentID, option: option)
        guard case .success(let value) = result, staged.world.failure == nil,
              let updated = staged.world.people.firstIndex(where: { $0.id == residentID }) else {
            if case .failure = result { return result }
            return .failure(.simulationFailed)
        }
        staged.world.people[updated].schoolAttendedToday = attended
        if let deferredDinner {
            staged.world.people[updated].visitorDeferredDinnerDay = deferredDinner
            if value.homeState == .sleepingAtHome {
                staged.serveDeferredVisitorDinner(updated)
                guard staged.world.failure == nil else { return .failure(.simulationFailed) }
            }
        }
        let finalResult = staged.world.people[updated].isDead ? value.reportingResidentDeath() : value
        adoptResidentWorkStage(staged)
        return .success(finalResult)
    }

    func issueOrderAfterCompletedHomeWork(
        residentID: ID, option: ResidentWorkInstructionOption, kind: World.WorkKind
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError>? {
        let staged = makeResidentWorkStage()
        let settled: Bool
        if kind == .market {
            // arriveHome already settled the offer. Remove its now-empty
            // record while keeping any day-end trading attribution.
            let offers = staged.world.allMarketOffers.filter { $0.sellerID == residentID }
            let gifts = staged.world.people.first(where: { $0.id == residentID })?.carriedVisitorGifts
            if let i = staged.world.people.firstIndex(where: { $0.id == residentID }) {
                staged.world.people[i].carriedVisitorGifts = nil
            }
            settled = offers.count == 1 && offers.allSatisfy {
                $0.remaining == 0 && $0.proceeds == 0
            } && staged.stageMarketWorkInterruption(residentID: residentID)
            if let i = staged.world.people.firstIndex(where: { $0.id == residentID }) {
                staged.world.people[i].carriedVisitorGifts = gifts
            }
        } else {
            settled = staged.stageCompletedHomeWorkInterruption(residentID: residentID)
        }
        guard settled else { return nil }
        let result = staged.executeResidentWorkInstruction(residentID: residentID, option: option)
        guard case .success = result, staged.world.failure == nil else {
            if case .failure = result { return result }
            return .failure(.simulationFailed)
        }
        adoptResidentWorkStage(staged)
        return result
    }

    // Keep destination-specific scratch storage off the stack of normalized
    // orders, including those that re-enter after an interruption.
    func issueRemainingResidentOrder(
        residentID: ID, option: ResidentWorkInstructionOption,
        currentPerson: World.Person?, currentJob: World.Job?
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        if option.task == .teacher || option.task == .student {
            return issueDivineSchoolInstruction(residentID: residentID, option: option)
        }
        if !stagingOrdinaryBuilderInterruption, currentJob?.kind == .builder,
           currentJob?.divineConstruction == nil {
            let staged = makeResidentWorkStage()
            guard staged.stageOrdinaryBuilderInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingOrdinaryBuilderInterruption = true
            let result = staged.executeResidentWorkInstruction(residentID: residentID, option: option)
            guard case .success = result, staged.world.failure == nil else {
                if case .failure = result { return result }
                return .failure(.simulationFailed)
            }
            adoptResidentWorkStage(staged)
            return result
        }
        if option.task == .builder {
            switch residentWorkInstructionOptions(residentID: residentID) {
            case .failure(let error): return .failure(error)
            case .success(let options):
                guard options.contains(option), let projectID = option.workplaceID else {
                    return .failure(.staleOption)
                }
                let staged = makeResidentWorkStage()
                if staged.world.constructionProject(id: projectID) == nil,
                   let house = staged.world.houses.first(where: { $0.id == projectID }),
                   let person = staged.world.people.first(where: { $0.id == residentID }) {
                    let target = house.level + 1
                    let level = max(Balance.minimumWorkSkill, staged.skill(person, .buildingEfficiency))
                    let costs = staged.houseUpgradeMaterials(level: target, skill: level)
                    let building = World.Building(id: house.id, name: house.name, type: .house,
                                                  position: house.position, level: house.level)
                    let project = World.ConstructionProject(
                        building: building, isNew: false, targetLevel: target,
                        payerHouseID: house.id, wood: costs.0, iron: costs.1, masonry: costs.2)
                    let coins = target * Balance.constructionCoinsPerLevel
                    guard !staged.world.queenEarned.addingReportingOverflow(coins).overflow else {
                        return .failure(.simulationFailed)
                    }
                    guard staged.payProject(project) else { return .failure(.staleOption) }
                    guard staged.world.addConstructionProject(project) else { return .failure(.simulationFailed) }
                    staged.emit(.buildingWorkStarted, severity: .low, details: staged.buildingFacts(building) +
                                [EventFact(key: "targetLevel", text: nil, number: target, entityID: nil)])
                }
                switch staged.executeDivineConstructionOrder(residentID: residentID, projectID: projectID) {
                case .failure(let error): return .failure(error)
                case .success(let value):
                    adoptResidentWorkStage(staged)
                    let person = world.people.first { $0.id == residentID }
                    let died = person?.isDead == true
                    let homeState: ResidentWorkInstructionHomeState = died || !value.shortage ? .notReturning :
                        (person?.journey?.purpose == .home ? .travellingHome : .sleepingAtHome)
                    return .success(.init(residentID: residentID, task: .builder, workplaceID: projectID,
                        outcome: died ? .residentDied : (value.shortage ? .sentHomeForMaterialShortage : .ordered),
                        homeState: homeState, returnedRawInput: value.returnedRawInput,
                        returnedNails: value.returnedNails))
                }
            }
        }
        if currentJob?.divineConstruction != nil, currentJob?.finished != true {
            let staged = makeResidentWorkStage()
            guard staged.stageDivineConstructionInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            let result = staged.executeResidentWorkInstruction(residentID: residentID, option: option)
            guard case .success = result, staged.world.failure == nil else {
                if case .failure = result { return result }
                return .failure(.simulationFailed)
            }
            adoptResidentWorkStage(staged)
            return result
        }
        if option.task == .market {
            switch residentWorkInstructionOptions(residentID: residentID) {
            case .failure(let error): return .failure(error)
            case .success(let options):
                guard options.contains(option), let marketID = option.workplaceID else {
                    return .failure(.staleOption)
                }
                let staged = makeResidentWorkStage()
                guard let index = staged.world.people.firstIndex(where: { $0.id == residentID }) else {
                    return .failure(.residentNotFound)
                }
                let returning = staged.world.people[index].journey?.purpose == .home
                let deferredDinner = staged.world.people[index].visitorDeferredDinnerDay
                guard staged.world.people[index].visitorReturningHome != true || returning else {
                    return .failure(.unsupportedInterruption)
                }
                // Normalize only on this disposable engine. A visitor return
                // may have marked a still-carried job finished before arrival.
                staged.world.people[index].visitorReturningHome = nil
                staged.world.people[index].visitorDeferredDinnerDay = nil
                if returning, currentJob?.finished == true, staged.world.people[index].workedToday,
                   let job = currentJob,
                   job.kind.objectKind != nil || job.kind == .farm ||
                     [.craftWood, .craftIron, .craftStone].contains(job.kind) {
                    staged.world.people[index].job?.finished = false
                }
                var previousRaw = 0, previousNails = 0
                if currentJob?.kind == .market &&
                    (currentJob?.finished == false ||
                     staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID })) {
                    // The market settlement does not touch independent gifts.
                    let gifts = staged.world.people[index].carriedVisitorGifts
                    staged.world.people[index].carriedVisitorGifts = nil
                    guard staged.stageMarketWorkInterruption(residentID: residentID) else {
                        return .failure(.unsupportedInterruption)
                    }
                    staged.world.people[index].carriedVisitorGifts = gifts
                } else if returning, staged.world.people[index].carriedResource == .luxury,
                          currentJob?.divineCraft == nil,
                          [.craftWood, .craftIron, .craftStone].contains(currentJob?.kind) {
                    // Keep the finished product typed across the job change,
                    // including a return trip that has crossed midnight.
                    guard staged.retainReturningCompletedCraft(index) else {
                        return .failure(.unsupportedInterruption)
                    }
                    staged.stagingDivineCraftInterruption = true
                } else if let job = staged.world.people[index].job,
                          staged.ordinaryStartedWorkNeedsSettlement(staged.world.people[index], job: job) {
                    guard staged.stageOrdinaryWorkInterruption(residentID: residentID, allowIndependentCargo: true) else {
                        return .failure(.unsupportedInterruption)
                    }
                    staged.stagingDivineCraftInterruption = job.kind != .farm
                } else if let job = staged.world.people[index].job,
                          job.divineGathering != nil ||
                            (job.kind.objectKind != nil && !job.finished &&
                             staged.world.people[index].workedToday && staged.world.people[index].collectedToday > 0) {
                    guard staged.stageGatheringInterruption(residentID: residentID, allowIndependentCargo: true) else {
                        return .failure(.unsupportedInterruption)
                    }
                } else if staged.world.people[index].job?.divineFarm != nil {
                    guard staged.stageFarmInterruption(residentID: residentID, allowIndependentCargo: true) else {
                        return .failure(.unsupportedInterruption)
                    }
                } else if staged.world.people[index].job?.divineCraft != nil {
                    guard let settlement = staged.stageCraftInterruptionForMarket(index) else {
                        return .failure(.unsupportedInterruption)
                    }
                    staged.stagingDivineCraftInterruption = true
                    previousRaw = settlement.returnedRawInput
                    previousNails = settlement.returnedNails
                } else if let interruption = staged.stageOrderInterruption(residentID: residentID) {
                    guard case .success(let stage) = interruption else {
                        return .failure(.unsupportedInterruption)
                    }
                    staged.adoptResidentWorkStage(stage.engine)
                    staged.stagingDivineCraftInterruption = stage.engine.stagingDivineCraftInterruption
                    previousRaw = stage.returnedRawInput
                    previousNails = stage.returnedNails
                }
                staged.world.people[index].visitorDeferredDinnerDay = deferredDinner
                let result = staged.startDivineMarketOrder(residentID: residentID, marketID: marketID)
                guard case .success(let started) = result else {
                    if case .failure(let error) = result { return .failure(error) }
                    return .failure(.simulationFailed)
                }
                let (raw, rawOverflow) = previousRaw.addingReportingOverflow(started.returnedRawInput)
                let (nails, nailOverflow) = previousNails.addingReportingOverflow(started.returnedNails)
                guard !rawOverflow, !nailOverflow, staged.world.failure == nil else {
                    return .failure(.simulationFailed)
                }
                if !started.shortage && !staged.world.people[index].isDead && !staged.world.gameOver {
                    guard staged.replanResidentMarketOrder(residentID: residentID, marketID: marketID) else {
                        return .failure(.unsupportedTask)
                    }
                }
                guard staged.world.failure == nil else { return .failure(.simulationFailed) }
                let person = staged.world.people.first { $0.id == residentID }
                let died = person?.isDead == true
                let homeState: ResidentWorkInstructionHomeState = died || !started.shortage ? .notReturning :
                    (person?.journey?.purpose == .home ? .travellingHome : .sleepingAtHome)
                adoptResidentWorkStage(staged)
                return .success(.init(residentID: residentID, task: .market, workplaceID: marketID,
                                      outcome: died ? .residentDied :
                                          (started.shortage ? .sentHomeForMaterialShortage : .ordered),
                                      homeState: homeState,
                                      returnedRawInput: raw, returnedNails: nails))
            }
        }
        if currentJob?.kind == .market {
            switch residentWorkInstructionOptions(residentID: residentID) {
            case .failure(let error): return .failure(error)
            case .success(let options):
                guard options.contains(option) else { return .failure(.staleOption) }
            }
            let staged = makeResidentWorkStage()
            guard staged.stageMarketWorkInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            // Immediate gathering shortage must preserve a reversed mid-edge
            // journey just as for other staged interruptions.
            staged.stagingGatheringInterruption = true
            let result = staged.issueResidentWorkInstructionDirect(residentID: residentID, option: option)
            guard case .success = result else { return result }
            guard staged.world.failure == nil else { return .failure(.simulationFailed) }
            adoptResidentWorkStage(staged)
            return result
        }
        if currentJob?.divineGathering != nil ||
            (currentJob?.kind.objectKind != nil && currentJob?.finished == false &&
             currentPerson?.workedToday == true && (currentPerson?.collectedToday ?? 0) > 0) {
            switch residentWorkInstructionOptions(residentID: residentID) {
            case .failure(let error): return .failure(error)
            case .success(let options):
                guard options.contains(option) else { return .failure(.staleOption) }
            }
            let staged = makeResidentWorkStage()
            guard staged.stageGatheringInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingGatheringInterruption = true
            let result = staged.issueResidentWorkInstructionDirect(residentID: residentID, option: option)
            guard case .success = result else { return result }
            guard staged.world.failure == nil else { return .failure(.simulationFailed) }
            adoptResidentWorkStage(staged)
            return result
        }
        if let currentJob, currentJob.divineCraft != nil {
            switch residentWorkInstructionOptions(residentID: residentID) {
            case .failure(let error): return .failure(error)
            case .success(let options):
                guard options.contains(option) else { return .failure(.staleOption) }
            }
            guard let index = world.people.firstIndex(where: { $0.id == residentID }) else {
                return .failure(.residentNotFound)
            }
            let staged = makeResidentWorkStage()
            guard let settlement = staged.interruptDivineCraft(residentIndex: index) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingDivineCraftInterruption = true
            let result = staged.issueResidentWorkInstructionDirect(residentID: residentID, option: option)
            guard case .success(let value) = result else { return result }
            let (returnedRawInput, rawOverflow) =
                value.returnedRawInput.addingReportingOverflow(settlement.returnedRawInput)
            let (returnedNails, nailsOverflow) =
                value.returnedNails.addingReportingOverflow(settlement.returnedNails)
            guard !rawOverflow, !nailsOverflow, staged.world.failure == nil else {
                return .failure(.simulationFailed)
            }
            staged.stagingDivineCraftInterruption = false
            adoptResidentWorkStage(staged)
            return .success(.init(
                residentID: value.residentID,
                task: value.task,
                workplaceID: value.workplaceID,
                outcome: value.outcome,
                homeState: value.homeState,
                returnedRawInput: returnedRawInput,
                returnedNails: returnedNails
            ))
        }
        guard currentJob?.divineFarm != nil else {
            return issueResidentWorkInstructionDirect(residentID: residentID, option: option)
        }
        switch residentWorkInstructionOptions(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let options):
            guard options.contains(option) else { return .failure(.staleOption) }
        }
        let staged = makeResidentWorkStage()
        guard staged.stageFarmInterruption(residentID: residentID) else {
            return .failure(.unsupportedInterruption)
        }
        staged.stagingFarmInterruption = true
        let result = staged.issueResidentWorkInstructionDirect(residentID: residentID, option: option)
        guard case .success = result else { return result }
        guard staged.world.failure == nil else { return .failure(.simulationFailed) }
        adoptResidentWorkStage(staged)
        return result
    }
}

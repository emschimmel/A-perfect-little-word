import Foundation

/// Work requested by the visitor through a resident conversation.
/// These cases are intentionally limited to work types with an existing
/// resident-order execution path.
public enum ResidentWorkInstructionTask: String, Codable, CaseIterable, Sendable {
    case wood, iron, stone, hunting, plants, farm, market, builder, teacher, student
    case craftWood, craftIron, craftStone

    fileprivate var gatheringTask: ResidentGatheringInstruction? {
        switch self {
        case .wood: .wood
        case .iron: .iron
        case .stone: .stone
        case .hunting: .hunting
        case .plants: .plants
        case .farm, .market, .builder, .teacher, .student, .craftWood, .craftIron, .craftStone: nil
        }
    }

    fileprivate var craftTask: ResidentCraftInstruction? {
        switch self {
        case .craftWood: .wood
        case .craftIron: .iron
        case .craftStone: .stone
        case .wood, .iron, .stone, .hunting, .plants, .farm, .market, .builder, .teacher, .student: nil
        }
    }

    fileprivate var workplaceTypes: [BuildingType]? {
        switch self {
        case .wood: [.woodGathererOffice]
        case .iron: [.ironGathererOffice]
        case .stone: [.stoneGathererOffice]
        case .hunting: [.huntingOffice]
        case .farm: [.farmPlants, .farmAnimals]
        case .market: [.market]
        case .builder: []
        case .teacher, .student: [.school]
        case .craftWood: [.woodWorker]
        case .craftIron: [.forge]
        case .craftStone: [.stoneMasonry]
        case .plants: nil
        }
    }

    public var skill: Skill {
        switch self {
        case .wood: .woodGathering
        case .iron: .ironGathering
        case .stone: .stoneGathering
        case .hunting: .hunting
        case .plants: .farming
        case .farm: .farming
        case .market: .trading
        case .builder: .buildingEfficiency
        case .teacher, .student: .teaching
        case .craftWood: .woodWorking
        case .craftIron: .ironWorking
        case .craftStone: .stoneWorking
        }
    }
}

/// One selectable task/workplace pair. A nil workplace is used only for plant
/// gathering, which has no building in the existing simulation model.
public struct ResidentWorkInstructionOption: Equatable, Codable, Sendable {
    public let task: ResidentWorkInstructionTask
    public let skillLevel: Int
    public let workplaceID: ID?
    /// Populated for construction projects, including not-yet-built sites.
    public let workplaceName: String?
    public let workplaceType: BuildingType?
    public let workplacePosition: GridPoint?
    /// D-605: chosen skill for a school student; nil for other tasks.
    public let studySkill: Skill?

    /// Stable quest identity, independent of the resident's changing skill level.
    public var scavengerTargetKey: String {
        "work:\(task.rawValue):\(workplaceID.map(String.init) ?? "-"):\(studySkill?.rawValue ?? "-")"
    }

    public init(task: ResidentWorkInstructionTask, skillLevel: Int, workplaceID: ID?,
                workplaceName: String? = nil, workplaceType: BuildingType? = nil,
                workplacePosition: GridPoint? = nil, studySkill: Skill? = nil) {
        self.task = task
        self.skillLevel = skillLevel
        self.workplaceID = workplaceID
        self.workplaceName = workplaceName
        self.workplaceType = workplaceType
        self.workplacePosition = workplacePosition
        self.studySkill = studySkill
    }
}

public enum ResidentWorkInstructionError: Error, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case residentNotFound
    case residentDead
    case householdNotFound
    case noWorkplace
    case workplaceFull
    case routeUnavailable
    case unsupportedTask
    case unsupportedInterruption
    case invalidReservation
    case staleOption
    case invalidOption
    case scavengerRewardUnavailable
}

public enum ResidentWorkInstructionOutcome: String, Codable, Sendable {
    case ordered
    case sentHomeForMaterialShortage
    case residentDied
}

public enum ResidentWorkInstructionHomeState: String, Codable, Sendable {
    case notReturning
    case travellingHome
    case sleepingAtHome
}

public struct ResidentWorkInstructionResult: Equatable, Sendable {
    public let residentID: ID
    public let task: ResidentWorkInstructionTask
    public let workplaceID: ID?
    public let outcome: ResidentWorkInstructionOutcome
    public let homeState: ResidentWorkInstructionHomeState
    public let returnedRawInput: Int
    public let returnedNails: Int

    public var materialShortage: Bool {
        outcome == .sentHomeForMaterialShortage
    }

    public init(
        residentID: ID,
        task: ResidentWorkInstructionTask,
        workplaceID: ID?,
        outcome: ResidentWorkInstructionOutcome,
        homeState: ResidentWorkInstructionHomeState,
        returnedRawInput: Int,
        returnedNails: Int
    ) {
        self.residentID = residentID
        self.task = task
        self.workplaceID = workplaceID
        self.outcome = outcome
        self.homeState = homeState
        self.returnedRawInput = returnedRawInput
        self.returnedNails = returnedNails
    }
}

private extension ResidentWorkInstructionResult {
    func reportingResidentDeath() -> Self {
        .init(residentID: residentID, task: task, workplaceID: workplaceID,
              outcome: .residentDied, homeState: .notReturning,
              returnedRawInput: returnedRawInput, returnedNails: returnedNails)
    }
}

extension GameEngine {
    /// Commits the order and matching hunt reward together.
    public func issueScavengerResidentWorkInstruction(
        residentID: ID, option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        let staged = GameEngine(world: world)
        staged.world = world
        switch staged.issueResidentWorkInstruction(residentID: residentID, option: option) {
        case .failure(let error): return .failure(error)
        case .success(let result):
            if result.outcome == .ordered,
               case .failure = staged.completeScavengerAction(
                    targetID: residentID, key: option.scavengerTargetKey, itemKind: nil) {
                return .failure(.scavengerRewardUnavailable)
            }
            world = staged.world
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
        let person: World.Person
        switch residentWorkInstructionPerson(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let value): person = value
        }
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
                    let building = world.constructionProject.flatMap {
                        $0.building.id == site.projectID ? $0.building : nil
                    } ?? world.firstMarketProject.flatMap {
                        $0.building.id == site.projectID ? $0.building : nil
                    }
                    guard let building else { continue }
                    options.append(.init(task: .builder, skillLevel: level,
                                         workplaceID: site.projectID, workplaceName: building.name,
                                         workplaceType: building.type, workplacePosition: building.position))
                }
                if world.constructionProject == nil, world.firstMarketProject == nil,
                   world.deferredConstructionProject == nil {
                    for house in world.houses.sorted(by: { $0.id < $1.id }) {
                        guard house.level < Balance.maximumHouseLevel else { continue }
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
        let currentPerson = world.people.first(where: { $0.id == residentID })
        guard currentPerson?.pregnancyDueDay == nil else { return .failure(.unsupportedTask) }
        let currentJob = currentPerson?.job
        if currentPerson?.journey?.purpose == .shopping || currentPerson?.journey?.purpose == .eggs {
            let staged = makeResidentWorkStage()
            guard staged.stageOutboundErrandInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            let result = staged.issueResidentWorkInstruction(residentID: residentID, option: option)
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

    private func issueOrderInterruptingSchool(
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

    private func issueOrderAfterSchoolAttendance(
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

    private func issueOrderOnSchoolStage(
        _ staged: GameEngine, residentID: ID, option: ResidentWorkInstructionOption,
        index: Int, attended: Bool?, deferredDinner: Int?
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        // Keep attendance persisted, but don't let ordinary-work validators
        // veto an explicit divine instruction because of it (D-586).
        staged.world.people[index].schoolAttendedToday = false
        staged.stagingSchoolInterruption = true
        let result = staged.issueResidentWorkInstruction(residentID: residentID, option: option)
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

    private func issueOrderAfterCompletedHomeWork(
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
        let result = staged.issueResidentWorkInstruction(residentID: residentID, option: option)
        guard case .success = result, staged.world.failure == nil else {
            if case .failure = result { return result }
            return .failure(.simulationFailed)
        }
        adoptResidentWorkStage(staged)
        return result
    }

    // Keep destination-specific scratch storage off the stack of normalized
    // orders, including those that re-enter after an interruption.
    private func issueRemainingResidentOrder(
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
            let result = staged.issueResidentWorkInstruction(residentID: residentID, option: option)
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
                if staged.world.constructionProject == nil, staged.world.firstMarketProject == nil,
                   staged.world.deferredConstructionProject == nil,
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
                    staged.world.constructionProject = project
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
            let result = staged.issueResidentWorkInstruction(residentID: residentID, option: option)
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

    private func stageCraftInterruptionForMarket(_ index: Int) -> (returnedRawInput: Int, returnedNails: Int)? {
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

    private func replanResidentMarketOrder(residentID: ID, marketID: ID) -> Bool {
        guard case .success(let replanned) = stagedSameDayReplanning(afterOrderBy: residentID, at: marketID) else {
            return false
        }
        world = replanned
        return true
    }

    // Keep the large World value temporaries out of the dispatcher: a staged
    // interruption can re-enter it before the previous frame returns.
    private func makeResidentWorkStage() -> GameEngine {
        let staged = GameEngine(world: world)
        staged.adoptResidentWorkStage(self)
        return staged
    }

    private func adoptResidentWorkStage(_ staged: GameEngine) {
        world = staged.world
    }

    private func issueNormalizedResidentOrder(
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

    private func issueResidentWorkInstructionDirect(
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
    private func replanningAfterOrder(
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

    private func applyDivineGatheringOrder(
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

    private func applyDivineCraftOrder(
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

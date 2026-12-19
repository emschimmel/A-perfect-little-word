import Foundation

extension GameEngine {
    /// Stage a normal builder's already completed day before replacing its
    /// job. WorkDay sets workedToday only after that day completes. A still
    /// unfinished ordinary day earns no construction progress (D-386).
    func stageOrdinaryBuilderInterruption(residentID: ID) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              !world.people[i].isDead, let job = world.people[i].job,
              job.kind == .builder, job.divineConstruction == nil else { return false }
        if !world.people[i].workedToday {
            let position = world.people[i].position
            let projectPosition = world.constructionProject.flatMap {
                $0.building.id == job.buildingID ? $0.building.position : nil
            } ?? world.firstMarketProject.flatMap {
                $0.building.id == job.buildingID ? $0.building.position : nil
            }
            if !job.finished, world.minute >= Balance.workStartMinute,
               world.people[i].journey == nil, let position,
               position == projectPosition {
                recordEarnedFoodWageClaim(personID: residentID, deferredUntilNextDay: false)
                guard world.failure == nil else { return false }
                var settlement = world.people[i].residentFarmSettlement ??
                    ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
                settlement.recordWork(day: world.day, skill: .buildingEfficiency, qualifies: true,
                                      workplaceID: job.buildingID, kind: .builder)
                world.people[i].residentFarmSettlement = settlement
            }
            return true
        }
        // A prior day's job can still exist while its owner is returning
        // home; its progress has already been settled at midnight.
        guard world.workStateDay == world.day else {
            world.people[i].workedToday = false
            return true
        }
        guard let projectID = job.buildingID else { return false }
        let units = builderWorkUnits(world.people[i])
        guard units >= 0 else { return false }
        if let project = world.constructionProject, project.building.id == projectID {
            let (total, overflow) = project.workUnits.addingReportingOverflow(units)
            guard !overflow else { return false }
            world.constructionProject?.workUnits = total
            world.constructionProject?.divineWorkedDay = world.day
        } else if let project = world.firstMarketProject, project.building.id == projectID {
            let (total, overflow) = project.workUnits.addingReportingOverflow(units)
            guard !overflow else { return false }
            world.firstMarketProject?.workUnits = total
            world.firstMarketProject?.divineWorkedDay = world.day
        } else {
            return false
        }
        recordEarnedFoodWageClaim(personID: residentID, deferredUntilNextDay: false)
        guard world.failure == nil else { return false }
        var settlement = world.people[i].residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        settlement.recordWork(day: world.day, skill: .buildingEfficiency, qualifies: true,
                              workplaceID: projectID, kind: .builder)
        world.people[i].residentFarmSettlement = settlement
        world.people[i].workedToday = false
        return true
    }

    struct DivineConstructionSite {
        let projectID: ID
        let targetLevel: Int
        let capacity: Int
        let occupants: Int
    }

    /// D-599/D-587: capacity is the target-level worker capacity, not the
    /// current level of an upgraded workplace. Only builders occupy a
    /// construction slot; the building's ordinary employees do not.
    /// This read-only helper deliberately does not advertise an executable
    /// instruction until the remaining execution rules are implemented.
    func divineConstructionSites(excluding residentID: ID) -> [DivineConstructionSite] {
        var sites: [(id: ID, level: Int, position: GridPoint)] = []
        if let project = world.constructionProject,
           project.workUnits < min(project.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits {
            sites.append((project.building.id, project.targetLevel, project.building.position))
        }
        if let project = world.firstMarketProject, project.workUnits < Balance.firstMarketWorkUnits {
            sites.append((project.building.id, Balance.starterLevel, project.building.position))
        }
        return sites.sorted { $0.id < $1.id }.map { site in
            let count = world.people.filter { person in
                guard person.id != residentID, !person.isDead,
                      let job = person.job, job.kind == .builder,
                      job.buildingID == site.id, !job.finished,
                      person.journey?.purpose != .home else { return false }
                // Divine orders reserve their slot while travelling; ordinary
                // assignments do not reserve it until actual work begins.
                if job.divineConstruction != nil { return true }
                if person.workedToday { return true }
                return person.journey == nil && person.position == site.position
            }.count
            return DivineConstructionSite(
                projectID: site.id, targetLevel: site.level,
                capacity: Balance.workerCapacity(level: site.level), occupants: count
            )
        }
    }

    struct DivineConstructionResult {
        var shortage: Bool
        var returnedRawInput: Int
        var returnedNails: Int
    }

    /// An autonomous craft returning home has already earned its output.
    /// Its old job identifies the product, so save that identity before
    /// replacing the job. No inputs are returned for completed work.
    private func stageReturningOrdinaryCraftForConstruction(residentIndex i: Int) -> Bool {
        let person = world.people[i]
        guard let job = person.job, job.divineCraft == nil,
              [.craftWood, .craftIron, .craftStone].contains(job.kind),
              person.journey?.purpose == .home,
              job.reservedCraftInput == nil, job.reservedNails == nil,
              person.carriedAmount >= 0,
              (person.carriedAmount == 0 &&
               (person.carriedResource == nil || person.carriedResource == .luxury)) ||
                (person.carriedAmount > 0 && person.carriedResource == .luxury),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false
        else { return false }
        let amount = person.carriedAmount
        if amount > 0 {
            let output: World.CarriedCraftOutput
            if let item = job.productFarmItem {
                output = .farmItem(item, amount)
            } else if let tool = job.productTool {
                output = .tool(tool, amount)
            } else if let product = job.product {
                output = product == .bricks ? .bricks(amount) : .product(product, amount)
            } else if job.kind == .craftIron && job.skill >= Balance.nailsMinimumSkill {
                output = .product(.nails, amount)
            } else if job.kind == .craftStone && job.skill >= Balance.brickCraftMinimumSkill {
                output = .bricks(amount)
            } else {
                output = .goods(amount)
            }
            world.people[i].carriedCraftOutputs = (person.carriedCraftOutputs ?? []) + [output]
        }
        if person.workedToday && world.workStateDay == world.day {
            var settlement = person.residentFarmSettlement ??
                ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
            settlement.recordWork(day: world.day, skill: job.kind.skill, qualifies: true,
                                  workplaceID: job.buildingID, kind: job.kind)
            world.people[i].residentFarmSettlement = settlement
        }
        world.people[i].carriedAmount = 0
        world.people[i].carriedResource = nil
        world.people[i].workedToday = false
        return true
    }

    /// Call on a staged engine before replacing a divine construction order.
    /// Credited project progress already belongs to the project; retaining the
    /// skill record and wage makes changing the person's job safe.
    func stageDivineConstructionInterruption(residentID: ID) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              let job = world.people[i].job, job.kind == .builder,
              job.divineConstruction != nil,
              !job.finished || world.people[i].journey?.purpose == .home else { return false }
        let person = world.people[i]
        var settlement = person.residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        if job.divineConstruction?.lastWorkDay == world.day {
            settlement.recordWork(day: world.day, skill: .buildingEfficiency, qualifies: true,
                                  workplaceID: job.buildingID, kind: .builder)
            world.people[i].divineBuilderWageDay = world.day
        }
        world.people[i].residentFarmSettlement = settlement
        world.people[i].workedToday = false
        world.people[i].job?.divineConstruction = nil
        return true
    }

    /// Validate interruption, project payment and same-day replanning on one
    /// isolated copy. A failed operation never commits partial state.
    func executeDivineConstructionOrder(
        residentID: ID, projectID: ID
    ) -> Result<DivineConstructionResult, ResidentWorkInstructionError> {
        let staged = GameEngine(world: world)
        staged.world = world
        guard let index = staged.world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let person = staged.world.people[index]
        let returning = person.journey?.purpose == .home
        guard person.visitorReturningHome != true || returning else {
            return .failure(.unsupportedInterruption)
        }
        // The existing work settlement helpers validate return and dinner
        // flags. Detach them only on this disposable engine, retaining the
        // meal for the next physical return, as with school orders.
        let deferredDinner = person.visitorDeferredDinnerDay
        staged.world.people[index].visitorReturningHome = nil
        staged.world.people[index].visitorDeferredDinnerDay = nil
        if returning, let old = person.job, old.finished, person.workedToday,
           old.divineFarm == nil, old.divineCraft == nil,
           old.kind.objectKind != nil || old.kind == .farm ||
             [.craftWood, .craftIron, .craftStone].contains(old.kind) {
            staged.world.people[index].job?.finished = false
        }
        let result = staged.applyDivineConstructionOrder(residentID: residentID, projectID: projectID)
        guard case .success(let value) = result else { return result }
        guard staged.world.failure == nil else { return .failure(.simulationFailed) }
        staged.world.people[index].visitorDeferredDinnerDay = deferredDinner
        if deferredDinner != nil, value.shortage,
           staged.world.people[index].journey == nil {
            staged.serveDeferredVisitorDinner(index)
            guard staged.world.failure == nil else { return .failure(.simulationFailed) }
        }
        if !value.shortage {
            switch staged.stagedSameDayReplanning(afterOrderBy: residentID, at: projectID) {
            case .success(let replanned): staged.world = replanned
            case .failure: return .failure(.unsupportedInterruption)
            }
        }
        guard staged.world.failure == nil else { return .failure(.simulationFailed) }
        world = staged.world
        return .success(value)
    }

    private func applyDivineConstructionOrder(
        residentID: ID, projectID: ID
    ) -> Result<DivineConstructionResult, ResidentWorkInstructionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let i = world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        guard !world.people[i].isDead else { return .failure(.residentDead) }
        guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else {
            return .failure(.householdNotFound)
        }
        guard let site = divineConstructionSites(excluding: residentID).first(where: {
            $0.projectID == projectID
        }) else { return .failure(.noWorkplace) }
        guard site.occupants < site.capacity else { return .failure(.workplaceFull) }
        let project = world.constructionProject.flatMap { $0.building.id == projectID ? $0 : nil }
        let firstMarket = world.firstMarketProject.flatMap { $0.building.id == projectID ? $0 : nil }
        guard let building = project?.building ?? firstMarket?.building else {
            return .failure(.noWorkplace)
        }

        var returnedRaw = 0
        var returnedNails = 0
        var stagedCraft = stagingDivineCraftInterruption
        if world.people[i].job?.divineConstruction != nil {
            guard stageDivineConstructionInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
        } else if world.people[i].job?.divineCraft != nil {
            guard let result = interruptDivineCraft(residentIndex: i, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
            returnedRaw = result.returnedRawInput
            returnedNails = result.returnedNails
            stagedCraft = true
        } else if let job = world.people[i].job,
                  ordinaryStartedWorkNeedsSettlement(world.people[i], job: job),
                  !(job.kind != .farm && world.people[i].journey?.purpose == .home &&
                    world.workStateDay != world.day) {
            let previousSkills = world.people[i].residentFarmSettlement
            let alreadySettledDay = world.people[i].journey?.purpose == .home &&
                world.workStateDay != world.day
            guard stageOrdinaryWorkInterruption(residentID: residentID, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
            if alreadySettledDay {
                // Midnight already settled the previous day's skill rolls.
                // Retain the helper's cargo changes without assigning that
                // work a second roll on the following calendar day.
                world.people[i].residentFarmSettlement?.skillWorkDay = previousSkills?.skillWorkDay ?? world.day
                world.people[i].residentFarmSettlement?.skillWork = previousSkills?.skillWork ?? []
            }
            stagedCraft = [.craftWood, .craftIron, .craftStone].contains(job.kind)
        } else if let job = world.people[i].job,
                  [.craftWood, .craftIron, .craftStone].contains(job.kind),
                  job.divineCraft == nil, world.people[i].journey?.purpose == .home,
                  (world.people[i].workedToday || world.people[i].carriedResource == .luxury) {
            guard stageReturningOrdinaryCraftForConstruction(residentIndex: i) else {
                return .failure(.unsupportedInterruption)
            }
            stagedCraft = true
        } else if world.people[i].job?.divineFarm != nil {
            guard stageFarmInterruption(residentID: residentID, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
        } else if world.people[i].job?.divineGathering != nil ||
                    (world.people[i].job?.kind.objectKind != nil &&
                     world.people[i].workedToday && world.people[i].collectedToday > 0) {
            guard stageGatheringInterruption(residentID: residentID, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
        } else if world.people[i].job?.kind == .market {
            if world.people[i].job?.finished != true ||
                world.allMarketOffers.contains(where: { $0.sellerID == residentID }) {
                let gifts = world.people[i].carriedVisitorGifts
                world.people[i].carriedVisitorGifts = nil
                guard stageMarketWorkInterruption(residentID: residentID) else {
                    return .failure(.unsupportedInterruption)
                }
                world.people[i].carriedVisitorGifts = gifts
            }
        } else if world.people[i].job?.kind == .builder {
            guard stageOrdinaryBuilderInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
        }

        let person = world.people[i]
        guard !person.workedToday, person.collectedToday == 0,
              person.schoolAttendedToday != true, person.carriedAmount >= 0,
              (person.carriedAmount == 0 && person.carriedResource == nil) ||
                (person.carriedAmount > 0 && person.carriedResource != nil &&
                 person.carriedResource != .luxury),
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
              person.visitorReturningHome != true || person.journey?.purpose == .home,
              !world.allMarketOffers.contains(where: { $0.sellerID == residentID }) else {
            return .failure(.unsupportedInterruption)
        }
        if let old = person.job, !old.finished {
            // These possessions are already typed independently of the job,
            // and construction does not consume them. Leave them on the
            // resident for the existing physical delivery on the next return.
            var validationPerson = person
            validationPerson.carriedAmount = 0
            validationPerson.carriedResource = nil
            validationPerson.carriedTools = []
            validationPerson.carriedBricks = 0
            validationPerson.carriedUpgradeWood = nil
            validationPerson.carriedUpgradeIron = nil
            validationPerson.carriedCraftStone = nil
            validationPerson.carriedFarmItems = nil
            validationPerson.carriedProducts = nil
            validationPerson.carriedVisitorGifts = nil
            validationPerson.visitorReturningHome = nil
            if old.kind == .errand && person.journey?.purpose == .home {
                validationPerson.journey = nil
            }
            guard canInterruptUnstartedResidentWork(validationPerson, job: old) else {
                return .failure(.unsupportedInterruption)
            }
            if [.craftWood, .craftIron, .craftStone].contains(old.kind), !stagedCraft {
                guard let h = world.houses.firstIndex(where: { $0.id == person.homeID }),
                      let raw = old.reservedCraftInput, raw >= 0,
                      old.kind != .craftWood || old.skill <= Balance.woodworkingNailThreshold ||
                        old.reservedNails != nil else {
                    return .failure(.invalidReservation)
                }
                let nails = old.reservedNails ?? 0
                guard nails >= 0, !world.houses[h].nails.addingReportingOverflow(nails).overflow else {
                    return .failure(.invalidReservation)
                }
                switch old.kind {
                case .craftWood:
                    guard !world.houses[h].wood.addingReportingOverflow(raw).overflow else { return .failure(.invalidReservation) }
                    world.houses[h].wood += raw
                case .craftIron:
                    guard !world.houses[h].iron.addingReportingOverflow(raw).overflow else { return .failure(.invalidReservation) }
                    world.houses[h].iron += raw
                case .craftStone:
                    guard !world.houses[h].stone.addingReportingOverflow(raw).overflow else { return .failure(.invalidReservation) }
                    world.houses[h].stone += raw
                default: break
                }
                world.houses[h].nails += nails
                let (newRaw, rawOverflow) = returnedRaw.addingReportingOverflow(raw)
                let (newNails, nailsOverflow) = returnedNails.addingReportingOverflow(nails)
                guard !rawOverflow, !nailsOverflow else { return .failure(.invalidReservation) }
                returnedRaw = newRaw
                returnedNails = newNails
            }
        }
        let start = person.position ?? home.position
        guard let path = route(start, building.position),
              route(start, home.position) != nil else { return .failure(.routeUnavailable) }
        var journey = path.points.count > 1
            ? World.Journey(purpose: .workplace, points: path.points) : nil
        var reversePrefix: GridPoint?
        var reverseDuration = 0.0
        if let prior = person.journey {
            guard (prior.purpose == .workplace || prior.purpose == .home ||
                   (person.job?.kind.objectKind != nil &&
                    (prior.purpose == .target || prior.purpose == .exploration))),
                  prior.next >= 1, prior.next < prior.points.count,
                  prior.points[prior.next - 1] == start,
                  prior.remainingOnEdge.isFinite, prior.remainingOnEdge >= 0,
                  let duration = world.routeTimes(prior).steps.first, duration.isFinite,
                  duration > 0, prior.remainingOnEdge <= duration
            else { return .failure(.unsupportedInterruption) }
            // A zero remainder denotes an edge not yet entered, not an edge
            // already traversed. Only reverse when actually between vertices.
            if prior.remainingOnEdge > 0 {
                guard let reverse = world.currentPaceEdgeMinutes(duration - prior.remainingOnEdge,
                                                                  onCurrentEdgeOf: prior) else {
                    return .failure(.unsupportedInterruption)
                }
                if reverse > 0 {
                    reversePrefix = prior.points[prior.next]
                    reverseDuration = reverse
                    journey = World.Journey(purpose: .workplace, points: [prior.points[prior.next]] + path.points)
                    journey?.remainingOnEdge = reverse
                }
            }
        }

        let cutoff = (world.day - 1) * Balance.minutesPerDay + Balance.dinnerMinute +
            (world.minute >= Balance.dinnerMinute ? Balance.minutesPerDay : 0)
        // D-600 fixes the minimum formula input without changing the resident's skill.
        let level = max(Balance.minimumWorkSkill, skill(person, .buildingEfficiency))
        var job = World.Job(kind: .builder, buildingID: projectID, skill: level)
        job.divineConstruction = .init(cutoff: cutoff, workStarted: journey == nil)
        world.people[i].job = job
        world.people[i].position = start
        world.people[i].journey = journey
        world.people[i].divineSleeping = nil
        world.people[i].visitorReturningHome = nil
        world.people[i].visitorDeferredWork = nil

        if let project, project.needsRestartPayment {
            guard payProject(project) else {
                guard let homePath = route(start, home.position) else { return .failure(.routeUnavailable) }
                world.people[i].job?.finished = true
                world.people[i].divineSleeping = true
                world.people[i].visitorReturningHome = true
                if let reversePrefix {
                    var homeJourney = World.Journey(purpose: .home, points: [reversePrefix] + homePath.points)
                    homeJourney.remainingOnEdge = reverseDuration
                    world.people[i].journey = homeJourney
                } else if homePath.points.count == 1 {
                    world.people[i].journey = nil
                    arriveHome(i, allowErrand: false)
                } else {
                    world.people[i].journey = World.Journey(purpose: .home, points: homePath.points)
                }
                return .success(.init(shortage: true, returnedRawInput: returnedRaw, returnedNails: returnedNails))
            }
            world.constructionProject?.needsRestartPayment = false
            world.constructionProject?.idleDays = 0
            emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) +
                 [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
        }
        if let firstMarket, firstMarket.needsRestartPayment {
            let (total, totalOverflow) = world.queenSpent.addingReportingOverflow(Balance.firstMarketCost)
            let (today, todayOverflow) = world.queenSpentToday.addingReportingOverflow(Balance.firstMarketCost)
            guard !totalOverflow, !todayOverflow else { return .failure(.simulationFailed) }
            world.queenSpent = total
            world.queenSpentToday = today
            world.firstMarketProject?.needsRestartPayment = false
            world.firstMarketProject?.idleDays = 0
            emit(.buildingWorkStarted, severity: .low, details: buildingFacts(firstMarket.building))
        }
        return .success(.init(shortage: false, returnedRawInput: returnedRaw, returnedNails: returnedNails))
    }

    func advanceDivineConstructionMinute() {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, let job = world.people[i].job,
                  var order = job.divineConstruction, !job.finished else { continue }
            let project = world.constructionProject.flatMap { $0.building.id == job.buildingID ? $0 : nil }
            let firstMarket = world.firstMarketProject.flatMap { $0.building.id == job.buildingID ? $0 : nil }
            guard let building = project?.building ?? firstMarket?.building else {
                finishDivineConstructionOrder(i, shortage: false)
                continue
            }
            let required = project.map {
                min($0.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits
            } ?? Balance.firstMarketWorkUnits
            if (project?.workUnits ?? firstMarket!.workUnits) >= required {
                finishDivineOrdersForCompletedConstruction(projectID: building.id)
                continue
            }
            if var journey = world.people[i].journey {
                guard journey.purpose == .workplace, !delayedBySlip(world.people[i]) else { continue }
                var time = 1.0
                while journey.next < journey.points.count && time > 0 {
                    if journey.remainingOnEdge == 0 {
                        journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
                    }
                    let step = min(time, journey.remainingOnEdge)
                    time -= step
                    journey.remainingOnEdge -= step
                    if journey.remainingOnEdge < 1e-10 {
                        journey.remainingOnEdge = 0
                        world.people[i].position = journey.points[journey.next]
                        journey.next += 1
                    }
                }
                if journey.next < journey.points.count {
                    world.people[i].journey = journey
                    continue
                }
                world.people[i].journey = nil
                order.workStarted = true
                world.people[i].job?.divineConstruction = order
                continue
            }
            guard order.workStarted, world.people[i].position == building.position else {
                finishDivineConstructionOrder(i, shortage: false)
                continue
            }
            if let project, project.needsRestartPayment {
                guard payProject(project) else {
                    finishDivineConstructionOrder(i, shortage: true)
                    continue
                }
                world.constructionProject?.needsRestartPayment = false
                world.constructionProject?.idleDays = 0
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) +
                     [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
            }
            if let firstMarket, firstMarket.needsRestartPayment {
                let (total, totalOverflow) = world.queenSpent.addingReportingOverflow(Balance.firstMarketCost)
                let (today, todayOverflow) = world.queenSpentToday.addingReportingOverflow(Balance.firstMarketCost)
                guard !totalOverflow, !todayOverflow else {
                    world.simulationError = "First-market construction payment overflow."
                    continue
                }
                world.queenSpent = total
                world.queenSpentToday = today
                world.firstMarketProject?.needsRestartPayment = false
                world.firstMarketProject?.idleDays = 0
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(firstMarket.building))
            }
            let (minutes, overflow) = order.workedMinutes.addingReportingOverflow(1)
            let rate = builderWorkUnits(world.people[i])
            let (numerator, productOverflow) = minutes.multipliedReportingOverflow(by: rate)
            guard !overflow, !productOverflow else {
                world.simulationError = "Divine construction work overflow for resident \(world.people[i].id)."
                continue
            }
            let earned = numerator / Balance.residentWorkdayMinutes
            let delta = max(0, earned - order.creditedUnits)
            let (units, unitsOverflow) = (project?.workUnits ?? firstMarket!.workUnits).addingReportingOverflow(delta)
            guard !unitsOverflow else {
                world.simulationError = "Divine construction progress overflow for project \(building.id)."
                continue
            }
            order.workedMinutes = minutes
            order.creditedUnits = earned
            order.lastWorkDay = world.day
            if project != nil {
                world.constructionProject?.workUnits = units
                world.constructionProject?.divineWorkedDay = world.day
            } else {
                world.firstMarketProject?.workUnits = units
                world.firstMarketProject?.divineWorkedDay = world.day
            }
            world.people[i].workedToday = true
            world.people[i].divineBuilderWageDay = world.day
            recordDivineBuilderWage(personID: world.people[i].id)
            if world.people[i].residentFarmSettlement == nil {
                world.people[i].residentFarmSettlement =
                    ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
            }
            recordFarmSettlementWork(i, job: job, qualifies: true)
            world.people[i].job?.divineConstruction = order
            awardResidentXP(i, skill: .buildingEfficiency,
                amount: Balance.residentFullDayXP / Double(Balance.residentWorkdayMinutes),
                workplaceID: building.id)
            // D-601 ends every order as soon as the project has enough
            // credited work. The normal end-of-day settlement still opens
            // the building on the next day (D-284).
            if (world.constructionProject?.building.id == building.id
                ? (world.constructionProject?.workUnits ?? units)
                : (world.firstMarketProject?.workUnits ?? units)) >= required {
                finishDivineOrdersForCompletedConstruction(projectID: building.id)
                continue
            }
            if minutes % Balance.residentWorkdayMinutes == 0 && now >= order.cutoff {
                finishDivineConstructionOrder(i, shortage: false)
            }
        }
    }

    /// D-601: completion ends all orders for this project immediately,
    /// including builders still travelling and work units not yet complete.
    func finishDivineOrdersForCompletedConstruction(projectID: ID) {
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, world.people[i].job?.buildingID == projectID,
                  world.people[i].job?.divineConstruction != nil,
                  world.people[i].job?.finished != true else { continue }
            finishDivineConstructionOrder(i, shortage: false)
        }
    }

    private func finishDivineConstructionOrder(_ i: Int, shortage: Bool) {
        guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return }
        let start = world.people[i].position ?? home.position
        guard let path = route(start, home.position) else {
            world.simulationError = "Divine construction resident \(world.people[i].id) cannot return home."
            return
        }
        var homeJourney = World.Journey(purpose: .home, points: path.points)
        if let prior = world.people[i].journey {
            guard prior.purpose == .workplace,
                  prior.next >= 1, prior.next < prior.points.count,
                  prior.points[prior.next - 1] == start,
                  prior.remainingOnEdge.isFinite, prior.remainingOnEdge >= 0,
                  let duration = world.routeTimes(prior).steps.first, duration.isFinite,
                  duration > 0, prior.remainingOnEdge <= duration else {
                world.simulationError = "Invalid divine builder journey for resident \(world.people[i].id)."
                return
            }
            if prior.remainingOnEdge > 0 {
                guard let reverse = world.currentPaceEdgeMinutes(duration - prior.remainingOnEdge,
                                                                  onCurrentEdgeOf: prior) else {
                    world.simulationError = "Cannot reverse divine builder journey for resident \(world.people[i].id)."
                    return
                }
                if reverse > 0 {
                    homeJourney.points.insert(prior.points[prior.next], at: 0)
                    homeJourney.remainingOnEdge = reverse
                }
            }
        }
        world.people[i].job?.finished = true
        world.people[i].divineSleeping = shortage ? true : nil
        world.people[i].visitorReturningHome = true
        if homeJourney.points.count == 1 {
            world.people[i].position = home.position
            world.people[i].journey = nil
            arriveHome(i, allowErrand: false)
        } else {
            world.people[i].journey = homeJourney
        }
    }
}

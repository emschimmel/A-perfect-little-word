import Foundation

extension GameEngine {
    func advanceDivineConstructionMinute(onlyResidentID: ID? = nil) {
        let now = currentMinuteIndex(world)
        for i in sortedResidentIndices(world) {
            let person = world.people[i]
            guard (onlyResidentID == nil || onlyResidentID == person.id),
                  person.workErrand == nil, isResidentActiveForDivineWork(person),
                  let job = person.job,
                  var order = job.divineConstruction else { continue }
            var project = job.buildingID.flatMap { world.constructionProject(id: $0) }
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
                stepJourneyMinute(i, journey: &journey)
                if !hasArrived(journey) {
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
            if var current = project, current.needsRestartPayment {
                guard payProject(current) else {
                    finishDivineConstructionOrder(i, shortage: true)
                    continue
                }
                current.needsRestartPayment = false
                current.idleDays = 0
                guard world.updateConstructionProject(current) else {
                    world.simulationError = "Construction project disappeared during restart."
                    continue
                }
                project = current
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(current.building) +
                     [EventFact(key: "targetLevel", text: nil, number: current.targetLevel, entityID: nil)])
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
            let baseDelta = max(0, earned - order.creditedUnits)
            guard let bonus = fairBonusForWorkMinute(
                rate: rate, duration: Balance.residentWorkdayMinutes,
                person: world.people[i], remainder: order.fairBonusRemainder
            ) else { continue }
            let (delta, deltaOverflow) = baseDelta.addingReportingOverflow(bonus.units)
            guard !deltaOverflow else {
                world.simulationError = "Divine construction bonus overflow for resident \(world.people[i].id)."
                continue
            }
            let (units, unitsOverflow) = (project?.workUnits ?? firstMarket!.workUnits).addingReportingOverflow(delta)
            guard !unitsOverflow else {
                world.simulationError = "Divine construction progress overflow for project \(building.id)."
                continue
            }
            order.workedMinutes = minutes
            order.creditedUnits = earned
            order.fairBonusRemainder = bonus.remainder == 0 ? nil : bonus.remainder
            order.lastWorkDay = world.day
            if var current = project {
                current.workUnits = units
                current.divineWorkedDay = world.day
                guard world.updateConstructionProject(current) else {
                    world.simulationError = "Construction project disappeared during work."
                    continue
                }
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
                amount: Balance.residentWorkdayXP / Double(Balance.residentWorkdayMinutes),
                workplaceID: building.id, actualWork: true)
            // D-601 ends every order as soon as the project has enough
            // credited work. The normal end-of-day settlement still opens
            // the building on the next day (D-284).
            if (project != nil
                ? (world.constructionProject(id: building.id)?.workUnits ?? units)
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
        for i in sortedResidentIndices(world) {
            guard !world.people[i].isDead, world.people[i].job?.buildingID == projectID,
                  world.people[i].job?.divineConstruction != nil,
                  world.people[i].job?.finished != true else { continue }
            if world.people[i].workErrand != nil,
               world.people[i].residentBusTrip?.phase == .riding {
                let busIndex = world.people[i].residentBusTrip?.busIndex ?? 0
                world.people[i].residentBusTrip?.pendingInstruction = .completedConstruction
                world.people[i].residentBusTrip?.pendingSkipStopID = currentBusStopID(busIndex: busIndex)
                world.people[i].residentBusTrip?.pendingRemoteRequestID = nil
                world.people[i].workErrand = nil
                world.people[i].job?.finished = true
                world.people[i].visitorReturningHome = true
                continue
            }
            if world.people[i].workErrand != nil {
                world.people[i].residentBusTrip = nil
            }
            finishDivineConstructionOrder(i, shortage: false)
        }
    }

    func finishDivineConstructionOrder(_ i: Int, shortage: Bool) {
        guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return }
        let start = world.people[i].position ?? home.position
        guard let path = route(start, home.position) else {
            world.simulationError = "Divine construction resident \(world.people[i].id) cannot return home."
            return
        }
        var homeJourney = World.Journey(purpose: .home, points: path.points)
        if let prior = world.people[i].journey {
            guard (prior.purpose == .workplace ||
                    (world.people[i].workErrand != nil &&
                     (prior.purpose == .shopping || prior.purpose == .eggs))),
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
        world.people[i].workErrand = nil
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

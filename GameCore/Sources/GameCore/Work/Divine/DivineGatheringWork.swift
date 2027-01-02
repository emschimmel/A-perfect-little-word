import Foundation

extension GameEngine {
    /// Advances only resident gathering orders. Ordinary gathering remains in
    /// `advanceWorkMinute` unchanged.
    func advanceDivineGatheringMinute() {
        let now = currentMinuteIndex(world)
        let indices = sortedResidentIndices(world)
        for i in indices {
            let person = world.people[i]
            guard isResidentActiveForDivineWork(person),
                  let job = person.job,
                  var order = job.divineGathering else { continue }

            if world.people[i].journey != nil && delayedBySlip(world.people[i]) { continue }
            let journeyPurpose = world.people[i].journey?.purpose
            // D-586: workplace travel is pre-work. Once the resident arrives,
            // travel to gathering targets is part of the ordered work interval.
            if order.workStarted == true,
               journeyPurpose != .workplace, journeyPurpose != .home {
                creditDivineGatheringMinute(i, job: job, order: &order)
                world.people[i].job?.divineGathering = order
            }

            if var journey = world.people[i].journey {
                stepJourneyMinute(i, journey: &journey)
                guard hasArrived(journey) else {
                    world.people[i].journey = journey
                    continue
                }
                world.people[i].journey = nil
                switch journey.purpose {
                case .workplace:
                    if let buildingID = job.buildingID,
                       !world.buildings.contains(where: { $0.id == buildingID }) {
                        finishDivineGathering(i, shortage: false)
                        continue
                    }
                    // D-587: a resident whose arrival is delayed beyond the
                    // cutoff may still start and complete one gathering unit.
                    guard beginDivineGatheringWork(&order, now: now) else {
                        finishDivineGathering(i, shortage: false)
                        continue
                    }
                    world.people[i].job?.divineGathering = order
                    startDivineGatheringUnit(i, now: now)
                case .target:
                    guard let targetID = journey.targetID else {
                        world.simulationError = "Divine gathering journey for resident \(world.people[i].id) has no target."
                        continue
                    }
                    if !world.gatherables.contains(where: { $0.id == targetID }) {
                        // Another resident or the visitor collected the target
                        // while this unit was in progress. Complete that unit
                        // at another available object, even after the cutoff.
                        startDivineGatheringUnit(i, now: now)
                        continue
                    }
                    guard collectDivineGatheringTarget(i, id: targetID, job: job) else {
                        world.simulationError = "Divine gathering target for resident \(world.people[i].id) has an invalid resource type."
                        continue
                    }
                    order.unitStarted = false
                    order.currentTargetID = nil
                    world.people[i].job?.divineGathering = order
                    if now >= order.cutoff {
                        finishDivineGathering(i, shortage: false)
                    }
                default:
                    finishDivineGathering(i, shortage: false)
                }
                continue
            }

            guard world.people[i].position != nil else {
                finishDivineGathering(i, shortage: false)
                continue
            }
            if order.unitStarted, order.currentTargetID == nil {
                // A zero-distance target is completed immediately by the
                // selector; this branch is a defensive recovery for older or
                // interrupted saves.
                finishDivineGathering(i, shortage: true)
                continue
            }
            let atWorkplace: Bool
            if order.workStarted == true {
                // Once on the selected site, moving between real gathering
                // objects remains ordered work, not a return to the workplace.
                atWorkplace = true
            } else if let buildingID = job.buildingID {
                atWorkplace = isAtBuilding(world, person: world.people[i], buildingID: buildingID)
            } else {
                // Plant gathering has no workplace; work starts from the
                // resident's current position.
                atWorkplace = true
            }
            guard atWorkplace else {
                finishDivineGathering(i, shortage: false)
                continue
            }
            guard beginDivineGatheringWork(&order, now: now) else {
                finishDivineGathering(i, shortage: false)
                continue
            }
            world.people[i].job?.divineGathering = order
            startDivineGatheringUnit(i, now: now)
        }
    }

    private func beginDivineGatheringWork(_ order: inout World.DivineGathering, now: Int) -> Bool {
        guard now < order.cutoff || order.lateArrivalUnitAvailable else { return false }
        if now >= order.cutoff { order.lateArrivalUnitAvailable = false }
        order.workStarted = true
        return true
    }

    func startDivineGatheringUnit(_ i: Int, now: Int) {
        guard let job = world.people[i].job,
              var order = job.divineGathering,
              let kind = job.kind.objectKind,
              let position = world.people[i].position else {
            finishDivineGathering(i, shortage: true)
            return
        }
        let candidates = world.gatherables.compactMap { object -> (World.Gatherable, GridRoute.Route)? in
            guard object.kind == kind, let path = route(position, object.position) else { return nil }
            return (object, path)
        }.sorted {
            $0.1.minutes == $1.1.minutes
                ? $0.0.id < $1.0.id
                : $0.1.minutes < $1.1.minutes
        }
        guard let (object, path) = candidates.first else {
            if world.gatherables.contains(where: { $0.kind == kind }) {
                // The resource still exists but is unreachable from this
                // work location; do not misreport a material shortage.
                world.simulationError = "Divine gathering order for resident \(world.people[i].id) cannot reach an available object."
                finishDivineGathering(i, shortage: false)
            } else {
                finishDivineGathering(i, shortage: true)
            }
            return
        }

        recordFarmSettlementWork(i, job: job, qualifies: false)
        order.currentTargetID = object.id
        order.unitStarted = true
        world.people[i].job?.divineGathering = order
        world.people[i].journey = World.Journey(purpose: .target, points: path.points, targetID: object.id)
        if path.points.count == 1 {
            guard collectDivineGatheringTarget(i, id: object.id, job: job) else {
                finishDivineGathering(i, shortage: true)
                return
            }
            order.unitStarted = false
            order.currentTargetID = nil
            world.people[i].journey = nil
            if now >= order.cutoff {
                world.people[i].job?.divineGathering = order
                finishDivineGathering(i, shortage: false)
            } else {
                world.people[i].job?.divineGathering = order
            }
        }
    }

    private func creditDivineGatheringMinute(
        _ i: Int,
        job: World.Job,
        order: inout World.DivineGathering
    ) {
        guard let kind = job.kind.objectKind else { return }
        recordFarmSettlementWork(i, job: job, qualifies: false)
        let (minutes, overflow) = order.workedMinutes.addingReportingOverflow(1)
        guard !overflow else {
            world.simulationError = "Divine gathering work-minute counter overflow for resident \(world.people[i].id)."
            return
        }
        let fullDayYield = kind.fullDayYield
        refreshResidentWorkConditionMood(i, skill: kind.skill)
        let multiplier = world.moodProductionMultiplier(for: world.people[i])
        let weighted = (order.moodWeightedMinutes ?? Double(order.workedMinutes)) + multiplier
        let output = Double(fullDayYield) * weighted / Double(Balance.residentWorkdayMinutes)
        guard fullDayYield >= 0, order.creditedOutput >= 0, Balance.residentWorkdayMinutes > 0,
              weighted.isFinite, weighted >= 0, output.isFinite, output >= 0,
              output < Double(Int.max) else {
            world.simulationError = "Invalid divine gathering output for resident \(world.people[i].id)."
            return
        }
        let moodAffected = abs(weighted - Double(minutes)) > 1e-8
        let roundedOutput = minutes % Balance.residentWorkdayMinutes == 0 && moodAffected
            ? output.rounded() : (output + 1e-9).rounded(.down)
        guard roundedOutput < Double(Int.max) else {
            world.simulationError = "Divine gathering output overflow for resident \(world.people[i].id)."
            return
        }
        let totalEarned = Int(roundedOutput)
        let baseDelta = max(0, totalEarned - order.creditedOutput)
        guard let bonus = fairBonusForWorkMinute(
            rate: fullDayYield, duration: Balance.residentWorkdayMinutes,
            person: world.people[i], remainder: order.fairBonusRemainder,
            outputMultiplier: multiplier
        ) else { return }
        let (delta, deltaOverflow) = baseDelta.addingReportingOverflow(bonus.units)
        guard !deltaOverflow else {
            world.simulationError = "Divine gathering bonus overflow for resident \(world.people[i].id)."
            return
        }
        order.workedMinutes = minutes
        order.moodWeightedMinutes = weighted
        order.fairBonusRemainder = bonus.remainder == 0 ? nil : bonus.remainder
        awardResidentXP(i, skill: kind.skill,
            amount: Balance.residentWorkdayXP / Double(Balance.residentWorkdayMinutes), actualWork: true)
        guard delta > 0 else {
            world.people[i].workedToday = true
            return
        }
        if let carried = world.people[i].carriedResource, carried != kind.resource {
            world.simulationError = "Divine gathering output conflicts with resident \(world.people[i].id)'s carried resource."
            return
        }
        if kind.resource == .food {
            let foodKind: FoodKind = kind == .wildAnimal ? .meat : .vegetables
            guard addCarriedFood(delta, of: foodKind, to: i) else {
                world.simulationError = "Divine gathering food output overflow for resident \(world.people[i].id)."
                return
            }
        } else {
            world.people[i].carriedResource = kind.resource
            let (amount, amountOverflow) = world.people[i].carriedAmount.addingReportingOverflow(delta)
            guard !amountOverflow else {
                world.simulationError = "Divine gathering output overflow for resident \(world.people[i].id)."
                return
            }
            world.people[i].carriedAmount = amount
        }
        order.creditedOutput = totalEarned
        world.people[i].workedToday = true
        recordDailyProduction(for: i, resource: kind.resource, amount: delta)
    }

    private func collectDivineGatheringTarget(_ i: Int, id: ID, job: World.Job) -> Bool {
        guard let index = world.gatherables.firstIndex(where: { $0.id == id }),
              let kind = job.kind.objectKind,
              world.gatherables[index].kind == kind else { return false }
        let prior = world.people[i].sameDayGatheringDay == world.day
            ? (world.people[i].sameDayGatheringCount ?? 0)
            : (world.people[i].sameDayGatheringDay == nil ? max(0, world.people[i].collectedToday) : 0)
        let (dailyCount, overflow) = prior.addingReportingOverflow(1)
        guard prior >= 0, !overflow else {
            world.simulationError = "Invalid daily gathering count for resident \(world.people[i].id)."
            return false
        }
        guard carryFruit(from: kind == .tree ? world.gatherables[index].fruitTree : nil, by: i) else {
            world.simulationError = "Cannot record gathered fruit for resident \(world.people[i].id)."
            return false
        }
        removeGatherable(at: index)
        world.people[i].collectedToday += 1
        world.people[i].sameDayGatheringDay = world.day
        world.people[i].sameDayGatheringCount = dailyCount
        world.people[i].collectedKind = kind
        world.people[i].workedToday = true
        recordFarmSettlementWork(i, job: job, qualifies: true)
        if let tool = toolKind(for: job.kind) { useTool(i, kind: tool) }
        if world.rng.nextUnit() < Balance.chestChance {
            var recipient = EventFact(key: "recipient", text: world.main.name, number: nil, entityID: world.main.id)
            if let house = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) {
                creditHouseholdBudget(houseID: world.houses[house].id, amount: Balance.chestCoins)
                recipient = EventFact(key: "recipient", text: world.houses[house].name, number: nil, entityID: world.houses[house].id)
            } else {
                world.queenEarned += Balance.chestCoins
            }
            emit(.gatheringChest, severity: .normal, person: world.people[i],
                 count: Balance.chestCoins, details: [recipient])
        }
        return true
    }

    func finishDivineGathering(_ i: Int, shortage: Bool) {
        guard world.people.indices.contains(i) else { return }
        let person = world.people[i]
        // An immediate shortage can occur while an interrupted worker is
        // still reversing the edge from the abandoned journey.
        if (stagingFarmInterruption || stagingDivineCraftInterruption ||
            stagingGatheringInterruption || stagingNormalizedResidentOrder), shortage,
           let journey = person.journey,
           journey.remainingOnEdge > 0, journey.next == 1, journey.points.count > 1,
           journey.points[1] == person.position,
           let home = world.houses.first(where: { $0.id == person.homeID }),
           let start = person.position, let path = route(start, home.position),
           // D-595: the homeward route is new, so it uses the current pace.
           let remaining = world.currentPaceEdgeMinutes(journey.remainingOnEdge, onCurrentEdgeOf: journey) {
            var homeward = World.Journey(purpose: .home, points: [journey.points[0]] + path.points)
            homeward.remainingOnEdge = remaining
            world.people[i].job?.divineGathering = nil
            world.people[i].job?.finished = true
            world.people[i].divineSleeping = true
            world.people[i].visitorReturningHome = true
            world.people[i].journey = homeward
            return
        }
        world.people[i].job?.divineGathering = nil
        world.people[i].job?.finished = true
        world.people[i].divineSleeping = shortage ? true : nil
        world.people[i].visitorReturningHome = true
        guard let home = world.houses.first(where: { $0.id == person.homeID }) else {
            world.simulationError = "Divine gathering resident \(person.id) has no home."
            return
        }
        let start = person.position ?? home.position
        guard start != home.position else {
            world.people[i].position = home.position
            world.people[i].journey = nil
            arriveHome(i, allowErrand: false)
            return
        }
        guard let path = route(start, home.position) else {
            world.simulationError = "Divine gathering resident \(person.id) cannot return home."
            return
        }
        world.people[i].journey = path.points.count > 1
            ? World.Journey(purpose: .home, points: path.points)
            : nil
        if path.points.count == 1 {
            world.people[i].position = home.position
            arriveHome(i, allowErrand: false)
        }
    }
}

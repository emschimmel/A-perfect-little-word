import Foundation

extension World {
    struct WorkErrandState: Codable, Sendable {
        enum Phase: String, Codable, Sendable { case toMarket, toCoop, returning }
        var day: Int
        var origin: GridPoint
        var marketID: ID?
        var jobKind: WorkKind
        var workplaceID: ID?
        var phase: Phase
        var coopID: ID? = nil
        var farmMinutes: Double = 0
        var weightedFarmMinutes: Double = 0
        var divineFarmMoodMultipliers: [Double]? = nil
        var divineCraftMinutes: Int? = nil
        var divineCraftMoodMultipliers: [Double]? = nil
        var ordinaryCraftMinutes: Int? = nil
        var ordinaryGatheringMinutes: Int? = nil
        var divineConstructionMinutes: Int? = nil
        var ordinaryConstructionMinutes: Int? = nil
    }

    indirect enum WorkErrand: Codable, Sendable {
        case active(WorkErrandState)
    }
}

extension World.Person {
    var workErrandState: World.WorkErrandState? {
        get {
            guard case .active(let state) = workErrand else { return nil }
            return state
        }
        set { workErrand = newValue.map { .active($0) } }
    }
}

extension GameEngine {
    /// D-956: use the same eligibility and interruption guards for work errands.
    /// D-967: market sellers buy within their market and do not leave for eggs.
    /// Divine gathering/market orders still need their own interruption and
    /// return handling before they can use these errands.
    func workErrandOrigin(_ i: Int) -> GridPoint? {
        let person = world.people[i]
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              !person.isDead, person.kind == .adult,
              person.workErrand == nil, person.journey == nil, person.residentBusTrip == nil,
              person.newspaperFoodTrip == nil, person.divineSleeping != true, !isFairResidentBusy(person.id),
              let job = person.job, !job.finished,
              (!hasOngoingSpecialWork(person) ||
                (job.kind == .teacher && job.divineSchool != nil) ||
                job.divineFarm?.workStarted == true || job.divineCraft != nil ||
                job.divineConstruction?.workStarted == true),
              job.kind != .student, job.kind != .market, job.kind != .errand,
              let position = person.position else { return nil }
        let atWork: Bool
        if job.kind.objectKind != nil {
            atWork = true
        } else if job.kind == .builder {
            atWork = job.buildingID.flatMap { world.constructionProject(id: $0)?.building.position } == position ||
                (world.firstMarketProject?.building.id == job.buildingID &&
                 world.firstMarketProject?.building.position == position)
        } else {
            atWork = world.buildings.contains { $0.id == job.buildingID && $0.position == position }
        }
        guard atWork else { return nil }
        if job.kind == .restaurant,
           (world.minute < Balance.restaurantOpenMinute || world.minute >= Balance.restaurantCloseMinute) {
            return nil
        }
        return position
    }

    func workErrandFits(_ i: Int, origin: GridPoint, destination: GridPoint) -> Bool {
        guard let job = world.people[i].job,
              let outward = residentTravelMinutes(from: origin, to: destination),
              outward.isFinite, outward >= 0,
              outward <= Double(Balance.workErrandMaximumMinutes) else { return false }
        let outwardMinutes = max(1, Int(ceil(outward)))
        guard let back = residentTravelMinutes(from: destination, to: origin,
                                               startingAfter: Double(outwardMinutes)),
              back.isFinite, back >= 0,
              back <= Double(Balance.workErrandMaximumMinutes) else { return false }
        let total = outwardMinutes + max(1, Int(ceil(back)))
        let workEnd = job.kind == .teacher
            ? min(job.returnMinute, Balance.schoolEndMinute) : job.returnMinute
        return total <= Balance.workErrandMaximumMinutes &&
            world.minute + total <= min(workEnd, Balance.dinnerMinute) &&
            job.divineFarm.map { world.absoluteMinute + total <= $0.cutoff } != false &&
            job.divineCraft.map { world.absoluteMinute + total <= $0.cutoff } != false &&
            job.divineConstruction.map { world.absoluteMinute + total <= $0.cutoff } != false
    }

    func retainWorkErrandCargo(_ i: Int) -> Bool {
        let person = world.people[i]
        guard person.carriedResource == .luxury else { return retainSchoolResidentResources(i) }
        guard person.carriedAmount >= 0,
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false
        else { return false }
        return true
    }

    func settleWorkErrandMarketArrival(_ i: Int, marketTime: Double) {
        let staged = stagedArrivalSettlementEngine()
        guard var trip = staged.world.people[i].workErrandState else {
            world.simulationError = "Missing work errand for resident \(world.people[i].id)."
            return
        }
        let craftCargo = staged.world.people[i].carriedResource == .luxury
            ? staged.world.people[i].carriedAmount : nil
        if craftCargo != nil {
            staged.world.people[i].carriedResource = nil
            staged.world.people[i].carriedAmount = 0
        }
        if staged.selectMarketDay(for: i), let day = staged.world.marketDay,
           marketTime >= Double(Balance.workStartMinute),
           marketTime <= Double(day.closeMinute - Balance.queenShoppingBeforeClose),
           !staged.world.people[i].isDead {
            staged.buyFood(i, returnHome: false, marketTime: marketTime)
        }
        guard staged.world.failure == nil, staged.retainWorkErrandCargo(i) else {
            world.simulationError = staged.world.failure ??
                "Cannot preserve work errand purchases for resident \(world.people[i].id)."
            return
        }
        if let craftCargo {
            staged.world.people[i].carriedResource = .luxury
            staged.world.people[i].carriedAmount = craftCargo
        }
        trip.phase = .returning
        staged.world.people[i].workErrandState = trip
        staged.send(i, to: trip.origin, purpose: .workplace)
        guard staged.world.failure == nil,
              staged.world.people[i].journey != nil || staged.world.people[i].residentBusTrip != nil else {
            world.simulationError = staged.world.failure ??
                "Cannot return work errand resident \(world.people[i].id) to work."
            return
        }
        commitArrivalSettlementState(from: staged)
    }

    func reconcileWorkErrand(_ i: Int) {
        guard let trip = world.people[i].workErrandState else { return }
        let person = world.people[i]
        guard trip.day == world.day, let job = person.job, !job.finished,
              job.kind == trip.jobKind, job.buildingID == trip.workplaceID,
              person.visitorReturningHome != true else {
            world.people[i].workErrand = nil
            return
        }
    }

    func beginWorkFoodErrands() {
        guard (world.marketDays ?? []).contains(where: { day in
            day.offers.contains { $0.remaining > 0 }
        }) else { return }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].shoppedToday, workErrandOrigin(i) != nil else { continue }
            beginFoodErrand(i, fromWork: true)
            if world.failure != nil { return }
        }
    }

    func recordWorkErrandMinute(_ i: Int) {
        guard var trip = world.people[i].workErrandState, trip.day == world.day else { return }
        if world.people[i].job?.kind.objectKind != nil {
            let (minutes, overflow) = (trip.ordinaryGatheringMinutes ?? 0).addingReportingOverflow(1)
            guard !overflow else {
                world.simulationError = "Invalid gathering work errand for resident \(world.people[i].id)."
                return
            }
            trip.ordinaryGatheringMinutes = minutes
            world.people[i].workErrandState = trip
            return
        }
        if world.people[i].job?.divineConstruction != nil {
            let (minutes, overflow) = (trip.divineConstructionMinutes ?? 0).addingReportingOverflow(1)
            guard !overflow else {
                world.simulationError = "Invalid construction work errand for resident \(world.people[i].id)."
                return
            }
            trip.divineConstructionMinutes = minutes
            world.people[i].workErrandState = trip
            return
        }
        if world.people[i].job?.kind == .builder {
            guard ordinaryBuilderWorkplace(world.people[i]) != nil else { return }
            let (minutes, overflow) = (trip.ordinaryConstructionMinutes ?? 0).addingReportingOverflow(1)
            guard !overflow else {
                world.simulationError = "Invalid construction work errand for resident \(world.people[i].id)."
                return
            }
            trip.ordinaryConstructionMinutes = minutes
            world.people[i].workErrandState = trip
            return
        }
        if world.people[i].job?.divineCraft != nil {
            let (minutes, overflow) = (trip.divineCraftMinutes ?? 0).addingReportingOverflow(1)
            guard !overflow else {
                world.simulationError = "Invalid divine craft work errand for resident \(world.people[i].id)."
                return
            }
            trip.divineCraftMinutes = minutes
            trip.divineCraftMoodMultipliers = (trip.divineCraftMoodMultipliers ?? []) +
                [world.moodProductionMultiplier(for: world.people[i])]
            world.people[i].workErrandState = trip
            return
        }
        if let kind = world.people[i].job?.kind,
           [.craftWood, .craftIron, .craftStone].contains(kind) {
            let (minutes, overflow) = (trip.ordinaryCraftMinutes ?? 0).addingReportingOverflow(1)
            guard !overflow else {
                world.simulationError = "Invalid craft work errand for resident \(world.people[i].id)."
                return
            }
            trip.ordinaryCraftMinutes = minutes
            world.people[i].workErrandState = trip
            return
        }
        guard world.people[i].job?.kind == .farm else { return }
        trip.farmMinutes += 1
        let mood = world.moodProductionMultiplier(for: world.people[i])
        trip.weightedFarmMinutes += world.fairWorkMultiplier(for: world.people[i]) * mood
        if world.people[i].job?.divineFarm != nil {
            trip.divineFarmMoodMultipliers = (trip.divineFarmMoodMultipliers ?? []) + [mood]
        }
        world.people[i].workErrandState = trip
    }

    func finishWorkErrand(_ i: Int) {
        guard let trip = world.people[i].workErrandState, trip.phase == .returning else { return }
        guard trip.day == world.day, world.people[i].position == trip.origin else {
            world.simulationError = "Invalid work errand return for resident \(world.people[i].id)."
            return
        }
        if let job = world.people[i].job, job.kind.objectKind != nil {
            let minutes = trip.ordinaryGatheringMinutes ?? 0
            guard minutes >= 0 else {
                world.simulationError = "Invalid gathering work errand for resident \(world.people[i].id)."
                return
            }
            for _ in 0..<minutes {
                awardResidentXP(i, skill: job.kind.skill,
                    amount: Balance.residentWorkdayXP / Double(Balance.residentWorkdayMinutes),
                    actualWork: true)
                if world.failure != nil { return }
            }
            if let workplaceID = trip.workplaceID {
                var workplaces = world.people[i].gatheringErrandCreditDay == world.day
                    ? world.people[i].gatheringErrandWorkplaceIDs ?? [] : []
                if !workplaces.contains(workplaceID) {
                    workplaces.append(workplaceID)
                    workplaces.sort()
                }
                world.people[i].gatheringErrandCreditDay = world.day
                world.people[i].gatheringErrandWorkplaceIDs = workplaces
            }
        } else if world.people[i].job?.divineConstruction != nil {
            let minutes = trip.divineConstructionMinutes ?? 0
            guard minutes >= 0 else {
                world.simulationError = "Invalid construction work errand for resident \(world.people[i].id)."
                return
            }
            let residentID = world.people[i].id
            world.people[i].workErrand = nil
            for _ in 0..<minutes {
                guard world.people[i].job?.divineConstruction != nil,
                      world.people[i].job?.finished == false else { break }
                advanceDivineConstructionMinute(onlyResidentID: residentID)
                if world.failure != nil { return }
            }
        } else if world.people[i].job?.kind == .builder {
            let minutes = trip.ordinaryConstructionMinutes ?? 0
            guard minutes >= 0 else {
                world.simulationError = "Invalid construction work errand for resident \(world.people[i].id)."
                return
            }
            for _ in 0..<minutes {
                awardResidentXP(i, skill: .buildingEfficiency,
                    amount: Balance.residentWorkdayXP / Double(Balance.residentWorkdayMinutes),
                    workplaceID: trip.workplaceID, actualWork: true)
                if world.failure != nil { return }
            }
        } else if world.people[i].job?.divineCraft != nil {
            let minutes = trip.divineCraftMinutes ?? 0
            let multipliers = trip.divineCraftMoodMultipliers ?? []
            guard minutes >= 0, multipliers.count <= minutes,
                  multipliers.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
                world.simulationError = "Invalid divine craft work errand for resident \(world.people[i].id)."
                return
            }
            let residentID = world.people[i].id
            world.people[i].workErrand = nil
            for minute in 0..<minutes {
                guard world.people[i].job?.divineCraft != nil,
                      world.people[i].job?.finished == false else { break }
                let earlierMinutes = minutes - multipliers.count
                let mood = minute < earlierMinutes ? 1 : multipliers[minute - earlierMinutes]
                advanceDivineCraftMinute(onlyResidentID: residentID, workMultiplier: mood)
                if world.failure != nil { return }
            }
        } else if world.people[i].job?.divineFarm != nil {
            let multipliers = trip.divineFarmMoodMultipliers ?? []
            guard trip.farmMinutes.isFinite, trip.farmMinutes >= 0,
                  Double(multipliers.count) == trip.farmMinutes,
                  multipliers.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
                world.simulationError = "Invalid divine farm work errand for resident \(world.people[i].id)."
                return
            }
            let residentID = world.people[i].id
            world.people[i].workErrand = nil
            for multiplier in multipliers {
                guard world.people[i].job?.divineFarm != nil,
                      world.people[i].job?.finished == false else { break }
                advanceDivineFarmMinute(onlyResidentID: residentID, workMultiplier: multiplier)
                if world.failure != nil { return }
            }
        } else if let job = world.people[i].job,
                  [.craftWood, .craftIron, .craftStone].contains(job.kind) {
            let minutes = trip.ordinaryCraftMinutes ?? 0
            guard minutes >= 0 else {
                world.simulationError = "Invalid craft work errand for resident \(world.people[i].id)."
                return
            }
            for _ in 0..<minutes {
                awardResidentXP(i, skill: job.kind.skill,
                    amount: Balance.residentWorkdayXP / Double(Balance.residentWorkdayMinutes),
                    workplaceID: job.buildingID, actualWork: true)
                if world.failure != nil { return }
            }
        } else if world.people[i].job?.kind == .farm, trip.farmMinutes > 0 {
            advanceFarmWorkMinute(
                arrivals: [world.people[i].id: Double(world.minute) - trip.farmMinutes],
                onlyResidentID: world.people[i].id,
                workMultiplier: trip.weightedFarmMinutes / trip.farmMinutes
            )
            if world.failure != nil { return }
        }
        world.people[i].workErrand = nil
    }
}

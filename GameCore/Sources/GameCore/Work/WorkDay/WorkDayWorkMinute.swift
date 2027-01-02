import Foundation

extension GameEngine {
    private func prepareWorkMinute(
        returnsOnly: Bool, divineMarketArrivals: [(ID, Double)]
    ) -> (arrivals: [(Int, ID)], shoppers: [(index: Int, elapsed: Double)],
          sellerArrivals: [(ID, Double)], eggCollectors: [(index: Int, coop: ID, elapsed: Double)],
          dinnerArrivals: [(index: Int, elapsed: Double)])? {
        var arrivals: [(Int, ID)] = []
        var shoppers: [(index: Int, elapsed: Double)] = []
        var sellerArrivals: [(ID, Double)] = divineMarketArrivals
        var eggCollectors: [(index: Int, coop: ID, elapsed: Double)] = []
        // All home arrivals of this minute: (index, arrival fraction), D-617.
        var dinnerArrivals: [(index: Int, elapsed: Double)] = []
        startRestaurantGuestJourneys()
        let diningIDs: Set<ID> = {
            Set(world.allRestaurantBreakfastPlans.filter { $0.day == world.day }
                .flatMap(\.bookings).filter { $0.phase == .dining }.flatMap(\.personIDs))
        }()
        if world.minute == Balance.schoolEndMinute {
            completeSchool()
            if world.failure != nil { return nil }
            settleDivineSchoolLearning()
            if world.failure != nil { return nil }
            settleSchoolPencils()
            if world.failure != nil { return nil }
            // D-724: convert school jobs to after-school restaurant jobs only
            // after the ordinary school settlement has seen them. It runs
            // before divine school orders finish, so residents whose order
            // ends now remain excluded and keep their fraction-0 arrival.
            assignAfterSchoolRestaurantJobs()
            if world.failure != nil { return nil }
            // D-617: school-end arrivals (fraction 0) are collected and settled
            // with the minute's other fraction-0 arrivals.
            collectingZeroFractionArrivals = true
            finishDivineSchoolOrders()
            collectingZeroFractionArrivals = false
            if world.failure != nil { pendingZeroFractionArrivals = []; return nil }
            // Settled below with every other arrival of this minute (D-617).
        }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            reconcileWorkErrand(i)
            if world.people[i].journey?.purpose == .fair { continue }
            if world.people[i].newspaperFoodTrip != nil ||
                newspaperFinishedThisMinute.contains(world.people[i].id) { continue }
            // D-724: an active restaurant session owns its guests until the
            // service ends or cancels that session.
            if diningIDs.contains(world.people[i].id) { continue }
            if !world.people[i].isDead, isRestaurantGuestJourney(world.people[i]) {
                if let elapsed = advanceRestaurantGuestJourney(i) {
                    dinnerArrivals.append((i, elapsed))
                }
                if world.failure != nil { return nil }
                continue
            }
            let feastClosure = WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day)
            let hasTravelToSettle = world.people[i].journey != nil ||
                world.people[i].residentBusTrip != nil
            if feastClosure && !hasTravelToSettle {
                if !world.people[i].isDead,
                   let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                   let position = world.people[i].position, position != home.position {
                    send(i, to: home.position, purpose: .home)
                }
                continue
            }
            let feastBusContinuation = feastClosure && world.people[i].residentBusTrip != nil
            let feastHomewardJourney = feastClosure && world.people[i].journey?.purpose == .home
            if !feastBusContinuation && !feastHomewardJourney && world.people[i].workErrand == nil &&
                (world.people[i].job?.divineCraft != nil || world.people[i].job?.divineGathering != nil ||
                (world.people[i].job?.divineFarm != nil && world.people[i].job?.finished != true) ||
                (world.people[i].job?.divineMarket != nil && world.people[i].job?.finished != true) ||
                (world.people[i].job?.divineSchool != nil && world.people[i].job?.finished != true) ||
                (world.people[i].job?.divineConstruction != nil && world.people[i].job?.finished != true)) {
                continue
            }
            if returnsOnly && !returningMarketSeller(world.people[i]) && !returningVisitorOrder(world.people[i]) &&
                world.people[i].residentBusTrip == nil && world.people[i].job?.kind != .restaurant { continue }
            guard !world.people[i].isDead else { continue }
            recordWorkErrandMinute(i)
            var job = world.people[i].job
            if job == nil && feastClosure {
                var journeyOnly = World.Job(kind: .errand, buildingID: nil, skill: 0)
                journeyOnly.finished = true
                job = journeyOnly
            }
            guard var job,
                  !job.finished || world.people[i].journey != nil || world.people[i].residentBusTrip != nil else { continue }
            if feastClosure { job.finished = true }
            if !job.finished, job.kind == .restaurant,
               world.minute >= Balance.restaurantOpenMinute, world.minute < Balance.restaurantCloseMinute,
               world.people[i].journey == nil, world.people[i].residentBusTrip == nil,
               world.buildings.contains(where: {
                   $0.id == job.buildingID && $0.type == .restaurant &&
                       $0.position == world.people[i].position
               }) {
                world.people[i].restaurantWorkedDay = world.day
                world.people[i].workedToday = true
                world.refreshOutgrownWorkMood(personID: world.people[i].id, skill: .cooking)
            }
            // D-724: restaurant opens 16:00; start worker travel in time.
            if !job.finished, job.kind == .restaurant, world.people[i].journey == nil,
               world.people[i].residentBusTrip == nil,
               let building = world.buildings.first(where: { $0.id == job.buildingID && $0.type == .restaurant }),
               let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                if world.people[i].position == nil { world.people[i].position = home.position }
                if world.people[i].position == home.position {
                    if let outMinutes = residentTravelMinutes(from: home.position, to: building.position),
                       outMinutes.isFinite, outMinutes < Double(Int.max) {
                        let departMinute = 16 * 60 - Int(ceil(outMinutes))
                        if world.minute >= max(Balance.workStartMinute, departMinute) {
                            startRestaurantWorkerJourney(i, building: building)
                        }
                    }
                }
            }
            guard let travelBudget = advanceResidentBusTravel(i) else {
                if world.failure != nil { return nil }
                continue
            }
            if world.people[i].journey != nil && delayedBySlip(world.people[i]) { continue }
            if world.minute >= Balance.schoolEndMinute, job.kind == .student,
               world.people[i].kind == .child, world.people[i].schoolAttendedToday == true,
               world.people[i].journey == nil,
               let school = world.buildings.first(where: { $0.id == job.buildingID && $0.type == .school }),
               world.people[i].position == school.position,
               let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                // D-481: play until the latest departure using the current route.
                let returnMinute = residentLatestDeparture(
                    from: school.position, to: home.position,
                    earliest: Balance.schoolEndMinute, by: Balance.dinnerMinute
                ) ?? Balance.schoolEndMinute
                world.people[i].job?.returnMinute = returnMinute
            }
            if !job.finished, world.minute >= Balance.workStartMinute, world.people[i].journey == nil,
               let tool = toolKind(for: job.kind), tool != .pencil,
               (job.kind.objectKind != nil || world.buildings.contains(where: { $0.id == job.buildingID && $0.position == world.people[i].position })) {
                useTool(i, kind: tool)
            }
            if !job.finished && world.minute >= Balance.workStartMinute, job.kind.objectKind == nil,
               world.people[i].workErrand == nil, world.people[i].residentBusTrip == nil,
               world.minute >= (world.people[i].job?.returnMinute ?? job.returnMinute),
               (job.visitorCraftOrder != true || world.buildings.contains {
                   $0.id == job.buildingID && $0.position == world.people[i].position
               }),
               let home = world.houses.first(where: { $0.id == world.people[i].homeID }), world.people[i].journey == nil {
                var craftOutput: Int?
                if job.kind != .teacher && job.kind != .student {
                    if job.kind != .farm && job.kind != .market && job.kind != .restaurant &&
                        (job.kind != .builder || world.people[i].position == world.firstMarketProject?.building.position ||
                         job.buildingID.flatMap { world.constructionProject(id: $0)?.building.position } == world.people[i].position) {
                        world.people[i].workedToday = true
                        recordFarmSettlementWork(i, job: job, qualifies: true)
                        if let tool = toolKind(for: job.kind) { useTool(i, kind: tool) }
                        if let buildingID = job.buildingID,
                           let level = world.buildings.first(where: { $0.id == buildingID })?.level {
                            let relevantSkill = world.people[i].skills.first(where: { $0.skill == job.kind.skill })?.level ?? job.skill
                            world.refreshWorkConditionMood(personID: world.people[i].id, relevantSkillLevel: relevantSkill, buildingLevel: level)
                            let produced: ResourceKind = {
                                switch job.kind {
                                case .farm: return .food
                                default: return .luxury
                                }
                            }()
                            world.refreshOverstockMood(personID: world.people[i].id, homeID: world.people[i].homeID, resource: produced, relevantSkillLevel: relevantSkill)
                        }
                        if [.craftWood, .craftIron, .craftStone].contains(job.kind) {
                            guard let amount = residentCraftWorkOutput(job, personIndex: i) else { return nil }
                            craftOutput = amount
                            recordDailyProduction(for: i, resource: .luxury, amount: amount)
                        }
                    }
                }
                if job.kind != .teacher && job.kind != .student && job.kind != .builder && job.kind != .market && job.kind != .restaurant {
                    world.people[i].carriedResource = job.kind == .farm ? .food : .luxury
                    if job.kind == .farm {
                        if (job.farmElapsedMinutes ?? Double(job.farmWorkMinutes ?? 0)) > 0,
                           let b = world.buildings.firstIndex(where: { $0.id == job.buildingID && $0.position == world.people[i].position }) {
                            guard collectFarmProduce(building: b, person: i) else {
                                world.simulationError = "Cannot collect farm food for resident \(world.people[i].id)."
                                return nil
                            }
                        }
                    } else {
                        guard let amount = craftOutput ?? residentWorkOutput(job.output, person: world.people[i]) else {
                            return nil
                        }
                        world.people[i].carriedAmount = amount
                    }
                    world.people[i].job?.reservedCraftInput = nil
                    world.people[i].job?.reservedNails = nil
                }
                if job.kind == .restaurant {
                    startRestaurantWorkerReturn(i, home: home)
                    // The newly created bus approach starts on the next
                    // minute, rather than being mistaken for a home arrival.
                    if world.people[i].residentBusTrip?.phase == .approaching { continue }
                } else {
                    send(i, to: home.position, purpose: .home)
                }
                if world.people[i].residentBusTrip?.phase == .approaching { continue }
            }
            if !job.finished && world.minute >= Balance.workStartMinute, job.kind.objectKind != nil,
               world.people[i].workErrand == nil, world.people[i].residentBusTrip == nil,
               world.people[i].journey == nil { chooseObject(i) }
            if world.people[i].residentBusTrip?.phase == .approaching { continue }
            guard var journey = world.people[i].journey else { continue }
            var time = travelBudget
            while journey.next < journey.points.count && time > 0 {
                if world.fairResidentMovementBoundary?.stops(journey, position: world.people[i].position, in: world) == true { break }
                let to = journey.points[journey.next]
                if journey.remainingOnEdge == 0 {
                    // D-595: the journey's own pace (pre-D-595 journeys finish at D-392 pace).
                    journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
                }
                let step = min(time, journey.remainingOnEdge)
                time -= step
                journey.remainingOnEdge -= step
                if journey.remainingOnEdge < 1e-10 {
                    journey.remainingOnEdge = 0
                    world.people[i].position = to
                    journey.next += 1
                    discover(i)
                }
            }
            if journey.next >= journey.points.count {
                world.people[i].journey = nil
                if world.people[i].residentBusTrip?.phase == .walking {
                    world.people[i].residentBusTrip = nil
                }
                if feastClosure, journey.purpose != .home,
                   let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                   world.people[i].position != home.position {
                    send(i, to: home.position, purpose: .home)
                    continue
                }
                switch journey.purpose {
                case .home:
                    dinnerArrivals.append((i, 1 - time))
                case .target: if let id = journey.targetID { arrivals.append((i, id)) }
                case .shopping: shoppers.append((i, 1 - time))
                case .eggs: if let coopID = journey.targetID { eggCollectors.append((i, coopID, 1 - time)) }
                case .workplace:
                    if world.people[i].workErrandState?.phase == .returning {
                        finishWorkErrand(i)
                        if world.failure != nil { return nil }
                        continue
                    }
                    // D-612: a traveller whose place was taken by a divine
                    // order chooses another normal task instead.
                    if !feastClosure, job.kind != .market, resolveWorkplaceArrival(i) { continue }
                    guard settleNewspaperLateWorkArrival(i, at: Double(world.minute) - time) else {
                        return nil
                    }
                    if job.newspaperLateWorkStartMinute != nil,
                       world.people[i].job?.newspaperWorkFraction == 0 {
                        guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else {
                            world.simulationError = "Cannot find home for zero-time newspaper worker \(world.people[i].id)."
                            return nil
                        }
                        world.people[i].job?.finished = true
                        send(i, to: home.position, purpose: .home)
                        guard world.people[i].journey != nil ||
                            world.people[i].residentBusTrip != nil ||
                            world.people[i].position == home.position else {
                            world.simulationError = "Cannot return zero-time newspaper worker \(world.people[i].id) home."
                            return nil
                        }
                        continue
                    }
                    if job.kind == .restaurant, let buildingID = job.buildingID,
                       (world.restaurantStocks ?? []).contains(where: {
                           $0.restaurantID == buildingID && $0.contributions.contains {
                               $0.carrierID == world.people[i].id && $0.phase == .toRestaurant
                           }
                       }) {
                        if case .failure(let error) = completeRestaurantFoodDelivery(
                            restaurantID: buildingID, carrierID: world.people[i].id) {
                            world.simulationError = "Cannot deliver restaurant food: \(error)"
                            return nil
                        }
                    }
                    if job.visitorCraftOrder == true {
                        // Travel delays must never count as crafting time.
                        let completion = world.minute + Balance.residentCraftTaskMinutes
                        let home = world.houses.first { $0.id == world.people[i].homeID }
                        let backMinutes = home.flatMap { residentTravelMinutes(from: world.people[i].position ?? $0.position, to: $0.position, departingAt: completion) }
                        if let backMinutes, completion + Int(ceil(backMinutes)) <= Balance.dinnerMinute {
                            world.people[i].job?.returnMinute = completion
                        } else {
                            // Refund the unfinished craft through the existing
                            // interruption path; no partial output is credited.
                            if case .failure(let error) = visitorSendResidentHome(residentID: world.people[i].id) {
                                world.simulationError = "Cannot safely interrupt delayed resident craft: \(error)"
                            }
                        }
                    }
                    if job.kind == .market && !job.finished {
                        sellerArrivals.append((world.people[i].id, Double(world.minute) + 1 - time))
                    }
                case .exploration: break
                case .fair: break
                }
                if world.failure != nil { return nil }
            } else { world.people[i].journey = journey }
        }
        return (arrivals, shoppers, sellerArrivals, eggCollectors, dinnerArrivals)
    }

    func advanceWorkMinute(
        returnsOnly: Bool = false, divineMarketArrivals: [(ID, Double)] = []
    ) {
        guard let events = prepareWorkMinute(returnsOnly: returnsOnly,
                                             divineMarketArrivals: divineMarketArrivals) else { return }
        let arrivals = events.arrivals
        let shoppers = events.shoppers
        let sellerArrivals = events.sellerArrivals
        let eggCollectors = events.eggCollectors
        let dinnerArrivals = events.dinnerArrivals
        var allArrivals = dinnerArrivals
        // D-617: direct fraction-0 arrivals of the divine loops and the school
        // end join the ordinary arrivals; equal fraction 0 forms one group.
        let zeroFractionIDs = pendingZeroFractionArrivals
        pendingZeroFractionArrivals = []
        for id in zeroFractionIDs {
            guard let index = world.people.firstIndex(where: { $0.id == id }) else {
                world.simulationError = "Home arrival resident \(id) is missing."
                return
            }
            allArrivals.append((index, 0.0))
        }
        var pickupIDs = Set<ID>()
        for pickup in pendingMarketPickups {
            guard let index = world.people.firstIndex(where: { $0.id == pickup.id }) else {
                world.simulationError = "Market pickup resident \(pickup.id) is missing."
                return
            }
            allArrivals.append((index, pickup.elapsed))
            pickupIDs.insert(pickup.id)
        }
        pendingMarketPickups = []
        settleHomeArrivals(allArrivals, allowErrand: !returnsOnly, pickups: pickupIDs)
        if world.failure != nil || world.gameOver { return }
        if returnsOnly { return }
        if !sellerArrivals.isEmpty {
            refreshMarketStalls(arrivals: sellerArrivals, asOf: Double(world.minute))
        }
        for coopID in Set(eggCollectors.map(\.coop)).sorted() {
            let ordered = eggCollectors.filter { $0.coop == coopID }.sorted {
                $0.elapsed == $1.elapsed ? world.people[$0.index].id < world.people[$1.index].id : $0.elapsed < $1.elapsed
            }
            var first = 0
            while first < ordered.count {
                var end = first + 1
                while end < ordered.count && ordered[end].elapsed - ordered[first].elapsed < 1e-9 { end += 1 }
                var tied = ordered[first..<end].map(\.index)
                if tied.count > 1 { tied.shuffle(using: &world.rng) }
                for i in tied {
                    if world.people[i].workErrand != nil {
                        settleWorkEggErrandArrival(i, coopID: coopID)
                    } else {
                        collectEggs(i, coopID: coopID)
                    }
                    if world.failure != nil { return }
                }
                first = end
            }
        }
        var marketArrivals = shoppers.map { (index: $0.index, elapsed: $0.elapsed, seller: false) }
        for (id, time) in sellerArrivals {
            if let i = world.people.firstIndex(where: { $0.id == id }) {
                marketArrivals.append((i, time - Double(world.minute), true))
            }
        }
        marketArrivals.sort {
            $0.elapsed == $1.elapsed ? world.people[$0.index].id < world.people[$1.index].id : $0.elapsed < $1.elapsed
        }
        var first = 0
        while first < marketArrivals.count {
            var end = first + 1
            while end < marketArrivals.count && marketArrivals[end].elapsed - marketArrivals[first].elapsed < 1e-9 { end += 1 }
            let marketTime = Double(world.minute) + marketArrivals[first].elapsed
            refreshMarketStalls(asOf: marketTime)
            // Market places are allocated in the existing chronological stall
            // order, not in the order in which the journey loop visited IDs.
            for event in marketArrivals[first..<end] where event.seller {
                _ = resolveWorkplaceArrival(event.index, marketTime: marketTime)
                if world.failure != nil { return }
            }
            let arrivedMarkets = Set(marketArrivals[first..<end].compactMap { event in
                event.seller && world.people[event.index].job?.kind == .market
                    ? world.people[event.index].job?.buildingID : nil
            })
            for marketID in arrivedMarkets.sorted() {
                buyForWaitingMarketSellers(at: marketID, before: marketTime)
            }
            var tied = Array(marketArrivals[first..<end])
            if tied.count > 1 { tied.shuffle(using: &world.rng) }
            for event in tied {
                let i = event.index
                if event.seller && world.people[i].job?.kind != .market { continue }
                if world.people[i].workErrand != nil {
                    settleWorkErrandMarketArrival(i, marketTime: marketTime)
                    if world.failure != nil { return }
                    continue
                }
                if selectMarketDay(for: i), let day = world.marketDay,
                   marketTime >= Double(Balance.workStartMinute),
                   marketTime <= Double(day.closeMinute - Balance.queenShoppingBeforeClose),
                   !world.people[i].isDead, world.people[i].job?.finished == false || !event.seller {
                    buyFood(i, returnHome: !event.seller, marketTime: marketTime)
                } else if !event.seller, let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                    send(i, to: home.position, purpose: .home)
                }
            }
            first = end
        }
        refreshMarketStalls(arrivals: sellerArrivals, force: false)
        // D-324: arrivals in the same simulated minute contest randomly.
        for id in Set(arrivals.map { $0.1 }).sorted() {
            var contenders = arrivals.filter { $0.1 == id }.map { $0.0 }
            contenders.shuffle(using: &world.rng)
            if let winner = contenders.first { collect(winner, id: id) }
        }
        for i in world.people.indices where world.people[i].collectedToday >= Balance.objectsPerWorkday &&
            world.people[i].job?.kind.objectKind != nil &&
            world.people[i].workErrand == nil && world.people[i].residentBusTrip == nil &&
            world.people[i].journey == nil && world.people[i].position != nil &&
            !isFairResidentBusy(world.people[i].id) {
            if let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                send(i, to: home.position, purpose: .home)
            }
        }
    }

    private func completeSchool() {
        let teachers = world.people.indices.sorted { world.people[$0].id < world.people[$1].id }
        var credited = Set<ID>()
        for teacher in teachers {
            guard !world.people[teacher].isDead, let job = world.people[teacher].job,
                  job.kind == .teacher, !job.finished, job.divineSchool == nil,
                  let school = world.buildings.first(where: { $0.id == job.buildingID && $0.type == .school }),
                  world.people[teacher].journey == nil,
                  world.people[teacher].position == school.position else { continue }
            let pupils = world.people.indices.filter { index in
                !world.people[index].isDead && job.pupils.contains(world.people[index].id) &&
                world.people[index].job?.kind == .student && world.people[index].job?.finished == false &&
                world.people[index].job?.buildingID == school.id &&
                world.people[index].journey == nil && world.people[index].position == school.position
            }.sorted { world.people[$0].id < world.people[$1].id }
            guard !pupils.isEmpty else { continue }
            world.people[teacher].workedToday = true
            recordFarmSettlementWork(teacher, job: job, qualifies: true)
            if world.people[teacher].schoolPencilTarget?.day != world.day {
                world.people[teacher].schoolPencilTarget = .init(day: world.day, skill: .teaching)
            }
            for index in pupils.prefix(Balance.studentsPerTeacher) {
                guard credited.insert(world.people[index].id).inserted,
                      let study = world.people[index].job?.studySkill else { continue }
                if world.people[index].schoolLessonAttendance?.contains(where: {
                    $0.day == world.day && $0.pupilID == world.people[index].id && $0.divineLesson == true
                }) == true { continue }
                if world.people[index].schoolPencilTarget?.day != world.day {
                    world.people[index].schoolPencilTarget = .init(day: world.day, skill: study)
                }
                registerSchoolAttendanceDay(index)
                if world.failure != nil { return }
            }
        }
    }

}

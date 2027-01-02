import Foundation

extension GameEngine {
    func earlyBreakfastHouseholdIDs() -> Set<ID> {
        guard world.earlyBreakfastPlanDay == world.day else { return [] }
        return Set(world.earlyBreakfastHouseIDs ?? [])
    }

    func earlyDepartureResidentIDs() -> Set<ID> {
        guard world.earlyDepartureDay == world.day else { return [] }
        return Set(world.earlyDepartureResidentIDs ?? [])
    }

    func morningDepartureMinute(for houseID: ID) -> Int {
        earlyBreakfastHouseholdIDs().contains(houseID)
            ? Balance.earliestHouseholdDepartureMinute : departureMinute
    }

    // D-719/D-972: use the same actual departure and return checks for
    // breakfast planning, class assignment and the early departure list.
    func canReachSchool(from home: GridPoint, to school: GridPoint, departingAt minute: Int) -> Bool {
        guard minute <= Balance.workStartMinute,
              let outward = residentTravelMinutes(from: home, to: school, departingAt: minute),
              outward.isFinite, outward >= 0,
              outward <= Double(Balance.workStartMinute - minute),
              let back = residentTravelMinutes(from: school, to: home,
                                               departingAt: Balance.schoolEndMinute),
              back.isFinite, back >= 0,
              back <= Double(Balance.dinnerMinute - Balance.schoolEndMinute) else { return false }
        return true
    }

    func schoolNeedsEarlyDeparture(from home: GridPoint, to school: GridPoint) -> Bool {
        Balance.earliestHouseholdDepartureMinute < departureMinute &&
            !canReachSchool(from: home, to: school, departingAt: departureMinute) &&
            canReachSchool(from: home, to: school, departingAt: Balance.earliestHouseholdDepartureMinute)
    }

    func schoolDepartureMinute(from home: World.House, to school: World.Building) -> Int {
        if earlyBreakfastHouseholdIDs().contains(home.id),
           schoolNeedsEarlyDeparture(from: home.position, to: school.position) {
            return Balance.earliestHouseholdDepartureMinute
        }
        return departureMinute
    }

    func prepareEarlyBreakfastPlan() {
        guard world.earlyBreakfastPlanDay != world.day,
              world.minute < Balance.earliestHouseholdBreakfastMinute else { return }

        let foodShortage = villageFoodShortage(allowingEarlyDeparturePlanning: true)
        let huntingOffice = world.buildings.first { $0.type == .huntingOffice }
        let availableWildAnimals = world.gatherables.filter { $0.kind == .wildAnimal }.count
        let schools = world.buildings.filter { $0.type == .school }.sorted { $0.id < $1.id }
        var earlyHouseIDs = Set(world.houses.filter { house in
            if !WorldCalendar.isFeastDay(day: world.day),
               world.people.contains(where: {
                   !$0.isDead && $0.kind == .child && $0.homeID == house.id &&
                       $0.divineSleeping != true && $0.residentBusTrip == nil &&
                       !hasOngoingSpecialWork($0) && !isFairResidentBusy($0.id)
               }),
               !schools.contains(where: {
                   canReachSchool(from: house.position, to: $0.position, departingAt: departureMinute)
               }),
               schools.contains(where: {
                   schoolNeedsEarlyDeparture(from: house.position, to: $0.position)
               }) {
                return true
            }
            return world.people.contains { person in
                guard !person.isDead, person.kind == .adult, person.homeID == house.id,
                      person.divineSleeping != true else { return false }
                let canBeginFoodWork = canWorkAsFoodBeginner(person)
                let canHunt = foodShortage &&
                    (skill(person, .hunting) >= Balance.minimumWorkSkill || canBeginFoodWork) &&
                    availableWildAnimals >= Balance.objectsPerWorkday &&
                    huntingOffice.map {
                        workplaceNeedsEarlyDeparture(from: house.position, to: $0.position)
                    } == true
                let canFarm = foodShortage &&
                    (skill(person, .farming) >= Balance.minimumWorkSkill || canBeginFoodWork) &&
                    world.buildings.contains { building in
                        [.farmPlants, .farmAnimals].contains(building.type) &&
                            workplaceNeedsEarlyDeparture(from: house.position, to: building.position)
                    }
                let canSell = !hasOngoingSpecialWork(person) &&
                    !returningMarketSeller(person) && !returningVisitorOrder(person) &&
                    world.houses.firstIndex(where: { $0.id == house.id }).map { index in
                        marketOfferResource(index) != nil &&
                            closestMarket(to: house.position).map {
                                workplaceNeedsEarlyDeparture(from: house.position, to: $0.position)
                            } == true
                    } == true
                return canHunt || canFarm || canSell
            }
        }.map(\.id))

        if !WorldCalendar.isFeastDay(day: world.day) {
            // Project the existing assignment rules on a copy, so a teacher
            // or pupil selected for a farther school can eat early too. The
            // actual assignment and bus trip are still checked at departure.
            let possibleSchoolHomes = Set(world.houses.filter { house in
                world.people.contains { person in
                    !person.isDead && person.homeID == house.id &&
                        person.divineSleeping != true && !hasOngoingSpecialWork(person) &&
                        !isFairResidentBusy(person.id)
                } && schools.contains {
                    schoolNeedsEarlyDeparture(from: house.position, to: $0.position)
                }
            }.map(\.id))
            if !possibleSchoolHomes.isEmpty {
                let planner = GameEngine(projecting: world)
                planner.world.earlyBreakfastPlanDay = world.day
                planner.world.earlyBreakfastHouseIDs = earlyHouseIDs.union(possibleSchoolHomes).sorted()
                planner.assignJobs(forecast: true)
                if planner.world.failure == nil {
                    for person in planner.world.people {
                        guard !person.isDead,
                              let kind = person.job?.kind, kind == .student || kind == .teacher,
                              let homeID = person.homeID, possibleSchoolHomes.contains(homeID),
                              let home = world.houses.first(where: { $0.id == homeID }),
                              let school = schools.first(where: { $0.id == person.job?.buildingID }),
                              schoolNeedsEarlyDeparture(from: home.position, to: school.position)
                        else { continue }
                        earlyHouseIDs.insert(homeID)
                    }
                }
            }
        }

        world.earlyBreakfastPlanDay = world.day
        world.earlyBreakfastHouseIDs = earlyHouseIDs.sorted()
    }

    func workplaceNeedsEarlyDeparture(from home: GridPoint, to workplace: GridPoint) -> Bool {
        let earlyDeparture = Balance.earliestHouseholdDepartureMinute
        let earlyTravelWindow = Double(Balance.workStartMinute - earlyDeparture)
        let regularTravelWindow = Double(Balance.workStartMinute - departureMinute)
        guard earlyDeparture < departureMinute,
              let earlyOutward = residentTravelMinutes(
                  from: home, to: workplace, departingAt: earlyDeparture
              ),
              earlyOutward.isFinite, earlyOutward >= 0,
              earlyOutward <= earlyTravelWindow,
              residentLatestDeparture(
                  from: workplace, to: home,
                  earliest: Balance.workStartMinute, by: Balance.dinnerMinute
              ) != nil else { return false }
        let regularOutward = residentTravelMinutes(
            from: home, to: workplace, departingAt: departureMinute
        )
        return regularOutward.map {
            !$0.isFinite || $0 < 0 || $0 > regularTravelWindow
        } ?? true
    }

    func calculateEarlyDepartureResidentIDs() -> Set<ID> {
        let earlyHouseIDs = earlyBreakfastHouseholdIDs()
        guard !earlyHouseIDs.isEmpty else { return [] }
        let buildingsByID = Dictionary(uniqueKeysWithValues: world.buildings.map { ($0.id, $0) })

        return Set(world.people.compactMap { person -> ID? in
            guard !person.isDead, let homeID = person.homeID, earlyHouseIDs.contains(homeID),
                  let jobKind = person.job?.kind,
                  let buildingID = person.job?.buildingID,
                  let building = buildingsByID[buildingID],
                  let house = world.houses.first(where: { $0.id == homeID })
            else { return nil }
            if jobKind == .student || jobKind == .teacher {
                guard schoolNeedsEarlyDeparture(from: house.position, to: building.position) else { return nil }
            } else {
                guard [.market, .hunting, .farm].contains(jobKind),
                      workplaceNeedsEarlyDeparture(from: house.position, to: building.position)
                else { return nil }
            }
            return person.id
        })
    }
}

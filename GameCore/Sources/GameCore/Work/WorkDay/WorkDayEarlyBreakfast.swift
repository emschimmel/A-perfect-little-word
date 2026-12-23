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

    func prepareEarlyBreakfastPlan() {
        guard world.earlyBreakfastPlanDay != world.day,
              world.minute < Balance.earliestHouseholdBreakfastMinute else { return }

        let foodShortage = villageFoodShortage(allowingEarlyDeparturePlanning: true)
        let huntingOffice = world.buildings.first { $0.type == .huntingOffice }
        let availableWildAnimals = world.gatherables.filter { $0.kind == .wildAnimal }.count
        let earlyHouseIDs = world.houses.filter { house in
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
        }.map(\.id).sorted()

        world.earlyBreakfastPlanDay = world.day
        world.earlyBreakfastHouseIDs = earlyHouseIDs
    }

    func workplaceNeedsEarlyDeparture(from home: GridPoint, to workplace: GridPoint) -> Bool {
        let earlyDeparture = Balance.earliestHouseholdDepartureMinute
        let earlyTravelWindow = Double(Balance.workStartMinute - earlyDeparture)
        let regularTravelWindow = Double(Balance.workStartMinute - departureMinute)
        guard let earlyOutward = residentTravelMinutes(
                  from: home, to: workplace, departingAt: earlyDeparture
              ),
              earlyOutward > regularTravelWindow,
              earlyOutward <= earlyTravelWindow,
              let regularOutward = residentTravelMinutes(
                  from: home, to: workplace, departingAt: departureMinute
              ),
              regularOutward > regularTravelWindow,
              residentLatestDeparture(
                  from: workplace, to: home,
                  earliest: Balance.workStartMinute, by: Balance.dinnerMinute
              ) != nil else { return false }
        return true
    }

    func calculateEarlyDepartureResidentIDs() -> Set<ID> {
        let earlyHouseIDs = earlyBreakfastHouseholdIDs()
        guard !earlyHouseIDs.isEmpty else { return [] }
        let buildingsByID = Dictionary(uniqueKeysWithValues: world.buildings.map { ($0.id, $0) })

        return Set(world.people.compactMap { person -> ID? in
            guard !person.isDead, let homeID = person.homeID, earlyHouseIDs.contains(homeID),
                  let jobKind = person.job?.kind,
                  [.market, .hunting, .farm].contains(jobKind),
                  let buildingID = person.job?.buildingID,
                  let building = buildingsByID[buildingID],
                  let house = world.houses.first(where: { $0.id == homeID }),
                  workplaceNeedsEarlyDeparture(from: house.position, to: building.position)
            else { return nil }
            return person.id
        })
    }
}

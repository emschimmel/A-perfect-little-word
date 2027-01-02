import Foundation

extension GameEngine {
    func assignJobs(forecast: Bool = false, preChoiceChecked: Bool = false) {
        if !forecast && !preChoiceChecked && world.strictness == .extremelyStrict {
            resolveKnownFoodWageShortages()
            assignJobsAfterPreChoice(forecast: false, preChoiceChecked: true)
            return
        }
        assignJobsAfterPreChoice(forecast: forecast, preChoiceChecked: preChoiceChecked)
    }

    private func assignJobsAfterPreChoice(forecast: Bool, preChoiceChecked: Bool) {
        func pendingMarketReturn(_ person: World.Person) -> Bool {
            person.job?.kind == .market && person.job?.finished == true &&
                person.visitorReturningHome == true
        }
        func hasOngoingSpecialWork(_ person: World.Person) -> Bool {
            self.hasOngoingSpecialWork(person) || isFairResidentBusy(person.id) || pendingMarketReturn(person)
        }
        if !forecast {
            world.blockedWorkplaceChoicesDay = world.day
            world.blockedWorkplaceChoices = []
        }
        // D-726: feast day (last day of season) - businesses closed, everyone free
        // except future feast-stall workers (not yet implemented).
        if WorldCalendar.isFeastDay(day: world.day) {
            if !forecast {
                for i in world.people.indices {
                    guard !world.people[i].isDead else { continue }
                    // A finished seller may still be carrying an offer or
                    // waiting for an interrupted bus trip to continue.
                    if world.people[i].job?.kind == .market,
                       world.people[i].job?.finished == true,
                       (world.people[i].residentBusTrip != nil ||
                        world.people[i].journey?.purpose == .home ||
                        world.people[i].visitorReturningHome == true) {
                        continue
                    }
                    // Preserve ongoing divine/visitor orders? keep minimal: clear ordinary jobs.
                    if world.people[i].job?.divineCraft == nil,
                       world.people[i].job?.divineGathering == nil,
                       world.people[i].job?.divineFarm == nil,
                       world.people[i].job?.divineMarket == nil,
                       world.people[i].job?.divineSchool == nil,
                       world.people[i].job?.divineConstruction == nil,
                       world.people[i].job?.visitorCraftOrder != true,
                       world.people[i].job?.visitorGatheringOrder != true {
                        world.people[i].job = nil
                    }
                }
            }
            return
        }
        func decisionStrictness() -> QueenStrictness {
            forecast ? world.strictness : queenDecisionStrictness()
        }
        var prohibitions = world.foodWageProhibitions ?? []
        if !preChoiceChecked { liftFundableFoodWageProhibitions(&prohibitions) }
        world.foodWageProhibitions = prohibitions
        world.workStateDay = world.day
        let previous = Dictionary(uniqueKeysWithValues: world.people.map { ($0.id, $0.job.map { "\($0.kind.rawValue):\($0.buildingID ?? 0):\($0.studySkill?.rawValue ?? "")" }) })
        if !(world.marketDays ?? []).contains(where: { day in
            day.offers.contains { offer in world.people.contains {
                $0.id == offer.sellerID &&
                    (returningMarketSeller($0) ||
                     ($0.job?.kind == .market && $0.job?.finished == true &&
                      ($0.visitorReturningHome == true || $0.residentBusTrip?.purpose == .home)) ||
                     ($0.job?.divineMarket != nil && $0.job?.finished == false))
            } }
        }) { world.marketDay = nil }
        let schools = world.buildings.filter { $0.type == .school }.sorted { $0.id < $1.id }
        let school = schools.first
        func canReachSchool(_ person: World.Person, _ school: World.Building) -> Bool {
            guard let house = world.houses.first(where: { $0.id == person.homeID }) else { return false }
            let departure = schoolDepartureMinute(from: house, to: school)
            return self.canReachSchool(from: house.position, to: school.position,
                                       departingAt: max(world.minute, departure))
        }
        // D-972 supersedes D-414's household-food gate for children only.
        let children = world.people.filter { person in
            guard !person.isDead, !hasOngoingSpecialWork(person),
                  person.divineSleeping != true, person.kind == .child,
                  world.houses.contains(where: { $0.id == person.homeID }) else { return false }
            return schools.contains { canReachSchool(person, $0) }
        }.map(\.id).sorted()
        var neededFoodSellers = neededFoodSellerIDs()
        var farmMaterialSellers = villageFoodShortage(plannedFoodSellers: neededFoodSellers)
            ? [] : neededFarmMaterialSellerIDs(excluding: neededFoodSellers)
        // D-978: reserve a reachable teacher before food and construction
        // reservations can consume every candidate.
        var priorityTeacher: (personID: ID, schoolID: ID)?
        if world.queenFocus == .moreResidents, !children.isEmpty {
            func childCanAttend(_ candidateSchool: World.Building) -> Bool {
                world.people.contains { children.contains($0.id) && canReachSchool($0, candidateSchool) }
            }
            let orderedTeachers = world.people.filter { person in
                !person.isDead && person.pregnancyDueDay == nil && person.job?.kind == .teacher &&
                    person.job?.finished == false &&
                    person.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
            }
            let alreadyTeachingChildren = orderedTeachers.contains { teacher in
                schools.contains { $0.id == teacher.job?.buildingID && childCanAttend($0) }
            }
            if !alreadyTeachingChildren {
                var candidates: [(person: World.Person, school: World.Building)] = []
                for candidateSchool in schools where childCanAttend(candidateSchool) {
                    let occupied = orderedTeachers.filter { $0.job?.buildingID == candidateSchool.id }.count
                    guard occupied < Balance.workerCapacity(level: candidateSchool.level) else { continue }
                    for person in world.people {
                        guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                              person.divineSleeping != true, !hasOngoingSpecialWork(person),
                              !returningMarketSeller(person), !returningVisitorOrder(person),
                              !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .teacher),
                              canReachSchool(person, candidateSchool) else { continue }
                        candidates.append((person, candidateSchool))
                    }
                }
                if let selected = candidates.sorted(by: {
                    let aFood = neededFoodSellers.contains($0.person.id)
                    let bFood = neededFoodSellers.contains($1.person.id)
                    if aFood != bFood { return !aFood }
                    let a = skill($0.person, .teaching), b = skill($1.person, .teaching)
                    if a != b { return a > b }
                    if $0.person.id != $1.person.id { return $0.person.id < $1.person.id }
                    return $0.school.id < $1.school.id
                }).first {
                    priorityTeacher = (selected.person.id, selected.school.id)
                    let reserved = Set([selected.person.id])
                    neededFoodSellers = neededFoodSellerIDs(excluding: reserved)
                    farmMaterialSellers = villageFoodShortage(plannedFoodSellers: neededFoodSellers)
                        ? [] : neededFarmMaterialSellerIDs(excluding: neededFoodSellers, reserved: reserved)
                }
            }
        }
        let neededSellers = neededFoodSellers.union(farmMaterialSellers)
        let teacherReservation = Set(priorityTeacher.map { [$0.personID] } ?? [])
        let builderReservations = neededSellers.union(teacherReservation)
        let neededSellerHomes = Set(world.people.filter { neededSellers.contains($0.id) }.compactMap(\.homeID))
        // D-784: a viable urgent farm precedes housing; otherwise an eligible
        // full household may prioritize creating room for children.
        var priorityBuilderID: ID?
        var priorityProjectID: ID?
        if let builder = queenFarmPriorityBuilder(prohibitions: prohibitions) {
            priorityBuilderID = builder.personID
            priorityProjectID = builder.projectID
        }
        if priorityBuilderID == nil, urgentFarmConstruction(),
           let builder = firstFarmPriorityBuilder(excluding: builderReservations, prohibitions: prohibitions, urgent: true) {
            priorityBuilderID = builder.personID
            priorityProjectID = builder.projectID
        }
        if priorityBuilderID == nil, !villageFoodShortage(),
           let builder = queenResidentPriorityBuilder(excluding: builderReservations, prohibitions: prohibitions) {
            priorityBuilderID = builder.personID
            priorityProjectID = builder.projectID
        }
        let independenceConstruction = independenceConstructionRequested()
        if priorityBuilderID == nil,
           let builder = priorityHousingBuilder(independenceConstruction: independenceConstruction,
                                                neededSellers: builderReservations, prohibitions: prohibitions) {
            priorityBuilderID = builder.personID
            priorityProjectID = builder.projectID
        }
        if priorityBuilderID == nil, !villageFoodShortage(),
           let builder = childWishPriorityBuilder(excluding: builderReservations, prohibitions: prohibitions) {
            priorityBuilderID = builder.personID
            priorityProjectID = builder.projectID
        }
        let foodShortage = villageFoodShortage(plannedFoodSellers: neededFoodSellers)
        if priorityBuilderID == nil, !foodShortage,
           let builder = firstFarmPriorityBuilder(excluding: builderReservations, prohibitions: prohibitions) {
            priorityBuilderID = builder.personID
            priorityProjectID = builder.projectID
        }
        if !forecast { world.priorityBuilderRecord = .init(day: world.day, personID: priorityBuilderID) }
        var reservedForFarm = builderReservations
        if let priorityBuilderID { reservedForFarm.insert(priorityBuilderID) }
        var farmGatherers = foodShortage ? [:] : neededFarmMaterialGatherers(excluding: reservedForFarm)
        if let farmer = firstUnworkedFarmWorker(
            excluding: reservedForFarm.union(farmGatherers.keys),
            prohibitions: prohibitions, foodShortage: foodShortage
        ) {
            farmGatherers[farmer] = .farm
        }
        var workReservations = neededSellers.union(farmGatherers.keys).union(teacherReservation)
        // D-412/D-413: choose among eligible brickmaking students using the
        // saved random generator and a stable candidate order.
        let brickCandidates = world.people.filter { person in
            guard !hasOngoingSpecialWork(person),
                  person.divineSleeping != true, !returningMarketSeller(person), !returningVisitorOrder(person), person.id != priorityBuilderID,
                  !workReservations.contains(person.id),
                  !(foodShortage && (skill(person, .hunting) >= Balance.minimumWorkSkill || skill(person, .farming) >= Balance.minimumWorkSkill)),
                  !(foodShortage && canWorkAsFoodBeginner(person)),
                  world.buildings.contains(where: { $0.type == .market && $0.unusedDays == 0 }),
                  !person.isDead, person.pregnancyDueDay == nil, person.kind == .adult,
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  householdHasAdultLearningFood(house),
                  schools.contains(where: { canReachSchool(person, $0) }),
                  (upgradeShortfall(house)?.bricks ?? 0) > 0,
                  skill(person, .stoneWorking) < Balance.brickCraftMinimumSkill else { return false }
            // TODO(design): permit brick study during another household's
            // shortage only when that household can produce its own food.
            let othersCanEat = world.houses.allSatisfy { other in
                householdHasLearningFood(other) || world.people.contains { resident in
                    !resident.isDead && resident.kind == .adult && resident.homeID == other.id &&
                    (skill(resident, .hunting) >= Balance.minimumWorkSkill || skill(resident, .farming) >= Balance.minimumWorkSkill)
                }
            }
            guard othersCanEat else { return false }
            return !world.people.contains { !$0.isDead && $0.homeID == house.id && skill($0, .stoneWorking) >= Balance.brickCraftMinimumSkill }
        }.sorted { $0.id < $1.id }
        // D-427 (Q14/Q15): drawn anew every day (seeded), one learner per household,
        // and several households' learners may study bricks at the same time.
        var brickLearners: [ID] = []
        for houseID in Set(brickCandidates.compactMap(\.homeID)).sorted() {
            let pool = brickCandidates.filter { $0.homeID == houseID }
            brickLearners.append(pool[Int.random(in: pool.indices, using: &world.rng)].id)
        }
        // D-414: learn a food skill only while the learner's household can eat.
        // TODO(design): one adult from a household without food skills studies
        // farming before brickmaking; lowest ID breaks the tie.
        let foodCandidates = world.people.filter { person in
            guard !hasOngoingSpecialWork(person),
                  person.divineSleeping != true, !returningMarketSeller(person), !returningVisitorOrder(person), person.id != priorityBuilderID, !workReservations.contains(person.id), !person.isDead, person.pregnancyDueDay == nil, person.kind == .adult,
                  world.buildings.contains(where: { $0.type == .market && $0.unusedDays == 0 }),
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  householdHasAdultLearningFood(house),
                  !(foodShortage && canWorkAsFoodBeginner(person)),
                  !world.people.contains(where: { !$0.isDead && $0.kind == .adult && $0.homeID == house.id &&
                      (skill($0, .hunting) >= Balance.minimumWorkSkill || skill($0, .farming) >= Balance.minimumWorkSkill) }),
                  schools.contains(where: { canReachSchool(person, $0) }) else { return false }
            return true
        }.sorted { $0.id < $1.id }
        // D-791/D-795: each eligible adult compares suitable subjects without
        // a village-wide subject limit or a fixed Cooking preference.
        let foodCandidateIDs = Set(foodCandidates.map(\.id))
        var studyChoices: [ID: Skill] = [:]
        var broadLearners: Set<ID> = []
        var tradeComparisonLearners: Set<ID> = []
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  person.divineSleeping != true, !hasOngoingSpecialWork(person),
                  !returningMarketSeller(person), !returningVisitorOrder(person),
                  person.id != priorityBuilderID, !workReservations.contains(person.id),
                  let h = world.houses.firstIndex(where: { $0.id == person.homeID }),
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  householdHasAdultLearningFood(house),
                  !(foodShortage && canWorkAsFoodBeginner(person)),
                  schools.contains(where: { canReachSchool(person, $0) }) else { continue }
            var subjects: [Skill] = []
            if foodCandidateIDs.contains(person.id),
               !(world.isHouseholdOverstocked(houseID: house.id, resource: .food) && max(skill(person, .farming), skill(person, .hunting)) >= Balance.adulthoodSkillLevel) {
                subjects.append(.farming)
            }
            if brickLearners.contains(person.id) { subjects.append(.stoneWorking) }
            if householdCanAffordRestaurantMeal(house),
               skill(person, .cooking) < Balance.maximumWorkSkill {
                subjects.append(.cooking)
            }
            let prefersBreadth = educationPrefersBreadth(personIndex: i, houseIndex: h)
            let broad = !brickLearners.contains(person.id) && prefersBreadth
            var additionalTradeSubjects: Set<Skill> = []
            if subjects.contains(.cooking) && !broad && !brickLearners.contains(person.id) {
                for subject in Skill.allCases where !subjects.contains(subject) &&
                    skill(person, subject) > 0 && skill(person, subject) < Balance.maximumWorkSkill {
                    if subject == .stoneWorking && (upgradeShortfall(house)?.bricks ?? 0) > 0 { continue }
                    subjects.append(subject)
                    additionalTradeSubjects.insert(subject)
                }
            }
            if broad {
                for subject in Skill.allCases where !subjects.contains(subject) &&
                    skill(person, subject) < Balance.maximumWorkSkill {
                    if subject == .cooking && !householdCanAffordRestaurantMeal(house) { continue }
                    if subject == .stoneWorking && (upgradeShortfall(house)?.bricks ?? 0) > 0 &&
                        !brickLearners.contains(person.id) { continue }
                    subjects.append(subject)
                }
            }
            guard !subjects.isEmpty else { continue }
            subjects = queenLimitedSchoolSubjects(personIndex: i, candidates: subjects)
            let levels = subjects.map { skill(person, $0) }
            guard let target = broad ? levels.min() : levels.max() else { continue }
            let tied = subjects.filter { skill(person, $0) == target }
                .sorted { $0.rawValue < $1.rawValue }
            let chosen = tied.count == 1 ? tied[0] : tied[Int.random(in: tied.indices, using: &world.rng)]
            studyChoices[person.id] = chosen
            if additionalTradeSubjects.contains(chosen) { tradeComparisonLearners.insert(person.id) }
            if broad { broadLearners.insert(person.id) }
        }
        var householdWork = reserveHouseholdWorkers()
        var learners = studyChoices.keys.sorted()
        // School orders waiting through breakfast retain their school places.
        // The ordinary scheduler currently assigns the first school only.
        let orderedStudents = world.people.filter { person in
            !person.isDead && person.pregnancyDueDay == nil && person.job?.kind == .student &&
                person.job?.finished == false && person.job?.buildingID == school?.id &&
                person.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
        }.sorted {
            if $0.kind != $1.kind { return $0.kind == .child }
            return $0.id < $1.id
        }.map(\.id)
        let orderedTeacher = world.people.filter { person in
            !person.isDead && person.pregnancyDueDay == nil && person.job?.kind == .teacher &&
                person.job?.finished == false && person.job?.buildingID == school?.id &&
                person.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
        }.sorted { $0.id < $1.id }.first?.id
        let plantsAvailable = world.gatherables.filter { $0.kind == .plant }.count >= Balance.objectsPerWorkday
        let animalsAvailable = world.gatherables.filter { $0.kind == .wildAnimal }.count >= Balance.objectsPerWorkday
        func protectsFood(_ person: World.Person) -> Bool {
            guard let house = world.houses.first(where: { $0.id == person.homeID }) else { return true }
            let canGatherFood =
                (skill(person, .farming) >= Balance.minimumWorkSkill && plantsAvailable) ||
                (skill(person, .hunting) >= Balance.minimumWorkSkill && animalsAvailable)
            return (!householdHasLearningFood(house) || foodShortage) &&
                (canGatherFood || (foodShortage && canWorkAsFoodBeginner(person)))
        }
        func chooseTeacher(_ excludedLearners: [ID], allowFoodWorker: Bool = false) -> ID? {
            children.isEmpty && studyChoices.isEmpty && orderedStudents.isEmpty ? nil : world.people.filter { person in
            guard !hasOngoingSpecialWork(person),
                  person.divineSleeping != true, !returningMarketSeller(person), !returningVisitorOrder(person), person.id != priorityBuilderID,
                  (!workReservations.contains(person.id) || (allowFoodWorker && householdWork[person.id] != nil)),
                  !person.isDead, person.pregnancyDueDay == nil, person.kind == .adult, !excludedLearners.contains(person.id), !orderedStudents.contains(person.id),
                  !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .teacher), let school,
                  world.houses.contains(where: { $0.id == person.homeID }) else { return false }
            if !allowFoodWorker && protectsFood(person) { return false }
            return canReachSchool(person, school)
        }.sorted {
            if allowFoodWorker {
                let aReserved = workReservations.contains($0.id), bReserved = workReservations.contains($1.id)
                if aReserved != bReserved { return !aReserved }
            }
            let a = skill($0, .teaching), b = skill($1, .teaching)
            return a == b ? $0.id < $1.id : a > b
        }.first?.id
        }
        var teacherID = orderedTeacher ??
            (priorityTeacher?.schoolID == school?.id ? priorityTeacher?.personID : nil) ??
            chooseTeacher(learners)
        if teacherID == nil, !learners.isEmpty, let teacher = chooseTeacher([]) {
            learners.removeAll { $0 == teacher }
            studyChoices[teacher] = nil
            teacherID = teacher
        }
        if teacherID == nil, let school,
           world.people.contains(where: {
               children.contains($0.id) && canReachSchool($0, school)
           }),
           let teacher = chooseTeacher(learners, allowFoodWorker: true) ??
                chooseTeacher([], allowFoodWorker: true) {
            learners.removeAll { $0 == teacher }
            studyChoices[teacher] = nil
            if householdWork.removeValue(forKey: teacher) != nil {
                workReservations.remove(teacher)
            }
            teacherID = teacher
        }
        func reserveHouseholdWorkers() -> [ID: World.WorkKind] {
            var householdWork: [ID: World.WorkKind] = [:]
            for h in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
                let house = world.houses[h]
                guard world.people.contains(where: {
                    $0.homeID == house.id && (studyChoices[$0.id] == .cooking ||
                        (studyChoices[$0.id] != nil && tradeComparisonLearners.contains($0.id)) ||
                        (studyChoices[$0.id] != nil && broadLearners.contains($0.id)))
                }) else { continue }
                let shortage = upgradeShortfall(house)
                let stoneNeeded = craftStoneShortfall(house) > 0
                let exchange = housingExchangeNeeds(h)
                let upgradeReserve = upgradeRequirements(house)
                let departure = morningDepartureMinute(for: house.id)
                let canSell: Bool = {
                    guard (householdNeedsFoodMoney(house) || householdNeedsUpgradeMoney(house) ||
                           exchange.values.contains(where: { $0 > 0 })),
                          let market = closestMarket(to: house.position),
                          let outward = residentTravelMinutes(from: house.position, to: market.position,
                                                              departingAt: departure),
                          outward <= Double(Balance.workStartMinute - departure) else { return false }
                    return marketCommonReturnDeparture(from: market.position, homes: [house.position],
                                                       earliest: Balance.workStartMinute) != nil
                }()
                let hasOffer = canSell && marketOfferResource(h) != nil
                var workers: [(id: ID, kind: World.WorkKind, level: Int, material: Bool)] = []
                for person in world.people.sorted(by: { $0.id < $1.id }) {
                    guard !person.isDead, person.kind == .adult, person.homeID == house.id,
                          person.pregnancyDueDay == nil, person.divineSleeping != true,
                          !hasOngoingSpecialWork(person), !returningMarketSeller(person),
                          !returningVisitorOrder(person), !workReservations.contains(person.id),
                          person.id != priorityBuilderID,
                          studyChoices[person.id] == nil || studyChoices[person.id] == .cooking ||
                            tradeComparisonLearners.contains(person.id) ||
                            broadLearners.contains(person.id) else { continue }
                    let (work, _) = autonomousWorkCandidates(
                        person: person, houseIndex: h, isSeller: hasOffer, hungry: false,
                        decisionStrictness: { .friendly }, earlyDepartureMinute: departure,
                        isBlocked: { _, building in
                            self.world.people.filter {
                                !$0.isDead && self.hasOngoingSpecialWork($0) &&
                                    $0.job?.buildingID == building.id && $0.job?.finished == false
                            }.count >= Balance.workerCapacity(level: building.level)
                        }
                    )
                    let options = work.filter { candidate in
                        guard !candidate.blocked else { return false }
                        return [.wood, .iron, .stone, .hunting, .plant, .farm,
                                .craftWood, .craftIron, .craftStone, .market].contains(candidate.kind)
                    }
                    let material = options.filter {
                        ($0.kind == .wood && ((shortage?.wood ?? 0) > 0 ||
                            (exchange[.wood] ?? 0) > max(0, house.wood - (upgradeReserve?.wood ?? 0)))) ||
                        ($0.kind == .iron && ((shortage?.iron ?? 0) > 0 ||
                            (exchange[.iron] ?? 0) > max(0, house.iron - (upgradeReserve?.iron ?? 0)))) ||
                        ($0.kind == .stone && (stoneNeeded ||
                            (exchange[.stone] ?? 0) > max(0, house.stone - craftStoneReserve(house)))) ||
                        ($0.kind == .craftStone && ((shortage?.bricks ?? 0) > 0 ||
                            (exchange[.luxury] ?? 0) > max(0, house.bricks - (upgradeReserve?.bricks ?? 0))))
                    }
                    let choices = material.isEmpty && canSell
                        ? options.filter { hasOffer ? $0.kind == .market : $0.kind != .market }
                        : material
                    guard let best = choices.sorted(by: {
                        $0.level == $1.level ? $0.kind.rawValue < $1.kind.rawValue : $0.level > $1.level
                    }).first else { continue }
                    workers.append((person.id, best.kind, best.level, !material.isEmpty))
                }
                guard !workers.isEmpty else { continue }
                let needsMaterials = workers.contains(where: \.material)
                let priority = workers.filter { !needsMaterials || $0.material }
                let hasNonLearner = priority.contains { studyChoices[$0.id] == nil }
                let eligible = priority.filter { !hasNonLearner || studyChoices[$0.id] == nil }
                let selected: (id: ID, kind: World.WorkKind, level: Int, material: Bool)
                if eligible.count == 1 {
                    selected = eligible[0]
                } else {
                    let total = eligible.reduce(0) { $0 + $1.level }
                    var roll = Int.random(in: 0..<total, using: &world.rng)
                    var chosen = eligible[eligible.count - 1]
                    for worker in eligible {
                        if roll < worker.level { chosen = worker; break }
                        roll -= worker.level
                    }
                    selected = chosen
                }
                householdWork[selected.id] = selected.kind
                workReservations.insert(selected.id)
                studyChoices[selected.id] = nil
            }
            return householdWork
        }
        var reserveFoodWorkers: Set<ID> = []
        if !children.isEmpty || !studyChoices.isEmpty {
            for h in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
                let house = world.houses[h]
                let foodAfterMeals = max(0, house.food - householdDailyFoodNeed(house))
                var shortfall = max(0, adultLearningFoodTarget(house) - foodAfterMeals)
                guard shortfall > 0 else { continue }
                var producers: [(id: ID, output: Int, level: Int)] = []
                for person in world.people.sorted(by: { $0.id < $1.id }) {
                    guard !person.isDead, person.kind == .adult, person.homeID == house.id,
                          person.pregnancyDueDay == nil, person.divineSleeping != true,
                          !hasOngoingSpecialWork(person), !returningMarketSeller(person),
                          !returningVisitorOrder(person), person.id != priorityBuilderID,
                          person.id != teacherID,
                          (!workReservations.contains(person.id) || householdWork[person.id] != nil) else { continue }
                    if studyChoices[person.id] == .farming,
                       skill(person, .farming) < Balance.minimumWorkSkill,
                       skill(person, .hunting) < Balance.minimumWorkSkill { continue }
                    let (candidates, _) = autonomousWorkCandidates(
                        person: person, houseIndex: h, isSeller: false, hungry: true,
                        decisionStrictness: { .friendly },
                        earlyDepartureMinute: morningDepartureMinute(for: house.id),
                        isBlocked: { _, building in
                            self.world.people.filter {
                                !$0.isDead && self.hasOngoingSpecialWork($0) &&
                                    $0.job?.buildingID == building.id && $0.job?.finished == false
                            }.count >= Balance.workerCapacity(level: building.level)
                        }
                    )
                    guard let best = candidates.filter({
                        [.hunting, .plant, .farm].contains($0.kind) &&
                            !$0.blocked && $0.expectedFood > 0
                    }).sorted(by: {
                        $0.expectedFood == $1.expectedFood ? $0.level > $1.level :
                            $0.expectedFood > $1.expectedFood
                    }).first else { continue }
                    producers.append((person.id, best.expectedFood, best.level))
                }
                while shortfall > 0, !producers.isEmpty {
                    let hasNonLearner = producers.contains { studyChoices[$0.id] == nil }
                    let pool = producers.filter { !hasNonLearner || studyChoices[$0.id] == nil }
                    let bestOutput = pool.map(\.output).max()!
                    let eligible = pool.filter { $0.output == bestOutput }.sorted { $0.id < $1.id }
                    let producer: (id: ID, output: Int, level: Int)
                    if eligible.count == 1 {
                        producer = eligible[0]
                    } else {
                        let total = eligible.reduce(0) { $0 + $1.level }
                        var roll = Int.random(in: 0..<total, using: &world.rng)
                        var selected = eligible[eligible.count - 1]
                        for candidate in eligible {
                            if roll < candidate.level { selected = candidate; break }
                            roll -= candidate.level
                        }
                        producer = selected
                    }
                    reserveFoodWorkers.insert(producer.id)
                    workReservations.insert(producer.id)
                    householdWork[producer.id] = nil
                    studyChoices[producer.id] = nil
                    shortfall = max(0, shortfall - producer.output)
                    producers.removeAll { $0.id == producer.id }
                }
            }
            learners = studyChoices.keys.sorted()
        }
        // D-387: don't close the only market by assigning every potential
        // seller to D-412 schooling. Other study choices are unchanged.
        func canCommuteToMarket(home: GridPoint, homeID: ID, market: GridPoint) -> Bool {
            let plannedDeparture = morningDepartureMinute(for: homeID)
            guard let outward = residentTravelMinutes(from: home, to: market,
                    departingAt: plannedDeparture),
                  outward <= Double(Balance.workStartMinute - plannedDeparture) else { return false }
            return marketCommonReturnDeparture(from: market, homes: [home],
                earliest: Balance.workStartMinute) != nil
        }
        if !learners.isEmpty, world.buildings.contains(where: { $0.type == .market }) {
            func canSell(_ person: World.Person) -> Bool {
                guard !hasOngoingSpecialWork(person),
                      person.divineSleeping != true, !returningMarketSeller(person), !returningVisitorOrder(person), !person.isDead, person.kind == .adult, person.id != priorityBuilderID, person.id != teacherID,
                      let h = world.houses.firstIndex(where: { $0.id == person.homeID }),
                      marketOfferResource(h) != nil, let market = closestMarket(to: world.houses[h].position) else { return false }
                return canCommuteToMarket(home: world.houses[h].position,
                    homeID: world.houses[h].id, market: market.position)
            }
            if !world.people.contains(where: { !learners.contains($0.id) && canSell($0) }),
               let seller = world.people.filter({ learners.contains($0.id) && canSell($0) })
                .sorted(by: { $0.id < $1.id }).first {
                learners.removeAll { $0 == seller.id }
                studyChoices[seller.id] = nil
            }
        }
        struct SchoolClass {
            var teacher: ID
            var school: ID
            var pupils: [ID]
        }
        var classes: [SchoolClass] = []
        let orderedTeachers = world.people.filter {
            !$0.isDead && $0.pregnancyDueDay == nil && $0.job?.kind == .teacher && $0.job?.finished == false &&
                $0.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
        }.sorted { $0.id < $1.id }
        for teacher in orderedTeachers {
            if let schoolID = teacher.job?.buildingID,
               schools.contains(where: { $0.id == schoolID }),
               classes.filter({ $0.school == schoolID }).count <
                    Balance.workerCapacity(level: schools.first(where: { $0.id == schoolID })!.level) {
                classes.append(.init(teacher: teacher.id, school: schoolID, pupils: []))
            }
        }
        if let priorityTeacher,
           !classes.contains(where: { $0.teacher == priorityTeacher.personID }),
           let prioritySchool = schools.first(where: { $0.id == priorityTeacher.schoolID }),
           classes.filter({ $0.school == prioritySchool.id }).count < Balance.workerCapacity(level: prioritySchool.level) {
            classes.append(.init(teacher: priorityTeacher.personID, school: prioritySchool.id, pupils: []))
        }
        if let teacherID, let school, !classes.contains(where: { $0.teacher == teacherID }),
           classes.filter({ $0.school == school.id }).count < Balance.workerCapacity(level: school.level) {
            classes.append(.init(teacher: teacherID, school: school.id, pupils: []))
        }
        // D-394: fixed school orders reserve their places; other pupils are
        // assigned children first, then adults, in ID order.
        let orderedAll = world.people.filter {
            !$0.isDead && $0.pregnancyDueDay == nil && $0.job?.kind == .student && $0.job?.finished == false &&
                $0.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
        }.sorted {
            if $0.kind != $1.kind { return $0.kind == .child }
            return $0.id < $1.id
        }.map(\.id)
        var queue = orderedAll + children + learners
        func pupilFits(_ id: ID, _ school: World.Building) -> Bool {
            guard let person = world.people.first(where: { $0.id == id }) else { return false }
            if person.job?.divineSchool != nil { return person.job?.buildingID == school.id }
            return canReachSchool(person, school)
        }
        func assignWaitingPupils() {
            for id in queue where !classes.contains(where: { $0.pupils.contains(id) }) {
                if let c = classes.indices.first(where: { index in
                    guard let school = schools.first(where: { $0.id == classes[index].school }) else { return false }
                    return classes[index].pupils.count < Balance.studentsPerTeacher && pupilFits(id, school)
                }) {
                    classes[c].pupils.append(id)
                }
            }
        }
        assignWaitingPupils()
        // Equally eligible schools use ascending ID as a deterministic tie-break.
        for candidateSchool in schools {
            while classes.filter({ $0.school == candidateSchool.id }).count <
                    Balance.workerCapacity(level: candidateSchool.level),
                  queue.contains(where: { id in
                      !classes.contains(where: { $0.pupils.contains(id) }) && pupilFits(id, candidateSchool)
                  }) {
                let waitingChild = children.contains { id in
                    !classes.contains(where: { $0.pupils.contains(id) }) && pupilFits(id, candidateSchool)
                }
                let selected = world.people.filter { person in
                    guard !person.isDead, person.pregnancyDueDay == nil, person.kind == .adult, !hasOngoingSpecialWork(person),
                          person.divineSleeping != true, !returningMarketSeller(person),
                          !returningVisitorOrder(person), person.id != priorityBuilderID,
                          (!workReservations.contains(person.id) ||
                              (waitingChild && (householdWork[person.id] != nil ||
                                                reserveFoodWorkers.contains(person.id)))),
                          (!queue.contains(person.id) ||
                              (waitingChild && studyChoices[person.id] != nil && !orderedAll.contains(person.id))),
                          !classes.contains(where: { $0.teacher == person.id }),
                          !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .teacher),
                          world.houses.contains(where: { $0.id == person.homeID }),
                          canReachSchool(person, candidateSchool) else { return false }
                    return waitingChild || !protectsFood(person)
                }.sorted {
                    let aFood = protectsFood($0), bFood = protectsFood($1)
                    if aFood != bFood { return !aFood }
                    let aLearner = queue.contains($0.id), bLearner = queue.contains($1.id)
                    if aLearner != bLearner { return !aLearner }
                    let a = skill($0, .teaching), b = skill($1, .teaching)
                    return a == b ? $0.id < $1.id : a > b
                }.first
                guard let selected else { break }
                queue.removeAll { $0 == selected.id }
                learners.removeAll { $0 == selected.id }
                studyChoices[selected.id] = nil
                for index in classes.indices {
                    classes[index].pupils.removeAll { $0 == selected.id }
                }
                let releasedHouseholdWork = householdWork.removeValue(forKey: selected.id) != nil
                let releasedFoodWork = reserveFoodWorkers.remove(selected.id) != nil
                if releasedHouseholdWork || releasedFoodWork {
                    workReservations.remove(selected.id)
                }
                classes.append(.init(teacher: selected.id, school: candidateSchool.id, pupils: []))
                assignWaitingPupils()
            }
        }
        classes.removeAll { group in
            group.pupils.isEmpty && !orderedTeachers.contains(where: { $0.id == group.teacher })
        }
        let pupils = classes.flatMap(\.pupils)
        let schoolTeacherIDs = Set(classes.map(\.teacher))
        // TODO(design): one seller per household; favor a worker without food
        // skills so the household can still produce food (D-405).
        var sellerIDs = Set<ID>()
        var sellerHomesByMarket: [ID: [GridPoint]] = [:]
        if world.buildings.contains(where: { $0.type == .market }) {
            for h in world.houses.indices.sorted(by: { a, b in
                let aNeeded = neededSellerHomes.contains(world.houses[a].id)
                let bNeeded = neededSellerHomes.contains(world.houses[b].id)
                return aNeeded == bNeeded ? world.houses[a].id < world.houses[b].id : aNeeded
            }) {
                // D-434: a seller goes to the market closest to their home.
                guard marketOfferResource(h) != nil, let market = closestMarket(to: world.houses[h].position) else { continue }
                let eligible = world.people.filter { person in
                    guard !hasOngoingSpecialWork(person),
                          person.divineSleeping != true, !returningMarketSeller(person), !returningVisitorOrder(person), person.id != priorityBuilderID, !person.isDead, person.pregnancyDueDay == nil, person.kind == .adult, person.homeID == world.houses[h].id,
                      farmGatherers[person.id] == nil,
                          (!neededSellerHomes.contains(world.houses[h].id) || neededSellers.contains(person.id)),
                          !(foodShortage && canWorkAsFoodBeginner(person) && !neededSellers.contains(person.id)),
                          !(skill(person, .stoneWorking) >= Balance.brickCraftMinimumSkill &&
                            (upgradeShortfall(world.houses[h])?.bricks ?? 0) > 0 &&
                            world.houses[h].stone >= Balance.craftingInputPerWorker &&
                            world.buildings.contains(where: { $0.type == .stoneMasonry }) &&
                            !neededSellers.contains(person.id)),
                          !schoolTeacherIDs.contains(person.id), !pupils.contains(person.id) else { return false }
                    return canCommuteToMarket(home: world.houses[h].position,
                        homeID: world.houses[h].id, market: market.position)
                }.sorted {
                    let aReserved = householdWork[$0.id] == .market
                    let bReserved = householdWork[$1.id] == .market
                    if aReserved != bReserved { return aReserved }
                    let a = max(skill($0, .hunting), skill($0, .farming))
                    let b = max(skill($1, .hunting), skill($1, .farming))
                    if a != b { return a < b }
                    let ta = skill($0, .trading), tb = skill($1, .trading)
                    return ta == tb ? $0.id < $1.id : ta > tb
                }
                if let seller = eligible.first {
                    let house = world.houses[h]
                    let foodNeed = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
                        $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
                    }
                    let foodForSale = world.houses.indices.contains { other in
                        other != h && marketOfferResource(other)?.0 == .food
                    }
                    // D-387: produce food before selling materials when hungry.
                    // TODO(design): Does potential household food surplus suffice
                    // to assume a food seller will actually reach the market?
                    let plantsAvailable = world.gatherables.filter { $0.kind == .plant }.count >= Balance.objectsPerWorkday
                    let animalsAvailable = world.gatherables.filter { $0.kind == .wildAnimal }.count >= Balance.objectsPerWorkday
                    let canProduceFood = plantsAvailable ||
                        (animalsAvailable && skill(seller, .hunting) >= Balance.minimumWorkSkill &&
                         world.buildings.contains { $0.type == .huntingOffice })
                    if !neededSellers.contains(seller.id), householdWork[seller.id] != .market,
                       house.food < foodNeed || foodShortage, !foodForSale, canProduceFood { continue }
                    // D-415: gather wood for this household's upgrade first.
                    let otherSeller = world.people.contains { other in
                        guard !hasOngoingSpecialWork(other), !returningMarketSeller(other), !returningVisitorOrder(other), !other.isDead, other.kind == .adult, other.homeID != house.id,
                              !(foodShortage && canWorkAsFoodBeginner(other)),
                              !schoolTeacherIDs.contains(other.id), !pupils.contains(other.id),
                              let h = world.houses.firstIndex(where: { $0.id == other.homeID }),
                              marketOfferResource(h) != nil,
                              let market = closestMarket(to: world.houses[h].position) else { return false }
                        return canCommuteToMarket(home: world.houses[h].position,
                            homeID: world.houses[h].id, market: market.position)
                    }
                    if !neededSellers.contains(seller.id), householdWork[seller.id] != .market,
                       house.food >= foodNeed, otherSeller,
                       !(world.houses.contains { !householdHasLearningFood($0) } && marketOfferResource(h)?.0 == .food),
                       skill(seller, .woodGathering) >= Balance.minimumWorkSkill,
                       (upgradeShortfall(house)?.wood ?? 0) > 0,
                       world.gatherables.filter({ $0.kind == .tree }).count >= Balance.objectsPerWorkday { continue }
                    let homes = (sellerHomesByMarket[market.id] ?? []) + [house.position]
                    guard marketCommonReturnDeparture(from: market.position, homes: homes,
                        earliest: Balance.workStartMinute) != nil else { continue }
                    sellerHomesByMarket[market.id] = homes
                    sellerIDs.insert(seller.id)
                }
            }
        }
        for i in world.people.indices {
            if isFairResidentBusy(world.people[i].id) ||
                world.people[i].residentBusTrip != nil || pendingMarketReturn(world.people[i]) ||
                returningMarketSeller(world.people[i]) || returningVisitorOrder(world.people[i]) ||
                world.people[i].job?.divineCraft != nil || world.people[i].job?.divineGathering != nil ||
                world.people[i].job?.divineFarm != nil || world.people[i].job?.divineMarket != nil ||
                (world.people[i].job?.divineSchool != nil && world.people[i].job?.finished != true) ||
                (world.people[i].job?.divineConstruction != nil && world.people[i].job?.finished != true) ||
                world.people[i].divineSleeping == true {
                if let settlement = world.people[i].residentFarmSettlement {
                    world.people[i].workedToday =
                        settlement.skillWorkDay == world.day && !settlement.skillWork.isEmpty
                } else {
                    world.people[i].workedToday = false
                }
                world.people[i].shoppedToday = false
                continue
            }
            world.people[i].job = nil
            world.people[i].journey = nil
            world.people[i].position = nil
            world.people[i].collectedToday = 0
            world.people[i].collectedKind = nil
            world.people[i].workedToday = false
            world.people[i].shoppedToday = false
        }
        var rescueDecisions: [ID: Bool] = [:]
        for i in jobAssignmentOrder().filter({
            !pendingMarketReturn(world.people[$0]) && !isFairResidentBusy(world.people[$0].id)
        }) {
            guard !world.people[i].isDead,
                  let houseIndex = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { continue }
            let person = world.people[i], house = world.houses[houseIndex]
            var earlyJob: World.Job?
            if person.id == priorityBuilderID, let priorityProjectID,
               let project = world.constructionProject(id: priorityProjectID) {
                if let returnMinute = residentLatestDeparture(
                    from: project.building.position, to: house.position,
                    earliest: Balance.workStartMinute, by: Balance.dinnerMinute
                ) {
                    var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                    job.returnMinute = returnMinute
                    earlyJob = job
                }
            }
            if person.kind == .child {
                if let group = classes.first(where: { $0.pupils.contains(person.id) }),
                   let school = schools.first(where: { $0.id == group.school }) {
                    var student = World.Job(kind: .student, buildingID: school.id, skill: 0)
                    student.studySkill = childStudySkill(personIndex: i, houseIndex: houseIndex,
                                                          schoolID: school.id, forecast: forecast)
                    student.returnMinute = Balance.schoolEndMinute
                    world.people[i].job = student
                }
                continue
            }
            if earlyJob == nil, let group = classes.first(where: { $0.pupils.contains(person.id) }),
               let school = schools.first(where: { $0.id == group.school }) {
                var student = World.Job(kind: .student, buildingID: school.id, skill: 0)
                student.studySkill = studyChoices[person.id]
                student.returnMinute = Balance.schoolEndMinute
                earlyJob = student
            }
            if earlyJob == nil, let group = classes.first(where: { $0.teacher == person.id }),
               let school = schools.first(where: { $0.id == group.school }) {
                var teaching = World.Job(kind: .teacher, buildingID: school.id, skill: skill(person, .teaching))
                teaching.pupils = group.pupils
                teaching.returnMinute = Balance.schoolEndMinute
                earlyJob = teaching
            }
            var preferenceRNG = world.rng
            let economicRescue: Bool
            if let prior = rescueDecisions[house.id] {
                economicRescue = prior
            } else {
                economicRescue = economicRescueDecision(for: house, forecast: forecast)
            }
            if earlyJob == nil, rescueDecisions[house.id] == nil {
                rescueDecisions[house.id] = economicRescue
            }
            let conditions = autonomousHouseholdConditions(person: person, house: house, economicRescue: economicRescue)
            let hungry = conditions.hungry
            let avoidBuilding = conditions.avoidBuilding
            let needsUpgradeWood = conditions.needsUpgradeWood
            let needsBricks = conditions.needsBricks
            let canCraftBricks = conditions.canCraftBricks
            // D-387/D-414: reserve food-producing adults for a hungry village
            // when another reachable adult can build the first market.
            let anotherMarketBuilder = world.people.contains { other in
                guard other.id != person.id, !hasOngoingSpecialWork(other), !other.isDead, other.kind == .adult,
                      !isFoodWageProfessionProhibited(prohibitions, personID: other.id, kind: .builder),
                      !schoolTeacherIDs.contains(other.id), !pupils.contains(other.id),
                      skill(other, .buildingEfficiency) >= Balance.minimumWorkSkill,
                      let otherHome = world.houses.first(where: { $0.id == other.homeID }),
                      householdHasLearningFood(otherHome), let site = world.firstMarketProject?.building.position else { return false }
                guard let outMinutes = residentTravelMinutes(from: otherHome.position, to: site,
                        departingAt: departureMinute),
                      residentLatestDeparture(from: site, to: otherHome.position,
                          earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil
                else { return false }
                return outMinutes <= Double(Balance.workStartMinute - departureMinute)
            }
            let protectFoodProducer = reserveFoodWorkers.contains(person.id) ||
                (!neededSellers.contains(person.id) && ((foodShortage && canWorkAsFoodBeginner(person)) ||
                (world.houses.contains { !householdHasLearningFood($0) } &&
                 (skill(person, .hunting) >= Balance.minimumWorkSkill ||
                  skill(person, .farming) >= Balance.minimumWorkSkill) && anotherMarketBuilder)))
            let foodWorkerForShortage = foodShortage &&
                ((skill(person, .hunting) >= Balance.minimumWorkSkill &&
                  world.gatherables.filter { $0.kind == .wildAnimal }.count >= Balance.objectsPerWorkday) ||
                 (skill(person, .farming) >= Balance.minimumWorkSkill &&
                  world.gatherables.filter { $0.kind == .plant }.count >= Balance.objectsPerWorkday) ||
                 canWorkAsFoodBeginner(person))
            let prioritizeFoodSale = sellerIDs.contains(person.id) &&
                (neededSellers.contains(person.id) || householdWork[person.id] == .market)
            let prioritizeFoodProduction = hungry || foodWorkerForShortage || prioritizeFoodSale ||
                reserveFoodWorkers.contains(person.id)
            let protectFoodSeller = prioritizeFoodSale
            let firstMarketProject = world.firstMarketProject
            let firstMarketCommute: (out: Double, returnMinute: Int)? = {
                guard let project = firstMarketProject else { return nil }
                if let outward = residentTravelMinutes(from: house.position, to: project.building.position,
                        departingAt: departureMinute),
                   let returnMinute = residentLatestDeparture(from: project.building.position, to: house.position,
                       earliest: Balance.workStartMinute, by: Balance.dinnerMinute) { return (outward, returnMinute) }
                return nil
            }()
            if earlyJob == nil, farmGatherers[person.id] != .farm,
               !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
               !avoidBuilding, !canCraftBricks, !protectFoodProducer, !protectFoodSeller,
               let project = firstMarketProject,
               !world.people.contains(where: { $0.job?.kind == .builder && $0.job?.buildingID == project.building.id }),
               skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill,
               let commute = firstMarketCommute,
               commute.out <= Double(Balance.workStartMinute - departureMinute) {
                if project.needsRestartPayment {
                    world.queenSpent += Balance.firstMarketCost
                    world.queenSpentToday += Balance.firstMarketCost
                    world.firstMarketProject?.needsRestartPayment = false
                    world.firstMarketProject?.idleDays = 0
                    emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building))
                }
                var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                job.returnMinute = commute.returnMinute
                earlyJob = job
                preferenceRNG = world.rng
            }
            if earlyJob == nil, farmGatherers[person.id] != .farm,
               !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
               !avoidBuilding, !canCraftBricks, !protectFoodProducer, !protectFoodSeller,
               (!needsUpgradeWood || !world.allConstructionProjects.isEmpty),
               let project = prepareConstruction(for: person) {
                let commute: (out: Double, returnMinute: Int)? = {
                    if let outward = residentTravelMinutes(from: house.position, to: project.building.position,
                            departingAt: departureMinute),
                       let returnMinute = residentLatestDeparture(from: project.building.position, to: house.position,
                           earliest: Balance.workStartMinute, by: Balance.dinnerMinute) { return (outward, returnMinute) }
                    return nil
                }()
                if let commute, commute.out <= Double(Balance.workStartMinute - departureMinute) {
                    var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                    job.returnMinute = commute.returnMinute
                    earlyJob = job
                    preferenceRNG = world.rng
                }
            }
            let (unreservedCandidates, preliminaryDecision) = autonomousWorkCandidates(
                person: person, houseIndex: houseIndex, isSeller: sellerIDs.contains(person.id),
                hungry: hungry || prioritizeFoodSale || reserveFoodWorkers.contains(person.id),
                foodShortage: foodShortage,
                decisionStrictness: { earlyJob == nil ? .friendly : decisionStrictness() },
                earlyDepartureMinute: morningDepartureMinute(for: house.id)
            )
            let rawCandidates = unreservedCandidates.filter { candidate in
                guard let objectKind = candidate.kind.objectKind else { return true }
                let available = world.gatherables.filter { $0.kind == objectKind }.count
                let alreadyNeeded = world.people.reduce(0) { total, other in
                    guard !other.isDead, let job = other.job, !job.finished,
                          job.kind.objectKind == objectKind else { return total }
                    return total + max(0, Balance.objectsPerWorkday - other.collectedToday)
                }
                return available - min(available, alreadyNeeded) >= Balance.objectsPerWorkday
            }
            let priorityMaterials = maximumHousingPriority() ? newHouseMaterialShortfall() : nil
            var priorities = AutonomousWorkSelection.Priorities(
                materials: priorityMaterials, protectFoodProducer: protectFoodProducer,
                hungry: prioritizeFoodProduction || foodShortage,
                needsUpgradeWood: needsUpgradeWood, canCraftBricks: canCraftBricks,
                prioritizeFoodSale: prioritizeFoodSale
            )
            let (candidates, workDecision) = earlyJob == nil
                ? applyOrdinaryWorkPlan(personIndex: i, houseIndex: houseIndex,
                                        candidates: rawCandidates, priorities: &priorities,
                                        reservedKind: farmGatherers[person.id])
                : (rawCandidates, preliminaryDecision)
            let available = candidates.filter { !$0.blocked }
            // A free place in the same field is a closer-workplace fallback, not
            // unmet demand for an additional place.
            let preferredPool = AutonomousWorkSelection.preferredPool(candidates, available: available)
            let farmPool = preferredPool.filter { $0.kind == farmGatherers[person.id] && !$0.blocked }
            let householdPool = preferredPool.filter { $0.kind == householdWork[person.id] && !$0.blocked }
            let workPool = !hungry && !foodShortage && !farmPool.isEmpty ? farmPool :
                (!prioritizeFoodProduction && !householdPool.isEmpty ? householdPool : preferredPool)
            let preferred = AutonomousWorkSelection.choose(
                workPool,
                priorities: priorities, rng: &world.rng)
            if !forecast, let preferred, preferred.blocked,
               let group = WorkplaceGroup.allCases.first(where: { $0.workKinds.contains(preferred.kind) }) {
                world.blockedWorkplaceChoices?.append(.init(personID: person.id, group: group))
            }
            if let earlyJob {
                world.rng = preferenceRNG
                world.people[i].job = earlyJob
                world.people[i].ordinaryWorkPlan = nil
                continue
            }
            guard let preferred else { continue }
            let chosen: AutonomousWorkSelection.Candidate
            if preferred.blocked {
                guard let fallback = AutonomousWorkSelection.choose(available, priorities: priorities, rng: &world.rng) else { continue }
                chosen = fallback
            } else {
                chosen = preferred
            }
            let ordinaryBest = available.map(\.ordinaryScore).max()!
            let ordinarySkill = available.filter { $0.ordinaryScore == ordinaryBest }.map(\.level).max()!
            guard let job = commitAutonomousCandidate(chosen, houseIndex: houseIndex,
                                                       needsBricks: needsBricks) else { continue }
            world.people[i].job = job
            if let workDecision, workDecision != .friendly &&
                (chosen.ordinaryScore != ordinaryBest || chosen.level != ordinarySkill) {
                emit(.queenIntervention, severity: .high, person: person,
                     details: [EventFact(key: "activity", text: chosen.kind.rawValue, number: nil, entityID: chosen.building?.id)])
            }
        }
        for group in classes {
            if let teacher = world.people.firstIndex(where: { $0.id == group.teacher }),
               world.people[teacher].job?.kind == .teacher,
               world.people[teacher].job?.divineSchool != nil {
                world.people[teacher].job?.pupils = group.pupils
            }
        }
        assignRestaurantJobs()
        for i in world.people.indices where world.people[i].educationPlan != nil {
            if world.people[i].job?.kind != .student || world.people[i].job?.divineSchool != nil {
                world.people[i].educationPlan = nil
            }
        }
        for i in world.people.indices where world.people[i].ordinaryWorkPlan != nil {
            guard let job = world.people[i].job,
                  [.wood, .iron, .stone, .hunting, .plant, .farm, .craftWood, .craftIron,
                   .craftStone, .market].contains(job.kind),
                  job.divineGathering == nil, job.divineCraft == nil,
                  job.divineFarm == nil, job.divineMarket == nil,
                  job.visitorGatheringOrder != true, job.visitorCraftOrder != true else {
                world.people[i].ordinaryWorkPlan = nil
                continue
            }
        }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead else { continue }
            selectIronCraftTool(i)
        }
        for person in world.people.sorted(by: { $0.id < $1.id }) {
            guard !person.isDead, let job = person.job else { continue }
            let description = "\(job.kind.rawValue):\(job.buildingID ?? 0):\(job.studySkill?.rawValue ?? "")"
            if previous[person.id] != description {
                var facts = [EventFact(key: "activity", text: job.kind.rawValue, number: nil, entityID: nil)]
                if let id = job.buildingID, let building = world.buildings.first(where: { $0.id == id }) {
                    facts.append(EventFact(key: "building", text: building.name, number: nil, entityID: id))
                }
                emit(.jobOrStudyAssignment, severity: .low, person: person, skill: job.studySkill, details: facts)
            }
        }
    }

    private func priorityHousingBuilder(
        independenceConstruction: Bool, neededSellers: Set<ID>,
        prohibitions: [FoodWageProfessionProhibition]
    ) -> (personID: ID, projectID: ID)? {
        guard (housingDemand() || independenceConstruction || world.houses.contains(where: birthBlockedByHousing) ||
               world.houses.contains(where: childWishNeedsUpgrade)), !villageFoodShortage() else { return nil }
        let order = jobAssignmentOrder().filter {
            let person = world.people[$0]
            return !(person.job?.kind == .market && person.job?.finished == true &&
                     person.visitorReturningHome == true)
        }
        for i in order {
            let person = world.people[i]
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  !neededSellers.contains(person.id), person.divineSleeping != true, !hasOngoingSpecialWork(person),
                  !returningMarketSeller(person), !returningVisitorOrder(person),
                  !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
                  let home = world.houses.first(where: { $0.id == person.homeID }),
                  (independenceConstruction ||
                   housingPriority(for: home) >= Balance.housingMaximumPriorityFraction ||
                   birthBlockedByHousing(home) || childWishNeedsUpgrade(home)),
                  skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill else { continue }
            let costs = projectMaterials(level: Balance.starterLevel, skill: skill(person, .buildingEfficiency))
            let canStartNew = (independenceConstruction ||
                (newHouseCanFreeSlot() && world.houses.allSatisfy { house in
                    world.occupiedHouseSlots(house.id) >= Balance.houseCapacity(level: house.level)
                })) && world.queenWood >= costs.0 && world.queenIron >= costs.1 && world.queenStone >= costs.2
            let target = home.level + 1
            let upgrade = houseUpgradeMaterials(level: target, skill: skill(person, .buildingEfficiency))
            let canStartUpgrade = home.level < Balance.maximumHouseLevel && householdWantsUpgrade(home) &&
                home.budget >= target * Balance.constructionCoinsPerLevel && home.wood >= upgrade.0 &&
                home.iron >= upgrade.1 && home.bricks >= upgrade.2
            guard world.allConstructionProjects.contains(where: { $0.building.type == .house }) ||
                canStartNew || canStartUpgrade else { continue }
            if let project = prepareConstruction(for: person, housingOnly: true), project.building.type == .house {
                return (person.id, project.building.id)
            }
        }
        return nil
    }

    func assignAfterSchoolRestaurantJobs() {
        // D-724: after school/worked or learned in school during day can work in restaurant after school.
        guard !WorldCalendar.isFeastDay(day: world.day) else { return }
        let restaurants = world.buildings.filter { $0.type == .restaurant }.sorted { $0.id < $1.id }
        guard !restaurants.isEmpty else { return }
        let restaurantWorkerFood = world.people.filter { !$0.isDead && $0.kind == .adult && skill($0, .cooking) >= Balance.restaurantMinimumCookingLevel }
            .compactMap { person in world.houses.first(where: { $0.id == person.homeID })?.id }
            .reduce(into: Set<ID>()) { $0.insert($1) }
            .compactMap { houseID in world.houses.first(where: { $0.id == houseID })?.food }
            .reduce(0, +)
        guard restaurantWorkerFood >= 200 else { return }
        for restaurant in restaurants {
            let capacity = Balance.workerCapacity(level: restaurant.level)
            let already = world.people.filter { !$0.isDead && $0.job?.kind == .restaurant && $0.job?.buildingID == restaurant.id }.count
            var slots = max(0, capacity - already)
            guard slots > 0 else { continue }
            let candidates = afterSchoolRestaurantCandidates(for: restaurant, allowFutureSchoolJobs: false)
            for i in candidates {
                guard slots > 0 else { break }
                let person = world.people[i]
                if person.job?.kind == .teacher && person.workedToday {
                    recordEarnedFoodWageClaim(personID: person.id, deferredUntilNextDay: false)
                    if world.failure != nil { return }
                }
                var job = World.Job(kind: .restaurant, buildingID: restaurant.id, skill: skill(person, .cooking))
                // D-724: the shift ends at closing, not early enough to be home by closing.
                job.returnMinute = Balance.restaurantCloseMinute
                world.people[i].job = job
                if world.people[i].position != restaurant.position {
                    if world.people[i].position == nil {
                        // Start from home/school context if known; fallback to house.
                        world.people[i].position = world.houses.first(where: { $0.id == world.people[i].homeID })?.position
                    }
                    let isFoodCarrier = world.allRestaurantBreakfastPlans.contains { plan in
                        plan.day == world.day && plan.restaurantID == restaurant.id &&
                        plan.contributions.contains {
                            $0.carrierID == world.people[i].id
                        }
                    }
                    if isFoodCarrier,
                       let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                       world.people[i].position != home.position {
                        guard let start = world.people[i].position else { continue }
                        if route(start, home.position) != nil ||
                            residentBusPlan(from: start, to: home.position) != nil {
                            send(i, to: home.position, purpose: .home)
                        } else {
                            if case .failure(let error) = recoverRestaurantFoodForCarrier(world.people[i].id) {
                                world.simulationError = "Cannot recover restaurant food after a failed pickup route: \(error)."
                                return
                            }
                            world.people[i].job?.finished = true
                        }
                    } else if world.people[i].position != nil {
                        startRestaurantWorkerJourney(i, building: restaurant)
                    }
                }

                slots -= 1
            }
        }
        recordBlockedRestaurantChoices(restaurants)
    }

    private func recordBlockedRestaurantChoices(_ restaurants: [World.Building]) {
        guard world.blockedWorkplaceChoicesDay == world.day else { return }
        let placed = Set(world.people.filter {
            !$0.isDead && $0.job?.kind == .restaurant && $0.job?.finished == false
        }.map(\.id))
        world.blockedWorkplaceChoices?.removeAll {
            $0.group == .restaurant && placed.contains($0.personID)
        }
        let available = restaurants.filter { restaurant in
            world.people.filter {
                !$0.isDead && $0.job?.kind == .restaurant &&
                    $0.job?.buildingID == restaurant.id && $0.job?.finished == false
            }.count < Balance.workerCapacity(level: restaurant.level)
        }
        let canUseFreePlace = Set(available.flatMap {
            afterSchoolRestaurantCandidates(for: $0, allowFutureSchoolJobs: false).map { world.people[$0].id }
        })
        let candidates = Set(restaurants.flatMap {
            afterSchoolRestaurantCandidates(for: $0, allowFutureSchoolJobs: false).map { world.people[$0].id }
        })
        let alreadyRecorded = Set((world.blockedWorkplaceChoices ?? []).filter {
            $0.group == .restaurant
        }.map(\.personID))
        for id in candidates.subtracting(canUseFreePlace).subtracting(alreadyRecorded).sorted() {
            world.blockedWorkplaceChoices?.append(.init(personID: id, group: .restaurant))
        }
    }

    func afterSchoolRestaurantCandidates(for restaurant: World.Building,
                                         allowFutureSchoolJobs: Bool) -> [Int] {
        guard !WorldCalendar.isFeastDay(day: world.day) else { return [] }
        let school = world.buildings.first(where: { $0.type == .school })
        return world.people.indices.filter { i in
            let person = world.people[i]
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  person.residentBusTrip == nil, person.journey == nil,
                  person.divineSleeping != true,
                  person.job?.divineCraft == nil, person.job?.divineGathering == nil,
                  person.job?.divineFarm == nil, person.job?.divineMarket == nil,
                  (person.job?.divineSchool == nil || person.job?.finished == true),
                  (person.job?.divineConstruction == nil || person.job?.finished == true),
                  skill(person, .cooking) >= Balance.restaurantMinimumCookingLevel,
                  let house = world.houses.first(where: { $0.id == person.homeID }) else { return false }
            let schoolJob = person.job?.kind == .student || person.job?.kind == .teacher
            guard person.job == nil || (schoolJob &&
                    (allowFutureSchoolJobs || world.minute >= Balance.schoolEndMinute)) else { return false }
            let start = allowFutureSchoolJobs && schoolJob
                ? (school?.position ?? person.position ?? house.position)
                : (person.position ?? house.position)
            let departureMinute = allowFutureSchoolJobs && schoolJob
                ? Balance.schoolEndMinute : world.minute
            guard let outMinutes = residentTravelMinutes(from: start, to: restaurant.position,
                                                         departingAt: departureMinute),
                  outMinutes.isFinite, outMinutes >= 0,
                  outMinutes < Double(Int.max - departureMinute),
                  residentTravelMinutes(from: restaurant.position, to: house.position,
                      departingAt: Balance.restaurantCloseMinute) != nil else { return false }
            return departureMinute + Int(ceil(outMinutes)) < Balance.restaurantCloseMinute
        }.sorted { i, j in
            let a = skill(world.people[i], .cooking)
            let b = skill(world.people[j], .cooking)
            return a == b ? world.people[i].id < world.people[j].id : a > b
        }
    }

    private func assignRestaurantJobs() {
        // D-726: restaurants closed on feast day (last day of season).
        guard !WorldCalendar.isFeastDay(day: world.day) else { return }
        let restaurants = world.buildings.filter { $0.type == .restaurant }.sorted { $0.id < $1.id }
        guard !restaurants.isEmpty else { return }
        // D-725: not open if workers brought too little food stock.
        let restaurantWorkerFood = world.people.filter { !$0.isDead && $0.kind == .adult && skill($0, .cooking) >= Balance.restaurantMinimumCookingLevel }
            .compactMap { person in world.houses.first(where: { $0.id == person.homeID })?.id }
            .reduce(into: Set<ID>()) { $0.insert($1) }
            .compactMap { houseID in world.houses.first(where: { $0.id == houseID })?.food }
            .reduce(0, +)
        guard restaurantWorkerFood >= 200 else { return }
        for restaurant in restaurants {
            let capacity = Balance.workerCapacity(level: restaurant.level)
            let already = world.people.filter { !$0.isDead && $0.job?.kind == .restaurant && $0.job?.buildingID == restaurant.id }.count
            var slots = max(0, capacity - already)
            guard slots > 0 else { continue }
            let candidates = world.people.indices.filter { i in
                let person = world.people[i]
                guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil else { return false }
                guard person.job == nil else { return false }
                guard person.divineSleeping != true, !hasOngoingSpecialWork(person) else { return false }
                guard skill(person, .cooking) >= Balance.restaurantMinimumCookingLevel else { return false }
                guard let house = world.houses.first(where: { $0.id == person.homeID }) else { return false }
                guard let outMinutes = residentTravelMinutes(from: house.position, to: restaurant.position,
                        departingAt: Balance.restaurantOpenMinute),
                      outMinutes.isFinite, outMinutes >= 0,
                      outMinutes < Double(Int.max - Balance.restaurantOpenMinute),
                      residentTravelMinutes(from: restaurant.position, to: house.position,
                          departingAt: Balance.restaurantCloseMinute) != nil else { return false }
                // Restaurant open 16:00-22:00 (D-724). Simple day assignment for now.
                let arrival = Balance.restaurantOpenMinute + Int(ceil(outMinutes))
                return arrival < Balance.restaurantCloseMinute
            }.sorted { i, j in
                let a = skill(world.people[i], .cooking)
                let b = skill(world.people[j], .cooking)
                return a == b ? world.people[i].id < world.people[j].id : a > b
            }
            for i in candidates {
                guard slots > 0 else { break }
                let person = world.people[i]
                var job = World.Job(kind: .restaurant, buildingID: restaurant.id, skill: skill(person, .cooking))
                // D-724: the shift ends at closing; the journey follows it.
                job.returnMinute = Balance.restaurantCloseMinute
                world.people[i].job = job
                slots -= 1
            }
        }
        recordBlockedRestaurantChoices(restaurants)
    }

}

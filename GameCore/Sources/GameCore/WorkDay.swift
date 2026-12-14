import Foundation

extension GameEngine {
    var blockedCells: Set<GridPoint> {
        StarterLayout.waterCells.union([world.main.position] + world.houses.map(\.position) + world.buildings.map(\.position))
    }

    func route(_ start: GridPoint, _ end: GridPoint) -> GridRoute.Route? {
        GridRoute.find(from: start, to: end, blocked: blockedCells, roads: Set(world.roads))
    }

    func skill(_ person: World.Person, _ skill: Skill) -> Int {
        person.skills.first { $0.skill == skill }?.level ?? 0
    }

    private func workplaceType(_ kind: World.WorkKind) -> [BuildingType] {
        switch kind {
        case .wood: return [.woodGathererOffice]
        case .iron: return [.ironGathererOffice]
        case .stone: return [.stoneGathererOffice]
        case .hunting: return [.huntingOffice]
        case .farm: return [.farmPlants, .farmAnimals]
        case .craftWood: return [.woodWorker]
        case .craftIron: return [.forge]
        case .craftStone: return [.stoneMasonry]
        case .teacher, .student: return [.school]
        case .market: return [.market]
        case .plant, .builder, .errand: return []
        }
    }

    // D-414: food for one full day for all current residents.
    func householdHasLearningFood(_ house: World.House) -> Bool {
        let need = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        return house.food >= need
    }

    // D-431: some household cannot feed itself today and no household offers
    // food on the market, so adults who can produce food should do so.
    func villageFoodShortage() -> Bool {
        world.houses.contains { !householdHasLearningFood($0) } &&
            !world.houses.indices.contains { marketOfferResource($0)?.0 == .food }
    }

    private func returningMarketSeller(_ person: World.Person) -> Bool {
        person.job?.kind == .market && person.job?.finished == true &&
            person.journey?.purpose == .home
    }

    private func returningVisitorOrder(_ person: World.Person) -> Bool {
        person.visitorReturningHome == true && person.journey?.purpose == .home
    }

    func jobAssignmentOrder() -> [Int] {
        // D-417: with risk, prefer an eligible lower-skill builder within the
        // calibrated margin of the best available builder. At zero, retain ID order.
        // D-427 Q10: the margin is one skill level per effective risk step.
        let bestBuildSkill = world.people.filter { !$0.isDead && $0.kind == .adult && !returningMarketSeller($0) }
            .map { skill($0, .buildingEfficiency) }.max() ?? 0
        func riskyBuilderRank(_ person: World.Person) -> Int {
            guard let home = world.houses.first(where: { $0.id == person.homeID }) else { return 1 }
            let risk = world.riskEffect(for: home)
            let level = skill(person, .buildingEfficiency)
            guard risk > 0, !person.isDead, person.kind == .adult,
                  level >= Balance.minimumWorkSkill,
                  Double(bestBuildSkill - level) <= risk * Balance.riskBuildSkillMarginPerLevel else { return 1 }
            return 0
        }
        return world.people.indices.filter {
            !returningMarketSeller(world.people[$0]) && !returningVisitorOrder(world.people[$0]) &&
                world.people[$0].job?.divineCraft == nil &&
                world.people[$0].job?.divineGathering == nil &&
                world.people[$0].divineSleeping != true
        }.sorted { lhs, rhs in
            let a = world.people[lhs], b = world.people[rhs]
            let ar = riskyBuilderRank(a), br = riskyBuilderRank(b)
            if ar != br { return ar < br }
            if ar == 0 {
                let aSkill = skill(a, .buildingEfficiency), bSkill = skill(b, .buildingEfficiency)
                if aSkill != bSkill { return aSkill < bSkill }
            }
            return a.id < b.id
        }
    }

    func economicRescueDecision(for house: World.House, forecast: Bool = false) -> Bool {
        guard world.strictness == .extremelyStrict, !householdHasLearningFood(house),
              max(world.generalRiskLevel ?? 0, house.riskLevel ?? 0) >= Balance.queenEconomicHighRiskStep else { return false }
        if queenMayRescue(house) { return true }
        guard !forecast else { return false }
        return queenMayRescue(house, strictness: queenDecisionStrictness())
    }

    private func queenRestartNeeds(_ kind: World.WorkKind, skill level: Int) -> Bool {
        guard let project = world.constructionProject, project.payerHouseID == nil,
              project.needsRestartPayment else { return false }
        switch kind {
        case .wood: return world.queenWood < project.wood
        case .iron: return world.queenIron < project.iron
        case .stone: return project.isNew && world.queenStone < project.masonry
        case .craftStone:
            return !project.isNew && level >= Balance.brickCraftMinimumSkill && world.queenBricks < project.masonry
        default: return false
        }
    }

    /// Select the same product for a craft job as the autonomous work planner.
    /// Iron-tool demand is resolved separately after all jobs have been assigned.
    func selectCraftProduct(_ job: inout World.Job, needsBricks: Bool) {
        let kind = job.kind, level = job.skill
        if kind == .craftWood && level >= Balance.fenceCraftMinimumSkill && farmItemDemand(.fence) {
            job.productFarmItem = .fence
        }
        if kind == .craftStone && !needsBricks &&
            level >= Balance.grindingStoneCraftMinimumSkill && farmItemDemand(.grindingStone) {
            job.productFarmItem = .grindingStone
        }
        guard job.productFarmItem == nil else { return }
        let scarce = scarceProduct(for: kind, skill: level)
        switch kind {
        case .craftWood:
            if scarce == .fence { job.productFarmItem = .fence }
            else { job.product = scarce ?? .woodDecoration }
        case .craftStone:
            if needsBricks || queenRestartNeeds(.craftStone, skill: level) { job.product = .bricks }
            else if scarce == .grindingStone { job.productFarmItem = .grindingStone }
            else { job.product = scarce ?? (level >= Balance.brickCraftMinimumSkill ? .bricks : .stoneDecoration) }
        case .craftIron:
            job.product = scarce ?? (level >= Balance.nailsMinimumSkill ? .nails : .ironDecoration)
        default: break
        }
    }

    func selectIronCraftTool(_ index: Int) {
        guard let job = world.people[index].job, job.kind == .craftIron else { return }
        let tool = preferredToolDemand(for: world.people[index], craftSkill: job.skill)
        if let tool {
            world.people[index].job?.productTool = tool
            world.people[index].job?.product = nil
        } else if let product = job.product {
            let tool: World.ToolKind?
            switch product {
            case .shovel: tool = .shovel
            case .pencil: tool = .pencil
            case .pickaxe: tool = .pickaxe
            case .gun: tool = .gun
            default: tool = nil
            }
            if let tool {
                world.people[index].job?.productTool = tool
                world.people[index].job?.product = nil
            }
        }
    }

    func assignJobs(forecast: Bool = false, preChoiceChecked: Bool = false) {
        if !forecast && !preChoiceChecked && world.strictness == .extremelyStrict {
            resolveKnownFoodWageShortages()
            assignJobs(preChoiceChecked: true)
            return
        }
        if !forecast {
            world.blockedWorkplaceChoicesDay = world.day
            world.blockedWorkplaceChoices = []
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
            day.offers.contains { offer in world.people.contains { $0.id == offer.sellerID && returningMarketSeller($0) } }
        }) { world.marketDay = nil }
        let school = world.buildings.first { $0.type == .school }
        // D-421: a maximum-risk housing project takes a builder before
        // ordinary jobs, including selling and teaching. Avoid starting any
        // other project during this selection pass.
        var priorityBuilderID: ID?
        var pausedProject: World.ConstructionProject?
        if housingDemand(), newHouseCanFreeSlot(), maximumHousingPriority(), world.deferredConstructionProject == nil,
           let existing = world.constructionProject, existing.building.type != .house, existing.building.type != .stoneMasonry {
            pausedProject = existing
            world.deferredConstructionProject = existing
            world.constructionProject = nil
        }
        if housingDemand(), world.constructionProject == nil || world.constructionProject?.building.type == .house {
            for i in jobAssignmentOrder() {
                let person = world.people[i]
                guard !person.isDead, person.kind == .adult,
                      !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
                      let home = world.houses.first(where: { $0.id == person.homeID }),
                      housingPriority(for: home) >= Balance.housingMaximumPriorityFraction,
                      skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill else { continue }
                let costs = projectMaterials(level: Balance.starterLevel, skill: skill(person, .buildingEfficiency))
                let canStartNew = newHouseCanFreeSlot() && world.houses.allSatisfy { house in
                    world.people.filter { !$0.isDead && $0.homeID == house.id }.count >= Balance.houseCapacity(level: house.level)
                } && world.queenWood >= costs.0 && world.queenIron >= costs.1 && world.queenStone >= costs.2
                let target = home.level + 1
                let upgrade = houseUpgradeMaterials(level: target, skill: skill(person, .buildingEfficiency))
                let canStartUpgrade = home.level < Balance.maximumHouseLevel && householdWantsUpgrade(home) &&
                    home.budget >= target * Balance.constructionCoinsPerLevel && home.wood >= upgrade.0 &&
                    home.iron >= upgrade.1 && home.bricks >= upgrade.2
                guard world.constructionProject?.building.type == .house || canStartNew || canStartUpgrade else { continue }
                if let project = prepareConstruction(for: person, housingOnly: true), project.building.type == .house {
                    priorityBuilderID = person.id
                    break
                }
            }
        }
        if let pausedProject {
            if priorityBuilderID == nil {
                world.constructionProject = pausedProject
                world.deferredConstructionProject = nil
            }
        }
        let children = world.people.filter { person in
            guard !person.isDead, person.job?.divineCraft == nil,
                  person.job?.divineGathering == nil, person.divineSleeping != true, person.kind == .child, let school,
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  householdHasLearningFood(house),
                  let trip = route(house.position, school.position) else { return false }
            return trip.minutes <= Double(Balance.workStartMinute - departureMinute)
        }.map(\.id).sorted()
        // D-412/D-413: choose among eligible brickmaking students using the
        // saved random generator and a stable candidate order.
        let foodShortage = villageFoodShortage()
        let brickCandidates = world.people.filter { person in
            guard person.job?.divineCraft == nil, person.job?.divineGathering == nil,
                  person.divineSleeping != true, !returningMarketSeller(person), person.id != priorityBuilderID,
                  !(foodShortage && (skill(person, .hunting) >= Balance.minimumWorkSkill || skill(person, .farming) >= Balance.minimumWorkSkill)),
                  world.buildings.contains(where: { $0.type == .market && $0.unusedDays == 0 }),
                  !person.isDead, person.kind == .adult,
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  householdHasLearningFood(house),
                  let school, let out = route(house.position, school.position),
                  let back = route(school.position, house.position),
                  out.minutes <= Double(Balance.workStartMinute - departureMinute),
                  Balance.schoolEndMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute,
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
            guard person.job?.divineCraft == nil, person.job?.divineGathering == nil,
                  person.divineSleeping != true, !returningMarketSeller(person), person.id != priorityBuilderID, !person.isDead, person.kind == .adult,
                  world.buildings.contains(where: { $0.type == .market && $0.unusedDays == 0 }),
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  householdHasLearningFood(house),
                  !world.people.contains(where: { !$0.isDead && $0.kind == .adult && $0.homeID == house.id &&
                      (skill($0, .hunting) >= Balance.minimumWorkSkill || skill($0, .farming) >= Balance.minimumWorkSkill) }),
                  let school, let out = route(house.position, school.position),
                  let back = route(school.position, house.position) else { return false }
            return out.minutes <= Double(Balance.workStartMinute - departureMinute) &&
                Balance.schoolEndMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
        }.sorted { $0.id < $1.id }
        let foodLearners = foodCandidates.first.map { [$0.id] } ?? []
        if !foodLearners.isEmpty { brickLearners = [] }
        var learners = (foodLearners + brickLearners).sorted()
        func chooseTeacher(_ learners: [ID]) -> ID? {
            children.isEmpty && learners.isEmpty ? nil : world.people.filter { person in
            guard person.job?.divineCraft == nil, person.job?.divineGathering == nil,
                  person.divineSleeping != true, !returningMarketSeller(person), person.id != priorityBuilderID, !person.isDead, person.kind == .adult, !learners.contains(person.id),
                  !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .teacher), let school,
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  let trip = route(house.position, school.position),
                  let back = route(school.position, house.position) else { return false }
            let canGatherFood = (skill(person, .farming) >= Balance.minimumWorkSkill && world.gatherables.filter { $0.kind == .plant }.count >= Balance.objectsPerWorkday) ||
                (skill(person, .hunting) >= Balance.minimumWorkSkill && world.gatherables.filter { $0.kind == .wildAnimal }.count >= Balance.objectsPerWorkday)
            if (!householdHasLearningFood(house) || foodShortage) && canGatherFood { return false }
            return trip.minutes <= Double(Balance.workStartMinute - departureMinute) &&
                Balance.schoolEndMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
        }.sorted {
            let a = skill($0, .teaching), b = skill($1, .teaching)
            return a == b ? $0.id < $1.id : a > b
        }.first?.id
        }
        var teacherID = chooseTeacher(learners)
        // D-387: don't close the only market by assigning every potential
        // seller to D-412 schooling. Other study choices are unchanged.
        if !learners.isEmpty, world.buildings.contains(where: { $0.type == .market }) {
            let sellerAvailable = world.people.contains { person in
                guard person.job?.divineCraft == nil, person.job?.divineGathering == nil,
                      person.divineSleeping != true, !returningMarketSeller(person), !person.isDead, person.kind == .adult, person.id != priorityBuilderID, person.id != teacherID,
                      !learners.contains(person.id), let h = world.houses.firstIndex(where: { $0.id == person.homeID }),
                      marketOfferResource(h) != nil, let market = closestMarket(to: world.houses[h].position),
                      let out = route(world.houses[h].position, market.position),
                      let back = route(market.position, world.houses[h].position) else { return false }
                return out.minutes <= Double(Balance.workStartMinute - departureMinute) &&
                    Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
            }
            if !sellerAvailable {
                brickLearners = []
                learners = []
                teacherID = chooseTeacher(learners)
            }
        }
        let pupils = teacherID == nil ? [] : Array((children + learners).prefix(Balance.studentsPerTeacher))
        // TODO(design): one seller per household; favor a worker without food
        // skills so the household can still produce food (D-405).
        var sellerIDs = Set<ID>()
        if world.buildings.contains(where: { $0.type == .market }) {
            for h in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
                // D-434: a seller goes to the market closest to their home.
                guard marketOfferResource(h) != nil, let market = closestMarket(to: world.houses[h].position) else { continue }
                let eligible = world.people.filter { person in
                    guard person.job?.divineCraft == nil, person.job?.divineGathering == nil,
                          person.divineSleeping != true, !returningMarketSeller(person), person.id != priorityBuilderID, !person.isDead, person.kind == .adult, person.homeID == world.houses[h].id,
                          !(skill(person, .stoneWorking) >= Balance.brickCraftMinimumSkill &&
                            (upgradeShortfall(world.houses[h])?.bricks ?? 0) > 0 &&
                            world.houses[h].stone >= Balance.craftingInputPerWorker &&
                            world.buildings.contains(where: { $0.type == .stoneMasonry })),
                          person.id != teacherID, !pupils.contains(person.id),
                          let out = route(world.houses[h].position, market.position),
                          let back = route(market.position, world.houses[h].position) else { return false }
                    return out.minutes <= Double(Balance.workStartMinute - departureMinute) &&
                        Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
                }.sorted {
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
                    let canProduceFood = (plantsAvailable && skill(seller, .farming) >= Balance.minimumWorkSkill) ||
                        (animalsAvailable && skill(seller, .hunting) >= Balance.minimumWorkSkill &&
                         world.buildings.contains { $0.type == .huntingOffice })
                    if house.food < foodNeed || foodShortage, !foodForSale, canProduceFood { continue }
                    // D-415: gather wood for this household's upgrade first.
                    let otherSeller = world.people.contains { other in
                        guard !returningMarketSeller(other), !other.isDead, other.kind == .adult, other.homeID != house.id,
                              other.id != teacherID, !pupils.contains(other.id),
                              let h = world.houses.firstIndex(where: { $0.id == other.homeID }),
                              marketOfferResource(h) != nil,
                              let market = closestMarket(to: world.houses[h].position),
                              let out = route(world.houses[h].position, market.position),
                              let back = route(market.position, world.houses[h].position) else { return false }
                        return out.minutes <= Double(Balance.workStartMinute - departureMinute) &&
                            Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
                    }
                    if house.food >= foodNeed, otherSeller,
                       !(world.houses.contains { !householdHasLearningFood($0) } && marketOfferResource(h)?.0 == .food),
                       skill(seller, .woodGathering) >= Balance.minimumWorkSkill,
                       (upgradeShortfall(house)?.wood ?? 0) > 0,
                       world.gatherables.filter({ $0.kind == .tree }).count >= Balance.objectsPerWorkday { continue }
                    sellerIDs.insert(seller.id)
                }
            }
        }
        let kinds: [World.WorkKind] = [.wood, .iron, .stone, .hunting, .plant, .farm,
                                       .craftWood, .craftIron, .craftStone, .market]
        for i in world.people.indices {
            if returningMarketSeller(world.people[i]) || returningVisitorOrder(world.people[i]) ||
                world.people[i].job?.divineCraft != nil || world.people[i].job?.divineGathering != nil ||
                world.people[i].job?.divineFarm != nil ||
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
        for i in jobAssignmentOrder() {
            guard !world.people[i].isDead,
                  let houseIndex = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { continue }
            let person = world.people[i], house = world.houses[houseIndex]
            var earlyJob: World.Job?
            if person.id == priorityBuilderID, let project = world.constructionProject,
               let back = route(project.building.position, house.position) {
                var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                job.returnMinute = Balance.dinnerMinute - Int(ceil(back.minutes))
                earlyJob = job
            }
            if person.kind == .child {
                if teacherID != nil, pupils.contains(person.id), let school {
                    var student = World.Job(kind: .student, buildingID: school.id, skill: 0)
                    let accelerated = (world.acceleratedChildIDs ?? []).contains(person.id)
                    let orderedSkills = person.skills.sorted {
                        $0.level == $1.level ? $0.skill.rawValue < $1.skill.rawValue : $0.level < $1.level
                    }
                    let hasStudyChoice = orderedSkills.first?.skill != orderedSkills.last?.skill
                    let accelerating = accelerated ||
                        (world.strictness == .extremelyStrict && hasStudyChoice && decisionStrictness() == .extremelyStrict)
                    // D-427 Q21: friendly children spread their studies across
                    // known skills; directed children focus on their highest skill.
                    let chosenSkills = person.skills.sorted {
                        if $0.level == $1.level { return $0.skill.rawValue < $1.skill.rawValue }
                        return accelerating ? $0.level > $1.level : $0.level < $1.level
                    }
                    student.studySkill = chosenSkills.first?.skill ?? .woodGathering
                    if accelerating, let directed = student.studySkill, let ordinary = person.skills.sorted(by: {
                        $0.level == $1.level ? $0.skill.rawValue < $1.skill.rawValue : $0.level < $1.level
                    }).first?.skill, directed != ordinary {
                        emit(.queenIntervention, severity: .high, person: person, skill: directed,
                             details: [EventFact(key: "action", text: "study", number: nil, entityID: school.id)])
                    }
                    student.returnMinute = Balance.schoolEndMinute
                    world.people[i].job = student
                }
                continue
            }
            if earlyJob == nil, teacherID != nil, pupils.contains(person.id), let school {
                var student = World.Job(kind: .student, buildingID: school.id, skill: 0)
                student.studySkill = brickLearners.contains(person.id) ? .stoneWorking : .farming
                student.returnMinute = Balance.schoolEndMinute
                earlyJob = student
            }
            if earlyJob == nil, person.id == teacherID, let school {
                var teaching = World.Job(kind: .teacher, buildingID: school.id, skill: skill(person, .teaching))
                teaching.pupils = Array(pupils)
                teaching.returnMinute = Balance.schoolEndMinute
                earlyJob = teaching
            }
            // D-427 Q19/Q27: one day's food need; skill ties use a seeded draw.
            let needed = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            } * Balance.foodDemandDays
            var preferenceRNG = world.rng
            // TODO(design): do not risk the starter family before it has room
            // for a child; apply food risk once expansion is possible.
            let occupants = world.people.filter { !$0.isDead && $0.homeID == house.id }
            let expanded = occupants.contains { $0.kind == .child } || occupants.count < Balance.houseCapacity(level: house.level)
            let risk = expanded ? world.riskEffect(for: house) : 0
            let buildFoodThreshold = Int(ceil(Double(needed) * max(0, 1 - risk * Balance.riskBuildFoodTolerancePerLevel)))
            let economicRescue: Bool
            if let prior = rescueDecisions[house.id] {
                economicRescue = prior
            } else {
                economicRescue = economicRescueDecision(for: house, forecast: forecast)
            }
            if earlyJob == nil, rescueDecisions[house.id] == nil {
                rescueDecisions[house.id] = economicRescue
            }
            let hungry = economicRescue || house.food < Int(ceil(Double(needed) * max(0, 1 - risk * Balance.riskJobFoodTolerancePerLevel)))
            let avoidBuilding = house.food < buildFoodThreshold
            let needsUpgradeWood = (upgradeShortfall(house)?.wood ?? 0) > 0 &&
                skill(person, .woodGathering) >= Balance.minimumWorkSkill &&
                world.gatherables.filter { $0.kind == .tree }.count >= Balance.objectsPerWorkday
            let needsBricks = (upgradeShortfall(house)?.bricks ?? 0) > 0 && skill(person, .stoneWorking) >= Balance.brickCraftMinimumSkill
            let canCraftBricks = needsBricks && house.stone >= Balance.craftingInputPerWorker && world.buildings.contains { $0.type == .stoneMasonry }
            // D-387/D-414: reserve food-producing adults for a hungry village
            // when another reachable adult can build the first market.
            let anotherMarketBuilder = world.people.contains { other in
                guard other.id != person.id, !other.isDead, other.kind == .adult,
                      !isFoodWageProfessionProhibited(prohibitions, personID: other.id, kind: .builder),
                      other.id != teacherID, !pupils.contains(other.id),
                      skill(other, .buildingEfficiency) >= Balance.minimumWorkSkill,
                      let otherHome = world.houses.first(where: { $0.id == other.homeID }),
                      householdHasLearningFood(otherHome), let site = world.firstMarketProject?.building.position,
                      let out = route(otherHome.position, site), let back = route(site, otherHome.position) else { return false }
                return out.minutes <= Double(Balance.workStartMinute - departureMinute) &&
                    Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
            }
            let protectFoodProducer = world.houses.contains { !householdHasLearningFood($0) } &&
                (skill(person, .hunting) >= Balance.minimumWorkSkill || skill(person, .farming) >= Balance.minimumWorkSkill) && anotherMarketBuilder
            if earlyJob == nil, !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
               !avoidBuilding, !canCraftBricks, !protectFoodProducer, let project = world.firstMarketProject,
               !world.people.contains(where: { $0.job?.kind == .builder && $0.job?.buildingID == project.building.id }),
               skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill,
               let outward = route(house.position, project.building.position),
               let back = route(project.building.position, house.position),
               outward.minutes <= Double(Balance.workStartMinute - departureMinute),
               Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute {
                if project.needsRestartPayment {
                    world.queenSpent += Balance.firstMarketCost
                    world.queenSpentToday += Balance.firstMarketCost
                    world.firstMarketProject?.needsRestartPayment = false
                    world.firstMarketProject?.idleDays = 0
                    emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building))
                }
                var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                job.returnMinute = Balance.dinnerMinute - Int(ceil(back.minutes))
                earlyJob = job
                preferenceRNG = world.rng
            }
            if earlyJob == nil, !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
               !avoidBuilding, !canCraftBricks, !protectFoodProducer, (!needsUpgradeWood || world.constructionProject != nil),
               !world.people.contains(where: { $0.job?.kind == .builder && $0.job?.buildingID == world.constructionProject?.building.id }),
               let project = prepareConstruction(for: person),
               let outward = route(house.position, project.building.position),
               let back = route(project.building.position, house.position),
               outward.minutes <= Double(Balance.workStartMinute - departureMinute),
               Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute {
                var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                job.returnMinute = Balance.dinnerMinute - Int(ceil(back.minutes))
                earlyJob = job
                preferenceRNG = world.rng
            }
            struct Candidate {
                let kind: World.WorkKind
                let building: World.Building?
                let score: Int
                let ordinaryScore: Int
                let level: Int
                let blocked: Bool
            }
            var candidates: [Candidate] = []
            var workDecision: QueenStrictness?
            for kind in kinds {
                if kind == .market && !sellerIDs.contains(person.id) { continue }
                let level = kind == .market
                    ? max(Balance.minimumWorkSkill, skill(person, kind.skill))
                    : skill(person, kind.skill)
                guard level >= Balance.minimumWorkSkill else { continue }
                if let object = kind.objectKind,
                   world.gatherables.filter({ $0.kind == object }).count < Balance.objectsPerWorkday { continue }
                let buildings = world.buildings.filter { building in
                    workplaceType(kind).contains(building.type) &&
                    (kind != .market || building.id == closestMarket(to: house.position)?.id)
                }
                let possible = kind == .plant ? [nil] : buildings.map { Optional($0) }
                for building in possible {
                    let blocked = building.map { building in
                        kind != .market && world.people.filter {
                            $0.job?.buildingID == building.id && $0.job?.kind != .student
                        }.count >= Balance.workerCapacity(level: building.level)
                    } ?? false
                    if let building {
                        guard let outward = route(house.position, building.position),
                              outward.minutes <= Double(Balance.workStartMinute - departureMinute),
                              let back = route(building.position, house.position),
                              Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute else { continue }
                    }
                    if kind == .market && marketOfferResource(houseIndex) == nil { continue }
                    if kind == .craftWood {
                        guard house.wood - (upgradeRequirements(house)?.wood ?? 0) >= Balance.craftingInputPerWorker,
                              let building,
                              let output = WorkRules.output(.craft, effectiveSkill: level, buildingLevel: building.level,
                                  mainBuildingLevel: world.mainLevel),
                              level <= Balance.woodworkingNailThreshold || house.nails >= output else { continue }
                    }
                    if kind == .craftIron && house.iron < Balance.craftingInputPerWorker { continue }
                    if kind == .craftStone && house.stone < Balance.craftingInputPerWorker { continue }
                    let foodTask = kind == .hunting || kind == .plant || kind == .farm || kind == .market
                    // D-398/D-427 Q2: intervene each day above friendly.
                    // TODO(implementation): account for other material needs
                    // beyond level-one construction and active project restarts.
                    if workDecision == nil { workDecision = decisionStrictness() }
                    let intervenes = workDecision != .friendly
                    let villageNeed = scarceProduct(for: kind, skill: level) != nil ||
                        queenRestartNeeds(kind, skill: level) ||
                        (kind == .wood && world.queenWood < Balance.constructionWoodPerLevel) ||
                        (kind == .iron && world.queenIron < Balance.constructionIronPerLevel) ||
                        (kind == .stone && world.queenStone < Balance.constructionMasonryPerLevel) ||
                        (kind == .craftWood && level >= Balance.fenceCraftMinimumSkill && farmItemDemand(.fence)) ||
                        (kind == .craftStone && level >= Balance.grindingStoneCraftMinimumSkill && farmItemDemand(.grindingStone))
                    let need: WorkRules.Need = hungry && foodTask
                        ? .survival
                        : (intervenes && villageNeed ? .village : .household)
                    let score = WorkRules.score(need, queenIntervenes: intervenes)
                    let ordinaryNeed: WorkRules.Need = hungry && foodTask ? .survival : .household
                    candidates.append(Candidate(kind: kind, building: building, score: score, ordinaryScore: WorkRules.score(ordinaryNeed, queenIntervenes: false), level: level, blocked: blocked))
                }
            }
            let priorityMaterials = maximumHousingPriority() ? newHouseMaterialShortfall() : nil
            func choose(_ pool: [Candidate]) -> Candidate? {
                guard let bestScore = pool.map(\.score).max() else { return nil }
                var scoreMatches = pool.filter { $0.score == bestScore }
                let neededMaterialCandidates = pool.filter { candidate in
                    (candidate.kind == .wood && (priorityMaterials?.wood ?? 0) > 0) ||
                    (candidate.kind == .iron && (priorityMaterials?.iron ?? 0) > 0) ||
                    (candidate.kind == .stone && (priorityMaterials?.stone ?? 0) > 0)
                }
                if !neededMaterialCandidates.isEmpty {
                    scoreMatches = neededMaterialCandidates
                } else if protectFoodProducer, scoreMatches.contains(where: { [.hunting, .plant, .farm].contains($0.kind) }) {
                    scoreMatches = scoreMatches.filter { [.hunting, .plant, .farm].contains($0.kind) }
                } else if !hungry, needsUpgradeWood, scoreMatches.contains(where: { $0.kind == .wood }) {
                    scoreMatches = scoreMatches.filter { $0.kind == .wood }
                } else if !hungry, canCraftBricks, scoreMatches.contains(where: { $0.kind == .craftStone }) {
                    scoreMatches = scoreMatches.filter { $0.kind == .craftStone }
                }
                let bestSkill = scoreMatches.map(\.level).max()!
                let tied = scoreMatches.filter { $0.level == bestSkill }.sorted {
                    ($0.building?.id ?? 0) < ($1.building?.id ?? 0)
                }
                return tied[Int.random(in: tied.indices, using: &world.rng)]
            }
            let available = candidates.filter { !$0.blocked }
            // A free place in the same field is a closer-workplace fallback, not
            // unmet demand for an additional place.
            let preferredPool = candidates.filter { candidate in
                guard candidate.blocked, let group = WorkplaceGroup.allCases.first(where: { $0.workKinds.contains(candidate.kind) }) else { return true }
                return !available.contains { group.workKinds.contains($0.kind) }
            }
            let preferred = choose(preferredPool)
            if !forecast, let preferred, preferred.blocked,
               let group = WorkplaceGroup.allCases.first(where: { $0.workKinds.contains(preferred.kind) }) {
                world.blockedWorkplaceChoices?.append(.init(personID: person.id, group: group))
            }
            if let earlyJob {
                world.rng = preferenceRNG
                world.people[i].job = earlyJob
                continue
            }
            guard let preferred else { continue }
            let chosen: Candidate
            if preferred.blocked {
                guard let fallback = choose(available) else { continue }
                chosen = fallback
            } else {
                chosen = preferred
            }
            let ordinaryBest = available.map(\.ordinaryScore).max()!
            let ordinarySkill = available.filter { $0.ordinaryScore == ordinaryBest }.map(\.level).max()!
            var job = World.Job(kind: chosen.kind, buildingID: chosen.building?.id, skill: chosen.level)
            selectCraftProduct(&job, needsBricks: needsBricks)
            if chosen.kind == .farm || [.craftWood, .craftIron, .craftStone].contains(chosen.kind) {
                guard let building = chosen.building,
                      let output = WorkRules.output(chosen.kind == .farm ? .farm : .craft,
                          effectiveSkill: chosen.level, buildingLevel: building.level, mainBuildingLevel: world.mainLevel),
                      let returnRoute = route(building.position, house.position) else { continue }
                job.output = output
                job.returnMinute = Balance.dinnerMinute - Int(ceil(returnRoute.minutes))
                guard job.returnMinute >= Balance.workStartMinute else { continue }
                switch chosen.kind {
                case .craftWood:
                    let nails = chosen.level > Balance.woodworkingNailThreshold ? output : 0
                    guard world.houses[houseIndex].nails >= nails else { continue }
                    world.houses[houseIndex].wood -= Balance.craftingInputPerWorker
                    world.houses[houseIndex].nails -= nails
                    job.reservedCraftInput = Balance.craftingInputPerWorker
                    job.reservedNails = nails
                case .craftIron:
                    world.houses[houseIndex].iron -= Balance.craftingInputPerWorker
                    job.reservedCraftInput = Balance.craftingInputPerWorker
                case .craftStone:
                    world.houses[houseIndex].stone -= Balance.craftingInputPerWorker
                    job.reservedCraftInput = Balance.craftingInputPerWorker
                default: break
                }
            }
            world.people[i].job = job
            if workDecision != .friendly && (chosen.ordinaryScore != ordinaryBest || chosen.level != ordinarySkill) {
                emit(.queenIntervention, severity: .high, person: person,
                     details: [EventFact(key: "activity", text: chosen.kind.rawValue, number: nil, entityID: chosen.building?.id)])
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

    func startJourneys() {
        let pending = (world.marketDays ?? []).map { day -> World.MarketDay in
            var old = day
            old.offers = day.offers.filter { offer in
                world.people.contains { $0.id == offer.sellerID && returningMarketSeller($0) }
            }
            return old
        }.filter { !$0.offers.isEmpty }
        let returning = world.people.indices.filter {
            world.people[$0].job?.kind == .market && world.people[$0].job?.finished == true
        }
            .map { ($0, world.people[$0].job) }
        for (i, _) in returning { world.people[i].job = nil }
        prepareMarketDay()
        for (i, job) in returning { world.people[i].job = job }
        for old in pending {
            if let d = world.marketDays?.firstIndex(where: { $0.buildingID == old.buildingID }) {
                world.marketDays?[d].offers.append(contentsOf: old.offers)
            } else {
                world.marketDays = (world.marketDays ?? []) + [old]
            }
        }
        for i in world.people.indices where world.people[i].job != nil && !world.people[i].isDead &&
            !(world.people[i].job?.kind == .market && world.people[i].job?.finished == true) &&
            !returningVisitorOrder(world.people[i]) && world.people[i].job?.divineCraft == nil &&
            world.people[i].job?.divineGathering == nil && world.people[i].job?.divineFarm == nil {
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { continue }
            world.people[i].position = home.position
            if let id = world.people[i].job?.buildingID,
               let building = world.buildings.first(where: { $0.id == id }) ?? (world.firstMarketProject?.building.id == id ? world.firstMarketProject?.building : nil) ?? (world.constructionProject?.building.id == id ? world.constructionProject?.building : nil) {
                send(i, to: building.position, purpose: .workplace)
            }
        }
    }

    func send(_ i: Int, to destination: GridPoint, purpose: World.Journey.Purpose, target: ID? = nil) {
        guard let start = world.people[i].position, let path = route(start, destination) else { return }
        world.people[i].journey = World.Journey(purpose: purpose, points: path.points, targetID: target)
    }

    private func discover(_ i: Int) {
        guard let position = world.people[i].position, let job = world.people[i].job,
              let kind = job.kind.objectKind else { return }
        // Level-zero divine gatherers use the level-one sight formula without
        // changing their actual skill or the ordinary skill rules.
        let sightSkill = job.visitorGatheringOrder == true
            ? max(job.skill, Balance.minimumWorkSkill) : job.skill
        guard let radius = WorkRules.sightRadius(effectiveSkill: sightSkill) else { return }
        let ids = world.gatherables.filter {
            $0.kind == kind && hypot(Double($0.position.x - position.x), Double($0.position.y - position.y)) <= radius
        }.map(\.id).sorted()
        for id in ids where !world.people[i].knownObjects.contains(id) { world.people[i].knownObjects.append(id) }
        world.people[i].knownObjects.sort()
    }

    private func chooseObject(_ i: Int) {
        guard let position = world.people[i].position, let job = world.people[i].job,
              let kind = job.kind.objectKind,
              let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return }
        discover(i)
        let known = world.gatherables.filter { $0.kind == kind && world.people[i].knownObjects.contains($0.id) }
        // D-427 Q26: exploration heads towards the nearest unknown object.
        let gathering = known.count >= Balance.objectsPerWorkday || world.people[i].collectedToday > 0
        let objects = gathering ? known : world.gatherables.filter { $0.kind == kind && !world.people[i].knownObjects.contains($0.id) }
        let candidates = objects.compactMap { object -> (World.Gatherable, GridRoute.Route)? in
            guard let outward = route(position, object.position), let back = route(object.position, home.position),
                  Double(world.minute) + outward.minutes + back.minutes + Double(Balance.gatheringMinutesPerObject) <= Double(Balance.dinnerMinute) else { return nil }
            return (object, outward)
        }.sorted { $0.1.minutes == $1.1.minutes ? $0.0.id < $1.0.id : $0.1.minutes < $1.1.minutes }
        guard let next = candidates.first else { send(i, to: home.position, purpose: .home); return }
        if gathering {
            recordFarmSettlementWork(i, job: job, qualifies: false)
        }
        send(i, to: next.0.position, purpose: gathering ? .target : .exploration, target: next.0.id)
    }

    func arriveHome(_ i: Int, allowErrand: Bool = true) {
        let person = world.people[i]
        let offerHouse = person.job?.kind == .market ? world.allMarketOffers.first {
            $0.sellerID == person.id && $0.houseID != person.homeID
        }?.houseID : nil
        let deliveryHouse = offerHouse.flatMap { id in
            world.houses.first { $0.id == id && $0.position == person.position }?.id
        } ?? person.homeID
        guard let deliveryIndex = world.houses.firstIndex(where: { $0.id == deliveryHouse }) else {
            world.simulationError = "Resident cannot deliver carried goods without a household."
            return
        }
        guard canDeliverFarmSettlement(i, houseIndex: deliveryIndex) else {
            world.simulationError = "Cannot deliver interrupted farm food for resident \(person.id)."
            return
        }
        guard deliverVisitorGifts(for: i, to: deliveryHouse) else { return }
        deliverFarmSettlement(i, houseIndex: deliveryIndex)
        if let h = world.houses.firstIndex(where: { $0.id == deliveryHouse }) {
            let amount = world.people[i].carriedAmount
            switch world.people[i].carriedResource {
            case .food: world.houses[h].food += amount
            case .wood: world.houses[h].wood += amount
            case .iron: world.houses[h].iron += amount
            case .stone: world.houses[h].stone += amount
            case .luxury:
                // D-427 Q18 retains the deterministic craft product choice.
                if let item = world.people[i].job?.productFarmItem { world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + Array(repeating: item, count: amount) }
                else if let tool = world.people[i].job?.productTool { world.houses[h].tools.append(contentsOf: repeatElement(tool, count: amount)) }
                else if let product = world.people[i].job?.product {
                    if product == .bricks { world.houses[h].bricks += amount }
                    else { addNamedProductToHouse(h, product: product, amount: amount) }
                }
                else if world.people[i].job?.kind == .craftIron && (world.people[i].job?.skill ?? 0) >= Balance.nailsMinimumSkill { world.houses[h].nails += amount }
                else if world.people[i].job?.kind == .craftStone && (world.people[i].job?.skill ?? 0) >= Balance.brickCraftMinimumSkill { world.houses[h].bricks += amount }
                else { world.houses[h].goods += amount }
            case nil: break
            }
        }
        if let h = world.houses.firstIndex(where: { $0.id == deliveryHouse }) {
            world.houses[h].tools.append(contentsOf: world.people[i].carriedTools)
            world.houses[h].bricks += world.people[i].carriedBricks
            world.houses[h].wood += world.people[i].carriedUpgradeWood ?? 0
            world.houses[h].iron += world.people[i].carriedUpgradeIron ?? 0
            world.houses[h].stone += world.people[i].carriedCraftStone ?? 0
            world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + (world.people[i].carriedFarmItems ?? [])
            for item in world.people[i].carriedProducts ?? [] { addNamedProductToHouse(h, product: item.product, amount: item.quantity) }
        }
        world.people[i].carriedTools = []
        world.people[i].carriedBricks = 0
        world.people[i].carriedUpgradeWood = nil
        world.people[i].carriedUpgradeIron = nil
        world.people[i].carriedCraftStone = nil
        world.people[i].carriedFarmItems = nil
        world.people[i].carriedProducts = nil
        world.people[i].carriedAmount = 0
        world.people[i].carriedResource = nil
        settleSeller(i)
        if deliveryHouse != person.homeID, let home = world.houses.first(where: { $0.id == person.homeID }) {
            world.people[i].job?.finished = true
            send(i, to: home.position, purpose: .home)
            return
        }
        world.people[i].position = nil
        world.people[i].job?.finished = true
        world.people[i].job?.divineFarm = nil
        let visitorReturn = world.people[i].visitorReturningHome == true
        world.people[i].visitorReturningHome = nil
        if visitorReturn && world.people[i].divineSleeping != true { serveDeferredVisitorDinner(i) }
        if allowErrand && !visitorReturn { beginFoodErrand(i) }
    }

    /// Remove an already validated object, including shared D-393 knowledge and
    /// D-62 replenishment bookkeeping. Resident-specific rewards remain separate.
    func removeGatherable(at objectIndex: Int) {
        let object = world.gatherables[objectIndex]
        world.gatherables.remove(at: objectIndex)
        for j in world.people.indices { world.people[j].knownObjects.removeAll { $0 == object.id } }
        if !world.collectedKinds.contains(object.kind) { world.collectedKinds.append(object.kind) }
    }

    func collect(_ i: Int, id: ID) {
        guard let objectIndex = world.gatherables.firstIndex(where: { $0.id == id }),
              let job = world.people[i].job, let kind = job.kind.objectKind,
              world.gatherables[objectIndex].kind == kind else { return }
        removeGatherable(at: objectIndex)
        world.people[i].collectedToday += 1
        world.people[i].collectedKind = kind
        world.people[i].workedToday = true
        recordFarmSettlementWork(i, job: job, qualifies: true)
        if let tool = toolKind(for: job.kind) { useTool(i, kind: tool) }
        world.people[i].carriedResource = kind.resource
        let yield = kind.fullDayYield / Balance.objectsPerWorkday
        world.people[i].carriedAmount += yield
        recordDailyProduction(for: i, resource: kind.resource, amount: yield)
        if world.rng.nextUnit() < Balance.chestChance {
            var recipient = EventFact(key: "recipient", text: world.main.name, number: nil, entityID: world.main.id)
            if let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) {
                creditHouseholdBudget(houseID: world.houses[h].id, amount: Balance.chestCoins)
                recipient = EventFact(key: "recipient", text: world.houses[h].name, number: nil, entityID: world.houses[h].id)
            } else { world.queenEarned += Balance.chestCoins }
            emit(.gatheringChest, severity: .normal, person: world.people[i], count: Balance.chestCoins, details: [recipient])
        }
    }

    func advanceWorkMinute(returnsOnly: Bool = false) {
        var arrivals: [(Int, ID)] = []
        var shoppers: [(index: Int, elapsed: Double)] = []
        var sellerArrivals: [(ID, Double)] = []
        var eggCollectors: [(index: Int, coop: ID, elapsed: Double)] = []
        if world.minute == Balance.schoolEndMinute { completeSchool() }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            if world.people[i].job?.divineCraft != nil || world.people[i].job?.divineGathering != nil ||
                (world.people[i].job?.divineFarm != nil && world.people[i].job?.finished != true) {
                continue
            }
            if returnsOnly && !returningMarketSeller(world.people[i]) && !returningVisitorOrder(world.people[i]) { continue }
            guard !world.people[i].isDead, let job = world.people[i].job, !job.finished || world.people[i].journey != nil else { continue }
            if world.people[i].journey != nil && delayedBySlip(world.people[i]) { continue }
            if world.minute >= Balance.schoolEndMinute, job.kind == .student,
               world.people[i].kind == .child, world.people[i].schoolAttendedToday == true,
               world.people[i].journey == nil,
               let school = world.buildings.first(where: { $0.id == job.buildingID && $0.type == .school }),
               world.people[i].position == school.position,
               let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                // D-481: play until the latest departure using the current route.
                let back = route(school.position, home.position)
                world.people[i].job?.returnMinute = back.map {
                    max(Balance.schoolEndMinute, Balance.dinnerMinute - Int(ceil($0.minutes)))
                } ?? Balance.schoolEndMinute
            }
            if !job.finished, world.minute >= Balance.workStartMinute, world.people[i].journey == nil,
               let tool = toolKind(for: job.kind), tool != .pencil,
               (job.kind.objectKind != nil || world.buildings.contains(where: { $0.id == job.buildingID && $0.position == world.people[i].position })) {
                useTool(i, kind: tool)
            }
            if !job.finished && world.minute >= Balance.workStartMinute, job.kind.objectKind == nil,
               world.minute >= (world.people[i].job?.returnMinute ?? job.returnMinute),
               (job.visitorCraftOrder != true || world.buildings.contains {
                   $0.id == job.buildingID && $0.position == world.people[i].position
               }),
               let home = world.houses.first(where: { $0.id == world.people[i].homeID }), world.people[i].journey == nil {
                if job.kind != .teacher && job.kind != .student {
                    if job.kind != .farm && job.kind != .market &&
                        (job.kind != .builder || world.people[i].position == world.firstMarketProject?.building.position || world.people[i].position == world.constructionProject?.building.position) {
                        world.people[i].workedToday = true
                        recordFarmSettlementWork(i, job: job, qualifies: true)
                        if let tool = toolKind(for: job.kind) { useTool(i, kind: tool) }
                        if [.craftWood, .craftIron, .craftStone].contains(job.kind) {
                            recordDailyProduction(for: i, resource: .luxury, amount: job.output)
                        }
                    }
                }
                if job.kind != .teacher && job.kind != .student && job.kind != .builder && job.kind != .market {
                    world.people[i].carriedResource = job.kind == .farm ? .food : .luxury
                    if job.kind == .farm {
                        if (job.farmElapsedMinutes ?? Double(job.farmWorkMinutes ?? 0)) > 0,
                           let b = world.buildings.firstIndex(where: { $0.id == job.buildingID && $0.position == world.people[i].position }) {
                            world.people[i].carriedAmount = world.buildings[b].farmStock ?? 0
                            world.buildings[b].farmStock = 0
                        }
                    } else {
                        world.people[i].carriedAmount = job.output
                    }
                    world.people[i].job?.reservedCraftInput = nil
                    world.people[i].job?.reservedNails = nil
                }
                send(i, to: home.position, purpose: .home)
            }
            if !job.finished && world.minute >= Balance.workStartMinute, job.kind.objectKind != nil,
               world.people[i].journey == nil { chooseObject(i) }
            guard var journey = world.people[i].journey else { continue }
            var time = 1.0
            while journey.next < journey.points.count && time > 0 {
                let from = journey.points[journey.next - 1], to = journey.points[journey.next]
                if journey.remainingOnEdge == 0 {
                    let length = from.x != to.x && from.y != to.y ? sqrt(2.0) : 1.0
                    let factor = world.roads.contains(from) && world.roads.contains(to) ? Balance.roadTravelMultiplier : 1.0
                    journey.remainingOnEdge = length * Balance.walkingMinutesPerHouseWidth * factor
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
                switch journey.purpose {
                case .home: arriveHome(i, allowErrand: !returnsOnly)
                case .target: if let id = journey.targetID { arrivals.append((i, id)) }
                case .shopping: shoppers.append((i, 1 - time))
                case .eggs: if let coopID = journey.targetID { eggCollectors.append((i, coopID, 1 - time)) }
                case .workplace:
                    if job.visitorCraftOrder == true {
                        // Travel delays must never count as crafting time.
                        let completion = world.minute + Balance.residentCraftTaskMinutes
                        let home = world.houses.first { $0.id == world.people[i].homeID }
                        let back = home.flatMap { route(world.people[i].position ?? $0.position, $0.position) }
                        if let back, completion + Int(ceil(back.minutes)) <= Balance.dinnerMinute {
                            world.people[i].job?.returnMinute = completion
                        } else {
                            // Refund the unfinished craft through the existing
                            // interruption path; no partial output is credited.
                            if case .failure(let error) = visitorSendResidentHome(residentID: world.people[i].id) {
                                world.simulationError = "Cannot safely interrupt delayed resident craft: \(error)"
                            }
                        }
                    }
                    if job.kind == .market {
                        sellerArrivals.append((world.people[i].id, Double(world.minute) + 1 - time))
                    }
                case .exploration: break
                }
            } else { world.people[i].journey = journey }
        }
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
                for i in tied { collectEggs(i, coopID: coopID) }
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
            let arrivedMarkets = Set(marketArrivals[first..<end].compactMap { event in
                event.seller ? world.people[event.index].job?.buildingID : nil
            })
            for marketID in arrivedMarkets.sorted() {
                buyForWaitingMarketSellers(at: marketID, before: marketTime)
            }
            var tied = Array(marketArrivals[first..<end])
            if tied.count > 1 { tied.shuffle(using: &world.rng) }
            for event in tied {
                let i = event.index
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
        for i in world.people.indices where world.people[i].collectedToday >= Balance.objectsPerWorkday && world.people[i].journey == nil && world.people[i].position != nil {
            if let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                send(i, to: home.position, purpose: .home)
            }
        }
    }

    private func completeSchool() {
        guard let teacher = world.people.indices.first(where: { index in
            guard let job = world.people[index].job, job.kind == .teacher,
                  let building = world.buildings.first(where: { $0.id == job.buildingID }) else { return false }
            return !world.people[index].isDead && world.people[index].journey == nil && world.people[index].position == building.position
        }), let job = world.people[teacher].job,
              let school = world.buildings.first(where: { $0.id == job.buildingID }) else { return }
        let pupils = world.people.indices.filter { index in
            !world.people[index].isDead && job.pupils.contains(world.people[index].id) &&
            world.people[index].job?.kind == .student && world.people[index].journey == nil &&
            world.people[index].position == school.position
        }
        guard !pupils.isEmpty else { return }
        world.people[teacher].workedToday = true
        recordFarmSettlementWork(teacher, job: job, qualifies: true)
        for index in pupils {
            guard let study = world.people[index].job?.studySkill else { continue }
            world.people[index].schoolAttendedToday = true
            let previousDays = world.people[index].schoolDaysAttended ?? world.people[index].skills.reduce(0) { $0 + $1.level }
            world.people[index].schoolDaysAttended = previousDays + 1
            if !world.people[index].skills.contains(where: { $0.skill == study }) {
                world.people[index].skills.append(SkillLevel(skill: study, level: 0))
            }
            let skillIndex = world.people[index].skills.firstIndex { $0.skill == study }!
            if !world.people[index].schoolProgress.contains(where: { $0.skill == study }) {
                world.people[index].schoolProgress.append(World.SkillProgress(skill: study, progress: 0))
            }
            let progressIndex = world.people[index].schoolProgress.firstIndex { $0.skill == study }!
            world.people[index].schoolProgress[progressIndex].progress += Balance.schoolProgressPerLevel + job.skill +
                Balance.schoolProgressPerBuildingLevel * (school.level - Balance.starterLevel)
            while world.people[index].schoolProgress[progressIndex].progress >= Balance.schoolProgressPerLevel &&
                    world.people[index].skills[skillIndex].level < Balance.maximumWorkSkill {
                world.people[index].schoolProgress[progressIndex].progress -= Balance.schoolProgressPerLevel
                world.people[index].skills[skillIndex].level += 1
                emit(.skillLevelUp, severity: .normal, person: world.people[index], count: world.people[index].skills[skillIndex].level, skill: study)
            }
            if world.people[index].skills[skillIndex].level >= Balance.maximumWorkSkill {
                world.people[index].schoolProgress[progressIndex].progress = 0
            }
            let newLevel = world.people[index].skills[skillIndex].level
            if world.people[index].kind == .child && newLevel >= Balance.adulthoodSkillLevel {
                world.people[index].kind = .adult
                world.people[index].wantsOwnHome = true // D-416; moves resolve at midnight (D-397).
                emit(.adulthood, severity: .normal, person: world.people[index])
            }
        }
        // D-256/D-396: normal learning precedes pencil rolls in worker-ID order.
        let participants = (pupils + [teacher]).sorted { world.people[$0].id < world.people[$1].id }
        for index in participants {
            let target = index == teacher ? Skill.teaching : world.people[index].job?.studySkill
            if let target { pencilRoll(index, skill: target) }
        }
    }

    func endWorkDay() {
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            if let settlement = world.people[i].residentFarmSettlement, settlement.skillWorkDay == world.day {
                if !world.people[i].isDead {
                    for entry in settlement.skillWork where entry.qualifiesForRoll {
                        if entry.skill == .trading &&
                            !world.people[i].skills.contains(where: { $0.skill == .trading }) {
                            world.people[i].skills.append(SkillLevel(skill: .trading, level: Balance.minimumWorkSkill))
                        }
                        guard let levelIndex = world.people[i].skills.firstIndex(where: { $0.skill == entry.skill }) else { continue }
                        if world.rng.nextUnit() < Balance.workSkillChance &&
                            world.people[i].skills[levelIndex].level < Balance.maximumWorkSkill {
                            world.people[i].skills[levelIndex].level += 1
                            if let kind = entry.lastWorkplaceKind,
                               [.craftWood, .craftIron, .craftStone, .builder].contains(kind),
                               let id = entry.lastWorkplaceID {
                                recordBuildingSkillGain(buildingID: id)
                            }
                            emit(.skillLevelUp, severity: .normal, person: world.people[i],
                                 count: world.people[i].skills[levelIndex].level, skill: entry.skill)
                        }
                    }
                }
                continue
            }
            guard !world.people[i].isDead, world.people[i].workedToday, let job = world.people[i].job else { continue }
            let targetSkill = world.people[i].collectedKind?.skill ?? job.kind.skill
            if job.kind == .market && !world.people[i].skills.contains(where: { $0.skill == .trading }) {
                world.people[i].skills.append(SkillLevel(skill: .trading, level: Balance.minimumWorkSkill))
            }

            guard let levelIndex = world.people[i].skills.firstIndex(where: { $0.skill == targetSkill }) else { continue }
            if world.rng.nextUnit() < Balance.workSkillChance && world.people[i].skills[levelIndex].level < Balance.maximumWorkSkill {
                world.people[i].skills[levelIndex].level += 1
                if [.craftWood, .craftIron, .craftStone, .builder].contains(job.kind), let id = job.buildingID {
                    recordBuildingSkillGain(buildingID: id)
                }
                emit(.skillLevelUp, severity: .normal, person: world.people[i], count: world.people[i].skills[levelIndex].level, skill: targetSkill)
            }
        }
    }

    func recordDailyProduction(for personIndex: Int, resource: ResourceKind, amount: Int) {
        guard amount > 0, world.dailyDataDay == world.day,
              var production = world.people[personIndex].productionToday else { return }
        if let index = production.firstIndex(where: { $0.resource == resource }) {
            production[index].amount += amount
        } else {
            production.append(ResourceAmount(resource: resource, amount: amount))
            production.sort {
                (ResourceKind.allCases.firstIndex(of: $0.resource) ?? 0) <
                    (ResourceKind.allCases.firstIndex(of: $1.resource) ?? 0)
            }
        }
        world.people[personIndex].productionToday = production
    }

    func finishBuildingUseDay() {
        for index in world.buildings.indices where world.buildings[index].type != .chickenCoop {
            let building = world.buildings[index]
            let used = (building.type == .farmPlants || building.type == .farmAnimals) ? building.farmWorkedDay == world.day : world.people.contains { person in
                guard !person.isDead, person.job?.buildingID == building.id else { return false }
                if building.type == .market { return person.job?.kind == .market && person.workedToday }
                return person.workedToday || (person.schoolAttendedToday ?? false)
            }
            if used {
                world.buildings[index].consecutiveActiveDays = (building.consecutiveActiveDays ?? 0) + 1
                world.buildings[index].consecutiveIdleDays = 0
            } else {
                world.buildings[index].consecutiveActiveDays = 0
                world.buildings[index].consecutiveIdleDays = (building.consecutiveIdleDays ?? 0) + 1
            }
        }
    }

    func replenishObjects() {
        var occupied = blockedCells.union(world.roads).union(world.gatherables.map(\.position))
        if let project = world.constructionProject, project.isNew { occupied.insert(project.building.position) }
        if let project = world.deferredConstructionProject, project.isNew { occupied.insert(project.building.position) }
        for kind in WorkRules.ObjectKind.allCases {
            let count = world.gatherables.filter { $0.kind == kind }.count
            let additions = WorkRules.replenishment(existing: count, collected: world.collectedKinds.contains(kind), rng: &world.rng) ?? 0
            for _ in 0..<additions {
                var position: GridPoint
                repeat {
                    position = StarterLayout.resourcePosition(ordinal: world.resourceOrdinal, rng: &world.rng)
                    world.resourceOrdinal += 1
                } while occupied.contains(position)
                occupied.insert(position)
                world.gatherables.append(World.Gatherable(id: world.nextID, kind: kind, position: position))
                world.nextID += 1
            }
        }
        world.collectedKinds = []
    }

    func retryUnpaidFoodWagesIfFundable() {
        let unpaid = world.people.filter {
            !$0.isDead && $0.workedToday &&
                ($0.job?.kind == .teacher || $0.job?.kind == .builder) &&
                !(world.foodWagePaidIDs ?? []).contains($0.id)
        }
        guard !unpaid.isEmpty else { return }
        if world.strictness != .extremelyStrict {
            guard world.queenFood >= Balance.foodWage else { return }
        } else {
            let credits = world.foodWageCredits ?? []
            guard unpaid.contains(where: { person in
                guard let homeID = person.homeID,
                      world.houses.contains(where: { $0.id == homeID }) else { return false }
                return world.houses.filter { $0.id != homeID }.reduce(0) { total, house in
                    let credited = credits.first(where: { $0.houseID == house.id })?.amount ?? 0
                    return total + max(0, house.food - credited)
                } >= Balance.foodWage
            }) else { return }
        }
        payWagesAndQueenDinner()
    }

    func payWagesAndQueenDinner() {
        let queenFirst = world.strictness == .veryStrict || world.strictness == .extremelyStrict
        func feedQueen() { withdrawQueenFood(Balance.queenFoodPerDay / Balance.mealsPerDay, for: .dinner) }
        if world.queenDinnerPaidDay != world.day && queenFirst { feedQueen() }
        var recipients = world.people.indices.filter { index in
            let person = world.people[index]
            return !person.isDead && person.workedToday &&
                (person.job?.kind == .teacher || person.job?.kind == .builder) &&
                !(world.foodWagePaidIDs ?? []).contains(person.id)
        }
        recipients = wagePriorityOrder(recipients)
        for i in recipients {
            guard let home = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { continue }
            if world.strictness != .extremelyStrict {
                guard world.queenFood >= Balance.foodWage else { continue }
                withdrawQueenFood(Balance.foodWage, for: .wage)
            } else {
                let homeID = world.houses[home].id
                let credits = world.foodWageCredits ?? []
                let eligible = world.houses.indices.filter { world.houses[$0].id != homeID }
                    .sorted { world.houses[$0].id < world.houses[$1].id }
                var donorStock = Dictionary(uniqueKeysWithValues: eligible.map { index in
                    let houseID = world.houses[index].id
                    let paidAsWage = credits.first(where: { $0.houseID == houseID })?.amount ?? 0
                    return (houseID, max(0, world.houses[index].food - paidAsWage))
                })
                guard eligible.reduce(0, { $0 + (donorStock[world.houses[$1].id] ?? 0) }) >= Balance.foodWage else { continue }
                let ranks = Set(eligible.map { donorStock[world.houses[$0].id] ?? 0 }).sorted(by: >)
                let donors = ranks.flatMap { rank -> [Int] in
                    var tied = eligible.filter { donorStock[world.houses[$0].id] == rank }
                    tied.shuffle(using: &world.rng)
                    return tied
                }
                var left = Balance.foodWage
                for donor in donors {
                    let donorID = world.houses[donor].id
                    let amount = min(left, donorStock[donorID] ?? 0)
                    world.houses[donor].food -= amount
                    donorStock[donorID, default: 0] -= amount
                    left -= amount
                }
            }
            let recipientHouseID = world.houses[home].id
            world.houses[home].food += Balance.foodWage
            var credits = world.foodWageCredits ?? []
            if let credit = credits.firstIndex(where: { $0.houseID == recipientHouseID }) {
                credits[credit].amount += Balance.foodWage
            } else {
                credits.append(.init(houseID: recipientHouseID, amount: Balance.foodWage))
            }
            world.foodWageCredits = credits
            var paidIDs = world.foodWagePaidIDs ?? []
            paidIDs.append(world.people[i].id)
            world.foodWagePaidIDs = paidIDs
            collectDeferredWageTax(for: world.people[i].id)
        }
        if world.queenDinnerPaidDay != world.day {
            if !queenFirst { feedQueen() }
            world.queenDinnerPaidDay = world.day
        }
        var prohibitions = world.foodWageProhibitions ?? []
        recordFoodWageProhibitions(&prohibitions, choicesFinalized: true)
        world.foodWageProhibitions = prohibitions
    }
}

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

    func assignJobs() {
        world.marketDay = nil
        let school = world.buildings.first { $0.type == .school }
        let children = world.people.filter { person in
            guard !person.isDead, person.kind == .child, let school,
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  let trip = route(house.position, school.position) else { return false }
            return trip.minutes <= Double(Balance.workStartMinute - Balance.departureMinute)
        }.map(\.id).sorted()
        // TODO(design): prioritise learning farming when a hungry adult lacks
        // any food-producing skill; specify learning demand and teacher choice.
        let learners = world.people.filter { person in
            guard !person.isDead, person.kind == .adult, let school,
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  let trip = route(house.position, school.position),
                  let back = route(school.position, house.position),
                  trip.minutes <= Double(Balance.workStartMinute - Balance.departureMinute),
                  Balance.schoolEndMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute else { return false }
            let needed = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            return house.food < needed && skill(person, .hunting) < Balance.minimumWorkSkill && skill(person, .farming) < Balance.minimumWorkSkill
        }.map(\.id).sorted()
        let teacherID = children.isEmpty && learners.isEmpty ? nil : world.people.filter { person in
            guard !person.isDead, person.kind == .adult, !learners.contains(person.id), let school,
                  let house = world.houses.first(where: { $0.id == person.homeID }),
                  let trip = route(house.position, school.position),
                  let back = route(school.position, house.position) else { return false }
            return trip.minutes <= Double(Balance.workStartMinute - Balance.departureMinute) &&
                Balance.schoolEndMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
        }.sorted {
            let a = skill($0, .teaching), b = skill($1, .teaching)
            return a == b ? $0.id < $1.id : a > b
        }.first?.id
        let pupils = Array((children + learners).prefix(Balance.studentsPerTeacher))
        // TODO(design): one seller per household; favor a worker without food
        // skills so the household can still produce food (D-405).
        var sellerIDs = Set<ID>()
        if let market = world.buildings.first(where: { $0.type == .market }) {
            for h in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
                guard marketOfferResource(h) != nil else { continue }
                let eligible = world.people.filter { person in
                    guard !person.isDead, person.kind == .adult, person.homeID == world.houses[h].id,
                          person.id != teacherID, !pupils.contains(person.id),
                          let out = route(world.houses[h].position, market.position),
                          let back = route(market.position, world.houses[h].position) else { return false }
                    return out.minutes <= Double(Balance.workStartMinute - Balance.departureMinute) &&
                        Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute
                }.sorted {
                    let a = max(skill($0, .hunting), skill($0, .farming))
                    let b = max(skill($1, .hunting), skill($1, .farming))
                    if a != b { return a < b }
                    let ta = skill($0, .trading), tb = skill($1, .trading)
                    return ta == tb ? $0.id < $1.id : ta > tb
                }
                if let seller = eligible.first { sellerIDs.insert(seller.id) }
            }
        }
        let kinds: [World.WorkKind] = [.wood, .iron, .stone, .hunting, .plant, .farm, .craftWood, .craftIron, .craftStone]
        for i in world.people.indices {
            world.people[i].job = nil
            world.people[i].journey = nil
            world.people[i].position = nil
            world.people[i].collectedToday = 0
            world.people[i].collectedKind = nil
            world.people[i].workedToday = false
            world.people[i].shoppedToday = false
        }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead,
                  let houseIndex = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { continue }
            let person = world.people[i], house = world.houses[houseIndex]
            if person.kind == .child {
                if teacherID != nil, pupils.contains(person.id), let school {
                    var student = World.Job(kind: .student, buildingID: school.id, skill: 0)
                    // TODO(design): pick the child's highest existing skill; ties
                    // follow the declared skill order until study choice is specified.
                    let accelerating = (world.acceleratedChildIDs ?? []).contains(person.id) || world.strictness == .extremelyStrict
                    // TODO(design): friendly children spread their studies across
                    // known skills; directed children focus on their highest skill.
                    let chosenSkills = person.skills.sorted {
                        if $0.level == $1.level { return $0.skill.rawValue < $1.skill.rawValue }
                        return accelerating ? $0.level > $1.level : $0.level < $1.level
                    }
                    student.studySkill = chosenSkills.first?.skill ?? .woodGathering
                    student.returnMinute = Balance.schoolEndMinute
                    world.people[i].job = student
                }
                continue
            }
            if teacherID != nil, pupils.contains(person.id), let school {
                var student = World.Job(kind: .student, buildingID: school.id, skill: 0)
                student.studySkill = .farming
                student.returnMinute = Balance.schoolEndMinute
                world.people[i].job = student
                continue
            }
            // D-387/D-394: the first teacher is the best available adult.
            if person.id == teacherID, let school, let trip = route(house.position, school.position),
               trip.minutes <= Double(Balance.workStartMinute - Balance.departureMinute),
               let back = route(school.position, house.position),
               Balance.schoolEndMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute {
                var teaching = World.Job(kind: .teacher, buildingID: school.id, skill: skill(person, .teaching))
                teaching.pupils = Array(pupils)
                teaching.returnMinute = Balance.schoolEndMinute
                world.people[i].job = teaching
                continue
            }
            if sellerIDs.contains(person.id), let market = world.buildings.first(where: { $0.type == .market }) {
                world.people[i].job = World.Job(kind: .market, buildingID: market.id,
                                                skill: max(Balance.minimumWorkSkill, skill(person, .trading)))
                continue
            }
            // TODO(design): use one day's remaining household need to flag
            // survival; rank by relevant skill, then seeded choice on ties.
            let needed = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            } * Balance.foodDemandDays
            let hungry = house.food < needed
            if !hungry, let project = world.firstMarketProject,
               !world.people.contains(where: { $0.job?.kind == .builder && $0.job?.buildingID == project.building.id }),
               skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill,
               let outward = route(house.position, project.building.position),
               let back = route(project.building.position, house.position),
               outward.minutes <= Double(Balance.workStartMinute - Balance.departureMinute),
               Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute {
                if project.needsRestartPayment {
                    world.queenSpent += Balance.firstMarketCost
                    world.queenSpentToday += Balance.firstMarketCost
                    world.firstMarketProject?.needsRestartPayment = false
                    world.firstMarketProject?.idleDays = 0
                }
                var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                job.returnMinute = Balance.dinnerMinute - Int(ceil(back.minutes))
                world.people[i].job = job
                continue
            }
            if !hungry,
               !world.people.contains(where: { $0.job?.kind == .builder && $0.job?.buildingID == world.constructionProject?.building.id }),
               let project = prepareConstruction(for: person),
               let outward = route(house.position, project.building.position),
               let back = route(project.building.position, house.position),
               outward.minutes <= Double(Balance.workStartMinute - Balance.departureMinute),
               Balance.workStartMinute + Int(ceil(back.minutes)) <= Balance.dinnerMinute {
                var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                job.returnMinute = Balance.dinnerMinute - Int(ceil(back.minutes))
                world.people[i].job = job
                continue
            }
            struct Candidate {
                let kind: World.WorkKind
                let building: World.Building?
                let score: Int
                let level: Int
            }
            var candidates: [Candidate] = []
            for kind in kinds {
                let level = skill(person, kind.skill)
                guard level >= Balance.minimumWorkSkill else { continue }
                if let object = kind.objectKind,
                   world.gatherables.filter({ $0.kind == object }).count < Balance.objectsPerWorkday { continue }
                let buildings = world.buildings.filter { building in
                    workplaceType(kind).contains(building.type) &&
                    (kind == .market || world.people.filter { $0.job?.buildingID == building.id && $0.job?.kind != .student }.count < Balance.workerCapacity(level: building.level))
                }
                let possible = kind == .plant ? [nil] : buildings.map { Optional($0) }
                for building in possible {
                    if let building {
                        guard let outward = route(house.position, building.position),
                              outward.minutes <= Double(Balance.workStartMinute - Balance.departureMinute),
                              route(building.position, house.position) != nil else { continue }
                    }
                    if kind == .market && marketOfferResource(houseIndex) == nil { continue }
                    if kind == .craftWood {
                        guard house.wood >= Balance.craftingInputPerWorker,
                              let building,
                              let output = WorkRules.output(.craft, effectiveSkill: level, buildingLevel: building.level,
                                  mainBuildingLevel: world.mainLevel),
                              level <= Balance.woodworkingNailThreshold || house.nails >= output else { continue }
                    }
                    if kind == .craftIron && house.iron < Balance.craftingInputPerWorker { continue }
                    if kind == .craftStone && house.stone < Balance.craftingInputPerWorker { continue }
                    let foodTask = kind == .hunting || kind == .plant || kind == .farm || kind == .market
                    // TODO(design): How often should the queen intervene and what
                    // material shortages count as village needs? Intervene each day
                    // above friendly and prioritize materials for a level-one build.
                    let intervenes = world.strictness != .friendly
                    let villageNeed = (kind == .wood && world.queenWood < Balance.constructionWoodPerLevel) ||
                        (kind == .iron && world.queenIron < Balance.constructionIronPerLevel) ||
                        (kind == .stone && world.queenStone < Balance.constructionMasonryPerLevel) ||
                        (kind == .craftWood && level >= Balance.fenceCraftMinimumSkill && farmItemDemand(.fence)) ||
                        (kind == .craftStone && level >= Balance.grindingStoneCraftMinimumSkill && farmItemDemand(.grindingStone))
                    let need: WorkRules.Need = hungry && foodTask ? .survival : (intervenes && villageNeed ? .village : .household)
                    let score = WorkRules.score(need, queenIntervenes: intervenes)
                    candidates.append(Candidate(kind: kind, building: building, score: score, level: level))
                }
            }
            guard let bestScore = candidates.map(\.score).max() else { continue }
            let scoreMatches = candidates.filter { $0.score == bestScore }
            let bestSkill = scoreMatches.map(\.level).max()!
            let tied = scoreMatches.filter { $0.level == bestSkill }.sorted {
                ($0.building?.id ?? 0) < ($1.building?.id ?? 0)
            }
            let chosen = tied[Int.random(in: tied.indices, using: &world.rng)]
            var job = World.Job(kind: chosen.kind, buildingID: chosen.building?.id, skill: chosen.level)
            if chosen.kind == .craftWood && chosen.level >= Balance.fenceCraftMinimumSkill && farmItemDemand(.fence) { job.productFarmItem = .fence }
            if chosen.kind == .craftStone && chosen.level >= Balance.grindingStoneCraftMinimumSkill && farmItemDemand(.grindingStone) { job.productFarmItem = .grindingStone }
            if chosen.kind == .craftIron {
                job.productTool = world.people.sorted(by: { $0.id < $1.id }).compactMap { person in
                    person.isDead ? nil : demandedTool(for: person)
                }.first { $0.minimumSkill <= chosen.level }
            }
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
                case .craftIron: world.houses[houseIndex].iron -= Balance.craftingInputPerWorker
                case .craftStone: world.houses[houseIndex].stone -= Balance.craftingInputPerWorker
                default: break
                }
            }
            world.people[i].job = job
        }
        // D-254/D-396: teacher before pupils, unless already at maximum.
        let order = world.people.indices.sorted { a, b in
            func priority(_ i: Int) -> Int {
                if world.people[i].job?.kind == .teacher && skill(world.people[i], .teaching) < Balance.maximumWorkSkill { return 0 }
                if world.people[i].job?.kind == .teacher { return 2 }
                return 1
            }
            let x = priority(a), y = priority(b)
            return x == y ? world.people[a].id < world.people[b].id : x < y
        }
        for i in order {
            guard let job = world.people[i].job else { continue }
            allocateTool(i, for: job.kind)
            let level = effectiveSkill(i, job: job.kind, actual: job.skill)
            world.people[i].job?.skill = level
            if job.kind == .farm, let building = world.buildings.first(where: { $0.id == job.buildingID }),
               let output = WorkRules.output(.farm, effectiveSkill: level, buildingLevel: building.level, mainBuildingLevel: world.mainLevel) {
                world.people[i].job?.output = output
            }
        }
    }

    func startJourneys() {
        prepareMarketDay()
        for i in world.people.indices where world.people[i].job != nil && !world.people[i].isDead {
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
              let kind = job.kind.objectKind, let radius = WorkRules.sightRadius(effectiveSkill: job.skill) else { return }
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
        // TODO(design): exploration heads towards the nearest not-yet-known
        // object; the exploration route/waypoint policy is not specified.
        let gathering = known.count >= Balance.objectsPerWorkday || world.people[i].collectedToday > 0
        let objects = gathering ? known : world.gatherables.filter { $0.kind == kind && !world.people[i].knownObjects.contains($0.id) }
        let candidates = objects.compactMap { object -> (World.Gatherable, GridRoute.Route)? in
            guard let outward = route(position, object.position), let back = route(object.position, home.position),
                  Double(world.minute) + outward.minutes + back.minutes + Double(Balance.gatheringMinutesPerObject) <= Double(Balance.dinnerMinute) else { return nil }
            return (object, outward)
        }.sorted { $0.1.minutes == $1.1.minutes ? $0.0.id < $1.0.id : $0.1.minutes < $1.1.minutes }
        guard let next = candidates.first else { send(i, to: home.position, purpose: .home); return }
        send(i, to: next.0.position, purpose: gathering ? .target : .exploration, target: next.0.id)
    }

    private func arriveHome(_ i: Int) {
        if let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) {
            let amount = world.people[i].carriedAmount
            switch world.people[i].carriedResource {
            case .food: world.houses[h].food += amount
            case .wood: world.houses[h].wood += amount
            case .iron: world.houses[h].iron += amount
            case .stone: world.houses[h].stone += amount
            case .luxury:
                // TODO(design): first craft product in each category is a
                // deterministic placeholder until product selection is defined.
                if let item = world.people[i].job?.productFarmItem { world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + Array(repeating: item, count: amount) }
                else if let tool = world.people[i].job?.productTool { world.houses[h].tools.append(contentsOf: repeatElement(tool, count: amount)) }
                else if world.people[i].job?.kind == .craftIron && (world.people[i].job?.skill ?? 0) >= Balance.nailsMinimumSkill { world.houses[h].nails += amount }
                else if world.people[i].job?.kind == .craftStone && (world.people[i].job?.skill ?? 0) >= Balance.brickCraftMinimumSkill { world.houses[h].bricks += amount }
                else { world.houses[h].goods += amount }
            case nil: break
            }
        }
        if let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) {
            world.houses[h].tools.append(contentsOf: world.people[i].carriedTools)
            world.houses[h].bricks += world.people[i].carriedBricks
        }
        world.people[i].carriedTools = []
        world.people[i].carriedBricks = 0
        world.people[i].carriedAmount = 0
        world.people[i].carriedResource = nil
        settleSeller(i)
        world.people[i].position = nil
        world.people[i].job?.finished = true
        beginFoodErrand(i)
    }

    private func collect(_ i: Int, id: ID) {
        guard let objectIndex = world.gatherables.firstIndex(where: { $0.id == id }),
              let job = world.people[i].job, let kind = job.kind.objectKind,
              world.gatherables[objectIndex].kind == kind else { return }
        world.gatherables.remove(at: objectIndex)
        for j in world.people.indices { world.people[j].knownObjects.removeAll { $0 == id } }
        if !world.collectedKinds.contains(kind) { world.collectedKinds.append(kind) }
        world.people[i].collectedToday += 1
        world.people[i].collectedKind = kind
        world.people[i].workedToday = true
        if let tool = toolKind(for: job.kind) { useTool(i, kind: tool) }
        world.people[i].carriedResource = kind.resource
        world.people[i].carriedAmount += kind.fullDayYield / Balance.objectsPerWorkday
        if world.rng.nextUnit() < Balance.chestChance,
           let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) {
            world.houses[h].budget += Balance.chestCoins
            emit(.gatheringChest, severity: .normal, person: world.people[i], count: Balance.chestCoins)
        }
    }

    func advanceWorkMinute() {
        var arrivals: [(Int, ID)] = []
        if world.minute == Balance.schoolEndMinute { completeSchool() }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, let job = world.people[i].job, !job.finished || world.people[i].journey != nil else { continue }
            if !job.finished, world.minute >= Balance.workStartMinute, world.people[i].journey == nil,
               let tool = toolKind(for: job.kind), tool != .pencil,
               (job.kind.objectKind != nil || world.buildings.contains(where: { $0.id == job.buildingID && $0.position == world.people[i].position })) {
                useTool(i, kind: tool)
            }
            if !job.finished && world.minute >= Balance.workStartMinute, job.kind.objectKind == nil,
               world.minute >= job.returnMinute,
               let home = world.houses.first(where: { $0.id == world.people[i].homeID }), world.people[i].journey == nil {
                if job.kind != .teacher && job.kind != .student {
                    if job.kind != .builder || world.people[i].position == world.firstMarketProject?.building.position || world.people[i].position == world.constructionProject?.building.position {
                        world.people[i].workedToday = true
                        if let tool = toolKind(for: job.kind) { useTool(i, kind: tool) }
                    }
                }
                if job.kind != .teacher && job.kind != .student && job.kind != .builder && job.kind != .market {
                    world.people[i].carriedResource = job.kind == .farm ? .food : .luxury
                    world.people[i].carriedAmount = job.output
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
                case .home: arriveHome(i)
                case .target: if let id = journey.targetID { arrivals.append((i, id)) }
                case .shopping: buyFood(i)
                case .eggs: if let coopID = journey.targetID { collectEggs(i, coopID: coopID) }
                case .workplace, .exploration: break
                }
            } else { world.people[i].journey = journey }
        }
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
        for index in pupils {
            guard let study = world.people[index].job?.studySkill else { continue }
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
            let previousLevel = world.people[index].skills[skillIndex].level
            while world.people[index].schoolProgress[progressIndex].progress >= Balance.schoolProgressPerLevel &&
                    world.people[index].skills[skillIndex].level < Balance.maximumWorkSkill {
                world.people[index].schoolProgress[progressIndex].progress -= Balance.schoolProgressPerLevel
                world.people[index].skills[skillIndex].level += 1
            }
            if world.people[index].skills[skillIndex].level >= Balance.maximumWorkSkill {
                world.people[index].schoolProgress[progressIndex].progress = 0
            }
            let newLevel = world.people[index].skills[skillIndex].level
            if newLevel > previousLevel {
                emit(.skillLevelUp, severity: .normal, person: world.people[index], count: newLevel, skill: study)
            }
            if world.people[index].kind == .child && newLevel >= Balance.adulthoodSkillLevel {
                world.people[index].kind = .adult
                world.people[index].wantsOwnHome = true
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

    func replenishObjects() {
        for kind in WorkRules.ObjectKind.allCases {
            let count = world.gatherables.filter { $0.kind == kind }.count
            let additions = WorkRules.replenishment(existing: count, collected: world.collectedKinds.contains(kind), rng: &world.rng) ?? 0
            for _ in 0..<additions {
                let position = StarterLayout.resourcePosition(ordinal: world.resourceOrdinal, rng: &world.rng)
                world.resourceOrdinal += 1
                world.gatherables.append(World.Gatherable(id: world.nextID, kind: kind, position: position))
                world.nextID += 1
            }
        }
        world.collectedKinds = []
    }

    func payWagesAndQueenDinner() {
        let queenFirst = world.strictness == .veryStrict || world.strictness == .extremelyStrict
        func feedQueen() { world.queenFood -= min(world.queenFood, Balance.queenFoodPerDay / Balance.mealsPerDay) }
        if queenFirst { feedQueen() }
        var recipients = world.people.indices.filter { index in
            let person = world.people[index]
            return !person.isDead && person.workedToday && (person.job?.kind == .teacher || person.job?.kind == .builder)
        }
        let ranks = Set(recipients.map { world.people[$0].missedMeals }).sorted(by: >)
        recipients = ranks.flatMap { rank -> [Int] in
            var group = recipients.filter { world.people[$0].missedMeals == rank }.sorted { world.people[$0].id < world.people[$1].id }
            group.shuffle(using: &world.rng)
            return group
        }
        var paid: [ID: Int] = [:]
        for i in recipients {
            guard let home = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { continue }
            if world.strictness != .extremelyStrict {
                guard world.queenFood >= Balance.foodWage else { continue }
                world.queenFood -= Balance.foodWage
            } else {
                let eligible = world.houses.indices.filter { $0 != home }
                func available(_ index: Int) -> Int {
                    max(0, world.houses[index].food - (paid[world.houses[index].id] ?? 0))
                }
                let ranks = Set(eligible.map { available($0) }).sorted(by: >)
                let donors = ranks.flatMap { rank -> [Int] in
                    var tied = eligible.filter { available($0) == rank }.sorted { world.houses[$0].id < world.houses[$1].id }
                    tied.shuffle(using: &world.rng)
                    return tied
                }
                guard donors.reduce(0, { $0 + available($1) }) >= Balance.foodWage else { continue }
                var left = Balance.foodWage
                for donor in donors {
                    let amount = min(left, available(donor))
                    world.houses[donor].food -= amount
                    left -= amount
                }
            }
            world.houses[home].food += Balance.foodWage
            paid[world.houses[home].id, default: 0] += Balance.foodWage
        }
        if !queenFirst { feedQueen() }
    }
}

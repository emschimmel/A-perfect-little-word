import Foundation

/// Codable simulation state. Construct a new village with a seed or restore it
/// using Codable; no UI snapshots are persisted as the source of truth.
public struct World: Codable, Sendable {
    struct Person: Codable, Sendable {
        var id: ID
        var name: String
        var sex: Sex
        var kind: WorkerKind
        var homeID: ID?
        var skills: [SkillLevel]
        var missedMeals = 0
        var isDead = false
        var knownObjects: [ID] = []
        var job: Job? = nil
        var journey: Journey? = nil
        var position: GridPoint? = nil
        var carriedResource: ResourceKind? = nil
        var carriedAmount = 0
        var carriedTools: [ToolKind] = []
        var carriedBricks = 0
        var carriedUpgradeWood: Int? = nil
        var carriedUpgradeIron: Int? = nil
        var carriedCraftStone: Int? = nil
        var carriedFarmItems: [FarmItem]? = nil
        var collectedToday = 0
        var collectedKind: WorkRules.ObjectKind? = nil
        var workedToday = false
        var toolAllocationDay: Int? = nil
        var slipDelayUntil: Int? = nil
        var shoppedToday = false
        var schoolProgress: [SkillProgress] = []
        var schoolDaysAttended: Int? = 0 // D-420; nil in older saves.
        var adultAbsentSince: Int? = nil
        var wantsOwnHome: Bool? = nil
        var queenTransferred: Bool? = nil
        var familyTransferFromHomeID: ID? = nil // D-418: prevent immediate transfer loops.
        var tools: [Tool] = []
    }

    struct SkillProgress: Codable, Sendable {
        var skill: Skill
        var progress: Int
    }

    struct House: Codable, Sendable {
        var id: ID
        var name: String
        var position: GridPoint
        var food: Int
        var budget: Int
        var level = Balance.starterLevel
        var wood = 0
        var iron = 0
        var stone = 0
        var goods = 0
        var nails = 0
        var bricks = 0
        var farmItems: [FarmItem]? = nil
        var tools: [ToolKind] = []
        var vacantSince: Int? = nil
        var appearance: BuildingAppearance? = nil
        var riskLevel: Int? = nil // D-417; nil in older saves means zero.
    }

    struct Building: Codable, Sendable {
        var id: ID
        var name: String
        var type: BuildingType
        var position: GridPoint
        var level = Balance.starterLevel
        var unusedDays = 0
        var craftSkillGains = 0
        var appearance: BuildingAppearance? = nil
    }

    enum WorkKind: String, Codable, Sendable {
        case wood, iron, stone, hunting, plant, farm, craftWood, craftIron, craftStone, teacher, student, builder, market, errand
        var skill: Skill {
            switch self {
            case .wood: return .woodGathering
            case .iron: return .ironGathering
            case .stone: return .stoneGathering
            case .hunting: return .hunting
            case .plant, .farm: return .farming
            case .craftWood: return .woodWorking
            case .craftIron: return .ironWorking
            case .craftStone: return .stoneWorking
            case .teacher, .student: return .teaching
            case .builder: return .buildingEfficiency
            case .market: return .trading
            case .errand: return .trading
            }
        }
        var objectKind: WorkRules.ObjectKind? {
            switch self {
            case .wood: return .tree
            case .iron: return .iron
            case .stone: return .stone
            case .hunting: return .wildAnimal
            case .plant: return .plant
            default: return nil
            }
        }
        var activity: WorkerActivity {
            switch self {
            case .wood: return .gatheringWood
            case .iron: return .gatheringIron
            case .stone: return .gatheringStone
            case .hunting: return .hunting
            case .plant: return .farming
            case .farm: return .farming
            case .craftWood: return .craftingWood
            case .craftIron: return .craftingIron
            case .craftStone: return .craftingStone
            case .teacher: return .teaching
            case .student: return .studying
            case .builder: return .building
            case .market: return .trading
            case .errand: return .buyingFood
            }
        }
    }

    struct Job: Codable, Sendable {
        var kind: WorkKind
        var buildingID: ID?
        var skill: Int
        var output: Int = 0
        var pupils: [ID] = []
        var studySkill: Skill? = nil
        var productTool: ToolKind? = nil
        var productFarmItem: FarmItem? = nil
        var finished = false
        var returnMinute = Balance.dinnerMinute
    }

    struct Journey: Codable, Sendable {
        enum Purpose: String, Codable, Sendable { case workplace, exploration, target, home, shopping, eggs }
        var purpose: Purpose
        var points: [GridPoint]
        var next = 1
        var remainingOnEdge = 0.0
        var targetID: ID? = nil
    }

    struct Gatherable: Codable, Sendable {
        var id: ID
        var kind: WorkRules.ObjectKind
        var position: GridPoint
    }

    var seed: UInt64
    var rng: SplitMix64
    var day = 1
    var minute = 0
    var nextID: ID = 1
    var villageName: String
    var queenName: String
    var main: Building
    var queenFood = Balance.startFoodMainBuilding
    var people: [Person]
    var houses: [House]
    var buildings: [Building]
    var gatherables: [Gatherable]
    var roads = StarterLayout.sorted(StarterLayout.roadCells)
    var squareCells = StarterLayout.sorted(StarterLayout.squareCells)
    var coops: [Coop] = []
    var coopScheduledDay = 0
    var cats: [Cat] = []
    var mice: [Mouse] = []
    var resourceOrdinal = Balance.initialObjectsPerKind * WorkRules.ObjectKind.allCases.count
    var collectedKinds: [WorkRules.ObjectKind] = []
    struct PendingChildMove: Codable, Sendable {
        var childID: ID
        var destinationID: ID
    }
    var lastFoodPrice: Int? = nil
    var acceleratedChildIDs: [ID]? = nil
    var brickLearnerID: ID? = nil // Obsolete since D-427 (drawn anew daily); kept so old saves decode.
    var generalRiskLevel: Int? = nil // D-417; nil in older saves means zero.
    var strictness: QueenStrictness = .friendly
    var pendingChildMoves: [PendingChildMove] = []
    var queenEarned = 0
    var queenSpent = 0
    var queenSpentToday = 0
    var queenWood = 0
    var queenIron = 0
    var queenStone = 0
    var queenGoods = 0
    var queenNails = 0
    var marketDay: MarketDay? = nil
    var firstMarketEligibleDay: Int? = 2 // D-388: initial food is tradable; starts next day.
    var firstMarketBuilt = false
    var firstMarketProject: MarketProject? = nil
    var constructionProject: ConstructionProject? = nil
    var deferredConstructionProject: ConstructionProject? = nil // D-421: paused without cancellation.
    var queenBricks = 0
    var queenFences = 0
    var queenGrindingStones = 0
    var queenTools: [ToolKind] = []
    var mainLevel = Balance.starterLevel
    var simulationError: String? = nil
    /// A simulation failure that requires intervention before advancing further.
    public var failure: String? { simulationError }
    var events: [GameEventView] = []
    var newEvents: [GameEventView] = []
    var gameOver = false

    /// Language chosen when the world was created (D-426); nil in old saves means English.
    var language: NameLanguage? = nil

    public init(seed: UInt64, language: NameLanguage = .english) {
        var random = SplitMix64(seed: seed)
        // All initial names are drawn without replacement across entity types (D-58/D-219).
        var names = ["Ada", "Bram", "Cora", "Daan", "Eira", "Freya", "Gijs", "Hugo",
                     "Iris", "Juno", "Kato", "Luna", "Mira", "Nora", "Odin", "Puck",
                     "Ravi", "Sofie", "Tara", "Vera", "Willem", "Yara", "Zora"]
        func name() -> String {
            names.remove(at: Int.random(in: names.indices, using: &random))
        }
        var id: ID = 1
        func allocateID() -> ID { defer { id += 1 }; return id }
        var usedBuildingNames = Set<String>()
        func buildingName(_ type: BuildingType) -> String {
            let picked = BuildingNames.pick(type: type, language: language, used: usedBuildingNames, rng: &random) ?? ""
            usedBuildingNames.insert(picked.lowercased())
            return picked
        }
        let villageName = name()
        let queenName = name()
        let main = Building(id: allocateID(), name: buildingName(.main), type: .main, position: StarterLayout.main)
        var houses = (1...2).map { index in
            House(id: allocateID(), name: buildingName(.house), position: StarterLayout.houses[index - 1],
                  food: 0,
                  budget: Balance.starterCoinsPerAdult * Balance.starterHouseCapacity)
        }
        let types: [BuildingType] = [.school, .woodGathererOffice, .ironGathererOffice,
                                     .stoneGathererOffice, .huntingOffice]
        let positions = [StarterLayout.school, StarterLayout.woodOffice, StarterLayout.ironOffice,
                         StarterLayout.stoneOffice, StarterLayout.huntingOffice]
        let buildings = types.enumerated().map { index, type in
            Building(id: allocateID(), name: buildingName(type), type: type, position: positions[index])
        }
        var trades: [Skill] = [.woodGathering, .ironGathering, .stoneGathering, .hunting]
        trades.shuffle(using: &random) // D-145
        var people: [Person] = []
        for house in houses {
            for sex in [Sex.male, .female] {
                let skill = trades.removeLast()
                let skills = [SkillLevel(skill: .buildingEfficiency, level: Balance.starterBuildingSkill),
                              SkillLevel(skill: skill, level: Balance.starterTradeSkill)]
                people.append(Person(id: allocateID(), name: name(), sex: sex, kind: .adult,
                                     homeID: house.id, skills: skills))
            }
        }
        for index in houses.indices { // D-429: resident count x daily need x days
            houses[index].food = people.filter { $0.homeID == houses[index].id }
                .reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) } * Balance.startFoodDaysPerHouse
        }
        var ordinal = 0
        var gatherables: [Gatherable] = []
        for kind in [WorkRules.ObjectKind.tree, .wildAnimal, .stone, .iron, .plant] {
            for _ in 0..<Balance.initialObjectsPerKind {
                let position = StarterLayout.resourcePosition(ordinal: ordinal, rng: &random)
                ordinal += 1
                gatherables.append(Gatherable(id: allocateID(), kind: kind, position: position))
            }
        }
        self.seed = seed
        self.language = language
        self.rng = random
        self.villageName = villageName
        self.queenName = queenName
        self.main = main
        self.houses = houses
        self.buildings = buildings
        self.gatherables = gatherables
        self.people = people
        // D-395: one centrally located starter coop. Use a vacant anchor.
        let coopPosition = StarterLayout.coop
        let coop = Building(id: allocateID(), name: buildingName(.chickenCoop), type: .chickenCoop, position: coopPosition)
        self.buildings.append(coop)
        var birds: [Chicken] = []
        for index in 0...Balance.coopStarterHens {
            birds.append(Chicken(id: allocateID(), name: name(), kind: index == 0 ? .rooster : .hen))
        }
        self.coops = [Coop(buildingID: coop.id, animals: birds)]
        self.cats = houses.map { house in
            Cat(id: allocateID(), name: name(), homeID: house.id, position: house.position)
        }
        self.rng = random
        self.nextID = id
    }

    /// Finds a free road-frontage site for a new house or workplace (D-406).
    /// Construction is responsible for reserving this site before starting work.
    func newBuildingPosition() -> GridPoint? {
        var occupied = StarterLayout.waterCells.union([main.position] + houses.map(\.position) + buildings.map(\.position) + gatherables.map(\.position))
        if let project = firstMarketProject { occupied.insert(project.building.position) }
        if let project = constructionProject, project.isNew { occupied.insert(project.building.position) }
        if let project = deferredConstructionProject, project.isNew { occupied.insert(project.building.position) }
        return StarterLayout.buildingPosition(seed: seed, roads: Set(roads), occupied: occupied)
    }

    /// Minutes per remaining route step and the walked fraction of the first step (derived, not saved).
    func routeTimes(_ journey: Journey?) -> (progress: Double, steps: [Double]) {
        guard let journey, journey.next >= 1, journey.next < journey.points.count else { return (0, []) }
        let points = Array(journey.points[(journey.next - 1)...])
        let steps = zip(points, points.dropFirst()).map { a, b -> Double in
            let length = a.x != b.x && a.y != b.y ? 2.0.squareRoot() : 1.0
            let road = roads.contains(a) && roads.contains(b) ? Balance.roadTravelMultiplier : 1.0
            return length * Balance.walkingMinutesPerHouseWidth * road
        }
        let progress = journey.remainingOnEdge > 0 ? min(max(1 - journey.remainingOnEdge / steps[0], 0), 0.999999) : 0
        return (progress, steps)
    }

    /// Derived animal positions and walking data (D-428); animals never use the road bonus.
    func animalViews() -> [AnimalView] {
        func timing(_ journey: AnimalJourney?, speed: Double) -> (route: [GridPoint], progress: Double, steps: [Double]) {
            guard let journey, journey.next >= 1, journey.next < journey.points.count else { return ([], 0, []) }
            let points = Array(journey.points[(journey.next - 1)...])
            let steps = zip(points, points.dropFirst()).map { a, b -> Double in
                (a.x != b.x && a.y != b.y ? 2.0.squareRoot() : 1.0) * Balance.walkingMinutesPerHouseWidth * speed
            }
            let progress = journey.remaining > 0 ? min(max(1 - journey.remaining / steps[0], 0), 0.999999) : 0
            return (points, progress, steps)
        }
        var views: [AnimalView] = []
        for cat in cats.sorted(by: { $0.id < $1.id }) {
            let t = timing(cat.journey, speed: 1)
            views.append(AnimalView(id: cat.id, name: cat.name, kind: .cat, position: cat.position, route: t.route, routeProgress: t.progress, routeStepMinutes: t.steps))
        }
        for mouse in mice.sorted(by: { $0.id < $1.id }) {
            let t = timing(mouse.journey, speed: Balance.mouseSpeedFactor)
            views.append(AnimalView(id: mouse.id, name: nil, kind: .mouse, position: mouse.position, route: t.route, routeProgress: t.progress, routeStepMinutes: t.steps))
        }
        for coop in coops {
            for bird in coop.animals.sorted(by: { $0.id < $1.id }) {
                guard let group = coop.foragingGroups?.first(where: { $0.animalIDs.contains(bird.id) }) else { continue }
                let kind: AnimalKind = bird.kind == .rooster ? .rooster : (bird.kind == .hen ? .hen : .chick)
                var route: [GridPoint] = [], progress = 0.0, steps: [Double] = []
                if let from = group.movedFrom, let at = group.movedAtMinute, minute - at < 1, from != group.position {
                    let step = (from.x != group.position.x && from.y != group.position.y ? 2.0.squareRoot() : 1.0) * Balance.walkingMinutesPerHouseWidth
                    route = [from, group.position]; steps = [step]; progress = 0
                }
                views.append(AnimalView(id: bird.id, name: bird.name, kind: kind, position: route.first ?? group.position, route: route, routeProgress: progress, routeStepMinutes: steps))
            }
        }
        return views
    }

    func effectiveRisk(for house: House) -> Double {
        let step = QueenStrictness.allCases.firstIndex(of: strictness) ?? 0
        let weighted = (generalRiskLevel ?? 0) * Balance.riskGeneralWeights[step] +
            (house.riskLevel ?? 0) * Balance.riskHouseholdWeights[step]
        return Double(weighted) / Double(Balance.riskWeightScale)
    }

    func riskEffect(for house: House) -> Double {
        let risk = effectiveRisk(for: house)
        return risk * risk * risk / (Balance.riskEffectReference * Balance.riskEffectReference)
    }

    /// Arrays are stable: workers and houses by name then ID; buildings by ID.
    /// `newEvents` contains events produced by the most recent advance call.
    public func snapshot() -> WorldSnapshot {
        let conditions = WorldCalendar.conditions(seed: seed, day: day, minute: minute)
        let season = WorldCalendar.season(day: day)
        let appearance = BuildingAppearance(wallColorHex: "#c9a27a", roofColorHex: "#8b3a2f", layoutIndex: 0)
        let houseViews: [HouseView] = houses.map { house -> HouseView in
            let residents: [Person] = people.filter { !$0.isDead && $0.homeID == house.id }.sorted { $0.id < $1.id }
            let residentIDs: [ID] = residents.map { $0.id }
            let residentNames: [String] = residents.map { $0.name }
            let adultCount = residents.filter { $0.kind == WorkerKind.adult }.count
            let starving = residents.contains { $0.missedMeals > 0 }
            let inventory = [ResourceAmount(resource: .food, amount: house.food),
                             ResourceAmount(resource: .wood, amount: house.wood),
                             ResourceAmount(resource: .iron, amount: house.iron),
                             ResourceAmount(resource: .stone, amount: house.stone),
                             ResourceAmount(resource: .luxury, amount: house.goods + house.nails + house.bricks + house.tools.count + (house.farmItems?.count ?? 0))]
            return HouseView(id: house.id, name: house.name, level: house.level,
                capacity: Balance.houseCapacity(level: house.level), residentIDs: residentIDs,
                residentNames: residentNames, householdBudget: house.budget,
                inventory: inventory, taxPerDay: adultCount * Balance.starterHousingTaxPerAdult,
                isStarving: starving, riskLevel: house.riskLevel ?? 0, effectiveRisk: effectiveRisk(for: house), position: house.position, appearance: house.appearance ?? appearance)
        }.sorted { $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name }
        let workerViews: [WorkerView] = people.map { person -> WorkerView in
            let home: House? = houses.first { $0.id == person.homeID }
            let age: Int? = person.kind == .child ? (person.skills.map { $0.level }.max() ?? 0) : nil
            let activity: WorkerActivity = person.isDead ? .dead : (person.journey?.purpose == .shopping || (person.shoppedToday && person.journey?.purpose == .home) ? .buyingFood : (person.job?.finished == false ? person.job!.kind.activity : .idle))
            let workplace = buildings.first { $0.id == person.job?.buildingID }
            let insideWorkplace = person.journey == nil && person.position != nil && person.position == workplace?.position &&
                ![BuildingType.farmPlants, .farmAnimals, .market].contains(where: { $0 == workplace?.type })
            let outdoors = person.position != nil && !person.isDead && !insideWorkplace
            let routeTiming = person.isDead ? (progress: 0.0, steps: [Double]()) : routeTimes(person.journey)
            let homeID: ID? = person.isDead ? nil : home?.id
            let homeName: String? = person.isDead ? nil : home?.name
            return WorkerView(id: person.id, name: person.name, sex: person.sex, kind: person.kind,
                age: age, isDead: person.isDead, activity: activity,
                activityText: person.isDead ? "Died" : (activity == .idle ? "Idle" : activity.rawValue), skills: person.skills,
                homeID: homeID, homeName: homeName,
                workplaceID: person.isDead ? nil : workplace?.id, workplaceName: person.isDead ? nil : workplace?.name,
                studyingSkill: person.job?.kind == .student ? person.job?.studySkill : nil, earnedYesterday: nil,
                position: outdoors ? person.position : nil, destination: person.isDead ? nil : person.journey?.points.last,
                route: person.isDead ? [] : person.journey.map { journey in
                    Array(journey.points[max(0, journey.next - 1)...])
                } ?? [],
                insideBuildingID: outdoors ? nil : (insideWorkplace ? workplace?.id : homeID),
                knownObjectCount: person.knownObjects.count,
                hasUmbrella: outdoors && (conditions.weather == .rain || conditions.weather == .storm),
                isTanned: outdoors && conditions.weather == .heatwave,
                routeProgress: routeTiming.progress, routeStepMinutes: routeTiming.steps,
                isRouteDelayed: routeTiming.steps.isEmpty ? false : (person.slipDelayUntil.map { (day - 1) * Balance.minutesPerDay + minute < $0 } ?? false))
        }.sorted { $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name }
        let buildingViews = buildings.sorted { $0.id < $1.id }.map { building in
            let assigned = people.filter { !$0.isDead && $0.job?.buildingID == building.id && $0.job?.finished == false && $0.job?.kind != .student }.map(\.id)
            return BuildingView(id: building.id, name: building.name, type: building.type, level: building.level,
                status: (constructionProject?.building.id == building.id || deferredConstructionProject?.building.id == building.id) ? .upgrading : (assigned.isEmpty ? .idle : .active), assignedWorkerIDs: assigned, workerCapacity: Balance.workerCapacity(level: building.level),
                upgradeProgress: nil, upgradeTargetLevel: nil, position: building.position, appearance: building.appearance ?? BuildingAppearance(wallColorHex: appearance.wallColorHex, roofColorHex: building.type == .market ? nil : appearance.roofColorHex, layoutIndex: appearance.layoutIndex))
        }
        let seasonView = SeasonView(season: season, dayInSeason: WorldCalendar.dayInSeason(day: day),
            weather: conditions.weather, temperatureCelsius: conditions.temperature, slipChance: conditions.slipChance,
            hasSnowCover: season == .winter, isPondFrozen: season == .winter,
            hasFallenLeaves: season == .autumn, hasBirdNests: season == .spring,
            hasPondSwimmers: season == .summer, babyAnimalBoost: season == .spring)
        // Court animation and staffing are outside this first simulation slice.
        let castle = CastleView(id: main.id, name: main.name, level: mainLevel, position: main.position, bridge: .closed, bridgeMinutesLeft: 0, queenRoom: .throneRoom,
            queenActivityText: "At home", queenTargetBuildingID: nil,
            rooms: CastleRoom.allCases.map { CastleRoomView(room: $0, staff: [], chestCount: 0) },
            jester: nil, appearance: main.appearance ?? appearance)
        return WorldSnapshot(schemaVersion: 12, generalRiskLevel: generalRiskLevel ?? 0, day: day,
            dayProgress: Double(minute) / Double(Balance.minutesPerDay), isPaused: false, speed: 1,
            season: seasonView, roads: StarterLayout.sorted(Set(roads)), squareCells: StarterLayout.sorted(Set(squareCells)), workers: workerViews, houses: houseViews, buildings: buildingViews,
            castle: castle, queen: QueenView(name: queenName, mainBuildingLevel: mainLevel,
                moneySpentTotal: queenSpent, moneyEarnedTotal: queenEarned, spentToday: queenSpentToday, food: queenFood, strictness: strictness),
            market: buildings.first { $0.type == .market }.map { market in
                // Offers belong to the trading market (marketDay.buildingID); other markets have no offers.
                let day = marketDay?.buildingID == market.id ? marketDay : nil
                return MarketView(id: market.id, buildingID: market.id, prices: day?.offers.map {
                    ItemPrice(item: $0.resource.rawValue, price: $0.price)
                } ?? [], workerIDs: day?.offers.map(\.sellerID) ?? [],
                    isOpen: day != nil && minute >= Balance.workStartMinute && minute < (day?.closeMinute ?? 0), unusedDays: market.unusedDays,
                    stalls: (0..<Balance.marketOfferSlots).map { index in
                        let offer = day?.offers.first { $0.stall == index }
                        return MarketStallView(index: index,
                            priorityKind: index < Balance.marketPriorityKinds.count ? Balance.marketPriorityKinds[index] : nil,
                            sellerID: offer?.sellerID, item: offer.map { $0.tool?.rawValue ?? $0.farmItem?.rawValue ?? $0.resource.rawValue },
                            price: offer?.price)
                    })
            }, school: buildings.first { $0.type == .school }.map {
                let schoolID = $0.id
                let teachers = people.filter { !$0.isDead && $0.job?.kind == .teacher && $0.job?.buildingID == schoolID && $0.job?.finished == false }.map(\.id)
                let pupils = people.filter { !$0.isDead && $0.job?.kind == .student && $0.job?.buildingID == schoolID && $0.job?.finished == false }.map(\.id)
                return SchoolView(buildingID: schoolID, teacherIDs: teachers, pupilIDs: pupils,
                    isInSession: minute >= Balance.workStartMinute && minute < Balance.schoolEndMinute && !teachers.isEmpty && !pupils.isEmpty,
                    playgroundIDs: [])
            }, coops: coops.map { coop in
                CoopView(id: coop.buildingID, buildingID: coop.buildingID,
                    animals: coop.animals.map { bird in
                        CoopAnimalView(name: bird.name, isRooster: bird.kind == .rooster,
                            isChick: bird.kind == .chick,
                            motherName: coop.animals.first { $0.id == bird.motherID }?.name,
                            isBroody: coop.eggs.contains { $0.broodyHenID == bird.id })
                    }, eggsUncollected: coop.eggs.count,
                    broodyDaysLeft: coop.eggs.compactMap { $0.hatchDay }.map { max(0, $0 - day) }.min() ?? 0)
            }, animals: animalViews(), resourceTotals: ResourceKind.allCases.map { kind in
                ResourceAmount(resource: kind, amount: (marketDay?.offers.filter { $0.resource == kind }.reduce(0) { $0 + $1.remaining } ?? 0) + (kind == .food ? (marketDay?.queenFood ?? 0) : (kind == .wood ? (marketDay?.queenWood ?? 0) : (kind == .iron ? (marketDay?.queenIron ?? 0) : (kind == .stone ? (marketDay?.queenStone ?? 0) : (kind == .luxury ? ((marketDay?.queenTools.count ?? 0) + (marketDay?.queenBricks ?? 0) + (marketDay?.queenFarmItems?.count ?? 0)) : 0))))) + people.reduce(0) { $0 + ($1.carriedResource == kind ? $1.carriedAmount : 0) + (kind == .wood ? ($1.carriedUpgradeWood ?? 0) : 0) + (kind == .iron ? ($1.carriedUpgradeIron ?? 0) : 0) + (kind == .stone ? ($1.carriedCraftStone ?? 0) : 0) + (kind == .luxury ? $1.tools.count + $1.carriedTools.count + $1.carriedBricks + ($1.carriedFarmItems?.count ?? 0) : 0) } + houses.reduce(kind == .food ? queenFood : (kind == .wood ? queenWood : (kind == .iron ? queenIron : (kind == .stone ? queenStone : (kind == .luxury ? queenGoods + queenNails + queenBricks + queenFences + queenGrindingStones + queenTools.count : 0))))) { total, house in
                    switch kind {
                    case .food: return total + house.food
                    case .wood: return total + house.wood
                    case .iron: return total + house.iron
                    case .stone: return total + house.stone
                    case .luxury: return total + house.goods + house.nails + house.bricks + house.tools.count + (house.farmItems?.count ?? 0)
                    }
                })
            }, newEvents: newEvents, latestEventID: events.last?.id ?? 0, isGameOver: gameOver, savedAt: nil)
    }
}

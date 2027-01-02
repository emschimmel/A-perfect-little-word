//
//  MockWorldSnapshot.swift
//  GameCore
//
// Mock snapshot for contract schemaVersion 99; illustrative village data.
//

import Foundation

public enum MockWorldSnapshot {
    public static func make() -> WorldSnapshot {
        let wall = BuildingAppearance(wallColorHex: "#c9a27a", roofColorHex: "#8b3a2f", layoutIndex: 0)

        func worker(_ id: ID, _ name: String, _ sex: Sex, _ kind: WorkerKind, _ activity: WorkerActivity,
                    _ text: String, home: ID, homeName: String, skills: [SkillLevel],
                    atSchool: Bool = false, study: Skill? = nil, mood: MoodView? = .neutral,
                    parents: [ID]? = nil, familyHome: ID? = nil, adoptiveHome: ID? = nil,
                    constructionTargetName: String? = nil,
                    craftingProduct: VisitorItemKind? = nil) -> WorkerView {
            WorkerView(id: id, name: name, sex: sex, kind: kind, age: kind == .child ? skills.map(\.level).max() : nil,
                       isDead: false, activity: activity, activityText: text, skills: skills,
                       homeID: home, homeName: homeName, workplaceID: atSchool ? 105 : nil, workplaceName: nil,
                       studyingSkill: study, earnedYesterday: nil, position: nil, destination: nil, route: [],
                       insideBuildingID: atSchool ? 105 : home, knownObjectCount: 0, hasUmbrella: false, isTanned: false,
                       routeProgress: 0, routeStepMinutes: [], isRouteDelayed: false, isPregnant: false,
                       skillProgressStorage: SkillProgressView.legacyViews(skills).map {
                           SkillProgressView(skill: $0.skill, level: $0.level,
                                             currentXP: $0.nextLevelXP == nil ? 0 : 2.5,
                                             nextLevelXP: $0.nextLevelXP)
                       }, mood: mood, knownParentIDs: parents, knownFamilyHomeID: familyHome,
                       knownAdoptiveHomeID: adoptiveHome, fairSouvenir: id == 4 ? .balloon : nil,
                       constructionTargetName: constructionTargetName, craftingProduct: craftingProduct)
        }

        let workers = [
            worker(1, "Tom", .male, .adult, .craftingWood, "Crafting wood", home: 1, homeName: "Huis Eik",
                   skills: [SkillLevel(skill: .woodWorking, level: 10)], mood: .happy,
                   craftingProduct: .woodDecoration),
            worker(2, "Sara", .female, .adult, .teaching, "Teaching", home: 1, homeName: "Huis Eik",
                   skills: [SkillLevel(skill: .ironGathering, level: 10), SkillLevel(skill: .trading, level: 3)],
                   atSchool: true, mood: .neutral),
            worker(3, "Mo", .male, .adult, .building, "Building", home: 2, homeName: "Huis Berk",
                   skills: [SkillLevel(skill: .buildingEfficiency, level: 20)], mood: .angry,
                   constructionTargetName: "Huis Berk"),
            worker(4, "Lina", .female, .child, .studying, "Studying wood gathering", home: 2, homeName: "Huis Berk",
                   skills: [SkillLevel(skill: .woodGathering, level: 2), SkillLevel(skill: .cooking, level: 1)], atSchool: true, study: .cooking, parents: [3], familyHome: 2),
        ]

        var houses = [
            HouseView(id: 1, name: "Huis Eik", level: 1, capacity: 2, residentIDs: [1, 2],
                      residentNames: ["Tom", "Sara"], householdBudget: 120,
                      inventory: [ResourceAmount(resource: .wood, amount: 20), ResourceAmount(resource: .food, amount: 30)],
                      taxPerDay: 0, isStarving: false, riskLevel: 0, effectiveRisk: 0, position: StarterLayout.houses[0], appearance: wall,
                      catNames: ["Mimi"], catCount: 1, occupiedDays: 0, emptyDays: nil,
                      collectedToday: [ResourceAmount(resource: .wood, amount: 10)],
                      birthConsideration: BirthConsideration(freeSlots: 0, adultWomen: 1, hasAdultMale: true, children: 0, foodAvailable: 30, foodRequired: 25, riskEffect: 0,
                          scenarios: [BirthConsiderationScenario(strictness: .friendly, blockers: [.noSpace], chance: nil)],
                          reservedSlots: 0, eligibleWomen: 1),
                      missingVisitorItemKinds: VisitorItemKind.allCases.filter { $0 != .wood && $0 != .food && $0 != .wool },
                      visitorHouseStock: VisitorHouseStock(amounts: [.init(kind: .food, quantity: 30), .init(kind: .wood, quantity: 20), .init(kind: .furniture, quantity: 2)], unidentifiedGoods: 0,
                          foodInventory: FoodInventory(amounts: [
                              .init(kind: .milk, quantity: 10), .init(kind: .eggs, quantity: 10),
                              .init(kind: .chickenLegs, quantity: 10),
                          ]), craftedAmounts: [.init(subtype: .chair, quantity: 1), .init(subtype: .table, quantity: 1)])),
            HouseView(id: 2, name: "Huis Berk", level: 1, capacity: 2, residentIDs: [3, 4],
                      residentNames: ["Mo", "Lina"], householdBudget: 90,
                      inventory: [ResourceAmount(resource: .wood, amount: 10), ResourceAmount(resource: .food, amount: 30)],
                      taxPerDay: 0, isStarving: false, riskLevel: 0, effectiveRisk: 0, position: StarterLayout.houses[1], appearance: wall,
                      catNames: [], catCount: 0, occupiedDays: 0, emptyDays: nil, collectedToday: [],
                      birthConsideration: BirthConsideration(freeSlots: 0, adultWomen: 0, hasAdultMale: true, children: 1, foodAvailable: 30, foodRequired: 20, riskEffect: 0,
                          scenarios: [BirthConsiderationScenario(strictness: .friendly, blockers: [.noAdultWoman, .noSpace], chance: nil)],
                          reservedSlots: 0, eligibleWomen: 0),
                      missingVisitorItemKinds: VisitorItemKind.allCases.filter { $0 != .wood && $0 != .food && $0 != .wool },
                      visitorHouseStock: VisitorHouseStock(amounts: [.init(kind: .food, quantity: 30), .init(kind: .wood, quantity: 10)], unidentifiedGoods: 0,
                          foodInventory: FoodInventory(amounts: [
                              .init(kind: .meat, quantity: 20), .init(kind: .vegetables, quantity: 10),
                          ]), craftedAmounts: [])),
        ]
        for index in houses.indices {
            houses[index].riskInfluence = RiskInfluenceView(village: 0.33, household: 0.50, queen: 0.17)
        }
        houses[1].riskInfluence = RiskInfluenceView(village: 0.31, household: 0.52, queen: 0.17)

        let buildings = [
            BuildingView(id: 101, name: nil, type: .woodGathererOffice, level: 1, status: .active,
                         assignedWorkerIDs: [1], workerCapacity: 1, upgradeProgress: nil, upgradeTargetLevel: nil,
                         position: StarterLayout.woodOffice, appearance: wall,
                         consecutiveIdleDays: 0, consecutiveActiveDays: 1, hasWorkedToday: true,
                         producedToday: [ResourceAmount(resource: .wood, amount: 10)]),
            BuildingView(id: 105, name: nil, type: .school, level: 1, status: .active,
                         assignedWorkerIDs: [2], workerCapacity: 1, upgradeProgress: nil, upgradeTargetLevel: nil,
                         position: StarterLayout.school, appearance: wall,
                         consecutiveIdleDays: 0, consecutiveActiveDays: 1, hasWorkedToday: true, producedToday: []),
            BuildingView(id: 106, name: "Example Farm", type: .farmPlants, level: 1, status: .idle,
                         assignedWorkerIDs: [], workerCapacity: 1, upgradeProgress: nil, upgradeTargetLevel: nil,
                         position: StarterLayout.stoneOffice, appearance: wall, farmType: .grain, farmStock: 3,
                         farmFoodInventory: FoodInventory(amounts: [.init(kind: .bread, quantity: 3)])),
            BuildingView(id: 107, name: "Market", type: .market, level: 1, status: .idle,
                         assignedWorkerIDs: [], workerCapacity: 0, upgradeProgress: nil,
                         upgradeTargetLevel: nil, position: GridPoint(x: 9, y: 13), appearance: wall),
            BuildingView(id: 301, name: nil, type: .chickenCoop, level: 1, status: .active,
                         assignedWorkerIDs: [], workerCapacity: 0, upgradeProgress: nil, upgradeTargetLevel: nil,
                         position: StarterLayout.coop, appearance: wall,
                         consecutiveIdleDays: nil, consecutiveActiveDays: nil, hasWorkedToday: nil, producedToday: nil),
        ]

        let castle = CastleView(
            id: 100, name: "Castle Overthinking", level: 1, position: StarterLayout.main, bridge: .closed, bridgeMinutesLeft: 0, queenRoom: .throneRoom,
            queenActivityText: "Sitting on the throne", queenTargetBuildingID: nil,
            rooms: [
                CastleRoomView(room: .kitchen, staff: [CastleStaffView(role: .chef, count: 3)], chestCount: 0),
                CastleRoomView(room: .dungeon, staff: [CastleStaffView(role: .prisoner, count: 2)], chestCount: 0),
                CastleRoomView(room: .treasury, staff: [], chestCount: 2),
                CastleRoomView(room: .staffQuarters, staff: [
                    CastleStaffView(role: .guardDuty, count: 4), CastleStaffView(role: .servant, count: 3),
                ], chestCount: 0),
            ],
            jester: JesterView(room: .throneRoom, animation: .juggling, cycleIndex: 0, minutesIntoCycle: 5),
            stable: CastleStableView(id: 100, name: "Castle Stable", horses: [
                CastleHorseView(id: 510, homeStall: 1, location: .stable),
                CastleHorseView(id: 511, homeStall: 2, location: .stable),
                CastleHorseView(id: 512, homeStall: 3, location: .stable),
            ], keeper: CastleKeeperView(id: 513, name: "Paardenverzorger", role: .horseGroom,
                location: .stable, bedroomRoom: .staffQuarters)),
            appearance: wall, carriagePosition: StarterLayout.main)

        var snapshot = WorldSnapshot(
            schemaVersion: 99, villageName: "Wobbleton", queenGoodMood: true, immigrationEnabled: false,
            generalRiskLevel: 0, day: 1, dayProgress: 10.0 / 24, isPaused: false, speed: 1,
            season: SeasonView(season: .summer, dayInSeason: 1, weather: .sunny, temperatureCelsius: 20,
                               slipChance: 0, hasSnowCover: false, isPondFrozen: false, hasFallenLeaves: false,
                               hasBirdNests: false, hasPondSwimmers: true, babyAnimalBoost: false),
            roads: StarterLayout.sorted(StarterLayout.starterRoads.union(
                (18...25).map { GridPoint(x: 13, y: $0) }
            )),
            squareCells: StarterLayout.sorted(StarterLayout.starterSquareCells),
            workers: workers, houses: houses, buildings: buildings, castle: castle,
            queen: QueenView(name: "Koningin", mood: .happy, mainBuildingLevel: 1,
                             moneySpentTotal: 0, moneyEarnedTotal: 0, spentToday: 0, food: 100,
                             strictness: .friendly),
            markets: [MarketView(id: 107, buildingID: 107, prices: [], workerIDs: [],
                                 isOpen: false, unusedDays: 0,
                                 stalls: (0..<10).map {
                                     MarketStallView(index: $0, priorityKind: nil, sellerID: nil,
                                                     item: nil, price: nil)
                                 })],
            school: SchoolView(buildingID: 105, teacherIDs: [2], pupilIDs: [4], isInSession: true, playgroundIDs: []),
            coops: [CoopView(id: 301, buildingID: 301, animals: [
                CoopAnimalView(name: "Karel", isRooster: true, isChick: false, motherName: nil, isBroody: false, id: 302, isLaying: false, broodyEggCount: 0),
                CoopAnimalView(name: "Tok", isRooster: false, isChick: false, motherName: nil, isBroody: false, id: 303, isLaying: false, broodyEggCount: 0),
                CoopAnimalView(name: "Piep", isRooster: false, isChick: false, motherName: nil, isBroody: false, id: 304, isLaying: false, broodyEggCount: 0),
                CoopAnimalView(name: "Veer", isRooster: false, isChick: false, motherName: nil, isBroody: false, id: 305, isLaying: false, broodyEggCount: 0),
                CoopAnimalView(name: "Kip", isRooster: false, isChick: false, motherName: nil, isBroody: false, id: 306, isLaying: false, broodyEggCount: 0),
            ], eggsUncollected: 0, broodyDaysLeft: 0, eggsLaidToday: 0, eggsIncubating: 0,
                foodStock: 0, foodInventory: FoodInventory())],
            animals: [
                AnimalView(id: 401, name: "Mimi", kind: .cat, position: GridPoint(x: 1, y: 1),
                           route: [], routeProgress: 0, routeStepMinutes: [], homeID: 1),
                AnimalView(id: 402, name: nil, kind: .mouse, position: GridPoint(x: 3, y: 3), route: [], routeProgress: 0, routeStepMinutes: []),
                AnimalView(id: 302, name: "Karel", kind: .rooster, position: StarterLayout.coop, route: [], routeProgress: 0, routeStepMinutes: [], chickenGroupLeaderID: 302),
                AnimalView(id: 303, name: "Tok", kind: .hen, position: StarterLayout.coop, route: [], routeProgress: 0, routeStepMinutes: [], chickenGroupLeaderID: 302),
            ],
            gatherables: [
                GatherableView(id: 501, kind: .tree, position: GridPoint(x: -8, y: -7), treeKind: .apple, bearsFruit: true),
                GatherableView(id: 502, kind: .iron, position: GridPoint(x: 8, y: -7)),
                GatherableView(id: 503, kind: .stone, position: GridPoint(x: 9, y: -6)),
                GatherableView(id: 504, kind: .wildAnimal, position: GridPoint(x: -9, y: 7)),
                GatherableView(id: 505, kind: .plant, position: GridPoint(x: 25, y: 7)),
            ],
            trainStation: TrainStationView(
                id: 108, position: GridPoint(x: 13, y: 26), appearance: wall
            ),
            busService: BusServiceView(station: GridPoint(x: 19, y: 19),
                stationRoad: GridPoint(x: 18, y: 19),
                stops: [
                    BusStopView(buildingID: 1, road: GridPoint(x: 10, y: 10), offsetX: 0, offsetY: 1),
                    BusStopView(buildingID: 2, road: GridPoint(x: 15, y: 10), offsetX: 0, offsetY: 1),
                    BusStopView(buildingID: 105, road: GridPoint(x: 8, y: 12), offsetX: 1, offsetY: 0),
                    BusStopView(buildingID: 106, road: GridPoint(x: 17, y: 15), offsetX: -1, offsetY: 0),
                    BusStopView(buildingID: 107, road: GridPoint(x: 7, y: 13), offsetX: -1, offsetY: 0),
                    BusStopView(buildingID: 108, road: GridPoint(x: 13, y: 25), offsetX: 0, offsetY: 1)
                ], position: GridPoint(x: 19, y: 19), route: [], routeProgress: 0,
                routeStepMinutes: [], waitingMinutes: 0, passengerIDs: [],
                secondBus: BusVehicleView(position: GridPoint(x: 18, y: 19), route: [],
                    routeProgress: 0, routeStepMinutes: [], waitingMinutes: 0, passengerIDs: [])),
            visitorAction: nil,
            scavengerHunt: nil,
            resourceTotals: [ResourceAmount(resource: .wood, amount: 30), ResourceAmount(resource: .food, amount: 160)],
            newEvents: [
                GameEventView(id: 1, day: 1, minuteOfDay: 0, kind: .jobOrStudyAssignment, defaultSeverity: .low,
                              facts: [EventFact(key: "subject", text: "Tom", number: nil, entityID: 1),
                                      EventFact(key: "workplace", text: nil, number: nil, entityID: 101)]),
                GameEventView(id: 2, day: 1, minuteOfDay: 0, kind: .buildingCompleted, defaultSeverity: .normal,
                              facts: [EventFact(key: "building", text: "Example Farm", number: nil, entityID: 106),
                                      EventFact(key: "buildingType", text: BuildingType.farmPlants.rawValue, number: nil, entityID: nil)]),
            ],
            latestEventID: 2, isGameOver: false, savedAt: nil)
        snapshot.riskFormula = RiskFormulaView(generalWeight: 3300, householdWeight: 5000, queenWeight: 1700, scale: 10000)
        snapshot.squareFootpaths = StarterLayout.sorted(StarterLayout.starterFootpaths)
        snapshot.hotel = VisitorHotelState(position: GridPoint(x: 6, y: 12),
            entranceRoad: GridPoint(x: 7, y: 12), nextRoom: 1, booking: nil,
            location: .outside, forcedCheckout: false)
        // This mock is an ordinary (non-feast) day; the optional v63 projection
        // is nil until the engine's active saved feast state exists.
        snapshot.feast = nil
        snapshot.fair = FairView(wallet: 0, editionStartDays: [], isFairWeek: false, isOpen: false,
            residentCount: 4, minimumResidents: Balance.fairMinimumResidents, daysUntilNextEdition: 60,
            admissionPrice: Balance.fairAdmissionPrice,
            admissionPriceMinimum: Balance.fairAdmissionPriceMinimum,
            admissionPriceMaximum: Balance.fairAdmissionPriceMaximum,
            parkVisitorsThisEdition: nil, parkVisitorsTotal: 0,
            parkVisitorsNow: 0, secondStallVisitorThreshold: Balance.fairSecondStallVisitorThreshold,
            stallProducts: [FairFoodStallProductView(side: .west, product: .popcorn),
                            FairFoodStallProductView(side: .east, product: .fries)],
            souvenirPrices: FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice),
            siteAvailability: FairSiteAvailabilityView(status: .outsideFairWeek, site: nil),
            statistics: FairStatisticsView(editions: [],
                attractions: FairWalkAttraction.allCases.map {
                    FairAttractionStatisticsView(attraction: $0, attractionID: nil, totalVisits: 0)
                }, foodStalls: [], foodSalesAvailable: false),
            attractionNames: FairAttractionNames(), foodStalls: [],
            residentRides: FairResidentRidesView(active: nil),
            stallNames: FairStallNames(), souvenirStallName: nil,
            souvenirSales: FairSouvenirSales(allTimeKnown: true))
        snapshot.castleClearance = StarterLayout.sorted(
            StarterLayout.castleBuffer(around: StarterLayout.main).subtracting(StarterLayout.starterRoads))
        return snapshot
    }

    public static func makeWorkplaceSearchDay() -> WorldSnapshot {
        var snapshot = make()
        snapshot.scavengerHuntEnabled = true
        snapshot.scavengerHunt = ScavengerHuntDayState(
            day: snapshot.day,
            quests: [.init(id: 901, kind: .find, displayKey: "hunt.find.redCone",
                           targetID: nil, targetKey: nil, itemKind: nil, searchItemID: 902,
                           isCompleted: false, rewardGranted: false, rewardKind: nil, rewardQuantity: nil)],
            searchItems: [.init(id: 902, kindKey: "redCone", position: GridPoint(x: -5, y: 3),
                                buildingID: 101, isCollected: false, floor: 0)],
            generationBlockers: [])
        return snapshot
    }

    public static func makeNewspaperDay() -> WorldSnapshot {
        var snapshot = make()
        snapshot.day = 7
        snapshot.season.dayInSeason = 7
        snapshot.newspaper = NewspaperIssueView(publicationDay: 7, storyEvent:
            GameEventView(id: 3, day: 6, minuteOfDay: 600, kind: .buildingCompleted,
                          defaultSeverity: .normal,
                          facts: [EventFact(key: "building", text: "Example Farm", number: nil, entityID: 106),
                                  EventFact(key: "buildingType", text: BuildingType.farmPlants.rawValue,
                                            number: nil, entityID: nil)]),
            foodAdvertisements: [
                NewspaperFoodAdvertisementView(houseID: 1, houseName: "Willow House",
                                               kind: .offer, amount: 10),
                NewspaperFoodAdvertisementView(houseID: 2, houseName: "Rose House",
                                               kind: .request, amount: 5)
            ], advertisements: [
                NewspaperAdvertisementView(houseID: 1, houseName: "Willow House", kind: .offer,
                                           product: .food, subtype: nil, amount: 10),
                NewspaperAdvertisementView(houseID: 2, houseName: "Rose House", kind: .request,
                                           product: .food, subtype: nil, amount: 5)
            ], upcomingFeastDay: 20, restaurantAdvertisements: [
                NewspaperRestaurantAdvertisementView(restaurantID: 130, restaurantName: "The Cozy Table")
            ], storyEvents: [
                GameEventView(id: 3, day: 6, minuteOfDay: 600, kind: .buildingCompleted,
                              defaultSeverity: .normal,
                              facts: [EventFact(key: "building", text: "Example Farm", number: nil, entityID: 106),
                                      EventFact(key: "buildingType", text: BuildingType.farmPlants.rawValue,
                                                number: nil, entityID: nil)])
            ], hasFairAdvertisement: false)
        return snapshot
    }

    public static func makeFeastDay() -> WorldSnapshot {
        var snapshot = make()
        snapshot.day = 20
        snapshot.season.dayInSeason = 20
        let positions = snapshot.squareCells.filter {
            !snapshot.roads.contains($0)
        }.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        let queenPosition = positions.first ?? GridPoint(x: 0, y: 0)
        let jesterPosition = positions.dropFirst().first ?? GridPoint(x: 1, y: 0)
        let goodsPosition = positions.dropFirst(2).first ?? GridPoint(x: 2, y: 0)
        let foodPosition = positions.dropFirst(3).first ?? GridPoint(x: 3, y: 0)
        snapshot.feast = FeastDayView(
            day: 20, ordinaryBusinessesClosed: true, busServiceClosed: true,
            queenAndJesterAttend: true, residentsCelebrate: true,
            jesterMakesResidentsExtraCheerful: true, decorationsAndMusicActive: true,
            stalls: [
                FeastStallView(id: 700, sellerID: 3, isFoodStall: false,
                    restaurantID: nil, position: goodsPosition, isStreetLocation: false,
                    item: ResourceKind.wood.rawValue, remaining: 3, price: 4,
                    foodInventory: nil, unsettledCoins: 0),
                FeastStallView(id: 701, sellerID: 1, isFoodStall: true,
                    restaurantID: 110, position: foodPosition, isStreetLocation: false,
                    item: ResourceKind.food.rawValue, remaining: 20, price: 50,
                    foodInventory: FoodInventory(amounts: [
                        .init(kind: .bread, quantity: 20),
                    ]), unsettledCoins: 0),
            ],
            mealPurchases: [],
            queenPosition: queenPosition,
            jesterPosition: jesterPosition)
        snapshot.newEvents = [
            GameEventView(id: 3, day: 20, minuteOfDay: 0, kind: .feastStarted,
                          defaultSeverity: .normal,
                          facts: [EventFact(key: "day", text: nil, number: 20, entityID: nil),
                                  EventFact(key: "stallCount", text: nil, number: 2, entityID: nil)]),
        ]
        snapshot.latestEventID = 3
        return snapshot
    }
}

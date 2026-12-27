import Foundation

public struct IntRangeConfig: Codable, Sendable, Equatable {
    public var min: Int
    public var max: Int
    public init(min: Int = 0, max: Int = 0) { self.min = min; self.max = max }
    public static let defaults = IntRangeConfig()
}

public struct DoubleRangeConfig: Codable, Sendable, Equatable {
    public var min: Double
    public var max: Double
    public init(min: Double = 0, max: Double = 0) { self.min = min; self.max = max }
    public static let defaults = DoubleRangeConfig()
}

public struct BalanceConfig: Codable, Sendable, Equatable {
    public var time_and_calendar: TimeAndCalendarConfig
    public var starter: StarterConfig
    public var gathering_and_resources: GatheringAndResourcesConfig
    public var scavenger_and_visitor: ScavengerAndVisitorConfig
    public var skills_and_school: SkillsAndSchoolConfig
    public var production_and_crafting: ProductionAndCraftingConfig
    public var queen: QueenConfig
    public var castle_and_court: CastleAndCourtConfig
    public var market_and_economy: MarketAndEconomyConfig
    public var food_restaurant_and_cooking: FoodRestaurantAndCookingConfig
    public var farming: FarmingConfig
    public var housing_and_construction: HousingAndConstructionConfig
    public var chicken: ChickenConfig
    public var cat: CatConfig
    public var mood: MoodConfig
    public var transport_and_movement: TransportAndMovementConfig
    public var population: PopulationConfig
    public var newspaper: NewspaperConfig
    public var risk: RiskConfig

    public init(time_and_calendar: TimeAndCalendarConfig = .defaults, starter: StarterConfig = .defaults, gathering_and_resources: GatheringAndResourcesConfig = .defaults, scavenger_and_visitor: ScavengerAndVisitorConfig = .defaults, skills_and_school: SkillsAndSchoolConfig = .defaults, production_and_crafting: ProductionAndCraftingConfig = .defaults, queen: QueenConfig = .defaults, castle_and_court: CastleAndCourtConfig = .defaults, market_and_economy: MarketAndEconomyConfig = .defaults, food_restaurant_and_cooking: FoodRestaurantAndCookingConfig = .defaults, farming: FarmingConfig = .defaults, housing_and_construction: HousingAndConstructionConfig = .defaults, chicken: ChickenConfig = .defaults, cat: CatConfig = .defaults, mood: MoodConfig = .defaults, transport_and_movement: TransportAndMovementConfig = .defaults, population: PopulationConfig = .defaults, newspaper: NewspaperConfig = .defaults, risk: RiskConfig = .defaults) {
        self.time_and_calendar = time_and_calendar
        self.starter = starter
        self.gathering_and_resources = gathering_and_resources
        self.scavenger_and_visitor = scavenger_and_visitor
        self.skills_and_school = skills_and_school
        self.production_and_crafting = production_and_crafting
        self.queen = queen
        self.castle_and_court = castle_and_court
        self.market_and_economy = market_and_economy
        self.food_restaurant_and_cooking = food_restaurant_and_cooking
        self.farming = farming
        self.housing_and_construction = housing_and_construction
        self.chicken = chicken
        self.cat = cat
        self.mood = mood
        self.transport_and_movement = transport_and_movement
        self.population = population
        self.newspaper = newspaper
        self.risk = risk
    }
    public static let defaults = BalanceConfig()
}

public struct TimeAndCalendarDayConfig: Codable, Sendable, Equatable {
    public var minutesPerDay: Int
    public var realSecondsPerDay: Double
    public var sunriseMinute: Int
    public var sunsetMinute: Int
    public var workStartMinute: Int
    public var bridgeOpenMinutes: Int
    public var bridgeTransitionMinutes: Int
    public var departureMinute: Int

    public init(minutesPerDay: Int = 1440, realSecondsPerDay: Double = 900.0, sunriseMinute: Int = 420, sunsetMinute: Int = 1140, workStartMinute: Int = 420, bridgeOpenMinutes: Int = 60, bridgeTransitionMinutes: Int = 1, departureMinute: Int = 390) {
        self.minutesPerDay = minutesPerDay
        self.realSecondsPerDay = realSecondsPerDay
        self.sunriseMinute = sunriseMinute
        self.sunsetMinute = sunsetMinute
        self.workStartMinute = workStartMinute
        self.bridgeOpenMinutes = bridgeOpenMinutes
        self.bridgeTransitionMinutes = bridgeTransitionMinutes
        self.departureMinute = departureMinute
    }
    public static let defaults = TimeAndCalendarDayConfig()
}

public struct TimeAndCalendarSeasonAndWeatherConfig: Codable, Sendable, Equatable {
    public var daysPerSeason: Int
    public var weatherChangeMinutes: Int
    public var firstWeatherChangeMinute: Int
    public var nightTemperatureOffset: Int
    public var rainChance: Double
    public var stormChance: Double
    public var snowChance: Double
    public var heatwaveChance: Double
    public var slipChanceAtMinusTen: Double
    public var slipFreeTemperature: Int
    public var slipMaxTemperature: Int
    public var slipTravelDelayMinutes: Int
    public var winterDepartureMarginMinutes: Int

    public init(daysPerSeason: Int = 20, weatherChangeMinutes: Int = 360, firstWeatherChangeMinute: Int = 180, nightTemperatureOffset: Int = -10, rainChance: Double = 0.2, stormChance: Double = 0.05, snowChance: Double = 0.2, heatwaveChance: Double = 0.2, slipChanceAtMinusTen: Double = 0.75, slipFreeTemperature: Int = 0, slipMaxTemperature: Int = -10, slipTravelDelayMinutes: Int = 3, winterDepartureMarginMinutes: Int = 5) {
        self.daysPerSeason = daysPerSeason
        self.weatherChangeMinutes = weatherChangeMinutes
        self.firstWeatherChangeMinute = firstWeatherChangeMinute
        self.nightTemperatureOffset = nightTemperatureOffset
        self.rainChance = rainChance
        self.stormChance = stormChance
        self.snowChance = snowChance
        self.heatwaveChance = heatwaveChance
        self.slipChanceAtMinusTen = slipChanceAtMinusTen
        self.slipFreeTemperature = slipFreeTemperature
        self.slipMaxTemperature = slipMaxTemperature
        self.slipTravelDelayMinutes = slipTravelDelayMinutes
        self.winterDepartureMarginMinutes = winterDepartureMarginMinutes
    }
    public static let defaults = TimeAndCalendarSeasonAndWeatherConfig()
}

public struct TimeAndCalendarConfig: Codable, Sendable, Equatable {
    public var day: TimeAndCalendarDayConfig
    public var season_and_weather: TimeAndCalendarSeasonAndWeatherConfig

    public init(day: TimeAndCalendarDayConfig = .defaults, season_and_weather: TimeAndCalendarSeasonAndWeatherConfig = .defaults) {
        self.day = day
        self.season_and_weather = season_and_weather
    }
    public static let defaults = TimeAndCalendarConfig()
}

public struct StarterConfig: Codable, Sendable, Equatable {
    public var starterLevel: Int
    public var starterHouseCapacity: Int
    public var starterWorkerCapacity: Int
    public var starterCoinsPerAdult: Int
    public var starterTradeSkill: Int
    public var starterBuildingSkill: Int
    public var starterHousingTaxPerAdult: Int
    public var nameMaximumLength: Int
    public var initialObjectsPerKind: Int
    public var maximumObjectsPerKind: Int

    public init(starterLevel: Int = 1, starterHouseCapacity: Int = 2, starterWorkerCapacity: Int = 1, starterCoinsPerAdult: Int = 100, starterTradeSkill: Int = 10, starterBuildingSkill: Int = 5, starterHousingTaxPerAdult: Int = 1, nameMaximumLength: Int = 20, initialObjectsPerKind: Int = 4, maximumObjectsPerKind: Int = 50) {
        self.starterLevel = starterLevel
        self.starterHouseCapacity = starterHouseCapacity
        self.starterWorkerCapacity = starterWorkerCapacity
        self.starterCoinsPerAdult = starterCoinsPerAdult
        self.starterTradeSkill = starterTradeSkill
        self.starterBuildingSkill = starterBuildingSkill
        self.starterHousingTaxPerAdult = starterHousingTaxPerAdult
        self.nameMaximumLength = nameMaximumLength
        self.initialObjectsPerKind = initialObjectsPerKind
        self.maximumObjectsPerKind = maximumObjectsPerKind
    }
    public static let defaults = StarterConfig()
}

public struct GatheringAndResourcesConfig: Codable, Sendable, Equatable {
    public var objectsPerWorkday: Int
    public var collectedKindReplenishment: Int
    public var uncollectedKindMaximumReplenishment: Int
    public var gathererDailyYield: Int
    public var huntedAnimalFood: Int
    public var gatheredPlantFood: Int
    public var appleTreeChance: Double
    public var pearTreeChance: Double
    public var fruitTreeBearingChance: Double
    public var fruitFoodPoints: Int
    public var visitorGatheringYield: Int
    public var visitorGatheringDurationMilliseconds: Int
    public var gatheringMinutesPerObject: Int
    public var chestChance: Double
    public var sightBase: Double

    public init(objectsPerWorkday: Int = 2, collectedKindReplenishment: Int = 1, uncollectedKindMaximumReplenishment: Int = 4, gathererDailyYield: Int = 20, huntedAnimalFood: Int = 20, gatheredPlantFood: Int = 10, appleTreeChance: Double = 0.1, pearTreeChance: Double = 0.1, fruitTreeBearingChance: Double = 0.6, fruitFoodPoints: Int = 5, visitorGatheringYield: Int = 10, visitorGatheringDurationMilliseconds: Int = 15000, gatheringMinutesPerObject: Int = 0, chestChance: Double = 0.005, sightBase: Double = 1.0) {
        self.objectsPerWorkday = objectsPerWorkday
        self.collectedKindReplenishment = collectedKindReplenishment
        self.uncollectedKindMaximumReplenishment = uncollectedKindMaximumReplenishment
        self.gathererDailyYield = gathererDailyYield
        self.huntedAnimalFood = huntedAnimalFood
        self.gatheredPlantFood = gatheredPlantFood
        self.appleTreeChance = appleTreeChance
        self.pearTreeChance = pearTreeChance
        self.fruitTreeBearingChance = fruitTreeBearingChance
        self.fruitFoodPoints = fruitFoodPoints
        self.visitorGatheringYield = visitorGatheringYield
        self.visitorGatheringDurationMilliseconds = visitorGatheringDurationMilliseconds
        self.gatheringMinutesPerObject = gatheringMinutesPerObject
        self.chestChance = chestChance
        self.sightBase = sightBase
    }
    public static let defaults = GatheringAndResourcesConfig()
}

public struct ScavengerAndVisitorConfig: Codable, Sendable, Equatable {
    public var hotelStayPrice: Int
    public var hotelCheckoutMinute: Int
    public var hotelWakeMinute: Int
    public var hotelRoomsPerFloor: Int
    public var scavengerCollectBonusMultiplier: Int
    public var scavengerGatheredRewardSources: Int
    public var scavengerDailyQuestCount: Int
    public var scavengerMinimumFindCount: Int
    public var scavengerDailyCandidateCount: Int
    public var scavengerDailyPotentialPlacementCount: Int
    public var scavengerMaximumFindNumerator: Int
    public var scavengerMaximumFindDenominator: Int
    public var scavengerOutsideFindDenominator: Int
    public var scavengerDoRewardFood: Int
    public var scavengerCraftRewardMinutes: Int
    public var scavengerReferenceWorkbenchLevel: Int
    public var scavengerReferenceCastleLevel: Int
    public var visitorGatheringXPPerItem: Int
    public var visitorXPPerLevel: Int

    public init(hotelStayPrice: Int = 100, hotelCheckoutMinute: Int = 600, hotelWakeMinute: Int = 420, hotelRoomsPerFloor: Int = 3, scavengerCollectBonusMultiplier: Int = 2, scavengerGatheredRewardSources: Int = 4, scavengerDailyQuestCount: Int = 10, scavengerMinimumFindCount: Int = 3, scavengerDailyCandidateCount: Int = 30, scavengerDailyPotentialPlacementCount: Int = 6, scavengerMaximumFindNumerator: Int = 3, scavengerMaximumFindDenominator: Int = 5, scavengerOutsideFindDenominator: Int = 2, scavengerDoRewardFood: Int = 100, scavengerCraftRewardMinutes: Int = 240, scavengerReferenceWorkbenchLevel: Int = 1, scavengerReferenceCastleLevel: Int = 1, visitorGatheringXPPerItem: Int = 1, visitorXPPerLevel: Int = 10) {
        self.hotelStayPrice = hotelStayPrice
        self.hotelCheckoutMinute = hotelCheckoutMinute
        self.hotelWakeMinute = hotelWakeMinute
        self.hotelRoomsPerFloor = hotelRoomsPerFloor
        self.scavengerCollectBonusMultiplier = scavengerCollectBonusMultiplier
        self.scavengerGatheredRewardSources = scavengerGatheredRewardSources
        self.scavengerDailyQuestCount = scavengerDailyQuestCount
        self.scavengerMinimumFindCount = scavengerMinimumFindCount
        self.scavengerDailyCandidateCount = scavengerDailyCandidateCount
        self.scavengerDailyPotentialPlacementCount = scavengerDailyPotentialPlacementCount
        self.scavengerMaximumFindNumerator = scavengerMaximumFindNumerator
        self.scavengerMaximumFindDenominator = scavengerMaximumFindDenominator
        self.scavengerOutsideFindDenominator = scavengerOutsideFindDenominator
        self.scavengerDoRewardFood = scavengerDoRewardFood
        self.scavengerCraftRewardMinutes = scavengerCraftRewardMinutes
        self.scavengerReferenceWorkbenchLevel = scavengerReferenceWorkbenchLevel
        self.scavengerReferenceCastleLevel = scavengerReferenceCastleLevel
        self.visitorGatheringXPPerItem = visitorGatheringXPPerItem
        self.visitorXPPerLevel = visitorXPPerLevel
    }
    public static let defaults = ScavengerAndVisitorConfig()
}

public struct SkillsAndSchoolSchoolConfig: Codable, Sendable, Equatable {
    public var moodHappyTeacherBonus: Double
    public var moodHappyTeacherSkill10Bonus: Double
    public var schoolEndMinute: Int
    public var studentsPerTeacher: Int
    public var schoolProgressPerLevel: Int
    public var schoolProgressPerBuildingLevel: Int
    public var pencilSkillChance: Double
    public var shovelPencilMinimumSkill: Int
    public var queenEconomicRemainingSchoolDayWeight: Int

    public init(moodHappyTeacherBonus: Double = 0.05, moodHappyTeacherSkill10Bonus: Double = 0.1, schoolEndMinute: Int = 855, studentsPerTeacher: Int = 10, schoolProgressPerLevel: Int = 40, schoolProgressPerBuildingLevel: Int = 2, pencilSkillChance: Double = 0.01, shovelPencilMinimumSkill: Int = 10, queenEconomicRemainingSchoolDayWeight: Int = 1) {
        self.moodHappyTeacherBonus = moodHappyTeacherBonus
        self.moodHappyTeacherSkill10Bonus = moodHappyTeacherSkill10Bonus
        self.schoolEndMinute = schoolEndMinute
        self.studentsPerTeacher = studentsPerTeacher
        self.schoolProgressPerLevel = schoolProgressPerLevel
        self.schoolProgressPerBuildingLevel = schoolProgressPerBuildingLevel
        self.pencilSkillChance = pencilSkillChance
        self.shovelPencilMinimumSkill = shovelPencilMinimumSkill
        self.queenEconomicRemainingSchoolDayWeight = queenEconomicRemainingSchoolDayWeight
    }
    public static let defaults = SkillsAndSchoolSchoolConfig()
}

public struct SkillsAndSchoolXpConfig: Codable, Sendable, Equatable {
    public var skillXPBase: Int
    public var skillXPIncrement: Int
    public var residentFullDayXP: Double
    public var residentWorkdayXP: Double
    public var homeDinnerCookingXP: Double
    public var residentXPRoundingTolerance: Double
    public var housingTaxPerAdult: Int

    public init(skillXPBase: Int = 90, skillXPIncrement: Int = 10, residentFullDayXP: Double = 90.0, residentWorkdayXP: Double = 45.0, homeDinnerCookingXP: Double = 9.0, residentXPRoundingTolerance: Double = 1e-09, housingTaxPerAdult: Int = 1) {
        self.skillXPBase = skillXPBase
        self.skillXPIncrement = skillXPIncrement
        self.residentFullDayXP = residentFullDayXP
        self.residentWorkdayXP = residentWorkdayXP
        self.homeDinnerCookingXP = homeDinnerCookingXP
        self.residentXPRoundingTolerance = residentXPRoundingTolerance
        self.housingTaxPerAdult = housingTaxPerAdult
    }
    public static let defaults = SkillsAndSchoolXpConfig()
}

public struct SkillsAndSchoolSkillsRiskConfig: Codable, Sendable, Equatable {
    public var riskBuildSkillMarginPerLevel: Double

    public init(riskBuildSkillMarginPerLevel: Double = 1.0) {
        self.riskBuildSkillMarginPerLevel = riskBuildSkillMarginPerLevel
    }
    public static let defaults = SkillsAndSchoolSkillsRiskConfig()
}

public struct SkillsAndSchoolSkillsConfig: Codable, Sendable, Equatable {
    public var adulthoodSkillLevel: Int
    public var minimumWorkSkill: Int
    public var maximumWorkSkill: Int
    public var sightSkillDivisor: Double
    public var workSkillChance: Double
    public var toolSkillBonus: Int
    public var furnitureMinimumSkill: Int
    public var pickaxeMinimumSkill: Int
    public var gunMinimumSkill: Int
    public var nailsMinimumSkill: Int
    public var brickCraftMinimumSkill: Int
    public var fenceCraftMinimumSkill: Int
    public var grindingStoneCraftMinimumSkill: Int
    public var immigrantAdultSkillLevel: Int
    public var risk: SkillsAndSchoolSkillsRiskConfig

    public init(adulthoodSkillLevel: Int = 10, minimumWorkSkill: Int = 1, maximumWorkSkill: Int = 40, sightSkillDivisor: Double = 13.0, workSkillChance: Double = 0.01, toolSkillBonus: Int = 1, furnitureMinimumSkill: Int = 6, pickaxeMinimumSkill: Int = 14, gunMinimumSkill: Int = 16, nailsMinimumSkill: Int = 6, brickCraftMinimumSkill: Int = 6, fenceCraftMinimumSkill: Int = 12, grindingStoneCraftMinimumSkill: Int = 14, immigrantAdultSkillLevel: Int = 10, risk: SkillsAndSchoolSkillsRiskConfig = .defaults) {
        self.adulthoodSkillLevel = adulthoodSkillLevel
        self.minimumWorkSkill = minimumWorkSkill
        self.maximumWorkSkill = maximumWorkSkill
        self.sightSkillDivisor = sightSkillDivisor
        self.workSkillChance = workSkillChance
        self.toolSkillBonus = toolSkillBonus
        self.furnitureMinimumSkill = furnitureMinimumSkill
        self.pickaxeMinimumSkill = pickaxeMinimumSkill
        self.gunMinimumSkill = gunMinimumSkill
        self.nailsMinimumSkill = nailsMinimumSkill
        self.brickCraftMinimumSkill = brickCraftMinimumSkill
        self.fenceCraftMinimumSkill = fenceCraftMinimumSkill
        self.grindingStoneCraftMinimumSkill = grindingStoneCraftMinimumSkill
        self.immigrantAdultSkillLevel = immigrantAdultSkillLevel
        self.risk = risk
    }
    public static let defaults = SkillsAndSchoolSkillsConfig()
}

public struct SkillsAndSchoolConfig: Codable, Sendable, Equatable {
    public var school: SkillsAndSchoolSchoolConfig
    public var xp: SkillsAndSchoolXpConfig
    public var skills: SkillsAndSchoolSkillsConfig

    public init(school: SkillsAndSchoolSchoolConfig = .defaults, xp: SkillsAndSchoolXpConfig = .defaults, skills: SkillsAndSchoolSkillsConfig = .defaults) {
        self.school = school
        self.xp = xp
        self.skills = skills
    }
    public static let defaults = SkillsAndSchoolConfig()
}

public struct ProductionAndCraftingConfig: Codable, Sendable, Equatable {
    public var productionFactors: Double
    public var craftingProductionBase: Double
    public var craftingProductionMultiplier: Double
    public var craftingInputPerWorker: Int
    public var residentCraftTaskMinutes: Int
    public var visitorCraftingBatchMinutes: Int

    public init(productionFactors: Double = 2.0, craftingProductionBase: Double = 10.0, craftingProductionMultiplier: Double = 5.0, craftingInputPerWorker: Int = 10, residentCraftTaskMinutes: Int = 60, visitorCraftingBatchMinutes: Int = 660) {
        self.productionFactors = productionFactors
        self.craftingProductionBase = craftingProductionBase
        self.craftingProductionMultiplier = craftingProductionMultiplier
        self.craftingInputPerWorker = craftingInputPerWorker
        self.residentCraftTaskMinutes = residentCraftTaskMinutes
        self.visitorCraftingBatchMinutes = visitorCraftingBatchMinutes
    }
    public static let defaults = ProductionAndCraftingConfig()
}

public struct QueenMovementConfig: Codable, Sendable, Equatable {
    public var queenRoomMinimumMinutes: Int
    public var queenRoomMaximumMinutes: Int

    public init(queenRoomMinimumMinutes: Int = 60, queenRoomMaximumMinutes: Int = 120) {
        self.queenRoomMinimumMinutes = queenRoomMinimumMinutes
        self.queenRoomMaximumMinutes = queenRoomMaximumMinutes
    }
    public static let defaults = QueenMovementConfig()
}

public struct QueenShoppingConfig: Codable, Sendable, Equatable {
    public var queenPurchaseChance: Double
    public var queenShoppingBeforeClose: Int
    public var queenFoodPerDay: Int

    public init(queenPurchaseChance: Double = 0.75, queenShoppingBeforeClose: Int = 10, queenFoodPerDay: Int = 20) {
        self.queenPurchaseChance = queenPurchaseChance
        self.queenShoppingBeforeClose = queenShoppingBeforeClose
        self.queenFoodPerDay = queenFoodPerDay
    }
    public static let defaults = QueenShoppingConfig()
}

public struct QueenEconomyRiskConfig: Codable, Sendable, Equatable {
    public var queenEconomicHighRiskStep: Int

    public init(queenEconomicHighRiskStep: Int = 5) {
        self.queenEconomicHighRiskStep = queenEconomicHighRiskStep
    }
    public static let defaults = QueenEconomyRiskConfig()
}

public struct QueenEconomyConfig: Codable, Sendable, Equatable {
    public var queenEconomicAdultWorkProxy: Int
    public var queenEconomicChildWorkProxy: Int
    public var queenEconomicInvestedDayWeight: Int
    public var queenEconomicBirthBonus: Double
    public var risk: QueenEconomyRiskConfig

    public init(queenEconomicAdultWorkProxy: Int = 10, queenEconomicChildWorkProxy: Int = 15, queenEconomicInvestedDayWeight: Int = 2, queenEconomicBirthBonus: Double = 0.1, risk: QueenEconomyRiskConfig = .defaults) {
        self.queenEconomicAdultWorkProxy = queenEconomicAdultWorkProxy
        self.queenEconomicChildWorkProxy = queenEconomicChildWorkProxy
        self.queenEconomicInvestedDayWeight = queenEconomicInvestedDayWeight
        self.queenEconomicBirthBonus = queenEconomicBirthBonus
        self.risk = risk
    }
    public static let defaults = QueenEconomyConfig()
}

public struct QueenScoringConfig: Codable, Sendable, Equatable {
    public var queenSurvivalScore: Int
    public var queenHouseholdScore: Int
    public var queenVillageScore: Int

    public init(queenSurvivalScore: Int = 4, queenHouseholdScore: Int = 2, queenVillageScore: Int = 3) {
        self.queenSurvivalScore = queenSurvivalScore
        self.queenHouseholdScore = queenHouseholdScore
        self.queenVillageScore = queenVillageScore
    }
    public static let defaults = QueenScoringConfig()
}

public struct QueenGeneralConfig: Codable, Sendable, Equatable {
    public var queenBreakfastMinute: Int
    public var queenEarliestDepartureMinute: Int
    public var queenBedtimeMinute: Int
    public var queenDinnerEndMinute: Int
    public var queenArrivalBeforeClose: Int

    public init(queenBreakfastMinute: Int = 420, queenEarliestDepartureMinute: Int = 450, queenBedtimeMinute: Int = 1320, queenDinnerEndMinute: Int = 1110, queenArrivalBeforeClose: Int = 60) {
        self.queenBreakfastMinute = queenBreakfastMinute
        self.queenEarliestDepartureMinute = queenEarliestDepartureMinute
        self.queenBedtimeMinute = queenBedtimeMinute
        self.queenDinnerEndMinute = queenDinnerEndMinute
        self.queenArrivalBeforeClose = queenArrivalBeforeClose
    }
    public static let defaults = QueenGeneralConfig()
}

public struct QueenConfig: Codable, Sendable, Equatable {
    public var movement: QueenMovementConfig
    public var shopping: QueenShoppingConfig
    public var economy: QueenEconomyConfig
    public var scoring: QueenScoringConfig
    public var general: QueenGeneralConfig

    public init(movement: QueenMovementConfig = .defaults, shopping: QueenShoppingConfig = .defaults, economy: QueenEconomyConfig = .defaults, scoring: QueenScoringConfig = .defaults, general: QueenGeneralConfig = .defaults) {
        self.movement = movement
        self.shopping = shopping
        self.economy = economy
        self.scoring = scoring
        self.general = general
    }
    public static let defaults = QueenConfig()
}

public struct CastleAndCourtCastleHorseKeeperWorkHoursConfig: Codable, Sendable, Equatable {
    public var startMinute: Int
    public var endMinute: Int

    public init(startMinute: Int = 420, endMinute: Int = 1140) {
        self.startMinute = startMinute
        self.endMinute = endMinute
    }
    public static let defaults = CastleAndCourtCastleHorseKeeperWorkHoursConfig()
}

public struct CastleAndCourtConfig: Codable, Sendable, Equatable {
    public var stableHorseCount: Int
    public var castleHorseKeeperWorkHours: CastleAndCourtCastleHorseKeeperWorkHoursConfig
    public var jesterPerformanceMinutes: Int
    public var jesterRestMinutes: Int

    public init(stableHorseCount: Int = 3, castleHorseKeeperWorkHours: CastleAndCourtCastleHorseKeeperWorkHoursConfig = .defaults, jesterPerformanceMinutes: Int = 15, jesterRestMinutes: Int = 30) {
        self.stableHorseCount = stableHorseCount
        self.castleHorseKeeperWorkHours = castleHorseKeeperWorkHours
        self.jesterPerformanceMinutes = jesterPerformanceMinutes
        self.jesterRestMinutes = jesterRestMinutes
    }
    public static let defaults = CastleAndCourtConfig()
}

public struct MarketAndEconomyMarketConfig: Codable, Sendable, Equatable {
    public var firstMarketCost: Int
    public var firstMarketWorkUnits: Int
    public var marketOfferSlots: Int
    public var marketPriorityKinds: [String]
    public var marketFoodReserveDays: Int
    public var basicMarketPrice: Int
    public var marketPriceScale: Int
    public var housingMarketLeadDays: Int

    public init(firstMarketCost: Int = 10, firstMarketWorkUnits: Int = 100, marketOfferSlots: Int = 10, marketPriorityKinds: [String] = [".food", ".wood", ".stone", ".iron"], marketFoodReserveDays: Int = 2, basicMarketPrice: Int = 10, marketPriceScale: Int = 100, housingMarketLeadDays: Int = 1) {
        self.firstMarketCost = firstMarketCost
        self.firstMarketWorkUnits = firstMarketWorkUnits
        self.marketOfferSlots = marketOfferSlots
        self.marketPriorityKinds = marketPriorityKinds
        self.marketFoodReserveDays = marketFoodReserveDays
        self.basicMarketPrice = basicMarketPrice
        self.marketPriceScale = marketPriceScale
        self.housingMarketLeadDays = housingMarketLeadDays
    }
    public static let defaults = MarketAndEconomyMarketConfig()
}

public struct MarketAndEconomyPricesConfig: Codable, Sendable, Equatable {
    public var restaurantMealPricePerPerson: Int
    public var feastMealPricePerPerson: Int
    public var toolBasePrice: Int
    public var furnitureBasePrice: Int
    public var nailBasePrice: Int
    public var decorationBasePrice: Int
    public var brickBasePrice: Int
    public var fenceBasePrice: Int
    public var grindingStoneBasePrice: Int

    public init(restaurantMealPricePerPerson: Int = 50, feastMealPricePerPerson: Int = 50, toolBasePrice: Int = 300, furnitureBasePrice: Int = 300, nailBasePrice: Int = 200, decorationBasePrice: Int = 100, brickBasePrice: Int = 300, fenceBasePrice: Int = 100, grindingStoneBasePrice: Int = 500) {
        self.restaurantMealPricePerPerson = restaurantMealPricePerPerson
        self.feastMealPricePerPerson = feastMealPricePerPerson
        self.toolBasePrice = toolBasePrice
        self.furnitureBasePrice = furnitureBasePrice
        self.nailBasePrice = nailBasePrice
        self.decorationBasePrice = decorationBasePrice
        self.brickBasePrice = brickBasePrice
        self.fenceBasePrice = fenceBasePrice
        self.grindingStoneBasePrice = grindingStoneBasePrice
    }
    public static let defaults = MarketAndEconomyPricesConfig()
}

public struct MarketAndEconomyTaxAndWagesConfig: Codable, Sendable, Equatable {
    public var foodWage: Int
    public var chestCoins: Int
    public var constructionCoinsPerLevel: Int
    public var immigrantHouseCoins: Int

    public init(foodWage: Int = 15, chestCoins: Int = 1000, constructionCoinsPerLevel: Int = 10, immigrantHouseCoins: Int = 1000) {
        self.foodWage = foodWage
        self.chestCoins = chestCoins
        self.constructionCoinsPerLevel = constructionCoinsPerLevel
        self.immigrantHouseCoins = immigrantHouseCoins
    }
    public static let defaults = MarketAndEconomyTaxAndWagesConfig()
}

public struct MarketAndEconomyConfig: Codable, Sendable, Equatable {
    public var market: MarketAndEconomyMarketConfig
    public var prices: MarketAndEconomyPricesConfig
    public var tax_and_wages: MarketAndEconomyTaxAndWagesConfig

    public init(market: MarketAndEconomyMarketConfig = .defaults, prices: MarketAndEconomyPricesConfig = .defaults, tax_and_wages: MarketAndEconomyTaxAndWagesConfig = .defaults) {
        self.market = market
        self.prices = prices
        self.tax_and_wages = tax_and_wages
    }
    public static let defaults = MarketAndEconomyConfig()
}

public struct FoodRestaurantAndCookingFoodRiskConfig: Codable, Sendable, Equatable {
    public var riskFoodTolerancePerLevel: Double
    public var riskBuildFoodTolerancePerLevel: Double
    public var riskJobFoodTolerancePerLevel: Double

    public init(riskFoodTolerancePerLevel: Double = 0.2, riskBuildFoodTolerancePerLevel: Double = 0.17, riskJobFoodTolerancePerLevel: Double = 0.15) {
        self.riskFoodTolerancePerLevel = riskFoodTolerancePerLevel
        self.riskBuildFoodTolerancePerLevel = riskBuildFoodTolerancePerLevel
        self.riskJobFoodTolerancePerLevel = riskJobFoodTolerancePerLevel
    }
    public static let defaults = FoodRestaurantAndCookingFoodRiskConfig()
}

public struct FoodRestaurantAndCookingFoodConfig: Codable, Sendable, Equatable {
    public var restaurantFoodPerHousehold: Int
    public var sheepFoodPerWool: Int
    public var foodDemandDays: Int
    public var adultLearningMaximumFoodDays: Int
    public var newAdultMovingFood: Int
    public var newAdultMoveMinimumRemainingFood: Int
    public var immigrantHouseFood: Int
    public var mouseFood: Int
    public var coopHenFood: Int
    public var coopFoodPerCollection: Int
    public var eggFood: Int
    public var newspaperNonFoodGiftReserve: Int
    public var childBreakfastFood: Int
    public var childDinnerFood: Int
    public var adultFoodPerDay: Int
    public var childFoodPerDay: Int
    public var startFoodDaysPerHouse: Int
    public var startFoodMainBuilding: Int
    public var risk: FoodRestaurantAndCookingFoodRiskConfig

    public init(restaurantFoodPerHousehold: Int = 200, sheepFoodPerWool: Int = 10, foodDemandDays: Int = 1, adultLearningMaximumFoodDays: Int = 2, newAdultMovingFood: Int = 5, newAdultMoveMinimumRemainingFood: Int = 15, immigrantHouseFood: Int = 1000, mouseFood: Int = 5, coopHenFood: Int = 20, coopFoodPerCollection: Int = 20, eggFood: Int = 5, newspaperNonFoodGiftReserve: Int = 1, childBreakfastFood: Int = 2, childDinnerFood: Int = 3, adultFoodPerDay: Int = 10, childFoodPerDay: Int = 5, startFoodDaysPerHouse: Int = 4, startFoodMainBuilding: Int = 100, risk: FoodRestaurantAndCookingFoodRiskConfig = .defaults) {
        self.restaurantFoodPerHousehold = restaurantFoodPerHousehold
        self.sheepFoodPerWool = sheepFoodPerWool
        self.foodDemandDays = foodDemandDays
        self.adultLearningMaximumFoodDays = adultLearningMaximumFoodDays
        self.newAdultMovingFood = newAdultMovingFood
        self.newAdultMoveMinimumRemainingFood = newAdultMoveMinimumRemainingFood
        self.immigrantHouseFood = immigrantHouseFood
        self.mouseFood = mouseFood
        self.coopHenFood = coopHenFood
        self.coopFoodPerCollection = coopFoodPerCollection
        self.eggFood = eggFood
        self.newspaperNonFoodGiftReserve = newspaperNonFoodGiftReserve
        self.childBreakfastFood = childBreakfastFood
        self.childDinnerFood = childDinnerFood
        self.adultFoodPerDay = adultFoodPerDay
        self.childFoodPerDay = childFoodPerDay
        self.startFoodDaysPerHouse = startFoodDaysPerHouse
        self.startFoodMainBuilding = startFoodMainBuilding
        self.risk = risk
    }
    public static let defaults = FoodRestaurantAndCookingFoodConfig()
}

public struct FoodRestaurantAndCookingMealsConfig: Codable, Sendable, Equatable {
    public var restaurantDinnerDurationMinutes: Int
    public var breakfastMinute: Int
    public var earliestHouseholdBreakfastMinute: Int
    public var householdBreakfastDuration: Int
    public var newspaperAcuteMissedMeals: Int
    public var dinnerMinute: Int
    public var dinnerEndMinute: Int
    public var dinnerOutdoorMinimumExclusiveCelsius: Int
    public var mealsPerDay: Int
    public var fatalMissedMeals: Int

    public init(restaurantDinnerDurationMinutes: Int = 60, breakfastMinute: Int = 360, earliestHouseholdBreakfastMinute: Int = 330, householdBreakfastDuration: Int = 30, newspaperAcuteMissedMeals: Int = 2, dinnerMinute: Int = 1080, dinnerEndMinute: Int = 1110, dinnerOutdoorMinimumExclusiveCelsius: Int = 0, mealsPerDay: Int = 2, fatalMissedMeals: Int = 4) {
        self.restaurantDinnerDurationMinutes = restaurantDinnerDurationMinutes
        self.breakfastMinute = breakfastMinute
        self.earliestHouseholdBreakfastMinute = earliestHouseholdBreakfastMinute
        self.householdBreakfastDuration = householdBreakfastDuration
        self.newspaperAcuteMissedMeals = newspaperAcuteMissedMeals
        self.dinnerMinute = dinnerMinute
        self.dinnerEndMinute = dinnerEndMinute
        self.dinnerOutdoorMinimumExclusiveCelsius = dinnerOutdoorMinimumExclusiveCelsius
        self.mealsPerDay = mealsPerDay
        self.fatalMissedMeals = fatalMissedMeals
    }
    public static let defaults = FoodRestaurantAndCookingMealsConfig()
}

public struct FoodRestaurantAndCookingRestaurantConfig: Codable, Sendable, Equatable {
    public var restaurantMinimumCookingLevel: Int
    public var restaurantDiningChance: Double
    public var restaurantRecentMoodDiningMultiplier: Double
    public var newspaperRestaurantChanceMultiplier: Double
    public var restaurantOpenMinute: Int
    public var restaurantCloseMinute: Int

    public init(restaurantMinimumCookingLevel: Int = 10, restaurantDiningChance: Double = 0.8, restaurantRecentMoodDiningMultiplier: Double = 1.1, newspaperRestaurantChanceMultiplier: Double = 1.25, restaurantOpenMinute: Int = 960, restaurantCloseMinute: Int = 1320) {
        self.restaurantMinimumCookingLevel = restaurantMinimumCookingLevel
        self.restaurantDiningChance = restaurantDiningChance
        self.restaurantRecentMoodDiningMultiplier = restaurantRecentMoodDiningMultiplier
        self.newspaperRestaurantChanceMultiplier = newspaperRestaurantChanceMultiplier
        self.restaurantOpenMinute = restaurantOpenMinute
        self.restaurantCloseMinute = restaurantCloseMinute
    }
    public static let defaults = FoodRestaurantAndCookingRestaurantConfig()
}

public struct FoodRestaurantAndCookingConfig: Codable, Sendable, Equatable {
    public var food: FoodRestaurantAndCookingFoodConfig
    public var meals: FoodRestaurantAndCookingMealsConfig
    public var restaurant: FoodRestaurantAndCookingRestaurantConfig

    public init(food: FoodRestaurantAndCookingFoodConfig = .defaults, meals: FoodRestaurantAndCookingMealsConfig = .defaults, restaurant: FoodRestaurantAndCookingRestaurantConfig = .defaults) {
        self.food = food
        self.meals = meals
        self.restaurant = restaurant
    }
    public static let defaults = FoodRestaurantAndCookingConfig()
}

public struct FarmingConfig: Codable, Sendable, Equatable {
    public var farmProductionBase: Double
    public var farmProductionMultiplier: Double
    public var farmFenceUpgradeLevel: Int
    public var farmGrindingStoneUpgradeLevel: Int
    public var farmSpecialItemsPerUpgrade: Int

    public init(farmProductionBase: Double = 70.0, farmProductionMultiplier: Double = 12.0, farmFenceUpgradeLevel: Int = 13, farmGrindingStoneUpgradeLevel: Int = 15, farmSpecialItemsPerUpgrade: Int = 1) {
        self.farmProductionBase = farmProductionBase
        self.farmProductionMultiplier = farmProductionMultiplier
        self.farmFenceUpgradeLevel = farmFenceUpgradeLevel
        self.farmGrindingStoneUpgradeLevel = farmGrindingStoneUpgradeLevel
        self.farmSpecialItemsPerUpgrade = farmSpecialItemsPerUpgrade
    }
    public static let defaults = FarmingConfig()
}

public struct HousingAndConstructionHousingRiskConfig: Codable, Sendable, Equatable {
    public var riskHouseholdWeights: [Int]

    public init(riskHouseholdWeights: [Int] = [5000, 4417, 3833, 3250, 2667, 2083, 1500]) {
        self.riskHouseholdWeights = riskHouseholdWeights
    }
    public static let defaults = HousingAndConstructionHousingRiskConfig()
}

public struct HousingAndConstructionHousingConfig: Codable, Sendable, Equatable {
    public var maximumHouseLevel: Int
    public var woodOnlyHouseUpgradeMaximumLevel: Int
    public var immigrantHouseMaterial: Int
    public var catsPerHouse: Int
    public var animalHouseSideWeight: Double
    public var legacyWalkingMinutesPerHouseWidth: Double
    public var walkingMinutesPerHouseWidth: Double
    public var workerHouseholdScore: Int
    public var risk: HousingAndConstructionHousingRiskConfig

    public init(maximumHouseLevel: Int = 10, woodOnlyHouseUpgradeMaximumLevel: Int = 3, immigrantHouseMaterial: Int = 50, catsPerHouse: Int = 5, animalHouseSideWeight: Double = 0.5, legacyWalkingMinutesPerHouseWidth: Double = 1.0, walkingMinutesPerHouseWidth: Double = 3.0, workerHouseholdScore: Int = 2, risk: HousingAndConstructionHousingRiskConfig = .defaults) {
        self.maximumHouseLevel = maximumHouseLevel
        self.woodOnlyHouseUpgradeMaximumLevel = woodOnlyHouseUpgradeMaximumLevel
        self.immigrantHouseMaterial = immigrantHouseMaterial
        self.catsPerHouse = catsPerHouse
        self.animalHouseSideWeight = animalHouseSideWeight
        self.legacyWalkingMinutesPerHouseWidth = legacyWalkingMinutesPerHouseWidth
        self.walkingMinutesPerHouseWidth = walkingMinutesPerHouseWidth
        self.workerHouseholdScore = workerHouseholdScore
        self.risk = risk
    }
    public static let defaults = HousingAndConstructionHousingConfig()
}

public struct HousingAndConstructionConstructionRiskConfig: Codable, Sendable, Equatable {
    public var riskUpgradeEarlySlotsPerLevel: Double

    public init(riskUpgradeEarlySlotsPerLevel: Double = 0.21) {
        self.riskUpgradeEarlySlotsPerLevel = riskUpgradeEarlySlotsPerLevel
    }
    public static let defaults = HousingAndConstructionConstructionRiskConfig()
}

public struct HousingAndConstructionConstructionConfig: Codable, Sendable, Equatable {
    public var maximumProductionBuildingLevel: Int
    public var mainBuildingBonusDivisor: Double
    public var woodworkingNailThreshold: Int
    public var defaultCollapseAfterDays: Int
    public var automaticUpgradeGains: Int
    public var toolDurationDays: Int
    public var constructionWoodPerLevel: Int
    public var constructionIronPerLevel: Int
    public var constructionMasonryPerLevel: Int
    public var constructionDiscountScale: Int
    public var maximumConstructionWorkdays: Int
    public var constructionIdleDays: Int
    public var builderBaseWorkUnits: Int
    public var roadTravelMultiplier: Double
    public var risk: HousingAndConstructionConstructionRiskConfig

    public init(maximumProductionBuildingLevel: Int = 20, mainBuildingBonusDivisor: Double = 100.0, woodworkingNailThreshold: Int = 20, defaultCollapseAfterDays: Int = 10, automaticUpgradeGains: Int = 5, toolDurationDays: Int = 10, constructionWoodPerLevel: Int = 10, constructionIronPerLevel: Int = 5, constructionMasonryPerLevel: Int = 5, constructionDiscountScale: Int = 100, maximumConstructionWorkdays: Int = 15, constructionIdleDays: Int = 2, builderBaseWorkUnits: Int = 100, roadTravelMultiplier: Double = 0.75, risk: HousingAndConstructionConstructionRiskConfig = .defaults) {
        self.maximumProductionBuildingLevel = maximumProductionBuildingLevel
        self.mainBuildingBonusDivisor = mainBuildingBonusDivisor
        self.woodworkingNailThreshold = woodworkingNailThreshold
        self.defaultCollapseAfterDays = defaultCollapseAfterDays
        self.automaticUpgradeGains = automaticUpgradeGains
        self.toolDurationDays = toolDurationDays
        self.constructionWoodPerLevel = constructionWoodPerLevel
        self.constructionIronPerLevel = constructionIronPerLevel
        self.constructionMasonryPerLevel = constructionMasonryPerLevel
        self.constructionDiscountScale = constructionDiscountScale
        self.maximumConstructionWorkdays = maximumConstructionWorkdays
        self.constructionIdleDays = constructionIdleDays
        self.builderBaseWorkUnits = builderBaseWorkUnits
        self.roadTravelMultiplier = roadTravelMultiplier
        self.risk = risk
    }
    public static let defaults = HousingAndConstructionConstructionConfig()
}

public struct HousingAndConstructionConfig: Codable, Sendable, Equatable {
    public var housing: HousingAndConstructionHousingConfig
    public var construction: HousingAndConstructionConstructionConfig

    public init(housing: HousingAndConstructionHousingConfig = .defaults, construction: HousingAndConstructionConstructionConfig = .defaults) {
        self.housing = housing
        self.construction = construction
    }
    public static let defaults = HousingAndConstructionConfig()
}

public struct ChickenCoopConfig: Codable, Sendable, Equatable {
    public var coopStarterHens: Int
    public var extraCoopStarterHens: Int
    public var maximumChickenCoopCount: Int
    public var coopAnimalCapacity: Int
    public var chickenNestVisitMinutes: Int
    public var chickenNestBoxes: Int

    public init(coopStarterHens: Int = 4, extraCoopStarterHens: Int = 3, maximumChickenCoopCount: Int = 6, coopAnimalCapacity: Int = 15, chickenNestVisitMinutes: Int = 30, chickenNestBoxes: Int = 4) {
        self.coopStarterHens = coopStarterHens
        self.extraCoopStarterHens = extraCoopStarterHens
        self.maximumChickenCoopCount = maximumChickenCoopCount
        self.coopAnimalCapacity = coopAnimalCapacity
        self.chickenNestVisitMinutes = chickenNestVisitMinutes
        self.chickenNestBoxes = chickenNestBoxes
    }
    public static let defaults = ChickenCoopConfig()
}

public struct ChickenChickensConfig: Codable, Sendable, Equatable {
    public var chickenGroupMaximum: Int
    public var chickenFamilyProximity: Int
    public var chickenMoveMaxInterval: Int
    public var chickenForageRadius: Int
    public var chickMaturityDays: Int

    public init(chickenGroupMaximum: Int = 3, chickenFamilyProximity: Int = 1, chickenMoveMaxInterval: Int = 120, chickenForageRadius: Int = 3, chickMaturityDays: Int = 7) {
        self.chickenGroupMaximum = chickenGroupMaximum
        self.chickenFamilyProximity = chickenFamilyProximity
        self.chickenMoveMaxInterval = chickenMoveMaxInterval
        self.chickenForageRadius = chickenForageRadius
        self.chickMaturityDays = chickMaturityDays
    }
    public static let defaults = ChickenChickensConfig()
}

public struct ChickenEggsConfig: Codable, Sendable, Equatable {
    public var eggLayChance: Double
    public var broodyChance: Double
    public var broodDays: Int
    public var eggsPerCollection: Int

    public init(eggLayChance: Double = 0.33, broodyChance: Double = 0.1, broodDays: Int = 3, eggsPerCollection: Int = 4) {
        self.eggLayChance = eggLayChance
        self.broodyChance = broodyChance
        self.broodDays = broodDays
        self.eggsPerCollection = eggsPerCollection
    }
    public static let defaults = ChickenEggsConfig()
}

public struct ChickenConfig: Codable, Sendable, Equatable {
    public var coop: ChickenCoopConfig
    public var chickens: ChickenChickensConfig
    public var eggs: ChickenEggsConfig

    public init(coop: ChickenCoopConfig = .defaults, chickens: ChickenChickensConfig = .defaults, eggs: ChickenEggsConfig = .defaults) {
        self.coop = coop
        self.chickens = chickens
        self.eggs = eggs
    }
    public static let defaults = ChickenConfig()
}

public struct CatCatsConfig: Codable, Sendable, Equatable {
    public var catCatchRadius: Double
    public var catRoamRadius: Int
    public var catPauseMinutes: Int

    public init(catCatchRadius: Double = 1.0, catRoamRadius: Int = 3, catPauseMinutes: Int = 10) {
        self.catCatchRadius = catCatchRadius
        self.catRoamRadius = catRoamRadius
        self.catPauseMinutes = catPauseMinutes
    }
    public static let defaults = CatCatsConfig()
}

public struct CatMiceConfig: Codable, Sendable, Equatable {
    public var mouseAppearanceChance: Double
    public var mouseFatalMissedNights: Int
    public var mouseSpeedFactor: Double

    public init(mouseAppearanceChance: Double = 0.02, mouseFatalMissedNights: Int = 2, mouseSpeedFactor: Double = 2.0) {
        self.mouseAppearanceChance = mouseAppearanceChance
        self.mouseFatalMissedNights = mouseFatalMissedNights
        self.mouseSpeedFactor = mouseSpeedFactor
    }
    public static let defaults = CatMiceConfig()
}

public struct CatConfig: Codable, Sendable, Equatable {
    public var cats: CatCatsConfig
    public var mice: CatMiceConfig

    public init(cats: CatCatsConfig = .defaults, mice: CatMiceConfig = .defaults) {
        self.cats = cats
        self.mice = mice
    }
    public static let defaults = CatConfig()
}

public struct MoodConfig: Codable, Sendable, Equatable {
    public var moodBoostDurationMinutes: Int
    public var moodPenaltyDurationMinutes: Int
    public var birthMoodPenaltyMultiplier: Double
    public var moodHappyProductionMultiplier: Double
    public var moodAngryProductionMultiplier: Double
    public var moodHappyLearningMultiplier: Double
    public var moodAngryLearningMultiplier: Double

    public init(moodBoostDurationMinutes: Int = 360, moodPenaltyDurationMinutes: Int = 360, birthMoodPenaltyMultiplier: Double = 0.75, moodHappyProductionMultiplier: Double = 1.1, moodAngryProductionMultiplier: Double = 0.9, moodHappyLearningMultiplier: Double = 1.1, moodAngryLearningMultiplier: Double = 0.9) {
        self.moodBoostDurationMinutes = moodBoostDurationMinutes
        self.moodPenaltyDurationMinutes = moodPenaltyDurationMinutes
        self.birthMoodPenaltyMultiplier = birthMoodPenaltyMultiplier
        self.moodHappyProductionMultiplier = moodHappyProductionMultiplier
        self.moodAngryProductionMultiplier = moodAngryProductionMultiplier
        self.moodHappyLearningMultiplier = moodHappyLearningMultiplier
        self.moodAngryLearningMultiplier = moodAngryLearningMultiplier
    }
    public static let defaults = MoodConfig()
}

public struct TransportAndMovementConfig: Codable, Sendable, Equatable {
    public var carriageHorseCount: Int
    public var movementSlowdownFactor: Double
    public var busSpeedRelativeToWalking: Double
    public var busStopWaitMinutes: Int
    public var legacyBusStopWaitMinutes: Int

    public init(carriageHorseCount: Int = 2, movementSlowdownFactor: Double = 0.5, busSpeedRelativeToWalking: Double = 2.0, busStopWaitMinutes: Int = 8, legacyBusStopWaitMinutes: Int = 24) {
        self.carriageHorseCount = carriageHorseCount
        self.movementSlowdownFactor = movementSlowdownFactor
        self.busSpeedRelativeToWalking = busSpeedRelativeToWalking
        self.busStopWaitMinutes = busStopWaitMinutes
        self.legacyBusStopWaitMinutes = legacyBusStopWaitMinutes
    }
    public static let defaults = TransportAndMovementConfig()
}

public struct PopulationBirthConfig: Codable, Sendable, Equatable {
    public var birthChance: Double
    public var pregnancyDays: Int

    public init(birthChance: Double = 0.2, pregnancyDays: Int = 1) {
        self.birthChance = birthChance
        self.pregnancyDays = pregnancyDays
    }
    public static let defaults = PopulationBirthConfig()
}

public struct PopulationImmigrationConfig: Codable, Sendable, Equatable {
    public var immigrationIntervalDays: IntRangeConfig
    public var immigrantLanguageDays: Int

    public init(immigrationIntervalDays: IntRangeConfig = .init(min: 30, max: 45), immigrantLanguageDays: Int = 180) {
        self.immigrationIntervalDays = immigrationIntervalDays
        self.immigrantLanguageDays = immigrantLanguageDays
    }
    public static let defaults = PopulationImmigrationConfig()
}

public struct PopulationHouseholdRulesConfig: Codable, Sendable, Equatable {
    public var strictChildLimit: Int
    public var adoptionFee: Int
    public var extremeChildPenalty: Int

    public init(strictChildLimit: Int = 2, adoptionFee: Int = 100, extremeChildPenalty: Int = 1000) {
        self.strictChildLimit = strictChildLimit
        self.adoptionFee = adoptionFee
        self.extremeChildPenalty = extremeChildPenalty
    }
    public static let defaults = PopulationHouseholdRulesConfig()
}

public struct PopulationDecisionWeightsConfig: Codable, Sendable, Equatable {
    public var workerSurvivalScore: Int
    public var workerVillageScore: Int
    public var housingPriorityFraction: Double

    public init(workerSurvivalScore: Int = 3, workerVillageScore: Int = 1, housingPriorityFraction: Double = 0.5) {
        self.workerSurvivalScore = workerSurvivalScore
        self.workerVillageScore = workerVillageScore
        self.housingPriorityFraction = housingPriorityFraction
    }
    public static let defaults = PopulationDecisionWeightsConfig()
}

public struct PopulationGeneralConfig: Codable, Sendable, Equatable {
    public var housingMaximumPriorityFraction: Double

    public init(housingMaximumPriorityFraction: Double = 0.99) {
        self.housingMaximumPriorityFraction = housingMaximumPriorityFraction
    }
    public static let defaults = PopulationGeneralConfig()
}

public struct PopulationConfig: Codable, Sendable, Equatable {
    public var birth: PopulationBirthConfig
    public var immigration: PopulationImmigrationConfig
    public var household_rules: PopulationHouseholdRulesConfig
    public var decision_weights: PopulationDecisionWeightsConfig
    public var general: PopulationGeneralConfig

    public init(birth: PopulationBirthConfig = .defaults, immigration: PopulationImmigrationConfig = .defaults, household_rules: PopulationHouseholdRulesConfig = .defaults, decision_weights: PopulationDecisionWeightsConfig = .defaults, general: PopulationGeneralConfig = .defaults) {
        self.birth = birth
        self.immigration = immigration
        self.household_rules = household_rules
        self.decision_weights = decision_weights
        self.general = general
    }
    public static let defaults = PopulationConfig()
}

public struct NewspaperConfig: Codable, Sendable, Equatable {
    public var newspaperIntervalDays: Int
    public var newspaperPublicationMinute: Int
    public var newspaperGiftMinimumChance: Double
    public var newspaperDeliveryDirectionChance: Double

    public init(newspaperIntervalDays: Int = 7, newspaperPublicationMinute: Int = 330, newspaperGiftMinimumChance: Double = 0.125, newspaperDeliveryDirectionChance: Double = 0.5) {
        self.newspaperIntervalDays = newspaperIntervalDays
        self.newspaperPublicationMinute = newspaperPublicationMinute
        self.newspaperGiftMinimumChance = newspaperGiftMinimumChance
        self.newspaperDeliveryDirectionChance = newspaperDeliveryDirectionChance
    }
    public static let defaults = NewspaperConfig()
}

public struct RiskConfig: Codable, Sendable, Equatable {
    public var newspaperGiftRiskChanceRange: Double
    public var riskMaximum: Int
    public var riskWeightScale: Int
    public var riskGeneralWeights: [Int]
    public var riskBirthChanceRange: Double
    public var riskEffectReference: Double

    public init(newspaperGiftRiskChanceRange: Double = 0.125, riskMaximum: Int = 6, riskWeightScale: Int = 10000, riskGeneralWeights: [Int] = [3300, 2833, 2367, 1900, 1433, 967, 500], riskBirthChanceRange: Double = 0.8, riskEffectReference: Double = 4.98) {
        self.newspaperGiftRiskChanceRange = newspaperGiftRiskChanceRange
        self.riskMaximum = riskMaximum
        self.riskWeightScale = riskWeightScale
        self.riskGeneralWeights = riskGeneralWeights
        self.riskBirthChanceRange = riskBirthChanceRange
        self.riskEffectReference = riskEffectReference
    }
    public static let defaults = RiskConfig()
}

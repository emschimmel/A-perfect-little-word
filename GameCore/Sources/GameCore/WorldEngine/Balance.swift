/// Every balance number lives here, with its decision. TODO(design) marks values the designer has not decided.
public enum Balance {
    // Time (D-215, D-184, D-186)
    public static let minutesPerDay = 1440
    public static let realSecondsPerDay = 900.0 // D-774
    public static let sunriseMinute = 7 * 60
    public static let sunsetMinute = 19 * 60

    // Seasons (D-345)
    public static let daysPerSeason = 20

    // Weather (D-390)
    public static let weatherChangeMinutes = 6 * 60
    public static let firstWeatherChangeMinute = 3 * 60
    public static let nightTemperatureOffset = -10
    public static let rainChance = 0.20
    public static let stormChance = 0.05
    // D-402: 20% snow in winter and 20% heatwave in summer per weather change.
    public static let snowChance = 0.20
    public static let heatwaveChance = 0.20
    public static let slipChanceAtMinusTen = 0.75
    public static let slipFreeTemperature = 0
    public static let slipMaxTemperature = -10
    static let slipTravelDelayMinutes = 3 // D-410/D-427 Q22
    static let winterDepartureMarginMinutes = 5 // D-410/D-427 Q22

    // Starter village (D-141, D-142, D-145, D-319; draft lines 98–104)
    public static let starterLevel = 1
    public static let hotelStayPrice = 100 // D-766
    public static let hotelCheckoutMinute = 10 * 60 // D-767
    public static let hotelWakeMinute = 7 * 60 // D-768
    public static let hotelRoomsPerFloor = 3 // D-829
    public static let starterHouseCapacity = 2
    public static let starterWorkerCapacity = 1 // D-78, D-312
    public static let starterCoinsPerAdult = 100
    public static let starterTradeSkill = 10
    public static let starterBuildingSkill = 5
    public static let starterHousingTaxPerAdult = 1 // D-226
    public static let nameMaximumLength = 20 // D-64

    // Gathering and discovery (D-40, D-62, D-69, D-74, D-153, D-273)
    static let initialObjectsPerKind = 4
    static let objectsPerWorkday = 2
    static let maximumObjectsPerKind = 50
    static let collectedKindReplenishment = 1
    static let uncollectedKindMaximumReplenishment = 4
    static let gathererDailyYield = 20
    static let huntedAnimalFood = 20
    static let gatheredPlantFood = 10
    static let appleTreeChance = 0.10 // D-707
    static let pearTreeChance = 0.10 // D-707
    static let fruitTreeBearingChance = 0.60 // D-692
    static let fruitFoodPoints = 5 // D-687/D-689/D-691
    static let visitorGatheringYield = 10 // D-538/D-540, per completed object
    static let scavengerCollectBonusMultiplier = 2 // D-625: twice the collected amount extra.
    static let scavengerGatheredRewardSources = 4 // D-626/D-627: four collected source objects.
    static let scavengerDailyQuestCount = 10 // D-662.
    static let scavengerMinimumFindCount = 3 // D-625/D-627.
    static let scavengerDailyCandidateCount = 30 // D-644/D-645.
    static let scavengerDailyPotentialPlacementCount = 6 // D-665.
    static let scavengerMaximumFindNumerator = 3 // D-662: 60%.
    static let scavengerMaximumFindDenominator = 5
    static let scavengerOutsideFindDenominator = 2 // D-662/D-666: at most half.
    static let scavengerDoRewardFood = 100 // D-625.
    static let scavengerCraftRewardMinutes = 4 * 60 // D-626/D-628: four in-game hours.
    static let scavengerReferenceWorkbenchLevel = 1 // D-628, user clarification.
    static let scavengerReferenceCastleLevel = 1 // D-628, user clarification.
    static let visitorGatheringXPPerItem = 1 // D-631, per collected inventory unit
    static let visitorXPPerLevel = 10 // D-631, multiplied by current level
    static let skillXPBase = 90 // D-778: one baseline school day.
    static let skillXPIncrement = 10 // D-778: linear increase per level.
    static let residentFullDayXP = 90.0 // D-778: before school bonuses.
    static let residentWorkdayXP = 45.0 // D-778: actual work, before school bonuses.
    static let homeDinnerCookingXP = 9.0 // D-736, expressed in D-778 XP units.
    static let restaurantMinimumCookingLevel = 10 // D-724: build/work threshold.
    static let restaurantDiningChance = 0.8 // D-815: initial calibration.
    static let restaurantRecentMoodDiningMultiplier = 1.1 // D-828 recent restaurant mood boost (tentative start, 2026-12-26).
    static let moodBoostDurationMinutes = 360 // D-824: 6 in-game hours (proposed).
    static let moodPenaltyDurationMinutes = 360 // D-823/D-825: 6 in-game hours (TODO(design)).
    static let birthMoodPenaltyMultiplier = 0.75 // D-823: not-happy (angry/neutral) mother lowers chance (confirmed 2026-12-26).
    static let moodHappyProductionMultiplier = 1.1 // D-823: +10% (confirmed 2026-12-26).
    static let moodAngryProductionMultiplier = 0.9 // D-823: -10% (confirmed 2026-12-26).
    static let moodHappyLearningMultiplier = 1.1 // D-823: +10% (tentative 2026-12-26).
    static let moodAngryLearningMultiplier = 0.9 // D-823: -10% (tentative 2026-12-26).
    static let moodHappyTeacherBonus = 0.05 // D-823: +5% (tentative 2026-12-26).
    static let moodHappyTeacherSkill10Bonus = 0.10 // D-823: extra +10% when relevant skill >=10 (tentative).
    static let newspaperRestaurantChanceMultiplier = 1.25 // D-814/D-815.
    static let restaurantMealPricePerPerson = 50 // D-724.
    static let restaurantFoodPerHousehold = 200 // D-724.
    static let restaurantDinnerDurationMinutes = 60 // D-724 (restaurants).
    static let feastMealPricePerPerson = 50 // D-754 (feast food-stall portion).
    static let restaurantOpenMinute = 16 * 60
    static let restaurantCloseMinute = 22 * 60
    static func restaurantTables(level: Int) -> Int { 1 + [5, 10, 15, 20].filter { level >= $0 }.count } // D-725
    static let residentXPRoundingTolerance = 1e-9 // D-632: accumulated fractional work precision.
    public static let visitorGatheringDurationMilliseconds = 15_000 // D-538/D-573
    static let adulthoodSkillLevel = 10 // D-343
    static let minimumWorkSkill = 1
    static let maximumWorkSkill = 40 // D-73
    static let sightBase = 1.0
    static let sightSkillDivisor = 13.0

    // Per-worker production and inputs (D-76, D-298, D-342, D-396)
    static let maximumProductionBuildingLevel = 20
    static let productionFactors = 2.0 // D-76
    static let farmProductionBase = 70.0 // D-776
    static let craftingProductionBase = 10.0
    static let farmProductionMultiplier = 12.0
    static let craftingProductionMultiplier = 5.0
    static let mainBuildingBonusDivisor = 100.0
    static let craftingInputPerWorker = 10
    static let sheepFoodPerWool = 10 // D-694
    static let residentCraftTaskMinutes = 60 // D-584: resident work orders, excluding travel.
    public static let visitorCraftingBatchMinutes = 660 // D-578: 07:00–18:00
    static var residentWorkdayMinutes: Int { dinnerMinute - workStartMinute } // D-87
    static let woodworkingNailThreshold = 20

    // Work and food wages (D-139/D-140/D-293/D-296/D-68/D-270)
    static let departureMinute = 6 * 60 + 30
    static var earliestHouseholdDepartureMinute: Int {
        earliestHouseholdBreakfastMinute + householdBreakfastDuration
    }
    static let workStartMinute = 7 * 60
    static let queenBreakfastMinute = 7 * 60 // D-439
    static let queenEarliestDepartureMinute = 7 * 60 + 30 // D-443
    static let queenBedtimeMinute = 22 * 60 // D-438
    static let queenDinnerEndMinute = 18 * 60 + 30 // D-464
    static let queenRoomMinimumMinutes = 60 // D-441
    static let queenRoomMaximumMinutes = 120 // D-441
    static let bridgeOpenMinutes = 60 // D-344
    static let bridgeTransitionMinutes = 1 // Presentation duration at minute resolution, D-344.
    public static let stableHorseCount = 3 // D-550
    public static let carriageHorseCount = 2 // D-550
    public static let castleHorseKeeperWorkHours = (startMinute: 7 * 60, endMinute: 19 * 60) // D-552: end exclusive.
    static let jesterPerformanceMinutes = 15 // D-346
    static let jesterRestMinutes = 30 // D-346
    static let schoolEndMinute = 14 * 60 + 15 // D-87
    static let studentsPerTeacher = 10 // D-312
    static let schoolProgressPerLevel = 40 // D-259
    static let schoolProgressPerBuildingLevel = 2 // D-259
    static let foodWage = 15
    static let housingTaxPerAdult = 1 // D-226/D-248
    static let chestChance = 0.005
    static let chestCoins = 1000
    static let workSkillChance = 0.01
    static let foodDemandDays = 1 // D-427 Q19
    static let adultLearningMaximumFoodDays = 2 // D-789
    static let newAdultMovingFood = 5 // D-781
    static let newAdultMoveMinimumRemainingFood = 15 // D-781: move waits if <= 15 remains
    static let gatheringMinutesPerObject = 0 // D-427 Q19

    static let houseVacancyMinutes = 10 * minutesPerDay // D-718 (was 2 days; D-281/D-282)
    static let maximumHouseLevel = 10 // D-46
    static let woodOnlyHouseUpgradeMaximumLevel = 3 // D-520
    static let automaticUpgradeGains = 5 // D-72/D-250

    // House slots by level (D-142).
    static func houseCapacity(level: Int) -> Int {
        switch level {
        case ...2: return 2
        case ...4: return 3
        case ...6: return 4
        case ...9: return 5
        default: return 6
        }
    }

    // D-78/D-312: gathering, crafting, farm and teacher slots by level.
    static func workerCapacity(level: Int) -> Int {
        switch level {
        case ...5: return 1
        case ...10: return 2
        case ...15: return 3
        case ...19: return 4
        default: return 5
        }
    }

    static let toolDurationDays = 10 // D-278/D-279
    static let toolSkillBonus = 1 // D-265
    static let pencilSkillChance = 0.01 // D-253
    static let toolBasePrice = 300 // D-79
    static let furnitureBasePrice = 300 // D-79
    static let furnitureMinimumSkill = 6 // D-79
    static let nailBasePrice = 200 // D-79
    static let decorationBasePrice = 100 // D-79
    static let shovelPencilMinimumSkill = 10 // D-79
    static let pickaxeMinimumSkill = 14 // D-79
    static let gunMinimumSkill = 16 // D-79
    static let nailsMinimumSkill = 6 // D-79

    // Builder-led projects (D-268/D-310/D-311/D-313/D-322/D-385/D-386).
    static let constructionCoinsPerLevel = 10
    static let constructionWoodPerLevel = 10
    static let constructionIronPerLevel = 5
    static let constructionMasonryPerLevel = 5
    static let constructionDiscountScale = 100
    static let maximumConstructionWorkdays = 15
    static let constructionIdleDays = 2
    static let farmFenceUpgradeLevel = 13 // D-300/D-313
    static let farmGrindingStoneUpgradeLevel = 15 // D-300/D-313
    static let farmSpecialItemsPerUpgrade = 1 // D-313
    static let brickCraftMinimumSkill = 6 // D-79
    static let brickBasePrice = 300 // D-79
    static let fenceCraftMinimumSkill = 12 // D-79
    static let grindingStoneCraftMinimumSkill = 14 // D-79
    static let fenceBasePrice = 100 // D-79
    static let grindingStoneBasePrice = 500 // D-79

    // Market (D-267, D-317, D-318, D-354)
    static let firstMarketCost = 10 // D-404
    static let firstMarketWorkUnits = 100 // D-311
    static let builderBaseWorkUnits = 100 // D-268
    static let marketUnusedDaysBeforeCollapse = 10 // D-718 (was 2; D-31/D-283)
    static let farmUnusedDaysBeforeCollapse = 10 // D-718 (was 2; D-341/D-283)
    static let marketOfferSlots = 10 // D-432: sale places per market
    static let marketPriorityKinds: [ResourceKind] = [.food, .wood, .stone, .iron] // D-433: one priority place each
    static let marketFoodReserveDays = 2 // D-408
    static let basicMarketPrice = 10
    static let marketPriceScale = 100
    static let queenPurchaseChance = 0.75
    static let queenArrivalBeforeClose = 60
    static let queenShoppingBeforeClose = 10

    // Population (D-326, D-327, D-329, D-90/D-389)
    static let birthChance = 0.20 // D-777
    static let pregnancyDays = 1 // D-522
    // Immigration (D-546/D-548).
    static let immigrationIntervalDays = 30...45
    static let immigrantLanguageDays = 180
    static let immigrantAdultSkillLevel = 10
    static let immigrantHouseFood = 1_000
    static let immigrantHouseCoins = 1_000
    static let immigrantHouseMaterial = 50
    static let strictChildLimit = 2
    static let adoptionFee = 100 // D-45
    static let extremeChildPenalty = 1000 // D-92/D-237

    // Cats and mice (D-60/D-178/D-191/D-199/D-200/D-201/D-202).
    static let mouseAppearanceChance = 0.02
    static let mouseFood = 5
    static let mouseFatalMissedNights = 2
    static let mouseSpeedFactor = 2.0
    static let catCatchRadius = 1.0 // D-201
    static let catRoamRadius = 3
    static let catPauseMinutes = 10
    static let catsPerHouse = 5

    // Coop (D-55/D-395).
    static let coopStarterHens = 4
    static let extraCoopStarterHens = 3 // D-499
    static let maximumChickenCoopCount = 6 // D-554: one starter plus five added coops
    static let chickenGroupMaximum = 3 // D-395
    /// D-474: extra cost for a step outside the animal's preferred house-adjacent zone.
    static let animalHouseSideWeight = 0.5
    static let chickenFamilyProximity = 1 // D-55/D-409/D-427 Q24
    static let chickenMoveMaxInterval = 120 // D-410/D-427 Q23
    static let chickenForageRadius = 3 // D-59/D-427 Q24
    static let coopAnimalCapacity = 15 // D-668
    static let chickMaturityDays = 7 // D-669
    static let coopHenFood = 20 // D-668
    static let coopFoodPerCollection = 20 // D-670
    static let eggLayChance = 0.33
    static let chickenNestVisitMinutes = 30 // D-509/D-651
    static let chickenNestBoxes = 4 // D-509/D-659
    static let broodyChance = 0.10
    static let broodDays = 3
    static let eggsPerCollection = 4
    static let eggFood = 5

    // Grid movement (D-370, D-392, D-595, D-774)
    /// D-392 adult pace (one standard house-width per in-game minute). Since
    /// D-595 it only applies to journeys already in progress in an older save.
    public static let legacyWalkingMinutesPerHouseWidth = 1.0
    /// D-774: preserve relative speeds while allowing travel across Knetterveen
    /// within 20 in-game minutes.
    public static let movementSlowdownFactor = 0.5
    /// Adult pace for routes started under the current rules.
    public static let walkingMinutesPerHouseWidth = legacyWalkingMinutesPerHouseWidth * movementSlowdownFactor
    static let roadTravelMultiplier = 0.75
    // D-725: five real seconds at 1x, converted using the D-774 day length.
    static let busSpeedRelativeToWalking = 2.0
    static let busStopWaitMinutes = 8
    static let legacyBusStopWaitMinutes = 24

    // Assignment priorities (D-387)
    static let workerSurvivalScore = 3
    static let workerHouseholdScore = 2
    static let workerVillageScore = 1
    static let queenSurvivalScore = 4
    static let queenHouseholdScore = 2
    static let queenVillageScore = 3

    // Meal timing and portions (D-158, D-159, D-164, D-293)
    public static let breakfastMinute = 6 * 60
    static let earliestHouseholdBreakfastMinute = 5 * 60 + 30 // D-719
    static let householdBreakfastDuration = 30 // D-166
    static let newspaperIntervalDays = 7 // D-802
    static let newspaperPublicationMinute = 5 * 60 + 30 // D-805
    static let newspaperAcuteMissedMeals = 2 // D-810/D-812: emergency-only first implementation.
    static let newspaperGiftMinimumChance = 0.125 // D-811/D-812: sceptical giving.
    static let newspaperGiftRiskChanceRange = 0.125 // D-801/D-812.
    static let newspaperNonFoodGiftReserve = 1 // D-801/D-812: retain one unit below maximum risk.
    static let newspaperDeliveryDirectionChance = 0.5 // D-812: deterministic collect/deliver preference.
    public static let dinnerMinute = 18 * 60
    public static let dinnerEndMinute = dinnerMinute + 30 // D-166
    // User decision 2026-12-11; no D-number recorded: frost excludes garden dining.
    public static let dinnerOutdoorMinimumExclusiveCelsius = 0
    public static let childBreakfastFood = 2
    public static let childDinnerFood = 3
    public static let mealsPerDay = 2 // D-158
    public static let fatalMissedMeals = 4 // D-165

    // Food (D-39, D-43, D-42)
    public static let adultFoodPerDay = 10
    public static let childFoodPerDay = 5
    public static let queenFoodPerDay = 20
    public static let startFoodDaysPerHouse = 4 // D-429: food for all of a starter house's residents
    public static let startFoodMainBuilding = 100
    // D-417: weights in ten-thousandths; queen risk is always zero.
    static let riskMaximum = 6
    static let riskWeightScale = 10_000
    static let riskGeneralWeights = [3300, 2833, 2367, 1900, 1433, 967, 500]
    static let riskHouseholdWeights = [5000, 4417, 3833, 3250, 2667, 2083, 1500]
    // D-462: agreed v1 risk effects; no change when effective risk is zero.
    static let riskBirthChanceRange = 0.80 // D-782: 20% through 100%.
    static let riskFoodTolerancePerLevel = 0.20
    static let riskBuildFoodTolerancePerLevel = 0.17
    static let riskJobFoodTolerancePerLevel = 0.15
    static let riskUpgradeEarlySlotsPerLevel = 0.21
    // D-462: retain the nonlinear effect used by World.riskEffect(for:).
    static let riskEffectReference = 4.98 // D-417: 6 × (0.33 + 0.50)
    static let riskBuildSkillMarginPerLevel = 1.0
    // D-421: TODO(design): calibrate the point at which housing outranks
    // ordinary construction and the estimated market lead time.
    static let housingPriorityFraction = 0.5
    static let housingMaximumPriorityFraction = 0.99
    static let housingMarketLeadDays = 1
    // D-419 TODO(design): economic value is skill sum × remaining-work proxy.
    // Adult age is unspecified: give all adults the same proxy, and children
    // the same proxy plus years still to reach adulthood.
    static let queenEconomicAdultWorkProxy = 10
    static let queenEconomicChildWorkProxy = 15
    static let queenEconomicHighRiskStep = 5
    static let queenEconomicInvestedDayWeight = 2
    static let queenEconomicRemainingSchoolDayWeight = 1
    static let queenEconomicBirthBonus = 0.10
}

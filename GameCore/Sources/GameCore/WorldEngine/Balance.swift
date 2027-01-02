/// Every balance number lives here, with its decision. TODO(design) marks values the designer has not decided.
public enum Balance {
    // Time (D-215, D-184, D-186)
    public static var minutesPerDay = 1440
    public static var realSecondsPerDay = 900.0 // D-774
    public static var sunriseMinute = 7 * 60
    public static var sunsetMinute = 19 * 60

    // Seasons (D-345)
    public static var daysPerSeason = 20
    static var fairDays = 7 // D-873: spring days 1–7.
    static var fairOpenMinute = 16 * 60 // D-865.
    static var fairCloseMinute = 22 * 60 // D-865.
    static var fairSouvenirInitialPrice = 10 // D-886; applied from fair configuration.
    static var fairAdmissionPrice = 100 // D-938: configured initial price.
    static let fairAdmissionPriceMinimum = 0 // D-938.
    static let fairAdmissionPriceMaximum = 1_000 // D-938.
    static var fairMoodEndMinute = 22 * 60 // D-915; applied from fair configuration.
    static var fairChildLearningBonus = 0.25 // D-894.
    static var fairAdultWorkBonus = 0.10 // D-894.
    static var fairSouvenirCarryDays = 7 // D-888/D-916.
    static var fairChildInitiativeWeight = 2 // D-893: operational attendance choice.
    static var fairSouvenirPurchaseChance = 0.5 // D-893: operational purchase choice.
    static var fairFoodStaffPayment = 10 // D-896: per free portion served.
    static var fairResidentRideMinutes = 20 // D-920: one resident ride.
    static var fairMinimumResidents = 20 // D-931: residents required at fair-week start.
    static var fairSecondStallVisitorThreshold = 15 // D-932: east stall opens above this site occupancy.

    // Weather (D-390)
    public static var weatherChangeMinutes = 6 * 60
    public static var firstWeatherChangeMinute = 3 * 60
    public static var nightTemperatureOffset = -10
    public static var rainChance = 0.20
    public static var stormChance = 0.05
    // D-402: 20% snow in winter and 20% heatwave in summer per weather change.
    public static var snowChance = 0.20
    public static var heatwaveChance = 0.20
    public static var slipChanceAtMinusTen = 0.75
    public static var slipFreeTemperature = 0
    public static var slipMaxTemperature = -10
    static var slipTravelDelayMinutes = 3 // D-410/D-427 Q22
    static var winterDepartureMarginMinutes = 5 // D-410/D-427 Q22

    // Starter village (D-141, D-142, D-145, D-319; draft lines 98–104)
    public static var starterLevel = 1
    public static var hotelStayPrice = 100 // D-766
    public static var hotelCheckoutMinute = 10 * 60 // D-767
    public static var hotelWakeMinute = 7 * 60 // D-768
    public static var hotelRoomsPerFloor = 3 // D-829
    public static var starterHouseCapacity = 2
    public static var starterWorkerCapacity = 1 // D-78, D-312
    public static var starterCoinsPerAdult = 100
    public static var starterTradeSkill = 10
    public static var starterBuildingSkill = 5
    public static var starterHousingTaxPerAdult = 1 // D-226
    public static var nameMaximumLength = 20 // D-64

    // Gathering and discovery (D-40, D-62, D-69, D-74, D-153, D-273)
    static var initialObjectsPerKind = 4
    static var objectsPerWorkday = 2
    static var maximumObjectsPerKind = 50
    static var collectedKindReplenishment = 1
    static var uncollectedKindMaximumReplenishment = 4
    static var gathererDailyYield = 20
    static var huntedAnimalFood = 20
    static var gatheredPlantFood = 10
    static var appleTreeChance = 0.10 // D-707
    static var pearTreeChance = 0.10 // D-707
    static var fruitTreeBearingChance = 0.60 // D-692
    static var fruitFoodPoints = 5 // D-687/D-689/D-691
    static var visitorGatheringYield = 10 // D-538/D-540, per completed object
    static var scavengerCollectBonusMultiplier = 2 // D-625: twice the collected amount extra.
    static var scavengerGatheredRewardSources = 4 // D-626/D-627: four collected source objects.
    static var scavengerDailyQuestCount = 10 // D-662.
    static var scavengerMinimumFindCount = 3 // D-625/D-627.
    static var scavengerDailyCandidateCount = 30 // D-644/D-645.
    static var scavengerDailyPotentialPlacementCount = 6 // D-665.
    static var scavengerMaximumFindNumerator = 3 // D-662: 60%.
    static var scavengerMaximumFindDenominator = 5
    static var scavengerOutsideFindDenominator = 2 // D-662/D-666: at most half.
    static var scavengerDoRewardFood = 100 // D-625.
    static var scavengerCraftRewardMinutes = 4 * 60 // D-626/D-628: four in-game hours.
    static var scavengerReferenceWorkbenchLevel = 1 // D-628, user clarification.
    static var scavengerReferenceCastleLevel = 1 // D-628, user clarification.
    static var visitorGatheringXPPerItem = 1 // D-631, per collected inventory unit
    static var visitorXPPerLevel = 10 // D-631, multiplied by current level
    static var skillXPBase = 90 // D-778: one baseline school day.
    static var skillXPIncrement = 10 // D-778: linear increase per level.
    static var residentFullDayXP = 90.0 // D-778: before school bonuses.
    static var residentWorkdayXP = 45.0 // D-778: actual work, before school bonuses.
    static var homeDinnerCookingXP = 9.0 // D-736, expressed in D-778 XP units.
    static var restaurantMinimumCookingLevel = 10 // D-724: build/work threshold.
    static var restaurantDiningChance = 0.8 // D-815: initial calibration.
    static var restaurantRecentMoodDiningMultiplier = 1.1 // D-828 recent restaurant mood boost (tentative start, 2026-12-26).
    static var moodBoostDurationMinutes = 360 // D-824: 6 in-game hours (proposed).
    static var moodPenaltyDurationMinutes = 360 // D-823/D-825: 6 in-game hours (TODO(design)).
    static var outgrownWorkSkillLevel = 20 // D-946.
    static var newAdultMoodInfluence = 0.33 // D-954; provisional and configurable.
    static var childWishWaitingDays = [10, 20, 30] // D-955.
    static var childWishMoodStepDays = 10
    static var childWishMinimumInfluences = [0.0, 0.0, 0.0, 0.05]
    static var childWishMaximumInfluences = [0.02, 0.10, 0.20, 0.33]
    static var birthMoodPenaltyMultiplier = 0.75 // D-823: not-happy (angry/neutral) mother lowers chance (confirmed 2026-12-26).
    static var moodHappyProductionMultiplier = 1.1 // D-823: +10% (confirmed 2026-12-26).
    static var moodAngryProductionMultiplier = 0.9 // D-823: -10% (confirmed 2026-12-26).
    static var moodHappyLearningMultiplier = 1.1 // D-823: +10% (tentative 2026-12-26).
    static var moodAngryLearningMultiplier = 0.9 // D-823: -10% (tentative 2026-12-26).
    static var moodHappyTeacherBonus = 0.05 // D-823: +5% (tentative 2026-12-26).
    static var moodHappyTeacherSkill10Bonus = 0.10 // D-823: extra +10% when relevant skill >=10 (tentative).
    static var newspaperRestaurantChanceMultiplier = 1.25 // D-814/D-815.
    static var restaurantMealPricePerPerson = 50 // D-724.
    static var restaurantFoodPerHousehold = 200 // D-724.
    static var restaurantDinnerDurationMinutes = 60 // D-724 (restaurants).
    static var feastMealPricePerPerson = 50 // D-754 (feast food-stall portion).
    static var restaurantOpenMinute = 16 * 60
    static var restaurantCloseMinute = 22 * 60
    static func restaurantTables(level: Int) -> Int { 1 + [5, 10, 15, 20].filter { level >= $0 }.count } // D-725
    static var residentXPRoundingTolerance = 1e-9 // D-632: accumulated fractional work precision.
    public static var visitorGatheringDurationMilliseconds = 15_000 // D-538/D-573
    static var adulthoodSkillLevel = 10 // D-343
    static var minimumWorkSkill = 1
    static var maximumWorkSkill = 40 // D-73
    static var sightBase = 1.0
    static var sightSkillDivisor = 13.0

    // Per-worker production and inputs (D-76, D-298, D-342, D-396)
    static var maximumProductionBuildingLevel = 20
    static var productionFactors = 2.0 // D-76
    static var farmProductionBase = 70.0 // D-776
    static var craftingProductionBase = 10.0
    static var farmProductionMultiplier = 12.0
    static var craftingProductionMultiplier = 5.0
    static var mainBuildingBonusDivisor = 100.0
    static var craftingInputPerWorker = 10
    static var sheepFoodPerWool = 10 // D-694
    static var residentCraftTaskMinutes = 60 // D-584: resident work orders, excluding travel.
    public static var visitorCraftingBatchMinutes = 660 // D-578: 07:00–18:00
    static var residentWorkdayMinutes: Int { dinnerMinute - workStartMinute } // D-87
    static var woodworkingNailThreshold = 20

    // Work and food wages (D-139/D-140/D-293/D-296/D-68/D-270)
    static var departureMinute = 6 * 60 + 30
    static var earliestHouseholdDepartureMinute: Int {
        earliestHouseholdBreakfastMinute + householdBreakfastDuration
    }
    static var workStartMinute = 7 * 60
    static var workErrandMaximumMinutes = 60 // D-913/D-956.
    static var queenBreakfastMinute = 7 * 60 // D-439
    static var queenEarliestDepartureMinute = 7 * 60 + 30 // D-443
    static var queenBedtimeMinute = 22 * 60 // D-438
    static var queenDinnerEndMinute = 18 * 60 + 30 // D-464
    static var queenRoomMinimumMinutes = 60 // D-441
    static var queenRoomMaximumMinutes = 120 // D-441
    static var bridgeOpenMinutes = 60 // D-344
    static var bridgeTransitionMinutes = 1 // Presentation duration at minute resolution, D-344.
    public static var stableHorseCount = 3 // D-550
    public static var carriageHorseCount = 2 // D-550
    public static var castleHorseKeeperWorkHours = (startMinute: 7 * 60, endMinute: 19 * 60) // D-552: end exclusive.
    static var jesterPerformanceMinutes = 15 // D-346
    static var jesterRestMinutes = 30 // D-346
    static var schoolEndMinute = 14 * 60 + 15 // D-87
    static var studentsPerTeacher = 10 // D-312
    static var schoolProgressPerLevel = 40 // D-259
    static var schoolProgressPerBuildingLevel = 2 // D-259
    static var foodWage = 15
    static var housingTaxPerAdult = 1 // D-226/D-248
    static var chestChance = 0.005
    static var chestCoins = 1000
    static var workSkillChance = 0.01
    static var foodDemandDays = 1 // D-427 Q19
    static var adultLearningMaximumFoodDays = 2 // D-789
    static var newAdultMovingFood = 100 // D-781
    static var newAdultMoveMinimumRemainingFood = 0
    static var gatheringMinutesPerObject = 0 // D-427 Q19

    public static let defaultCollapseAfterDays = 10 // D-718
    nonisolated(unsafe) public static var debugCollapseAfterDays: Int? = nil
    static var collapseAfterDays: Int { max(1, debugCollapseAfterDays ?? defaultCollapseAfterDays) }
    static var houseVacancyMinutes: Int { collapseAfterDays * minutesPerDay } // D-718 (was 2 days; D-281/D-282)
    static var maximumHouseLevel = 10 // D-46
    static var woodOnlyHouseUpgradeMaximumLevel = 3 // D-520
    static var automaticUpgradeGains = 5 // D-72/D-250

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

    static var toolDurationDays = 10 // D-278/D-279
    static var toolSkillBonus = 1 // D-265
    static var pencilSkillChance = 0.01 // D-253
    static var toolBasePrice = 300 // D-79
    static var furnitureBasePrice = 300 // D-79
    static var furnitureMinimumSkill = 6 // D-79
    static var nailBasePrice = 200 // D-79
    static var decorationBasePrice = 100 // D-79
    static var shovelPencilMinimumSkill = 10 // D-79
    static var pickaxeMinimumSkill = 14 // D-79
    static var gunMinimumSkill = 16 // D-79
    static var nailsMinimumSkill = 6 // D-79

    // Builder-led projects (D-268/D-310/D-311/D-313/D-322/D-385/D-386).
    static var constructionCoinsPerLevel = 10
    static var constructionWoodPerLevel = 10
    static var constructionIronPerLevel = 5
    static var constructionMasonryPerLevel = 5
    static var constructionDiscountScale = 100
    static var maximumConstructionWorkdays = 15
    static var constructionIdleDays = 2
    static var farmFenceUpgradeLevel = 13 // D-300/D-313
    static var farmGrindingStoneUpgradeLevel = 15 // D-300/D-313
    static var farmSpecialItemsPerUpgrade = 1 // D-313
    static var brickCraftMinimumSkill = 6 // D-79
    static var brickBasePrice = 300 // D-79
    static var fenceCraftMinimumSkill = 12 // D-79
    static var grindingStoneCraftMinimumSkill = 14 // D-79
    static var fenceBasePrice = 100 // D-79
    static var grindingStoneBasePrice = 500 // D-79

    // Market (D-267, D-317, D-318, D-354)
    static var firstMarketCost = 10 // D-404
    static var firstMarketWorkUnits = 100 // D-311
    static var builderBaseWorkUnits = 100 // D-268
    static var marketUnusedDaysBeforeCollapse: Int { collapseAfterDays } // D-718 (was 2; D-31/D-283)
    static var farmUnusedDaysBeforeCollapse: Int { collapseAfterDays } // D-718 (was 2; D-341/D-283)
    static var marketOfferSlots = 10 // D-432: sale places per market
    static var marketPriorityKinds: [ResourceKind] = [.food, .wood, .stone, .iron] // D-433: one priority place each
    static var marketFoodReserveDays = 2 // D-408
    static var basicMarketPrice = 10
    static var marketPriceScale = 100
    static var queenPurchaseChance = 0.75
    static var queenArrivalBeforeClose = 60
    static var queenShoppingBeforeClose = 10

    // Population (D-326, D-327, D-329, D-90/D-389)
    static var birthChance = 0.20 // D-777
    static var pregnancyDays = 1 // D-522
    // Immigration (D-546/D-548).
    static var immigrationIntervalDays = 30...45
    static var immigrantLanguageDays = 180
    static var immigrantAdultSkillLevel = 10
    static var immigrantHouseFood = 1_000
    static var immigrantHouseCoins = 1_000
    static var immigrantHouseMaterial = 50
    static var strictChildLimit = 2
    static var adoptionFee = 100 // D-45
    static var extremeChildPenalty = 1000 // D-92/D-237

    // Cats and mice (D-60/D-178/D-191/D-199/D-200/D-201/D-202).
    static var mouseAppearanceChance = 0.02
    static var mouseFood = 5
    static var mouseFatalMissedNights = 2
    static var mouseSpeedFactor = 2.0
    static var catCatchRadius = 1.0 // D-201
    static var catRoamRadius = 3
    static var catPauseMinutes = 10
    static var catsPerHouse = 5

    // Coop (D-55/D-395).
    static var coopStarterHens = 4
    static var extraCoopStarterHens = 3 // D-499
    static var maximumChickenCoopCount = 6 // D-554: one starter plus five added coops
    static var chickenGroupMaximum = 3 // D-395
    /// D-474: extra cost for a step outside the animal's preferred house-adjacent zone.
    static var animalHouseSideWeight = 0.5
    static var chickenFamilyProximity = 1 // D-55/D-409/D-427 Q24
    static var chickenMoveMaxInterval = 120 // D-410/D-427 Q23
    static var chickenForageRadius = 3 // D-59/D-427 Q24
    static var coopAnimalCapacity = 15 // D-668
    static var chickMaturityDays = 7 // D-669
    static var coopHenFood = 20 // D-668
    static var coopFoodPerCollection = 20 // D-670
    static var eggLayChance = 0.33
    static var chickenNestVisitMinutes = 30 // D-509/D-651
    static var chickenNestBoxes = 4 // D-509/D-659
    static var broodyChance = 0.10
    static var broodDays = 3
    static var eggsPerCollection = 4
    static var eggFood = 5

    // Grid movement (D-370, D-392, D-595, D-774)
    /// D-392 adult pace (one standard house-width per in-game minute). Since
    /// D-595 it only applies to journeys already in progress in an older save.
    public static var legacyWalkingMinutesPerHouseWidth = 1.0
    /// D-774: preserve relative speeds while allowing travel across Knetterveen
    /// within 20 in-game minutes.
    public static var movementSlowdownFactor = 0.5
    /// Adult pace for routes started under the current rules.
    public static var walkingMinutesPerHouseWidth = legacyWalkingMinutesPerHouseWidth * movementSlowdownFactor
    static var roadTravelMultiplier = 0.75
    // D-725: five real seconds at 1x, converted using the D-774 day length.
    static var busSpeedRelativeToWalking = 2.0
    static var busStopWaitMinutes = 8
    static var legacyBusStopWaitMinutes = 24

    // Assignment priorities (D-387)
    static var workerSurvivalScore = 3
    static var workerHouseholdScore = 2
    static var workerVillageScore = 1
    static var queenSurvivalScore = 4
    static var queenHouseholdScore = 2
    static var queenVillageScore = 3

    // Meal timing and portions (D-158, D-159, D-164, D-293)
    public static var breakfastMinute = 6 * 60
    static var earliestHouseholdBreakfastMinute = 5 * 60 + 30 // D-719
    static var householdBreakfastDuration = 30 // D-166
    static var newspaperIntervalDays = 7 // D-802
    static var newspaperPublicationMinute = 5 * 60 + 30 // D-805
    static var newspaperAcuteMissedMeals = 2 // D-810/D-812: emergency-only first implementation.
    static var newspaperGiftMinimumChance = 0.125 // D-811/D-812: sceptical giving.
    static var newspaperGiftRiskChanceRange = 0.125 // D-801/D-812.
    static var newspaperNonFoodGiftReserve = 1 // D-801/D-812: retain one unit below maximum risk.
    static var newspaperDeliveryDirectionChance = 0.5 // D-812: deterministic collect/deliver preference.
    public static var dinnerMinute = 18 * 60
    public static var dinnerEndMinute = dinnerMinute + 30 // D-166
    // User decision 2026-12-11; no D-number recorded: frost excludes garden dining.
    public static var dinnerOutdoorMinimumExclusiveCelsius = 0
    public static var childBreakfastFood = 2
    public static var childDinnerFood = 3
    public static var mealsPerDay = 2 // D-158
    public static var fatalMissedMeals = 4 // D-165

    // Food (D-39, D-43, D-42)
    public static var adultFoodPerDay = 10
    public static var childFoodPerDay = 5
    public static var queenFoodPerDay = 20
    public static var startFoodDaysPerHouse = 4 // D-429: food for all of a starter house's residents
    public static var startFoodMainBuilding = 100
    // D-417: weights in ten-thousandths; queen risk is always zero.
    static var riskMaximum = 6
    static var riskWeightScale = 10_000
    static var queenInfluencePerRiskStep = 0.005
    static var villageShareAtVillageMaximum = 0.875
    static var villageShareAtHouseholdMaximum = 0.0625
    static var moodHouseholdInfluenceShift = 0.02 // D-944/D-946.
    static var riskGeneralWeights = [3300, 2833, 2367, 1900, 1433, 967, 500]
    static var riskHouseholdWeights = [5000, 4417, 3833, 3250, 2667, 2083, 1500]
    static var riskQueenWeights: [Int] { zip(riskGeneralWeights, riskHouseholdWeights).map { pair in riskWeightScale - pair.0 - pair.1 } }
    // D-462: agreed v1 risk effects; no change when effective risk is zero.
    static var riskBirthChanceRange = 0.80 // D-782: 20% through 100%.
    static var riskFoodTolerancePerLevel = 0.20
    static var riskBuildFoodTolerancePerLevel = 0.17
    static var riskJobFoodTolerancePerLevel = 0.15
    static var riskUpgradeEarlySlotsPerLevel = 0.21
    // D-462: retain the nonlinear effect used by World.riskEffect(for:).
    static var riskEffectReference = 4.98 // D-417: 6 × (0.33 + 0.50)
    static var riskBuildSkillMarginPerLevel = 1.0
    // D-421: TODO(design): calibrate the point at which housing outranks
    // ordinary construction and the estimated market lead time.
    static var housingPriorityFraction = 0.5
    static var housingMaximumPriorityFraction = 0.99
    static var housingMarketLeadDays = 1
    // D-419 TODO(design): economic value is skill sum × remaining-work proxy.
    // Adult age is unspecified: give all adults the same proxy, and children
    // the same proxy plus years still to reach adulthood.
    static var queenEconomicAdultWorkProxy = 10
    static var queenEconomicChildWorkProxy = 15
    static var queenEconomicHighRiskStep = 5
    static var queenEconomicInvestedDayWeight = 2
    static var queenEconomicRemainingSchoolDayWeight = 1
    static var queenEconomicBirthBonus = 0.10
}

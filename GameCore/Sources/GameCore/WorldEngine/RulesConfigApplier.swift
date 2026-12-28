import Shared

public enum RulesConfigApplier {
    public static func applyNames(_ names: NameLists) {
        PersonNames.apply(male: names.male, female: names.female)
        ChickenNames.apply(roosters: names.roosters, hens: names.hens)
    }

    /// Configurations read through GameConfig.loadBalance are already validated.
    public static func apply(_ config: RulesConfig) {
        TimeRulesApplier.apply(config.time_and_calendar)
        StarterRulesApplier.apply(config.starter)
        GatheringRulesApplier.apply(config.gathering_and_resources)
        VisitorRulesApplier.apply(config.scavenger_and_visitor)
        SkillsRulesApplier.apply(config.skills_and_school)
        ProductionRulesApplier.apply(config.production_and_crafting)
        QueenRulesApplier.apply(config.queen)
        CastleRulesApplier.apply(config.castle_and_court)
        MarketRulesApplier.apply(config.market_and_economy)
        FoodRulesApplier.apply(config.food_restaurant_and_cooking)
        FarmingRulesApplier.apply(config.farming)
        HousingRulesApplier.apply(config.housing_and_construction)
        ChickenRulesApplier.apply(config.chicken)
        CatRulesApplier.apply(config.cat)
        MoodRulesApplier.apply(config.mood)
        TransportRulesApplier.apply(config.transport_and_movement)
        PopulationRulesApplier.apply(config.population)
        NewspaperRulesApplier.apply(config.newspaper)
        RiskRulesApplier.apply(config.risk)
    }

    public static func applyFair(_ fair: FairCalendarConfig) throws {
        try fair.validate(minutesPerDay: Balance.minutesPerDay, daysPerSeason: Balance.daysPerSeason)
        TimeRulesApplier.applyFair(fair)
    }
}

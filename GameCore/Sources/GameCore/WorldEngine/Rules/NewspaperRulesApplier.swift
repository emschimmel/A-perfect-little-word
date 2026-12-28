import Shared

enum NewspaperRulesApplier {
    static func apply(_ config: NewspaperConfig) {
        Balance.newspaperIntervalDays = config.newspaperIntervalDays
        Balance.newspaperPublicationMinute = config.newspaperPublicationMinute
        Balance.newspaperGiftMinimumChance = config.newspaperGiftMinimumChance
        Balance.newspaperDeliveryDirectionChance = config.newspaperDeliveryDirectionChance
    }
}

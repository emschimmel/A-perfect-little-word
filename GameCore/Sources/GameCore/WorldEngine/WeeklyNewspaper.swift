extension GameEngine {
    func updateNewspaperPublication() {
        guard world.minute == Balance.newspaperPublicationMinute else { return }
        if world.day.isMultiple(of: Balance.newspaperIntervalDays) {
            let firstDay = world.day - Balance.newspaperIntervalDays
            let events = world.events.filter { event in
                (event.day > firstDay || (event.day == firstDay &&
                    event.minuteOfDay >= Balance.newspaperPublicationMinute)) &&
                (event.day < world.day || (event.day == world.day &&
                    event.minuteOfDay < Balance.newspaperPublicationMinute))
            }.sorted {
                if $0.day != $1.day { return $0.day < $1.day }
                if $0.minuteOfDay != $1.minuteOfDay { return $0.minuteOfDay < $1.minuteOfDay }
                return $0.id < $1.id
            }
            world.newspaperIssue = World.NewspaperIssue(publicationDay: world.day, events: events)
        } else if let issue = world.newspaperIssue, issue.publicationDay < world.day {
            world.newspaperIssue = nil
        }
    }
}

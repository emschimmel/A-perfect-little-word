extension GameEngine {
    private func newspaperIssue(for publicationDay: Int) -> World.NewspaperIssue {
        let firstDay = publicationDay - Balance.newspaperIntervalDays
        let events = world.events.filter { event in
            (event.day > firstDay || (event.day == firstDay &&
                event.minuteOfDay >= Balance.newspaperPublicationMinute)) &&
            (event.day < publicationDay || (event.day == publicationDay &&
                event.minuteOfDay < Balance.newspaperPublicationMinute))
        }.sorted {
            if $0.day != $1.day { return $0.day < $1.day }
            if $0.minuteOfDay != $1.minuteOfDay { return $0.minuteOfDay < $1.minuteOfDay }
            return $0.id < $1.id
        }
        return World.NewspaperIssue(publicationDay: publicationDay, events: events)
    }

    func restoreNewspaperForLegacySave() {
        guard world.newspaperIssue == nil else { return }
        let issueDay = world.minute >= Balance.newspaperPublicationMinute ? world.day : world.day - 1
        guard issueDay >= Balance.newspaperIntervalDays,
              issueDay.isMultiple(of: Balance.newspaperIntervalDays) else { return }
        world.newspaperIssue = newspaperIssue(for: issueDay)
    }

    func updateNewspaperPublication() {
        guard world.minute == Balance.newspaperPublicationMinute else { return }
        if world.day.isMultiple(of: Balance.newspaperIntervalDays) {
            world.newspaperIssue = newspaperIssue(for: world.day)
        } else if let issue = world.newspaperIssue, issue.publicationDay < world.day {
            world.newspaperIssue = nil
        }
    }
}

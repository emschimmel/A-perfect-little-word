extension GameEngine {
    func prepareIndependencePlans() {
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard !person.isDead, let mood = person.independenceMood,
                  let home = world.houses.first(where: { $0.id == person.homeID }) else { continue }
            let destinations = world.houses.filter { house in
                guard house.id != home.id, freeSlots(homeID: house.id) > 0,
                      adultMayMove(person, to: house.id),
                      !world.houseContainsKnownParent(house.id),
                      !world.houseContainsKnownCouple(house.id) else { return false }
                return !mood.existingHouseIDs.contains(house.id) || world.people.contains {
                    !$0.isDead && $0.kind == .adult && $0.homeID == house.id && $0.sex != person.sex
                }
            }.map(\.id).sorted()
            let influence = world.riskInfluence(for: home)
            let old = mood.plan
            if old?.homeID != home.id || old?.destinationIDs != destinations ||
                old?.riskInfluence != influence || old?.personalInfluence != Balance.newAdultMoodInfluence {
                let leads = !destinations.isEmpty && Balance.newAdultMoodInfluence > 0 &&
                    world.rng.nextUnit() < Balance.newAdultMoodInfluence
                world.people[i].independenceMood?.plan = .init(
                    homeID: home.id, destinationIDs: destinations,
                    riskInfluence: influence, personalInfluence: Balance.newAdultMoodInfluence,
                    personalInterestLeads: leads
                )
            }
        }
    }

    func childWishPartners(for woman: World.Person) -> [World.Person] {
        guard let destination = woman.homeID else { return [] }
        return world.people.filter { man in
            guard !man.isDead, man.kind == .adult, man.sex == .male,
                  let source = man.homeID, source != destination,
                  adultMayMove(man, to: destination),
                  !world.suitableFathers(for: woman, among: [man]).isEmpty else { return false }
            let residents = world.people.filter { !$0.isDead && $0.homeID == source }
            guard !residents.contains(where: {
                $0.kind == .adult && $0.sex == .female &&
                    !world.suitableFathers(for: $0, among: [man]).isEmpty
            }) else { return false }
            let remaining = residents.filter { $0.id != man.id }
            return !remaining.contains(where: { $0.kind == .child }) ||
                remaining.contains(where: { $0.kind == .adult })
        }.sorted { $0.id < $1.id }
    }

    func prepareChildWishPlans() {
        world.refreshChildWishTracking()
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard person.childWishSinceMinute != nil, person.wantsOwnHome != true,
                  let home = world.houses.first(where: { $0.id == person.homeID }) else {
                world.people[i].childWishPlan = nil
                continue
            }
            let residents = world.people.filter { !$0.isDead && $0.kind == .adult && $0.homeID == home.id }
            let hasPartner = !world.suitableFathers(for: person, among: residents).isEmpty
            let partners = hasPartner ? [] : childWishPartners(for: person).map(\.id)
            let slots = max(0, freeSlots(homeID: home.id))
            let influence = world.childWishInfluence(for: person, house: home)
            let context = World.ChildWishPlan.Context(
                homeID: home.id, homeLevel: home.level, freeSlots: slots,
                hasPartner: hasPartner, eligiblePartnerIDs: partners, influence: influence,
                riskInfluence: world.riskInfluence(for: home)
            )
            if person.childWishPlan?.context != context {
                let actionable = (home.level < Balance.maximumHouseLevel && slots < (hasPartner ? 1 : 2)) ||
                    (!hasPartner && slots > 0 && !partners.isEmpty)
                let leads = actionable && influence > 0 && world.rng.nextUnit() < influence
                world.people[i].childWishPlan = .init(context: context, personalInterestLeads: leads)
            }
        }
    }

    func childWishNeedsUpgrade(_ house: World.House) -> Bool {
        world.people.contains { person in
            guard person.homeID == house.id, person.childWishSinceMinute != nil,
                  person.wantsOwnHome != true, let plan = person.childWishPlan,
                  plan.personalInterestLeads, plan.context.homeID == house.id else { return false }
            return freeSlots(homeID: house.id) < (plan.context.hasPartner ? 1 : 2)
        }
    }
}

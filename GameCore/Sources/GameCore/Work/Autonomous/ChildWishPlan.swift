extension GameEngine {
    func prepareIndependencePlans() {
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            if let target = world.people[i].queenResidentPlannedHouseID,
               !world.houses.contains(where: { $0.id == target }),
               world.constructionProject(id: target) == nil {
                world.people[i].queenResidentPlannedHouseID = nil
            }
            if let target = world.people[i].independenceMood?.plannedHouseID,
               !world.houses.contains(where: { $0.id == target }),
               world.constructionProject(id: target) == nil {
                world.people[i].independenceMood?.plannedHouseID = nil
            }
            let person = world.people[i]
            guard !person.isDead, let mood = person.independenceMood,
                  let home = world.houses.first(where: { $0.id == person.homeID }) else { continue }
            let remaining = world.people.filter {
                !$0.isDead && $0.homeID == home.id && $0.id != person.id
            }
            let mayLeave = !remaining.contains(where: { $0.kind == .child }) ||
                remaining.contains(where: { $0.kind == .adult })
            let canMove = mayLeave && (mood.firstMoveCompleted ||
                home.food - Balance.newAdultMoveMinimumRemainingFood >= Balance.newAdultMovingFood)
            let destinations = world.houses.filter { house in
                guard canMove, house.id != home.id,
                      freeSlots(homeID: house.id) >= (person.pregnancyDueDay == nil ? 1 : 2),
                      adultMayMove(person, to: house.id),
                      !world.houseContainsKnownParent(house.id),
                      !world.houseContainsKnownCouple(house.id),
                      !world.people.contains(where: {
                          !$0.isDead && $0.id != person.id &&
                              ($0.independenceMood?.plannedHouseID == house.id ||
                               $0.queenResidentPlannedHouseID == house.id)
                      }) else { return false }
                return house.id == mood.plannedHouseID || world.people.contains {
                    !$0.isDead && $0.kind == .adult && $0.homeID == house.id && $0.sex != person.sex
                }
            }.map(\.id).sorted()
            let influence = world.riskInfluence(for: home)
            let old = mood.plan
            let site = destinations.isEmpty && mood.plannedHouseID == nil && canMove
                ? world.newBuildingPosition() : nil
            let builders = site.map { position in
                world.people.filter { builder in
                    guard !builder.isDead, builder.kind == .adult, builder.pregnancyDueDay == nil,
                          builder.divineSleeping != true, !hasOngoingSpecialWork(builder),
                          !returningMarketSeller(builder), !returningVisitorOrder(builder),
                          !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [],
                                                          personID: builder.id, kind: .builder),
                          let builderHome = world.houses.first(where: { $0.id == builder.homeID }) else {
                        return false
                    }
                    let level = skill(builder, .buildingEfficiency)
                    guard level >= Balance.minimumWorkSkill else { return false }
                    let costs = projectMaterials(level: Balance.starterLevel, skill: level)
                    guard world.queenWood >= costs.0, world.queenIron >= costs.1,
                          world.queenStone >= costs.2,
                          let outward = residentTravelMinutes(from: builderHome.position, to: position,
                                                              departingAt: departureMinute),
                          outward <= Double(Balance.workStartMinute - departureMinute) else { return false }
                    return residentLatestDeparture(from: position, to: builderHome.position,
                                                   earliest: Balance.workStartMinute,
                                                   by: Balance.dinnerMinute) != nil
                }.map(\.id).sorted()
            } ?? []
            let constructionSite = builders.isEmpty ? nil : site
            if old?.homeID != home.id || old?.destinationIDs != destinations ||
                old?.riskInfluence != influence || old?.personalInfluence != Balance.newAdultMoodInfluence ||
                old?.constructionSite != constructionSite || old?.eligibleBuilderIDs != builders {
                let personal = Balance.newAdultMoodInfluence
                guard personal.isFinite, (0...1).contains(personal),
                      influence.village.isFinite, influence.village >= 0,
                      influence.household.isFinite, influence.household >= 0,
                      influence.queen.isFinite, influence.queen >= 0 else {
                    world.simulationError = "Invalid independence-plan influence."
                    return
                }
                let nonQueen = influence.village + influence.household
                let remaining = max(0, nonQueen - personal)
                let factor = nonQueen > 0 ? remaining / nonQueen : 0
                let village = influence.village * factor
                let household = influence.household * factor
                let interest: World.IndependenceMood.Plan.Interest?
                if !destinations.isEmpty || constructionSite != nil {
                    let roll = world.rng.nextUnit()
                    interest = roll < personal ? .personal :
                        roll < personal + village ? .village :
                        roll < personal + village + household ? .household : .queen
                } else {
                    interest = nil
                }
                world.people[i].independenceMood?.plan = .init(
                    homeID: home.id, destinationIDs: destinations,
                    riskInfluence: influence, personalInfluence: personal,
                    personalInterestLeads: interest == .personal, constructionSite: constructionSite,
                    eligibleBuilderIDs: builders, leadingInterest: interest
                )
            }
        }
    }

    func independenceConstructionRequested() -> Bool {
        world.people.contains {
            !$0.isDead && $0.independenceMood?.plannedHouseID == nil &&
                $0.independenceMood?.plan?.isPersonalInterestLeading == true &&
                $0.independenceMood?.plan?.constructionSite != nil
        }
    }

    func childWishPartners(for woman: World.Person) -> [World.Person] {
        guard let destination = woman.homeID else { return [] }
        return world.people.filter { man in
            guard !man.isDead, man.kind == .adult, man.sex == .male,
                  let source = man.homeID, source != destination,
                  adultMayMove(man, to: destination),
                  !world.suitableFathers(for: woman, among: [man]).isEmpty else { return false }
            if world.people.contains(where: {
                !$0.isDead && $0.id != man.id &&
                    ($0.independenceMood?.plannedHouseID == destination ||
                     $0.queenResidentPlannedHouseID == destination)
            }) { return false }
            if (man.wantsOwnHome == true || man.independenceMood != nil) &&
                (world.houseContainsKnownParent(destination) || world.houseContainsKnownCouple(destination)) {
                return false
            }
            if man.wantsOwnHome == true && man.independenceMood?.firstMoveCompleted != true {
                guard let home = world.houses.first(where: { $0.id == source }),
                      home.food - Balance.newAdultMoveMinimumRemainingFood >= Balance.newAdultMovingFood else {
                    return false
                }
            }
            let residents = world.people.filter { !$0.isDead && $0.homeID == source }
            // D-954/D-955: an adult who still wants to leave must not be
            // trapped by a woman (including a parent) in his current home.
            if man.wantsOwnHome != true && man.independenceMood == nil {
                // TODO(design): may a man without a housing wish leave a
                // household with a suitable woman who is not a known partner?
                guard !residents.contains(where: {
                    $0.kind == .adult && $0.sex == .female &&
                        !world.suitableFathers(for: $0, among: [man]).isEmpty
                }) else { return false }
            }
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
                  person.independenceMood == nil,
                  let home = world.houses.first(where: { $0.id == person.homeID }) else {
                world.people[i].childWishPlan = nil
                continue
            }
            let residents = world.people.filter { !$0.isDead && $0.kind == .adult && $0.homeID == home.id }
            let hasPartner = !world.suitableFathers(for: person, among: residents).isEmpty
            let partners = hasPartner ? [] : childWishPartners(for: person).map(\.id)
            let slots = max(0, freeSlots(homeID: home.id))
            let influence = world.childWishInfluence(for: person, house: home)
            let needsUpgrade = home.level < Balance.maximumHouseLevel && slots < (hasPartner ? 1 : 2)
            let upgradeState: World.ChildWishPlan.Context.UpgradeState?
            if needsUpgrade {
                let builders = world.people.sorted { $0.id < $1.id }.compactMap { builder -> World.ChildWishPlan.Context.Builder? in
                    guard !builder.isDead, builder.kind == .adult, builder.pregnancyDueDay == nil,
                          builder.divineSleeping != true, !hasOngoingSpecialWork(builder),
                          !returningMarketSeller(builder), !returningVisitorOrder(builder),
                          !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [],
                                                          personID: builder.id, kind: .builder),
                          let builderHome = world.houses.first(where: { $0.id == builder.homeID }) else { return nil }
                    let level = skill(builder, .buildingEfficiency)
                    guard level >= Balance.minimumWorkSkill,
                          let outward = residentTravelMinutes(from: builderHome.position, to: home.position,
                                                              departingAt: departureMinute),
                          outward <= Double(Balance.workStartMinute - departureMinute),
                          residentLatestDeparture(from: home.position, to: builderHome.position,
                                                  earliest: Balance.workStartMinute,
                                                  by: Balance.dinnerMinute) != nil else { return nil }
                    return .init(id: builder.id, level: level)
                }
                upgradeState = .value(wood: home.wood, iron: home.iron, bricks: home.bricks,
                    budget: home.budget, restartPayment: world.constructionProject(id: home.id)?.needsRestartPayment,
                    builders: builders)
            } else {
                upgradeState = nil
            }
            let context = World.ChildWishPlan.Context(
                homeID: home.id, homeLevel: home.level, freeSlots: slots,
                hasPartner: hasPartner, eligiblePartnerIDs: partners, influence: influence,
                riskInfluence: world.riskInfluence(for: home), upgradeState: upgradeState
            )
            if person.childWishPlan?.context != context {
                let actionable = needsUpgrade || (!hasPartner && slots > 0 && !partners.isEmpty)
                let leads = actionable && influence > 0 && world.rng.nextUnit() < influence
                world.people[i].childWishPlan = .init(context: context, personalInterestLeads: leads)
            }
        }
    }

    func childWishNeedsUpgrade(_ house: World.House) -> Bool {
        house.level < Balance.maximumHouseLevel && world.people.contains { person in
            guard person.homeID == house.id, person.childWishSinceMinute != nil,
                  person.wantsOwnHome != true, person.independenceMood == nil,
                  let plan = person.childWishPlan,
                  plan.personalInterestLeads, plan.context.homeID == house.id else { return false }
            return freeSlots(homeID: house.id) < (plan.context.hasPartner ? 1 : 2)
        }
    }
}

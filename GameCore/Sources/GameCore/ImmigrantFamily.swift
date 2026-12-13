/// Internal building block for D-546/D-548. The caller must not treat a
/// successful creation as a complete immigration implementation.
enum ImmigrantFamilyCreationError: Error, Equatable {
    case gameOver, simulationFailed, noHouseSite, idExhausted, invalidClock, nameUnavailable, notScheduledForToday
}

extension GameEngine {
    /// Complete a caller-selected due-day arrival and schedule the next one.
    /// A blocked or not-due attempt does not advance the schedule or RNG.
    /// It deliberately does not choose when in the day to call this, or what
    /// to do when a day passes without a successful arrival.
    func completeScheduledImmigrationArrival() -> Result<ID, ImmigrantFamilyCreationError> {
        guard world.immigrationNextArrivalDay == world.day else {
            return .failure(.notScheduledForToday)
        }
        guard world.day > 0, world.day <= Int.max - Balance.immigrationIntervalDays.upperBound else {
            return .failure(.invalidClock)
        }
        switch createImmigrantFamily() {
        case .failure(let error):
            return .failure(error)
        case .success(let houseID):
            world.immigrationNextArrivalDay =
                world.day + Int.random(in: Balance.immigrationIntervalDays, using: &world.rng)
            return .success(houseID)
        }
    }

    /// Atomically create the decided family at an existing road-frontage site.
    /// No state, including RNG, changes on failure.
    ///
    /// TODO(design): determine arrival timing/order, blocked-site retry and road
    /// extension, the arrival event, and household-funded workplace projects.
    /// Until those are resolved this method is deliberately not called by the
    /// day loop or exposed as a player setting.
    func createImmigrantFamily() -> Result<ID, ImmigrantFamilyCreationError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let position = world.newBuildingPosition() else { return .failure(.noHouseSite) }

        let family: [(sex: Sex, kind: WorkerKind)] = [
            (.male, .adult), (.female, .adult), (.male, .child), (.female, .child)
        ]
        let idCount = ID(family.count + 1) // house and four people
        guard world.nextID > 0, world.nextID <= ID.max - idCount else {
            return .failure(.idExhausted)
        }
        guard world.day > 0, (0..<Balance.minutesPerDay).contains(world.minute) else {
            return .failure(.invalidClock)
        }
        let (dayMinutes, dayOverflow) = (world.day - 1).multipliedReportingOverflow(by: Balance.minutesPerDay)
        let (now, minuteOverflow) = dayMinutes.addingReportingOverflow(world.minute)
        guard !dayOverflow, !minuteOverflow else { return .failure(.invalidClock) }

        // Stage all random draws and names before modifying the saved world.
        var rng = world.rng
        var used = usedNames()
        guard let houseName = BuildingNames.pick(type: .house, language: world.language ?? .english,
                                                 used: used, rng: &rng) else {
            return .failure(.nameUnavailable)
        }
        used.insert(houseName.lowercased())
        var names: [String] = []
        for member in family {
            guard let name = PersonNames.pick(sex: member.sex, used: used, rng: &rng) else {
                return .failure(.nameUnavailable)
            }
            names.append(name)
            used.insert(name.lowercased())
        }
        let skills = Skill.allCases
        let houseID = world.nextID
        // D-142: select the lowest level that accommodates the whole family.
        guard let level = (Balance.starterLevel...Balance.maximumHouseLevel)
            .first(where: { Balance.houseCapacity(level: $0) >= family.count }) else {
            return .failure(.simulationFailed)
        }
        var house = World.House(id: houseID, name: houseName, position: position,
                                food: Balance.immigrantHouseFood, budget: Balance.immigrantHouseCoins)
        house.level = level
        house.wood = Balance.immigrantHouseMaterial
        house.stone = Balance.immigrantHouseMaterial
        house.iron = Balance.immigrantHouseMaterial
        house.occupiedSince = now

        var people: [World.Person] = []
        for (index, member) in family.enumerated() {
            let personSkills: [SkillLevel]
            if member.kind == .adult {
                let skill = skills[Int.random(in: skills.indices, using: &rng)]
                personSkills = [SkillLevel(skill: skill, level: Balance.immigrantAdultSkillLevel)]
            } else {
                personSkills = []
            }
            people.append(World.Person(id: houseID + ID(index + 1), name: names[index],
                                       sex: member.sex, kind: member.kind,
                                       homeID: houseID, skills: personSkills))
        }
        let childIndices = people.indices.filter { people[$0].kind == .child }
        let first = childIndices[0], second = childIndices[1]
        people[first].immigrantSibling = .init(siblingID: people[second].id, familyHomeID: houseID)
        people[second].immigrantSibling = .init(siblingID: people[first].id, familyHomeID: houseID)

        world.houses.append(house)
        world.people.append(contentsOf: people)
        world.nextID += idCount
        world.rng = rng
        return .success(houseID)
    }
}

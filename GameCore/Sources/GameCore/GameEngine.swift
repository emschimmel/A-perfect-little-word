/// Advances the clock, work and meal subset of the D-397 event order.
public final class GameEngine {
    public internal(set) var world: World

    public init(world: World) { self.world = world }
    public convenience init(seed: UInt64) { self.init(world: World(seed: seed)) }

    public var snapshot: WorldSnapshot { world.snapshot() }

    public func setQueenStrictness(_ level: QueenStrictness) {
        guard !world.gameOver else { return }
        world.strictness = level
        evaluateChildInterventions()
    }

    /// Advances in-game minutes, stopping immediately at game over (D-151).
    /// A zero or negative request does not change the state.
    @discardableResult
    public func advance(minutes: Int) -> WorldSnapshot {
        guard minutes > 0, !world.gameOver, world.failure == nil else { return snapshot }
        world.newEvents = []
        if world.coopScheduledDay != world.day { startCoopDay() }
        updateVacantHouses()
        var remaining = minutes
        while remaining > 0 && !world.gameOver && world.failure == nil {
            world.minute += 1
            remaining -= 1
            if world.minute == Balance.minutesPerDay {
                world.minute = Balance.minutesPerDay - 1
                endWorkDay()
                finishMarketDay()
                finishFirstMarketWork()
                finishConstructionDay()
                world.queenSpentToday = 0
                world.day += 1
                world.minute = 0
                expireTools()
                replenishObjects()
                startCoopDay()
                resolveChildMoves()
                resolveAdultMoves()
                evaluateChildInterventions()
                resolveChildMoves()
                updateChildSafety(resolveAdoption: true)
                if !world.gameOver { checkBirths(); evaluateChildInterventions() }
                scheduleFirstMarketIfNeeded()
            } else if world.minute == Balance.breakfastMinute {
                meal(isBreakfast: true)
                if !world.gameOver { prepareFirstMarket(); assignJobs() }
            } else if world.minute == Balance.departureMinute {
                startJourneys()
            } else if world.minute > Balance.departureMinute && world.minute <= Balance.dinnerMinute {
                advanceWorkMinute()
                advanceMarketMinute()
                if world.minute == Balance.dinnerMinute {
                    payWagesAndQueenDinner()
                    meal(isBreakfast: false, queenAlreadyFed: true)
                }
            }
            if !world.gameOver { advanceCoops(); advanceAnimals(); updateChildSafety(resolveAdoption: false); updateVacantHouses() }
        }
        return snapshot
    }

    private func meal(isBreakfast: Bool, queenAlreadyFed: Bool = false) {
        // Queen consumes any partial portion; she cannot die (D-173).
        let queenPortion = Balance.queenFoodPerDay / Balance.mealsPerDay
        if !queenAlreadyFed { world.queenFood -= min(world.queenFood, queenPortion) }
        var served = Set<ID>()
        for houseIndex in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            let residents = world.people.indices.filter {
                !world.people[$0].isDead && world.people[$0].homeID == world.houses[houseIndex].id
            }.sorted { world.people[$0].id < world.people[$1].id }
            func portion(_ index: Int) -> Int {
                if world.people[index].kind == .adult { return Balance.adultFoodPerDay / Balance.mealsPerDay }
                return isBreakfast ? Balance.childBreakfastFood : Balance.childDinnerFood
            }
            var order = residents
            let total = residents.reduce(0) { $0 + portion($1) }
            if total > world.houses[houseIndex].food {
                // D-161: rank by missed meals, shuffle only equal-priority groups.
                let ranks = Set(residents.map { world.people[$0].missedMeals }).sorted(by: >)
                order = ranks.flatMap { rank -> [Int] in
                    var tied = residents.filter { world.people[$0].missedMeals == rank }
                    tied.shuffle(using: &world.rng)
                    return tied
                }
            }
            for index in order {
                let amount = portion(index)
                if world.houses[houseIndex].food >= amount {
                    world.houses[houseIndex].food -= amount
                    served.insert(world.people[index].id)
                }
            }
        }
        // Evaluate all deaths and notifications in stable worker ID order (D-397).
        for index in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[index].isDead else { continue }
            if served.contains(world.people[index].id) {
                if world.people[index].missedMeals > 0 {
                    world.people[index].missedMeals = 0
                    emit(.starvationRecovery, severity: .normal, person: world.people[index])
                }
            } else {
                world.people[index].missedMeals += 1
                let person = world.people[index]
                if person.missedMeals >= Balance.fatalMissedMeals {
                    world.people[index].isDead = true
                    emit(.villagerDeath, severity: .critical, person: person, cause: "starvation")
                    if world.people.allSatisfy(\.isDead) {
                        world.gameOver = true
                        emit(.gameOver, severity: .critical)
                        return
                    }
                } else {
                    emit(.starvationWarning, severity: .high, person: person, count: person.missedMeals)
                }
            }
        }
    }

    func emit(_ kind: EventKind, severity: EventSeverity, person: World.Person? = nil,
                      count: Int? = nil, cause: String? = nil, skill: Skill? = nil) {
        var facts: [EventFact] = []
        if let person {
            facts.append(EventFact(key: "subject", text: person.name, number: nil, entityID: person.id))
        }
        if let count {
            let key = kind == .starvationWarning ? "missedMeals" : (kind == .gatheringChest ? "amount" : "level")
            facts.append(EventFact(key: key, text: nil, number: count, entityID: nil))
        }
        if let skill { facts.append(EventFact(key: "skill", text: skill.rawValue, number: nil, entityID: nil)) }
        if let cause { facts.append(EventFact(key: "cause", text: cause, number: nil, entityID: nil)) }
        let event = GameEventView(id: world.nextID, day: world.day, minuteOfDay: world.minute,
                                  kind: kind, defaultSeverity: severity, facts: facts)
        world.nextID += 1
        world.events.append(event)
        world.newEvents.append(event)
    }
}

import Foundation

extension GameEngine {
    func beginAfterSchoolGathering(_ i: Int) {
        guard world.people.indices.contains(i), !world.gameOver, world.failure == nil,
              !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              world.minute >= Balance.schoolEndMinute, world.minute < Balance.dinnerMinute else { return }
        let person = world.people[i]
        guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
              person.journey == nil, person.residentBusTrip == nil, person.position == nil,
              let job = person.job, job.finished,
              (job.kind == .student && person.schoolAttendedToday == true) ||
                  (job.kind == .teacher && person.workedToday),
              let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else { return }
        let house = world.houses[h]
        let needsFood = !householdHasAdultLearningFood(house)
        let shortfall = upgradeShortfall(house)
        let materials = (wood: shortfall?.wood ?? 0, iron: shortfall?.iron ?? 0,
                         stone: craftStoneShortfall(house))
        guard needsFood || materials.wood > 0 || materials.iron > 0 || materials.stone > 0 else { return }

        let (candidates, _) = autonomousWorkCandidates(
            person: person, houseIndex: h, isSeller: false, hungry: needsFood,
            decisionStrictness: { .friendly },
            fullTaskFeasible: { kind, building in
                guard let objectKind = kind.objectKind else { return false }
                let site = building?.position ?? house.position
                guard let toSite = self.residentTravelMinutes(from: house.position, to: site,
                                                              departingAt: self.world.minute),
                      toSite.isFinite, toSite >= 0,
                      toSite <= Double(Balance.dinnerMinute - self.world.minute) else { return false }
                let siteMinute = self.world.minute + Int(ceil(toSite))
                return self.world.gatherables.contains { object in
                    guard object.kind == objectKind,
                          let outward = self.residentTravelMinutes(from: site, to: object.position,
                                                                   departingAt: siteMinute),
                          outward.isFinite, outward >= 0,
                          outward <= Double(Balance.dinnerMinute - siteMinute) else { return false }
                    let returnMinute = siteMinute + Int(ceil(outward)) + Balance.gatheringMinutesPerObject
                    guard returnMinute <= Balance.dinnerMinute,
                          let back = self.residentTravelMinutes(from: object.position, to: house.position,
                                                               departingAt: returnMinute),
                          back.isFinite, back >= 0 else { return false }
                    return Double(returnMinute) + back <= Double(Balance.dinnerMinute)
                }
            },
            isBlocked: { _, building in
                self.world.people.filter {
                    !$0.isDead && $0.job?.buildingID == building.id &&
                        $0.job?.kind != .student && $0.job?.finished == false
                }.count >= Balance.workerCapacity(level: building.level)
            }
        )
        let eligible = candidates.filter { candidate in
            guard !candidate.blocked else { return false }
            switch candidate.kind {
            case .plant, .hunting: return needsFood
            case .wood: return materials.wood > 0
            case .iron: return materials.iron > 0
            case .stone: return materials.stone > 0
            default: return false
            }
        }
        let priorities = AutonomousWorkSelection.Priorities(
            materials: materials, protectFoodProducer: false, hungry: needsFood,
            needsUpgradeWood: materials.wood > 0, canCraftBricks: false
        )
        guard let chosen = AutonomousWorkSelection.choose(eligible, priorities: priorities, rng: &world.rng),
              let nextJob = commitAutonomousCandidate(chosen, houseIndex: h, needsBricks: false) else { return }
        if job.kind == .teacher {
            recordEarnedFoodWageClaim(personID: person.id, deferredUntilNextDay: false)
            guard world.failure == nil else { return }
        }
        world.people[i].job = nextJob
        var facts = [EventFact(key: "activity", text: nextJob.kind.rawValue, number: nil, entityID: nil)]
        if let id = nextJob.buildingID, let building = world.buildings.first(where: { $0.id == id }) {
            facts.append(EventFact(key: "building", text: building.name, number: nil, entityID: id))
        }
        emit(.jobOrStudyAssignment, severity: .low, person: person, details: facts)
        startJourneys(onlyResidentIDs: [person.id], prepareMarkets: false, planBusDeparture: false)
    }
}

extension World.Person {
    func afterSchoolGatheringWorked(day: Int) -> Bool? {
        guard let objectKind = job?.kind.objectKind,
              schoolAttendedToday == true || (schoolLessonAttendance ?? []).contains(where: {
                  $0.day == day && $0.teacherID == id && $0.minutes > 0
              }) else { return nil }
        return collectedToday > 0 && collectedKind == objectKind
    }
}

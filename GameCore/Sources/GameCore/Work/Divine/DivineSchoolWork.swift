extension GameEngine {
    func divineSchoolOptions(
        resident: World.Person, task: ResidentWorkInstructionTask
    ) -> [ResidentWorkInstructionOption] {
        let schools = world.buildings.filter { $0.type == .school }.sorted { $0.id < $1.id }
        var options: [ResidentWorkInstructionOption] = []
        for school in schools {
            let teachers = world.people.filter {
                !$0.isDead && $0.id != resident.id && $0.job?.kind == .teacher &&
                    $0.job?.buildingID == school.id && $0.job?.finished == false &&
                    ($0.job?.divineSchool != nil ||
                     ($0.journey == nil && $0.position == school.position) ||
                     ($0.journey?.purpose == .workplace &&
                      $0.journey?.points.last == school.position))
            }
            if task == .teacher {
                let occupied = teachers.filter {
                    $0.job?.divineSchool != nil ||
                        ($0.journey == nil && $0.position == school.position)
                }.count
                guard occupied < Balance.workerCapacity(level: school.level) else { continue }
                options.append(.init(task: .teacher, skillLevel: skill(resident, .teaching),
                                     workplaceID: school.id))
            } else {
                // D-603 permits an order without a teacher: the resident
                // chooses a normal alternative after reaching the school.
                let (capacity, overflow) = Balance.workerCapacity(level: school.level)
                    .multipliedReportingOverflow(by: Balance.studentsPerTeacher)
                guard !overflow else { continue }
                let occupied = world.people.filter {
                    !$0.isDead && $0.id != resident.id &&
                        $0.job?.kind == .student && $0.job?.buildingID == school.id &&
                        $0.job?.finished == false &&
                        ($0.job?.divineSchool != nil ||
                         ($0.journey == nil && $0.position == school.position))
                }.count
                guard occupied < capacity else { continue }
                for study in Skill.allCases {
                    options.append(.init(task: .student, skillLevel: skill(resident, study),
                                         workplaceID: school.id, studySkill: study))
                }
            }
        }
        return options
    }

    func issueDivineSchoolInstruction(
        residentID: ID, option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        guard case .success(let options) = residentWorkInstructionOptions(residentID: residentID),
              options.contains(option), let schoolID = option.workplaceID,
              let school = world.buildings.first(where: { $0.id == schoolID && $0.type == .school }),
              let index = world.people.firstIndex(where: { $0.id == residentID }),
              let home = world.houses.first(where: { $0.id == world.people[index].homeID })
        else { return .failure(.staleOption) }
        // A pre-tracking world loaded after today's lessons started has an
        // unknown lesson prefix, even after the school cutoff.
        guard (world.schoolLessonTrackingStartedDay ?? Int.max) <= world.day else {
            return .failure(.unsupportedInterruption)
        }
        let staged = GameEngine(world: world)
        staged.world = world
        let oldJob = staged.world.people[index].job
        let returning = staged.world.people[index].journey?.purpose == .home
        let deferredDinner = staged.world.people[index].visitorDeferredDinnerDay
        if staged.world.people[index].visitorReturningHome == true && !returning {
            return .failure(.unsupportedInterruption)
        }
        // Existing interruption helpers validate a return as if it were still
        // being completed. Temporarily detach only its routing/meal flags on
        // this disposable engine; the deferred meal remains owed.
        if returning {
            staged.world.people[index].visitorReturningHome = nil
            staged.world.people[index].visitorDeferredDinnerDay = nil
            // A visitor go-home marks the interrupted job finished before
            // its still-carried output is delivered. Restore it only on this
            // staged copy so the normal settlement can retain its identity.
            if oldJob?.finished == true, staged.world.people[index].workedToday,
               oldJob?.divineFarm == nil, oldJob?.divineCraft == nil,
               (oldJob?.kind.objectKind != nil || oldJob?.kind == .farm ||
                [.craftWood, .craftIron, .craftStone].contains(oldJob?.kind)) {
                staged.world.people[index].job?.finished = false
            }
        }
        var returnedRaw = 0
        var returnedNails = 0
        var stagedCraft = false
        if oldJob?.divineConstruction != nil, oldJob?.finished != true {
            guard staged.stageDivineConstructionInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
        } else if oldJob?.kind == .builder, oldJob?.divineConstruction == nil {
            guard staged.stageOrdinaryBuilderInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
        } else if returning, staged.world.people[index].carriedResource == .luxury,
                  oldJob?.divineCraft == nil,
                  [.craftWood, .craftIron, .craftStone].contains(oldJob?.kind) {
            // The product identity still belongs to the old craft job, even
            // after midnight reset workedToday. Preserve it until home delivery.
            guard staged.retainReturningCompletedCraft(index) else {
                return .failure(.unsupportedInterruption)
            }
            stagedCraft = true
        } else if let oldJob,
                  let activeJob = staged.world.people[index].job,
                  staged.ordinaryStartedWorkNeedsSettlement(staged.world.people[index], job: activeJob) {
            guard staged.stageOrdinaryWorkInterruption(residentID: residentID, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
            stagedCraft = [.craftWood, .craftIron, .craftStone].contains(oldJob.kind)
        } else if oldJob?.kind == .market {
            // Market interruption never consumes gifts. Keep their IDs on the
            // carrier while the existing reservation settlement is staged.
            let gifts = staged.world.people[index].carriedVisitorGifts
            staged.world.people[index].carriedVisitorGifts = nil
            if staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID }) {
                guard staged.stageMarketWorkInterruption(residentID: residentID) else {
                    return .failure(.unsupportedInterruption)
                }
            } else {
                // Before preparation, or while a divine seller is collecting
                // at home, there is no reservation to release. A completed
                // visitor-home interruption has already released its offer.
                guard !staged.world.people[index].workedToday,
                      oldJob?.finished == true || oldJob?.divineMarket == nil ||
                        oldJob?.divineMarket?.phase == .collecting else {
                    return .failure(.unsupportedInterruption)
                }
            }
            staged.world.people[index].carriedVisitorGifts = gifts
        } else if oldJob?.divineGathering != nil ||
                    (oldJob?.kind.objectKind != nil && staged.world.people[index].job?.finished == false &&
                     staged.world.people[index].workedToday &&
                     staged.world.people[index].collectedToday > 0) {
            guard staged.stageGatheringInterruption(residentID: residentID, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
        } else if oldJob?.divineFarm != nil {
            guard staged.stageFarmInterruption(residentID: residentID, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
        } else if oldJob?.divineCraft != nil {
            guard let result = staged.interruptDivineCraft(residentIndex: index, allowIndependentCargo: true) else {
                return .failure(.unsupportedInterruption)
            }
            returnedRaw = result.returnedRawInput
            returnedNails = result.returnedNails
            stagedCraft = true
        }
        staged.world.people[index].visitorDeferredDinnerDay = deferredDinner
        let person = staged.world.people[index]
        let interruptionJob = person.job ?? World.Job(kind: .wood, buildingID: nil, skill: 0)
        guard person.carriedAmount >= 0,
              (person.carriedAmount == 0 && person.carriedResource == nil) ||
                (person.carriedAmount > 0 && person.carriedResource != nil &&
                 person.carriedResource != .luxury),
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false
        else { return .failure(.unsupportedInterruption) }
        // These possessions retain their own identities when the job changes
        // and are delivered by arriveHome, not at the new school.
        var validationPerson = person
        validationPerson.carriedAmount = 0
        validationPerson.carriedResource = nil
        validationPerson.carriedTools = []
        validationPerson.carriedBricks = 0
        validationPerson.carriedUpgradeWood = nil
        validationPerson.carriedUpgradeIron = nil
        validationPerson.carriedCraftStone = nil
        validationPerson.carriedFarmItems = nil
        validationPerson.carriedProducts = nil
        validationPerson.carriedVisitorGifts = nil
        validationPerson.visitorReturningHome = nil
        validationPerson.visitorDeferredDinnerDay = nil
        if returning && interruptionJob.kind == .errand {
            validationPerson.journey = nil
        }
        guard staged.canInterruptUnstartedResidentWork(validationPerson, job: interruptionJob) else {
            return .failure(.unsupportedInterruption)
        }
        // A D-603 fallback can later choose a different ordinary job, whose
        // work loop reuses carriedResource/carriedAmount. Move generic cargo to
        // the existing independently typed settlement before that can happen.
        if person.carriedAmount > 0, let resource = person.carriedResource {
            var settlement = person.residentFarmSettlement ??
                ResidentFarmSettlement(carriedFood: 0, skillWorkDay: staged.world.day, skillWork: [])
            var resources = settlement.carriedResources ?? []
            guard settlement.carriedFood >= 0,
                  resources.allSatisfy({ $0.amount > 0 && [.wood, .iron, .stone].contains($0.resource) }),
                  Set(resources.map(\.resource)).count == resources.count else {
                return .failure(.unsupportedInterruption)
            }
            if resource == .food {
                let previousFood = settlement.carriedFood
                let (amount, overflow) = settlement.carriedFood.addingReportingOverflow(person.carriedAmount)
                guard !overflow else { return .failure(.unsupportedInterruption) }
                var foods = (settlement.carriedFoodInventory ?? .distributed(previousFood))
                    .reconciled(to: previousFood)
                guard let carried = staged.carriedFoodInventory(for: index),
                      foods?.add(carried) == true,
                      let reconciledFoods = foods?.reconciled(to: amount) else {
                    return .failure(.unsupportedInterruption)
                }
                settlement.carriedFood = amount
                settlement.carriedFoodInventory = reconciledFoods
            } else if let item = resources.firstIndex(where: { $0.resource == resource }) {
                let (amount, overflow) = resources[item].amount.addingReportingOverflow(person.carriedAmount)
                guard !overflow else { return .failure(.unsupportedInterruption) }
                resources[item].amount = amount
            } else {
                resources.append(.init(resource: resource, amount: person.carriedAmount))
            }
            settlement.carriedResources = resources
            staged.world.people[index].residentFarmSettlement = settlement
            staged.world.people[index].carriedResource = nil
            staged.world.people[index].carriedAmount = 0
            staged.world.people[index].carriedFoodInventory = nil
        }
        if let old = person.job, !old.finished {
            if [.craftWood, .craftIron, .craftStone].contains(old.kind), !stagedCraft {
                guard let h = staged.world.houses.firstIndex(where: { $0.id == person.homeID }),
                      let raw = old.reservedCraftInput, raw >= 0,
                      old.kind != .craftWood || old.skill <= Balance.woodworkingNailThreshold ||
                        old.reservedNails != nil else { return .failure(.invalidReservation) }
                let nails = old.reservedNails ?? 0
                guard nails >= 0 else { return .failure(.invalidReservation) }
                let (newNails, nailsOverflow) = staged.world.houses[h].nails.addingReportingOverflow(nails)
                guard !nailsOverflow else { return .failure(.invalidReservation) }
                switch old.kind {
                case .craftWood:
                    let (value, overflow) = staged.world.houses[h].wood.addingReportingOverflow(raw)
                    guard !overflow else { return .failure(.invalidReservation) }
                    staged.world.houses[h].wood = value
                case .craftIron:
                    let (value, overflow) = staged.world.houses[h].iron.addingReportingOverflow(raw)
                    guard !overflow else { return .failure(.invalidReservation) }
                    staged.world.houses[h].iron = value
                case .craftStone:
                    let (value, overflow) = staged.world.houses[h].stone.addingReportingOverflow(raw)
                    guard !overflow else { return .failure(.invalidReservation) }
                    staged.world.houses[h].stone = value
                default: break
                }
                staged.world.houses[h].nails = newNails
                returnedRaw = raw
                returnedNails = nails
            }
        }
        let start = person.position ?? home.position
        guard let outward = staged.route(start, school.position) else { return .failure(.routeUnavailable) }
        var journey = outward.points.count > 1
            ? World.Journey(purpose: .workplace, points: outward.points) : nil
        if let prior = person.journey {
            guard (prior.purpose == .workplace || prior.purpose == .home ||
                   (oldJob?.kind.objectKind != nil &&
                    (prior.purpose == .target || prior.purpose == .exploration))),
                  prior.stepMinutes == nil,
                  prior.next >= 1, prior.next < prior.points.count,
                  prior.points[prior.next - 1] == start,
                  prior.remainingOnEdge.isFinite, prior.remainingOnEdge >= 0,
                  let duration = staged.world.routeTimes(prior).steps.first, duration.isFinite,
                  duration > 0, prior.remainingOnEdge <= duration,
                  let reverse = prior.remainingOnEdge == 0 ? 0 :
                    staged.world.currentPaceEdgeMinutes(
                        duration - prior.remainingOnEdge, onCurrentEdgeOf: prior
                    ) else { return .failure(.unsupportedInterruption) }
            if reverse > 0 {
                journey = World.Journey(purpose: .workplace,
                                        points: [prior.points[prior.next]] + outward.points)
                journey?.remainingOnEdge = reverse
            }
        }
        // Remove stale links to the resident's previous school assignment.
        for t in staged.world.people.indices where staged.world.people[t].job?.kind == .teacher {
            staged.world.people[t].job?.pupils.removeAll { $0 == residentID }
        }
        var job = World.Job(kind: option.task == .teacher ? .teacher : .student,
                            buildingID: schoolID,
                            skill: option.task == .teacher ? skill(person, .teaching) : 0)
        job.studySkill = option.studySkill
        let (nextDay, overflow) = staged.world.day.addingReportingOverflow(
            staged.world.minute >= Balance.schoolEndMinute ? 1 : 0
        )
        guard !overflow else { return .failure(.simulationFailed) }
        job.divineSchool = .init(issuedDay: staged.world.day, firstSchoolDay: nextDay)
        if option.task == .teacher {
            job.pupils = staged.world.people.filter { pupil in
                !pupil.isDead && pupil.id != residentID && pupil.job?.kind == .student &&
                    pupil.job?.buildingID == schoolID && pupil.job?.finished == false &&
                    !staged.world.people.contains(where: { teacher in
                        !teacher.isDead && teacher.job?.kind == .teacher &&
                        teacher.job?.finished == false && teacher.job?.pupils.contains(pupil.id) == true
                    })
            }.sorted {
                if $0.kind != $1.kind { return $0.kind == .child }
                return $0.id < $1.id
            }.prefix(Balance.studentsPerTeacher).map(\.id)
        } else {
            guard option.studySkill != nil else { return .failure(.invalidOption) }
        }
        staged.world.people[index].job = job
        staged.world.people[index].position = start
        staged.world.people[index].journey = journey
        staged.world.people[index].divineSleeping = nil
        staged.world.people[index].visitorReturningHome = nil
        staged.world.people[index].visitorDeferredWork = nil
        if option.task == .student, staged.world.workStateDay == staged.world.day,
           staged.world.minute >= Balance.breakfastMinute,
           staged.world.minute < Balance.schoolEndMinute,
           !staged.reserveSchoolPlaceForOrderedStudent(residentID: residentID, schoolID: schoolID) {
            return .failure(.unsupportedInterruption)
        }
        if option.task == .teacher, staged.world.workStateDay == staged.world.day,
           staged.world.minute >= Balance.breakfastMinute,
           staged.world.minute < Balance.schoolEndMinute,
           !staged.replanUnstartedSchoolTeachers(orderedResidentID: residentID, schoolID: schoolID) {
            return .failure(.unsupportedInterruption)
        }
        guard staged.world.failure == nil else { return .failure(.simulationFailed) }
        world = staged.world
        return .success(.init(residentID: residentID, task: option.task, workplaceID: schoolID,
                              outcome: .ordered, homeState: .notReturning,
                              returnedRawInput: returnedRaw, returnedNails: returnedNails))
    }
}

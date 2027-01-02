import Foundation

extension GameEngine {
    func migrateMarketPropertyOwnership() {
        for i in world.people.indices {
            var properties = world.people[i].marketPropertyBundles
            for index in properties.indices where properties[index].houseID == nil {
                properties[index].houseID = world.people[i].homeID
            }
            world.people[i].marketPropertyBundles = properties
        }
    }

    func releaseMarketReservation(for i: Int, asOf: Double? = nil) {
        guard world.people.indices.contains(i), var days = world.marketDays else { return }
        let person = world.people[i]
        for d in days.indices {
            guard let o = days[d].offers.firstIndex(where: { $0.sellerID == person.id }),
                  days[d].offers[o].remaining > 0 else { continue }
            let offer = days[d].offers[o]
            let craftedStock: [World.ProductSalesDay.Amount]?
            if let product = offer.product, CraftedProductSubtype.defaultSubtype(for: product) != nil {
                guard let stock = offer.craftedStock() else {
                    world.simulationError = "Cannot release invalid crafted market inventory."
                    return
                }
                craftedStock = stock
            } else {
                craftedStock = nil
            }
            guard let h = world.houses.firstIndex(where: { $0.id == offer.houseID }) else {
                world.simulationError = "Cannot release market reservation for resident \(person.id): household not found"
                return
            }
            let home = world.houses[h].position
            let stillAtHome = (person.position == nil || person.position == home) &&
                (person.journey == nil ||
                 (person.journey?.next == 1 && world.routeTimes(person.journey).progress == 0))
            if stillAtHome {
                switch offer.resource {
                case .food:
                    guard let food = offer.foodInventory?.reconciled(to: offer.remaining),
                          addFood(food, toHouse: h) else {
                        world.simulationError = "Cannot return reserved market food to house \(offer.houseID)."
                        return
                    }
                case .wood: world.houses[h].wood += offer.remaining
                case .iron: world.houses[h].iron += offer.remaining
                case .stone: world.houses[h].stone += offer.remaining
                case .luxury:
                    if let tool = offer.tool {
                        world.houses[h].tools.append(contentsOf: repeatElement(tool, count: offer.remaining))
                    } else if let item = offer.farmItem {
                        world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + Array(repeating: item, count: offer.remaining)
                    } else if let product = offer.product {
                        if let craftedStock {
                            for item in craftedStock {
                                addNamedProductToHouse(h, product: product, amount: item.quantity, subtype: item.subtype)
                            }
                        } else {
                            addNamedProductToHouse(h, product: product, amount: offer.remaining)
                        }
                    } else {
                        world.houses[h].bricks += offer.remaining
                    }
                }
            } else {
                switch offer.resource {
                case .food:
                    guard person.carriedAmount == 0 || person.carriedResource == .food else {
                        world.simulationError = "Cannot carry released market food for resident \(person.id): incompatible carried goods"
                        return
                    }
                    guard let foods = offer.foodInventory?.reconciled(to: offer.remaining),
                          addCarriedFood(foods, to: i) else {
                        world.simulationError = "Cannot carry released market food for resident \(person.id)."
                        return
                    }
                case .wood: world.people[i].carriedUpgradeWood = (person.carriedUpgradeWood ?? 0) + offer.remaining
                case .iron: world.people[i].carriedUpgradeIron = (person.carriedUpgradeIron ?? 0) + offer.remaining
                case .stone: world.people[i].carriedCraftStone = (person.carriedCraftStone ?? 0) + offer.remaining
                case .luxury:
                    if let tool = offer.tool {
                        world.people[i].carriedTools.append(contentsOf: repeatElement(tool, count: offer.remaining))
                    } else if let item = offer.farmItem {
                        world.people[i].carriedFarmItems = (person.carriedFarmItems ?? []) + Array(repeating: item, count: offer.remaining)
                    } else if let product = offer.product {
                        if let craftedStock {
                            for item in craftedStock {
                                adjustProducts(&world.people[i].carriedProducts, product: product,
                                               amount: item.quantity, subtype: item.subtype)
                            }
                        } else {
                            adjustProducts(&world.people[i].carriedProducts, product: product, amount: offer.remaining)
                        }
                    } else {
                        world.people[i].carriedBricks += offer.remaining
                    }
                }
            }
            days[d].offers[o].remaining = 0
            days[d].offers[o].craftedInventory = nil
            days[d].offers[o].productSubtype = nil
            days[d].offers[o].foodInventory = FoodInventory()
            days[d].offers[o].foodKind = nil
            days[d].offers[o].stall = nil
            if let market = world.buildings.first(where: { $0.id == days[d].buildingID }) {
                recalculateMarketClosing(&days[d], market: market)
            }
        }
        world.marketDays = days
        refreshMarketStalls(asOf: asOf)
    }

    /// D-569/D-586: normalize a seller before planning a replacement order.
    /// Even a caller operating on a staged engine must not retain partial
    /// reservation, skill or stall changes when validation fails.
    func stageMarketWorkInterruption(residentID: ID, asOf: Double? = nil) -> Bool {
        // Initializer migrations must not be included in this operation; the
        // projecting initializer copies the world without running them.
        let staged = GameEngine(projecting: world)
        // Stack budget: each branch lives in its own frame so the large debug
        // temporaries of `World` are not all reserved in this caller frame.
        if let result = stageUnpreparedMarketAssignmentInterruption(staged, residentID: residentID) {
            return result
        }
        if let result = stageCollectingDivineMarketInterruption(staged, residentID: residentID) {
            return result
        }
        guard staged.stageMarketWorkInterruptionInPlace(residentID: residentID, asOf: asOf),
              staged.world.failure == nil else { return false }
        world = staged.world
        return true
    }

    /// Returns nil when the resident is not an unprepared ordinary seller.
    @inline(never)
    private func stageUnpreparedMarketAssignmentInterruption(_ staged: GameEngine, residentID: ID) -> Bool? {
        // Before the market-day preparation an ordinary seller has an
        // assignment but no offer yet. Replacing it must not require a
        // reservation that has not been made.
        if let i = staged.world.people.firstIndex(where: { $0.id == residentID }),
           let job = staged.world.people[i].job, job.kind == .market,
           job.divineMarket == nil, !job.finished,
           staged.world.workStateDay == staged.world.day,
           staged.world.minute < staged.departureMinute,
           !staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID }),
           let home = staged.world.houses.first(where: { $0.id == staged.world.people[i].homeID }),
           staged.world.people[i].journey == nil,
           (staged.world.people[i].position == nil || staged.world.people[i].position == home.position) {
            var validationPerson = staged.world.people[i]
            // Independent typed possessions are not part of this unreserved
            // offer and remain untouched for their physical home delivery.
            guard (validationPerson.carriedAmount == 0 && validationPerson.carriedResource == nil) ||
                    (validationPerson.carriedAmount > 0 && validationPerson.carriedResource != nil &&
                     validationPerson.carriedResource != .luxury),
                  validationPerson.carriedBricks >= 0, (validationPerson.carriedUpgradeWood ?? 0) >= 0,
                  (validationPerson.carriedUpgradeIron ?? 0) >= 0, (validationPerson.carriedCraftStone ?? 0) >= 0,
                  (validationPerson.carriedProducts ?? []).allSatisfy({
                      $0.quantity > 0 &&
                      [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains($0.product)
                  }),
                  validationPerson.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false
            else { return false }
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
            guard staged.canInterruptUnstartedResidentWork(validationPerson, job: job) else { return false }
            staged.world.people[i].position = home.position
            staged.world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
            world = staged.world
            return true
        }
        return nil
    }

    /// Returns nil when the resident is not a collecting divine-market seller.
    @inline(never)
    private func stageCollectingDivineMarketInterruption(_ staged: GameEngine, residentID: ID) -> Bool? {
        if let i = staged.world.people.firstIndex(where: { $0.id == residentID }),
           let job = staged.world.people[i].job,
           job.kind == .market, job.divineMarket?.phase == .collecting,
           !staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID }) {
            let person = staged.world.people[i]
            guard !person.isDead, !job.finished, !person.workedToday,
                  person.collectedToday == 0,
                  let home = staged.world.houses.first(where: { $0.id == person.homeID }) else { return false }
            if let journey = person.journey {
                guard journey.purpose == .workplace, person.position != nil,
                      journey.next >= 1, journey.next < journey.points.count,
                      journey.points[journey.next - 1] == person.position,
                      journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                      let duration = staged.world.routeTimes(journey).steps.first,
                      duration.isFinite, duration > 0, journey.remainingOnEdge <= duration else { return false }
            }
            staged.world.people[i].position = person.position ?? home.position
            staged.world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
            world = staged.world
            return true
        }
        return nil
    }

    func stageMarketWorkInterruptionInPlace(residentID: ID, asOf: Double?) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              let job = world.people[i].job, job.kind == .market,
              !world.people[i].isDead,
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              let days = world.marketDays else { return false }
        let person = world.people[i]
        let matches = days.indices.flatMap { d in
            days[d].offers.indices.compactMap { o in
                days[d].offers[o].sellerID == residentID ? (d, o) : nil
            }
        }
        guard matches.count == 1, let (d, o) = matches.first else { return false }
        let offer = days[d].offers[o]
        let variantCount = [offer.tool != nil, offer.farmItem != nil, offer.product != nil]
            .filter { $0 }.count
        let reservationHouse = world.houses.first(where: { $0.id == offer.houseID })
        let reservationAtHome = reservationHouse.map { home in
            !job.finished && (person.position == home.position ||
                (person.position == nil && person.homeID == home.id)) &&
                (person.journey == nil ||
                 (person.journey?.next == 1 && world.routeTimes(person.journey).progress == 0))
        } ?? false
        guard offer.remaining >= 0,
              offer.proceeds >= 0, offer.sold >= 0, offer.price >= 0,
              variantCount <= 1, offer.resource == .luxury || variantCount == 0,
              offer.product.map({
                  [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains($0)
              }) != false,
              days[d].buildingID == job.buildingID,
              (job.finished || world.buildings.contains(where: { $0.id == days[d].buildingID && $0.type == .market })),
              !(person.position == nil && person.homeID != offer.houseID && !job.finished),
              person.collectedToday == 0, person.schoolAttendedToday != true,
              person.visitorDeferredDinnerDay == nil,
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
              person.carriedAmount >= 0,
              (person.carriedAmount == 0 && person.carriedResource == nil) ||
                (person.carriedAmount > 0 && person.carriedResource != nil && person.carriedResource != .luxury),
              (person.carriedUpgradeWood ?? 0) >= 0, (person.carriedUpgradeIron ?? 0) >= 0,
              (person.carriedCraftStone ?? 0) >= 0, person.carriedBricks >= 0,
              (person.carriedProducts ?? []).allSatisfy({
                  $0.quantity > 0 &&
                  [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains($0.product)
              }),
              !reservationAtHome || reservationHouse.map({
                  canReleaseVisitorMarketOffer(offer, person: person, home: $0)
              }) == true
        else { return false }
        if let journey = person.journey {
            guard [.workplace, .home].contains(journey.purpose),
                  journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == person.position,
                  journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                  let duration = world.routeTimes(journey).steps.first,
                  duration.isFinite, duration > 0, journey.remainingOnEdge <= duration else { return false }
        }
        var settlement = person.residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        guard settlement.carriedFood >= 0,
              (settlement.carriedMarketProceeds ?? 0) >= 0 else { return false }
        let actuallyOffered = (person.workedToday && world.workStateDay == world.day) ||
            (!WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) &&
             world.minute >= Balance.workStartMinute && !job.finished &&
             offer.stall != nil && offer.remaining > 0 && person.journey == nil &&
             world.buildings.contains { $0.id == days[d].buildingID && $0.position == person.position })
        if actuallyOffered {
            guard world.workStateDay == world.day else { return false }
            settlement.recordWork(day: world.day, skill: .trading, qualifies: true,
                                  workplaceID: job.buildingID, kind: .market)
            if let marketIndex = world.buildings.firstIndex(where: { $0.id == days[d].buildingID }) {
                world.buildings[marketIndex].marketWorkedDay = world.day
            }
        }

        // Stock that never left the original house remains there. Otherwise
        // it was carried with the seller, even if that house has since gone.
        if reservationAtHome { releaseMarketReservation(for: i, asOf: asOf) }
        guard world.failure == nil, var updatedDays = world.marketDays,
              updatedDays.indices.contains(d), updatedDays[d].offers.indices.contains(o) else { return false }
        updatedDays[d].offers.remove(at: o)
        if let market = world.buildings.first(where: { $0.id == updatedDays[d].buildingID }) {
            recalculateMarketClosing(&updatedDays[d], market: market)
        }
        world.marketDays = updatedDays

        let carrier = world.people[i]
        var properties = carrier.marketPropertyBundles
        for index in properties.indices where properties[index].houseID == nil {
            properties[index].houseID = carrier.homeID
        }
        let legacyProceeds = settlement.carriedMarketProceeds ?? 0
        let legacyHouse = settlement.marketProceedsHouseID ?? carrier.homeID ?? offer.houseID
        if legacyProceeds > 0 && legacyHouse != offer.houseID {
            if let index = properties.firstIndex(where: { $0.houseID == legacyHouse }) {
                let (total, overflow) = properties[index].proceeds.addingReportingOverflow(legacyProceeds)
                guard !overflow else { return false }
                properties[index].proceeds = total
            } else {
                properties.append(.init(proceeds: legacyProceeds, goods: [], houseID: legacyHouse))
            }
        }
        let propertyIndex = properties.firstIndex { $0.houseID == offer.houseID }
        var property = propertyIndex.map { properties[$0] } ??
            .init(proceeds: 0, goods: [], houseID: offer.houseID)
        guard property.proceeds >= 0, property.goods.allSatisfy({ $0.quantity > 0 }),
              Set(property.goods.map(\.key)).count == property.goods.count else { return false }
        let (proceeds, overflow) = property.proceeds.addingReportingOverflow(offer.proceeds)
        guard !overflow else { return false }
        let (allProceeds, legacyOverflow) =
            proceeds.addingReportingOverflow(legacyHouse == offer.houseID ? legacyProceeds : 0)
        guard !legacyOverflow else { return false }
        property.proceeds = allProceeds
        settlement.carriedMarketProceeds = nil
        settlement.marketProceedsHouseID = nil
        let priorFood = property.goods.first(where: { $0.product == .food })?.quantity ?? 0
        guard var propertyFood = (property.foodInventory ?? .distributed(priorFood))
                .reconciled(to: priorFood) else { return false }
        if !reservationAtHome, offer.resource == .food, offer.remaining > 0 {
            guard let reservedFood = offer.foodInventory?.reconciled(to: offer.remaining),
                  propertyFood.add(reservedFood) else { return false }
        }
        if carrier.carriedResource == .food {
            guard let carriedFood = carriedFoodInventory(for: i),
                  propertyFood.add(carriedFood) else { return false }
        }
        func retain(_ product: World.SoldProduct, _ amount: Int,
                    subtype: CraftedProductSubtype? = nil) -> Bool {
            guard amount >= 0 else { return false }
            guard amount > 0 else { return true }
            if let index = property.goods.firstIndex(where: { $0.product == product && $0.subtype == subtype }) {
                let (quantity, overflow) = property.goods[index].quantity.addingReportingOverflow(amount)
                guard !overflow else { return false }
                property.goods[index].quantity = quantity
            } else {
                property.goods.append(.init(product: product, quantity: amount, subtype: subtype))
            }
            return true
        }
        if !reservationAtHome, offer.remaining > 0 {
            guard let product = product(of: offer) else { return false }
            if CraftedProductSubtype.defaultSubtype(for: product) != nil {
                guard let stock = offer.craftedStock() else { return false }
                for item in stock {
                    guard retain(product, item.quantity, subtype: item.subtype) else { return false }
                }
            } else {
                guard retain(product, offer.remaining) else { return false }
            }
        }
        if let kind = carrier.carriedResource {
            let product: World.SoldProduct
            switch kind {
            case .food: product = .food
            case .wood: product = .wood
            case .iron: product = .iron
            case .stone: product = .stone
            case .luxury: return false
            }
            guard retain(product, carrier.carriedAmount) else { return false }
        }
        guard retain(.wood, carrier.carriedUpgradeWood ?? 0),
              retain(.iron, carrier.carriedUpgradeIron ?? 0),
              retain(.stone, carrier.carriedCraftStone ?? 0),
              retain(.bricks, carrier.carriedBricks) else { return false }
        for tool in carrier.carriedTools { guard retain(.init(tool), 1) else { return false } }
        for item in carrier.carriedFarmItems ?? [] { guard retain(.init(item), 1) else { return false } }
        for item in carrier.carriedProducts ?? [] { guard retain(item.product, item.quantity, subtype: item.subtype) else { return false } }
        property.goods.sort { $0.product.rawValue < $1.product.rawValue }
        guard propertyFood.total == (property.goods.first(where: { $0.product == .food })?.quantity ?? 0) else {
            return false
        }
        property.foodInventory = propertyFood
        world.people[i].residentFarmSettlement = settlement
        if let propertyIndex {
            if property.proceeds == 0 && property.goods.isEmpty {
                properties.remove(at: propertyIndex)
            } else {
                properties[propertyIndex] = property
            }
        } else if property.proceeds != 0 || !property.goods.isEmpty {
            properties.append(property)
        }
        world.people[i].marketPropertyBundles = properties
        world.people[i].carriedResource = nil
        world.people[i].carriedAmount = 0
        world.people[i].carriedFoodInventory = nil
        world.people[i].carriedTools = []
        world.people[i].carriedBricks = 0
        world.people[i].carriedUpgradeWood = nil
        world.people[i].carriedUpgradeIron = nil
        world.people[i].carriedCraftStone = nil
        world.people[i].carriedFarmItems = nil
        world.people[i].carriedProducts = nil
        world.people[i].workedToday = false
        world.people[i].visitorReturningHome = nil
        world.people[i].divineSleeping = nil
        world.people[i].position = person.position ?? world.houses[h].position
        world.people[i].journey?.purpose = .workplace
        // A neutral unfinished gathering job allows the existing planners to
        // redirect a workplace journey, including an in-progress edge.
        world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
        refreshMarketStalls(asOf: asOf)
        return true
    }

    // Called after death, before removing the person or their household.
    func settleMarketReservationOnDeath(for personID: ID) {
        guard world.failure == nil, var days = world.marketDays else { return }
        for d in days.indices {
            var changed = false
            for o in days[d].offers.indices where days[d].offers[o].sellerID == personID {
                if world.workStateDay == world.day,
                   world.people.contains(where: {
                       $0.id == personID && $0.workedToday && $0.job?.kind == .market &&
                           $0.job?.buildingID == days[d].buildingID
                   }),
                   let building = world.buildings.firstIndex(where: { $0.id == days[d].buildingID }) {
                    world.buildings[building].marketWorkedDay = world.day
                }
                if days[d].offers[o].remaining > 0 || days[d].offers[o].proceeds > 0 || days[d].offers[o].stall != nil {
                    changed = settleMarketOffer(&days[d].offers[o]) || changed
                }
            }
            if changed, let market = world.buildings.first(where: { $0.id == days[d].buildingID }) {
                recalculateMarketClosing(&days[d], market: market)
            }
        }
        world.marketDays = days
        refreshMarketStalls()
    }

    func beginFoodErrand(_ i: Int, fromWork: Bool = false) {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        selectMarketDay(for: i, from: fromWork ? world.people[i].position : nil)
        guard let day = world.marketDay, let market = world.buildings.first(where: { $0.id == day.buildingID }),
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              world.people[i].kind == .adult, !world.people[i].shoppedToday, world.people[i].job?.kind != .market,
              world.houses[h].budget >= Balance.basicMarketPrice else { return }
        let origin = fromWork ? world.people[i].position : world.houses[h].position
        guard let origin else { return }
        if fromWork {
            guard let job = world.people[i].job,
                  let outward = residentTravelMinutes(from: origin, to: market.position),
                  outward.isFinite, outward >= 0,
                  outward <= Double(Balance.workErrandMaximumMinutes) else { return }
            let outwardMinutes = max(1, Int(ceil(outward)))
            guard let back = residentTravelMinutes(from: market.position, to: origin,
                                                   startingAfter: Double(outwardMinutes)),
                  back.isFinite, back >= 0,
                  back <= Double(Balance.workErrandMaximumMinutes) else { return }
            let total = outwardMinutes + max(1, Int(ceil(back)))
            let workEnd = job.kind == .teacher
                ? min(job.returnMinute, Balance.schoolEndMinute) : job.returnMinute
            guard total <= Balance.workErrandMaximumMinutes,
                  world.minute + outwardMinutes <= day.closeMinute - Balance.queenShoppingBeforeClose,
                  world.minute + total <= min(workEnd, Balance.dinnerMinute),
                  job.divineFarm.map({ world.absoluteMinute + total <= $0.cutoff }) != false,
                  job.divineCraft.map({ world.absoluteMinute + total <= $0.cutoff }) != false,
                  job.divineConstruction.map({ world.absoluteMinute + total <= $0.cutoff }) != false else { return }
        } else {
            guard let outward = route(origin, market.position),
                  let back = route(market.position, origin),
                  world.minute + Int(ceil(outward.minutes)) <= day.closeMinute - Balance.queenShoppingBeforeClose,
                  world.minute + Int(ceil(outward.minutes + back.minutes)) <= Balance.dinnerMinute else { return }
        }
        let need = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        let wantsTool = householdToolDemand(for: world.people[i]).map { tool in
            day.offers.contains { $0.tool == tool && $0.houseID != world.houses[h].id && $0.remaining > 0 &&
                $0.price <= world.houses[h].budget && sellerPresent($0, market: market) }
        } ?? false
        let house = world.houses[h]
        let foodTarget = max(need * Balance.marketFoodReserveDays, queenResidentFoodTarget(house))
        let wantsFood = house.food < foodTarget &&
            day.offers.contains {
                $0.houseID != house.id && $0.resource == .food &&
                    $0.remaining > 0 && $0.price <= house.budget && sellerPresent($0, market: market)
            }
        let shortfall = upgradeShortfall(house)
        let wantsMaterials = day.offers.contains { offer in
            guard offer.houseID != house.id, offer.remaining > 0, offer.price <= house.budget,
                  sellerPresent(offer, market: market) else { return false }
            switch offer.resource {
            case .wood: return (shortfall?.wood ?? 0) > 0
            case .iron: return (shortfall?.iron ?? 0) > 0
            case .stone: return craftStoneShortfall(house) > 0
            case .luxury: return offer.tool == nil && offer.farmItem == nil && offer.product == nil && (shortfall?.bricks ?? 0) > 0
            default: return false
            }
        }
        guard wantsFood || wantsTool || wantsMaterials else { return }
        if fromWork {
            guard retainWorkErrandCargo(i), let job = world.people[i].job else {
                world.simulationError = "Cannot preserve work cargo for resident \(world.people[i].id)."
                return
            }
            world.people[i].workErrandState = .init(
                day: world.day, origin: origin, marketID: market.id,
                jobKind: job.kind, workplaceID: job.buildingID, phase: .toMarket
            )
        }
        world.people[i].position = origin
        if world.people[i].job == nil {
            var errand = World.Job(kind: .errand, buildingID: nil, skill: 0)
            errand.finished = true
            world.people[i].job = errand
        }
        world.people[i].shoppedToday = true
        send(i, to: market.position, purpose: .shopping)
        if fromWork && world.people[i].journey == nil && world.people[i].residentBusTrip == nil {
            world.simulationError = "Cannot start work errand for resident \(world.people[i].id)."
        }
    }

    func buyFood(_ i: Int, returnHome: Bool = true, marketTime: Double? = nil) {
        if WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) {
            if returnHome, let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                send(i, to: home.position, purpose: .home)
            }
            return
        }
        selectMarketDay(for: i)
        guard var day = world.marketDay, let market = world.buildings.first(where: { $0.id == day.buildingID }),
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return }
        let previousSales = day.offers.map(\.sold)
        let need = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        let foodTarget = max(need * Balance.marketFoodReserveDays, queenResidentFoodTarget(world.houses[h]))
        // D-354: the seller spends their sale proceeds before household funds.
        let ownOffer = day.offers.firstIndex { $0.sellerID == world.people[i].id }
        func availableMoney() -> Int { world.houses[h].budget + (ownOffer.map { day.offers[$0].proceeds } ?? 0) }
        func charge(_ price: Int) {
            var left = price
            if let ownOffer {
                let fromProceeds = min(left, day.offers[ownOffer].proceeds)
                day.offers[ownOffer].proceeds -= fromProceeds
                left -= fromProceeds
            }
            world.houses[h].budget -= left
        }
        func incomingHouseholdFood() -> Int {
            world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0) {
                $0 + ($1.residentFarmSettlement?.carriedFood ?? 0) +
                    ($1.carriedResource == .food ? $1.carriedAmount : 0)
            }
        }
        func departIfSoldOut(_ index: Int) {
            guard day.offers[index].remaining == 0 else { return }
            world.marketDay = day
            departSoldOutSellers(asOf: marketTime)
            if let updated = world.marketDay { day = updated }
        }
        // TODO(design): choose wood, iron, bricks, then stone among materials.
        func buyBuildingMaterials(reserve: Int = 0) {
            for resource in [ResourceKind.wood, .iron, .luxury, .stone] {
                while let shortfall = upgradeShortfall(world.houses[h]) {
                    let missing = resource == .wood ? shortfall.wood : (resource == .iron ? shortfall.iron : (resource == .stone ? craftStoneShortfall(world.houses[h]) : shortfall.bricks))
                    guard missing > 0 else { break }
                    let available = day.offers.indices.filter { index in
                        let offer = day.offers[index]
                        return offer.resource == resource && (resource != .luxury || (offer.tool == nil && offer.farmItem == nil && offer.product == nil)) &&
                            offer.houseID != world.houses[h].id && offer.remaining > 0 && offer.price <= max(0, availableMoney() - reserve) && sellerPresent(offer, market: market)
                    }
                    guard let price = available.map({ day.offers[$0].price }).min() else { break }
                    let ties = available.filter { day.offers[$0].price == price }
                    let weights = ties.map { index in Balance.marketPriceScale + skill(world.people.first { $0.id == day.offers[index].sellerID }!, .trading) }
                    var roll = Int.random(in: 0..<weights.reduce(0, +), using: &world.rng)
                    var selected = ties[0]
                    for (index, weight) in zip(ties, weights) {
                        if roll < weight { selected = index; break }; roll -= weight
                    }
                    charge(price)
                    day.offers[selected].remaining -= 1
                    day.offers[selected].sold += 1
                    day.offers[selected].proceeds += price
                    recordSellerEarnings(sellerID: day.offers[selected].sellerID, amount: price)
                    switch resource {
                    case .wood: world.people[i].carriedUpgradeWood = (world.people[i].carriedUpgradeWood ?? 0) + 1
                    case .iron: world.people[i].carriedUpgradeIron = (world.people[i].carriedUpgradeIron ?? 0) + 1
                    case .stone: world.people[i].carriedCraftStone = (world.people[i].carriedCraftStone ?? 0) + 1
                    default: world.people[i].carriedBricks += 1
                    }
                    departIfSoldOut(selected)
                }
            }
        }
        // D-422: gradually release the one-day food-money reserve. At zero
        // retain the original food-first ordering; maximum risk reserves zero.
        // D-427 Q20: the food-money reserve scales linearly with risk.
        // TODO(design): price used for the food-money reserve.
        let fraction = min(1, max(0, housingPriority(for: world.houses[h])))
        let housingFirst = fraction > 0 && householdWantsUpgrade(world.houses[h])
        if housingFirst {
            let missingFood = max(0, need - world.houses[h].food - incomingHouseholdFood())
            let foodPrice = day.offers.filter { $0.resource == .food && $0.houseID != world.houses[h].id && $0.remaining > 0 && sellerPresent($0, market: market) }.map(\.price).min() ?? world.lastFoodPrice ?? Balance.basicMarketPrice
            let reserve = Int(ceil(Double(missingFood * foodPrice) * (1 - fraction)))
            buyBuildingMaterials(reserve: reserve)
        }
        while world.houses[h].food + incomingHouseholdFood() < foodTarget {
            let available = day.offers.indices.filter {
                let offer = day.offers[$0]
                return offer.houseID != world.houses[h].id && offer.resource == .food &&
                    offer.remaining > 0 && offer.price > 0 &&
                    (offer.foodInventory?.amounts.contains {
                        $0.quantity >= $0.kind.pointsPerItem &&
                            $0.kind.pointsPerItem <= availableMoney() / offer.price
                    } ?? false) && sellerPresent(offer, market: market)
            }
            guard let price = available.map({ day.offers[$0].price }).min() else { break }
            let tied = available.filter { day.offers[$0].price == price }
            // D-362: weight = 100 + trading level, in integer hundredths.
            let weights = tied.map { index in Balance.marketPriceScale + skill(world.people.first { $0.id == day.offers[index].sellerID }!, .trading) }
            var roll = Int.random(in: 0..<weights.reduce(0, +), using: &world.rng)
            var selected = tied[0]
            for (index, weight) in zip(tied, weights) {
                if roll < weight { selected = index; break }; roll -= weight
            }
            var selectedOffer = day.offers[selected]
            guard var stock = selectedOffer.foodInventory else {
                world.simulationError = "Cannot read household market food for resident \(world.people[i].id)."
                return
            }
            var foodRNG = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)
            guard let purchasedFood = stock.takeRandomWholeItem(maximumPoints: availableMoney() / price, using: &foodRNG) else {
                world.simulationError = "Cannot settle household market food for resident \(world.people[i].id)."
                return
            }
            let points = purchasedFood.total
            let totalPrice = price * points
            guard !selectedOffer.sold.addingReportingOverflow(points).overflow,
                  !selectedOffer.proceeds.addingReportingOverflow(totalPrice).overflow,
                  addCarriedFood(purchasedFood, to: i) else {
                world.simulationError = "Cannot settle household market food for resident \(world.people[i].id)."
                return
            }
            selectedOffer.foodInventory = stock
            selectedOffer.foodKind = stock.amounts.count == 1 ? stock.amounts.first?.kind : nil
            world.foodCompositionRNG = foodRNG
            charge(totalPrice)
            day.offers[selected] = selectedOffer
            day.offers[selected].remaining -= points
            day.offers[selected].sold += points
            day.offers[selected].proceeds += totalPrice
            recordSellerEarnings(sellerID: day.offers[selected].sellerID, amount: totalPrice)
            departIfSoldOut(selected)
        }
        if let tool = householdToolDemand(for: world.people[i]),
           !world.people.contains(where: { !$0.isDead && $0.homeID == world.houses[h].id && $0.carriedTools.contains(tool) }) {
            let available = day.offers.indices.filter { day.offers[$0].tool == tool && day.offers[$0].houseID != world.houses[h].id && day.offers[$0].remaining > 0 && day.offers[$0].price <= availableMoney() && sellerPresent(day.offers[$0], market: market) }
            if let price = available.map({ day.offers[$0].price }).min() {
                let tied = available.filter { day.offers[$0].price == price }
                let weights = tied.map { index in Balance.marketPriceScale + skill(world.people.first { $0.id == day.offers[index].sellerID }!, .trading) }
                var roll = Int.random(in: 0..<weights.reduce(0, +), using: &world.rng)
                var offer = tied[0]
                for (index, weight) in zip(tied, weights) {
                    if roll < weight { offer = index; break }; roll -= weight
                }
                charge(price)
                day.offers[offer].remaining -= 1
                day.offers[offer].sold += 1
                day.offers[offer].proceeds += price
                recordSellerEarnings(sellerID: day.offers[offer].sellerID, amount: price)
                world.people[i].carriedTools.append(tool)
                departIfSoldOut(offer)
            }
        }
        if !housingFirst && world.houses[h].food + incomingHouseholdFood() >= need {
            // D-431: food comes before materials; keep the coins for the food
            // the household still lacks for its market reserve.
            let missingFood = max(0, foodTarget - world.houses[h].food - incomingHouseholdFood())
            let foodPrice = day.offers.filter { $0.resource == .food && $0.houseID != world.houses[h].id && $0.remaining > 0 && sellerPresent($0, market: market) }.map(\.price).min() ?? world.lastFoodPrice ?? Balance.basicMarketPrice
            buyBuildingMaterials(reserve: missingFood * foodPrice)
        }
        if world.people[i].job?.kind == .market,
           day.offers.indices.contains(where: { day.offers[$0].sold > previousSales[$0] }) {
            world.people[i].shoppedToday = true
        }
        for index in day.offers.indices where day.offers[index].sold > previousSales[index] {
            emitTrade(day.offers[index], quantity: day.offers[index].sold - previousSales[index], buyer: world.people[i], market: market)
        }
        world.marketDay = day
        departSoldOutSellers(asOf: marketTime)
        if returnHome { send(i, to: world.houses[h].position, purpose: .home) }
    }
}

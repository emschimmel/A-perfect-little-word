extension GameEngine {
    func startNewspaperFoodTrips() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              let issue = world.newspaperIssue, issue.publicationDay == world.day,
              let advertisements = issue.advertisements ?? issue.foodAdvertisements?.map({
                  World.NewspaperAdvertisement(houseID: $0.houseID, houseName: $0.houseName,
                      kind: $0.kind, product: .food, subtype: nil, amount: $0.amount)
              }) else { return }
        let requests = advertisements.filter { $0.kind == .request }.sorted {
            ($0.houseID, $0.product.rawValue, $0.subtype ?? "") <
                ($1.houseID, $1.product.rawValue, $1.subtype ?? "")
        }
        let offers = advertisements.filter { $0.kind == .offer }.sorted {
            ($0.houseID, $0.product.rawValue, $0.subtype ?? "") <
                ($1.houseID, $1.product.rawValue, $1.subtype ?? "")
        }
        var scheduledRecipients = Set(world.people.compactMap { person -> ID? in
            guard let trip = person.newspaperFoodTrip, trip.day == world.day else { return nil }
            return trip.recipientHouseID
        })
        let earlyHouses = earlyBreakfastHouseholdIDs()
        func giftDeparture(for house: World.House) -> Int {
            let planned = earlyHouses.contains(house.id)
                ? Balance.earliestHouseholdDepartureMinute
                : max(departureMinute, Balance.breakfastMinute + Balance.householdBreakfastDuration)
            return max(world.minute, planned)
        }
        for request in requests {
            guard !scheduledRecipients.contains(request.houseID),
                  let recipient = world.houses.first(where: { $0.id == request.houseID }) else { continue }
            let need = newspaperGiftNeed(recipient, product: request.product, subtype: request.subtype)
            guard world.failure == nil else { return }
            guard need > 0 else { continue }
            let recipientDeparture = giftDeparture(for: recipient)
            for offer in offers where offer.houseID != recipient.id &&
                offer.product == request.product && offer.subtype == request.subtype {
                let donor = world.houses.first(where: { $0.id == offer.houseID })
                let donorPosition = offer.isQueen ? world.main.position : donor?.position
                let donorAvailable = offer.isQueen
                    ? newspaperQueenAvailable(product: offer.product, subtype: offer.subtype)
                    : donor.map { newspaperDonorAvailable($0, product: offer.product, subtype: offer.subtype) } ?? 0
                guard world.failure == nil else { return }
                let willing = offer.isQueen ? newspaperQueenWilling(recipient) :
                    donor.map(newspaperDonorWilling) ?? false
                guard donorPosition != nil, donorAvailable > 0, willing else { continue }
                let recipientCourier = newspaperCourier(in: recipient)
                let donorCourier = donor.flatMap(newspaperCourier(in:))
                guard recipientCourier != nil || donorCourier != nil else { continue }
                func finishesBeforeDinner(from start: GridPoint, via destination: GridPoint,
                                          departure: Int) -> Bool {
                    guard let outward = residentTravelMinutes(from: start, to: destination,
                                                              departingAt: departure),
                          outward.isFinite, outward >= 0 else { return false }
                    let arrival = Double(departure) + outward
                    guard arrival <= Double(Balance.dinnerMinute),
                          let returning = residentTravelMinutes(from: destination, to: start,
                                                                startingAfter: arrival - Double(world.minute)),
                          returning.isFinite, returning >= 0 else { return false }
                    return arrival + returning <= Double(Balance.dinnerMinute)
                }
                let canCollect: Bool = {
                    guard recipientCourier != nil, let donorPosition else { return false }
                    return finishesBeforeDinner(from: recipient.position, via: donorPosition,
                                               departure: recipientDeparture)
                }()
                let canDeliver: Bool = {
                    guard !offer.isQueen, donorCourier != nil, let donorPosition, let donor else { return false }
                    return finishesBeforeDinner(from: donorPosition, via: recipient.position,
                                               departure: giftDeparture(for: donor))
                }()
                guard canCollect || canDeliver else { continue }
                let donorID = donor?.id ?? world.main.id
                let pairSeed = world.seed ^ 0x4E45_5753_4449_5245 ^
                    UInt64(bitPattern: donorID) ^
                    (UInt64(bitPattern: recipient.id) &* 0x9E37_79B9_7F4A_7C15)
                var rng = SplitMix64.derived(seed: pairSeed, world.day, Int(donorID))
                let preferDeliver = rng.nextUnit() < Balance.newspaperDeliveryDirectionChance
                let direction: World.NewspaperFoodTrip.Direction =
                    !offer.isQueen && canDeliver && (!canCollect || preferDeliver) ? .deliver : .collect
                guard let courier = direction == .deliver ? donorCourier : recipientCourier else { continue }
                let departure: Int
                if direction == .deliver {
                    guard let donor else { continue }
                    departure = giftDeparture(for: donor)
                } else {
                    departure = recipientDeparture
                }
                world.people[courier].newspaperFoodTrip = .init(
                    day: world.day, donorHouseID: donorID, recipientHouseID: recipient.id,
                    maximumAmount: offer.amount, departureMinute: departure, phase: .planned,
                    product: offer.product, subtype: offer.subtype, direction: direction,
                    donorIsQueen: offer.isQueen)
                scheduledRecipients.insert(recipient.id)
                break
            }
        }
    }

    private func newspaperCourier(in house: World.House) -> Int? {
        world.people.indices.filter { index in
            let person = world.people[index]
            return !person.isDead && person.kind == .adult && person.homeID == house.id &&
                person.newspaperReadDay == world.day && person.newspaperFoodTrip == nil &&
                person.journey == nil && person.residentBusTrip == nil &&
                (person.position == nil || person.position == house.position) &&
                person.job?.finished == false && person.job?.kind != .restaurant &&
                person.job?.kind != .errand && person.job?.visitorCraftOrder != true &&
                person.job?.visitorGatheringOrder != true &&
                !hasOngoingSpecialWork(person) && person.carriedAmount == 0 &&
                person.marketPropertyBundles.isEmpty
        }.sorted { world.people[$0].id < world.people[$1].id }.first
    }

    private func newspaperGiftNeed(_ house: World.House, product: NewspaperAdvertisedProduct,
                                   subtype: String?) -> Int {
        let residents = world.people.filter { !$0.isDead && $0.homeID == house.id }
        guard !residents.isEmpty else { return 0 }
        let stock = newspaperStock(house, product: product, subtype: subtype)
        guard stock >= 0 else {
            world.simulationError = "Invalid newspaper stock at house \(house.id) for \(product.rawValue)."
            return 0
        }
        guard product == .food else {
            return stock == 0 ? 1 : 0
        }
        guard residents.contains(where: { $0.missedMeals >= Balance.newspaperAcuteMissedMeals }) else { return 0 }
        let dinner = residents.reduce(0) { total, person in
            total + (person.kind == .adult
                ? Balance.adultFoodPerDay / Balance.mealsPerDay : Balance.childDinnerFood)
        }
        return max(0, dinner - house.food)
    }

    private func newspaperDonorAvailable(_ house: World.House, product: NewspaperAdvertisedProduct,
                                        subtype: String?) -> Int {
        let stock = newspaperStock(house, product: product, subtype: subtype)
        let residents = world.people.filter { !$0.isDead && $0.homeID == house.id }
        guard !residents.isEmpty else { return 0 }
        guard stock >= 0 else {
            world.simulationError = "Invalid newspaper stock at house \(house.id) for \(product.rawValue)."
            return 0
        }
        return newspaperHouseholdSurplus(house, residents: residents, product: product,
                                        stock: stock, beforeBreakfast: false)
    }

    func newspaperQueenAvailable(product: NewspaperAdvertisedProduct, subtype: String?) -> Int {
        let stock = queenNewspaperStock(product, subtype: subtype)
        guard stock >= 0 else {
            world.simulationError = "Invalid newspaper stock at the main building for \(product.rawValue)."
            return 0
        }
        let wages = product == .food ? min(stock, outstandingPlannedFoodWages) : 0
        let remaining = stock - wages
        let reserve = product == .food ? Balance.queenFoodPerDay : Balance.newspaperNonFoodGiftReserve
        return max(0, remaining - reserve)
    }

    private func newspaperDonorWilling(_ house: World.House) -> Bool {
        let fraction = min(1, max(0, world.effectiveRisk(for: house) / Balance.riskEffectReference))
        let chance = Balance.newspaperGiftMinimumChance + fraction * Balance.newspaperGiftRiskChanceRange
        var rng = SplitMix64.derived(seed: world.seed ^ 0x4E45_5753_4749_4654, world.day, Int(house.id))
        return rng.nextUnit() < chance
    }

    private func newspaperQueenWilling(_ house: World.House) -> Bool {
        let chance = Balance.newspaperGiftMinimumChance + Balance.newspaperGiftRiskChanceRange
        var rng = SplitMix64.derived(seed: world.seed ^ 0x5155_4545_4E47_4946, world.day, Int(house.id))
        return rng.nextUnit() < chance
    }

    func advanceNewspaperFoodTrips() {
        for index in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard let trip = world.people[index].newspaperFoodTrip else { continue }
            if world.people[index].isDead {
                world.people[index].newspaperFoodTrip = nil
                continue
            }
            if world.people[index].job?.kind == .market,
               (world.marketDays ?? []).contains(where: { day in
                   day.offers.contains(where: { $0.sellerID == world.people[index].id }) &&
                       (WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) ||
                        world.minute >= day.closeMinute)
               }) {
                world.people[index].job?.finished = true
                world.people[index].visitorReturningHome = true
            }
            if trip.phase == .planned {
                if trip.day != world.day || world.people[index].journey != nil ||
                    world.people[index].residentBusTrip != nil {
                    world.people[index].newspaperFoodTrip = nil
                    continue
                }
                guard world.minute >= trip.departureMinute else { continue }
                let direction = trip.direction ?? .collect
                let originID = direction == .deliver ? trip.donorHouseID : trip.recipientHouseID
                let destinationID = direction == .deliver ? trip.recipientHouseID : trip.donorHouseID
                let donorIsQueen = trip.donorIsQueen == true
                guard world.people[index].homeID == originID,
                      let home = world.houses.first(where: { $0.id == originID }),
                      let destinationPosition = donorIsQueen && direction == .collect
                        ? Optional(world.main.position)
                        : world.houses.first(where: { $0.id == destinationID }).map(\.position),
                      world.people[index].journey == nil, world.people[index].residentBusTrip == nil,
                      world.people[index].position == nil || world.people[index].position == home.position
                else {
                    world.people[index].newspaperFoodTrip = nil
                    continue
                }
                world.people[index].position = home.position
                if direction == .deliver {
                    guard !donorIsQueen else {
                        newspaperResumeWork(index)
                        continue
                    }
                    guard let donorIndex = world.houses.firstIndex(where: { $0.id == trip.donorHouseID }),
                          let recipient = world.houses.first(where: { $0.id == trip.recipientHouseID }) else {
                        newspaperResumeWork(index)
                        continue
                    }
                    let product = trip.product ?? .food
                    let available = newspaperDonorAvailable(world.houses[donorIndex],
                                                             product: product, subtype: trip.subtype)
                    let need = newspaperGiftNeed(recipient, product: product, subtype: trip.subtype)
                    guard world.failure == nil else { return }
                    let limit = min(trip.maximumAmount, available, need)
                    let staged = GameEngine(projecting: world)
                    guard let property = staged.newspaperTakeProperty(from: donorIndex, product: product,
                        subtype: trip.subtype, upTo: limit, ownerHouseID: trip.recipientHouseID) else {
                        world.simulationError = "Invalid newspaper donor stock at house \(trip.donorHouseID)."
                        return
                    }
                    guard !property.goods.isEmpty else {
                        newspaperResumeWork(index)
                        continue
                    }
                    staged.world.people[index].marketPropertyBundles.append(property)
                    staged.world.people[index].newspaperFoodTrip?.phase = .toRecipient
                    staged.send(index, to: destinationPosition, purpose: .shopping)
                    guard staged.world.people[index].journey != nil ||
                            staged.world.people[index].residentBusTrip != nil else {
                        world.simulationError = "Cannot route newspaper donor \(world.people[index].id) to the recipient."
                        return
                    }
                    world = staged.world
                    continue
                }
                send(index, to: destinationPosition, purpose: .shopping)
                guard world.people[index].journey != nil || world.people[index].residentBusTrip != nil else {
                    world.simulationError = "Cannot route newspaper courier \(world.people[index].id) to the donor."
                    return
                }
                world.people[index].newspaperFoodTrip?.phase = .toDonor
                continue
            }
            if let journey = world.people[index].journey,
               journey.purpose != .shopping && !(trip.phase == .toWork && journey.purpose == .home) {
                world.simulationError = "Newspaper courier \(world.people[index].id) was diverted during a saved trip."
                return
            }
            guard world.people[index].journey != nil || world.people[index].residentBusTrip != nil else {
                guard resumeNewspaperTripRoute(index, trip: trip) else {
                    if world.failure == nil {
                        world.simulationError = "Cannot resume newspaper courier \(world.people[index].id)'s saved trip."
                    }
                    return
                }
                continue
            }
            guard let budget = advanceResidentBusTravel(index) else {
                if world.failure != nil { return }
                continue
            }
            guard var journey = world.people[index].journey else { continue }
            if delayedBySlip(world.people[index]) { continue }
            var time = budget
            while journey.next < journey.points.count && time > 0 {
                if world.fairResidentMovementBoundary?.stops(journey, position: world.people[index].position, in: world) == true { break }
                if journey.remainingOnEdge == 0 {
                    journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
                }
                let step = min(time, journey.remainingOnEdge)
                time -= step
                journey.remainingOnEdge -= step
                if journey.remainingOnEdge < 1e-10 {
                    journey.remainingOnEdge = 0
                    world.people[index].position = journey.points[journey.next]
                    journey.next += 1
                    discover(index)
                }
            }
            guard journey.next >= journey.points.count else {
                world.people[index].journey = journey
                continue
            }
            world.people[index].journey = nil
            if world.people[index].residentBusTrip?.phase == .walking {
                world.people[index].residentBusTrip = nil
            }
            switch trip.phase {
            case .planned:
                break
            case .toDonor:
                newspaperCollectGift(index, trip: trip)
            case .toRecipient:
                newspaperFinishFoodTrip(index, trip: trip)
            case .toWork:
                newspaperResumeWork(index)
            }
            if world.failure != nil { return }
        }
    }

    private func resumeNewspaperTripRoute(_ index: Int, trip: World.NewspaperFoodTrip) -> Bool {
        let destination: GridPoint
        let purpose: World.Journey.Purpose
        switch trip.phase {
        case .planned:
            return false
        case .toDonor:
            guard let donorPosition = trip.donorIsQueen == true
                ? Optional(world.main.position)
                : world.houses.first(where: { $0.id == trip.donorHouseID }).map(\.position) else {
                return false
            }
            destination = donorPosition
            purpose = .shopping
        case .toRecipient:
            guard let recipient = world.houses.first(where: { $0.id == trip.recipientHouseID }) else {
                return false
            }
            destination = recipient.position
            purpose = .shopping
        case .toWork:
            guard let homeID = world.people[index].homeID,
                  let home = world.houses.first(where: { $0.id == homeID }) else { return false }
            destination = home.position
            purpose = .home
        }
        send(index, to: destination, purpose: purpose)
        return world.people[index].journey != nil || world.people[index].residentBusTrip != nil
    }

    private func newspaperCollectGift(_ index: Int, trip: World.NewspaperFoodTrip) {
        let staged = GameEngine(projecting: world)
        if let recipient = staged.world.houses.first(where: { $0.id == trip.recipientHouseID }) {
            let product = trip.product ?? .food
            let donor = trip.donorIsQueen == true ? nil :
                staged.world.houses.firstIndex(where: { $0.id == trip.donorHouseID })
            if let donor {
                let available = staged.newspaperDonorAvailable(staged.world.houses[donor],
                    product: product, subtype: trip.subtype)
                let need = staged.newspaperGiftNeed(recipient, product: product, subtype: trip.subtype)
                guard staged.world.failure == nil else {
                    world.simulationError = staged.world.failure
                    return
                }
                let limit = min(trip.maximumAmount, available, need)
                guard let property = staged.newspaperTakeProperty(from: donor, product: product,
                    subtype: trip.subtype, upTo: limit, ownerHouseID: trip.recipientHouseID) else {
                    world.simulationError = "Invalid newspaper donor stock at house \(trip.donorHouseID)."
                    return
                }
                let transferred = !property.goods.isEmpty || (property.foodInventory?.total ?? 0) > 0
                if transferred {
                    staged.world.registerMoodBoost(personID: staged.world.people[index].id) // D-824: newspaper transfer
                    for donorPerson in staged.world.people where !donorPerson.isDead && donorPerson.homeID == trip.donorHouseID {
                        staged.world.registerMoodBoost(personID: donorPerson.id) // D-824: gave away via newspaper
                    }
                }
                if !property.goods.isEmpty {
                    staged.world.people[index].marketPropertyBundles.append(property)
                }
            } else if trip.donorIsQueen == true {
                let available = staged.newspaperQueenAvailable(product: product, subtype: trip.subtype)
                let need = staged.newspaperGiftNeed(recipient, product: product, subtype: trip.subtype)
                guard staged.world.failure == nil else {
                    world.simulationError = staged.world.failure
                    return
                }
                let limit = min(trip.maximumAmount, available, need)
                guard let property = staged.newspaperTakeQueenProperty(product: product, subtype: trip.subtype,
                    upTo: limit, ownerHouseID: trip.recipientHouseID) else {
                    world.simulationError = "Invalid newspaper donor stock at the main building."
                    return
                }
                let transferred = !property.goods.isEmpty || (property.foodInventory?.total ?? 0) > 0
                if transferred {
                    staged.world.registerMoodBoost(personID: staged.world.people[index].id) // D-824: newspaper transfer
                    staged.world.registerQueenMoodBoost() // D-824: queen gave away via newspaper
                }
                if !property.goods.isEmpty {
                    staged.world.people[index].marketPropertyBundles.append(property)
                }
            }
        }
        let home = staged.world.houses.first { $0.id == trip.recipientHouseID } ??
            staged.world.houses.first { $0.id == staged.world.people[index].homeID }
        guard let home else {
            world.simulationError = "Cannot return newspaper courier \(world.people[index].id): household not found."
            return
        }
        staged.world.people[index].newspaperFoodTrip?.phase = .toRecipient
        staged.send(index, to: home.position, purpose: .shopping)
        guard staged.world.people[index].journey != nil || staged.world.people[index].residentBusTrip != nil else {
            world.simulationError = "Cannot route newspaper courier \(world.people[index].id) home."
            return
        }
        world = staged.world
    }

    private func newspaperTakeProperty(from houseIndex: Int, product: NewspaperAdvertisedProduct,
                                       subtype: String?, upTo limit: Int,
                                       ownerHouseID: ID) -> World.MarketProperty? {
        guard limit >= 0, let sold = World.SoldProduct(rawValue: product.rawValue) else { return nil }
        var amount = limit
        var food: FoodInventory?
        if product == .food {
            guard let stock = houseFoodInventory(at: houseIndex),
                  let whole = stock.maximumWholeTransfer(upTo: amount),
                  let consumed = consumeExactFood(whole, fromHouse: houseIndex) else { return nil }
            amount = whole
            food = consumed
        } else {
            let house = world.houses[houseIndex]
            amount = min(amount, newspaperStock(house, product: product, subtype: subtype))
            switch product {
            case .wood: world.houses[houseIndex].wood -= amount
            case .iron: world.houses[houseIndex].iron -= amount
            case .stone: world.houses[houseIndex].stone -= amount
            case .bricks: world.houses[houseIndex].bricks -= amount
            case .nails: world.houses[houseIndex].nails -= amount
            case .shovel, .pencil, .pickaxe, .gun:
                guard let tool = World.ToolKind(rawValue: product.rawValue) else { return nil }
                for _ in 0..<amount {
                    guard let index = world.houses[houseIndex].tools.firstIndex(of: tool) else { return nil }
                    world.houses[houseIndex].tools.remove(at: index)
                }
            case .fence, .grindingStone:
                guard let item = World.FarmItem(rawValue: product.rawValue) else { return nil }
                for _ in 0..<amount {
                    guard let index = world.houses[houseIndex].farmItems?.firstIndex(of: item) else { return nil }
                    world.houses[houseIndex].farmItems?.remove(at: index)
                }
            case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
                guard let subtype = subtype.flatMap(CraftedProductSubtype.init(rawValue:)),
                      var goods = world.houses[houseIndex].identifiedGoods,
                      world.houses[houseIndex].goods >= amount else { return nil }
                var remaining = amount
                for index in goods.indices where goods[index].product == sold && goods[index].subtype == subtype {
                    let taken = min(remaining, goods[index].quantity)
                    goods[index].quantity -= taken
                    remaining -= taken
                    if remaining == 0 { break }
                }
                guard remaining == 0 else { return nil }
                goods.removeAll { $0.quantity == 0 }
                world.houses[houseIndex].identifiedGoods = goods
                world.houses[houseIndex].goods -= amount
            case .food: break
            }
        }
        guard amount > 0 else {
            return .init(proceeds: 0, goods: [], foodInventory: food,
                         houseID: ownerHouseID)
        }
        let itemSubtype = subtype.flatMap(CraftedProductSubtype.init(rawValue:))
        return .init(proceeds: 0, goods: [.init(product: sold, quantity: amount, subtype: itemSubtype)],
                     foodInventory: food, houseID: ownerHouseID)
    }

    private func newspaperTakeQueenProperty(product: NewspaperAdvertisedProduct, subtype: String?,
                                            upTo limit: Int, ownerHouseID: ID) -> World.MarketProperty? {
        guard limit >= 0, let sold = World.SoldProduct(rawValue: product.rawValue) else { return nil }
        var amount = min(limit, newspaperQueenAvailable(product: product, subtype: subtype))
        var food: FoodInventory?
        if product == .food {
            guard let stock = (world.queenFoodInventory ?? .distributed(world.queenFood))
                    .reconciled(to: world.queenFood),
                  let whole = stock.maximumWholeTransfer(upTo: amount),
                  let consumed = consumeQueenFood(whole) else { return nil }
            amount = whole
            food = consumed
        } else {
            switch product {
            case .wood: world.queenWood -= amount
            case .iron: world.queenIron -= amount
            case .stone: world.queenStone -= amount
            case .bricks: world.queenBricks -= amount
            case .nails: world.queenNails -= amount
            case .shovel, .pencil, .pickaxe, .gun:
                guard let tool = World.ToolKind(rawValue: product.rawValue) else { return nil }
                for _ in 0..<amount {
                    guard let index = world.queenTools.firstIndex(of: tool) else { return nil }
                    world.queenTools.remove(at: index)
                }
            case .fence: world.queenFences -= amount
            case .grindingStone: world.queenGrindingStones -= amount
            case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
                guard let subtype = subtype.flatMap(CraftedProductSubtype.init(rawValue:)),
                      var goods = world.queenIdentifiedGoods, world.queenGoods >= amount else { return nil }
                var remaining = amount
                for index in goods.indices where goods[index].product == sold && goods[index].subtype == subtype {
                    let taken = min(remaining, goods[index].quantity)
                    goods[index].quantity -= taken
                    remaining -= taken
                    if remaining == 0 { break }
                }
                guard remaining == 0 else { return nil }
                goods.removeAll { $0.quantity == 0 }
                world.queenIdentifiedGoods = goods
                world.queenGoods -= amount
            case .food: break
            }
        }
        guard amount > 0 else {
            return .init(proceeds: 0, goods: [], foodInventory: food, houseID: ownerHouseID)
        }
        return .init(proceeds: 0,
            goods: [.init(product: sold, quantity: amount,
                          subtype: subtype.flatMap(CraftedProductSubtype.init(rawValue:)))],
            foodInventory: food, houseID: ownerHouseID)
    }

    private func newspaperFinishFoodTrip(_ index: Int, trip: World.NewspaperFoodTrip) {
        let staged = GameEngine(projecting: world)
        let receivedGift = staged.world.people[index].marketPropertyBundles.contains {
            $0.houseID == trip.recipientHouseID && !$0.goods.isEmpty
        }
        let homeIndex = staged.world.houses.firstIndex { $0.id == trip.recipientHouseID } ??
            staged.world.houses.firstIndex { $0.id == staged.world.people[index].homeID }
        guard let homeIndex, staged.deliverCarriedMarketProperty(index, houseIndex: homeIndex) else {
            world.simulationError = "Cannot settle newspaper delivery for resident \(world.people[index].id)."
            return
        }
        if receivedGift {
            for recipient in staged.world.people where !recipient.isDead && recipient.homeID == trip.recipientHouseID {
                staged.world.registerMoodBoost(personID: recipient.id)
            }
            staged.world.registerMoodBoost(personID: staged.world.people[index].id)
        }
        let currentHome = staged.world.houses.first { $0.id == staged.world.people[index].homeID }
        if let currentHome, staged.world.people[index].position != currentHome.position {
            staged.world.people[index].newspaperFoodTrip?.phase = .toWork
            staged.send(index, to: currentHome.position, purpose: .home)
            guard staged.world.people[index].journey != nil || staged.world.people[index].residentBusTrip != nil else {
                world.simulationError = "Cannot route newspaper courier \(world.people[index].id) to their current home."
                return
            }
            world = staged.world
            return
        }
        staged.newspaperResumeWork(index)
        world = staged.world
        newspaperFinishedThisMinute.formUnion(staged.newspaperFinishedThisMinute)
    }

    private func newspaperResumeWork(_ index: Int) {
        let residentID = world.people[index].id
        world.people[index].newspaperFoodTrip = nil
        if world.people[index].job?.kind == .market &&
            (world.people[index].job?.finished == true || world.minute >= Balance.dinnerMinute) {
            // A saved reservation stays with the original market day until
            // the courier physically reaches home, even after market close.
            world.people[index].job?.finished = true
            world.people[index].visitorReturningHome = true
            arriveHome(index, allowErrand: false)
            newspaperFinishedThisMinute.insert(residentID)
            return
        }
        if world.minute < Balance.dinnerMinute &&
            (world.minute >= departureMinute ||
             earlyDepartureResidentIDs().contains(residentID)) {
            if var job = world.people[index].job {
                job.newspaperLateWorkStartMinute = world.minute
                world.people[index].job = job
            }
            if world.people[index].job?.kind == .market,
               !world.allMarketOffers.contains(where: { $0.sellerID == residentID }) {
                if world.queenMarketTrip?.day == world.day {
                    let originalJob = world.people[index].job
                    let gap = replanJoinPreparedMarketDay(index)
                    guard world.failure == nil else {
                        newspaperFinishedThisMinute.insert(residentID)
                        return
                    }
                    if gap != nil || world.people[index].job == nil {
                        world.people[index].job = originalJob
                        switch stagedNormalTaskFromCurrentPosition(residentID: residentID) {
                        case .success(let replanned):
                            world = replanned
                        case .failure(let failure):
                            world.simulationError = "Cannot replan newspaper courier \(residentID) after market work: \(failure)"
                        }
                        newspaperFinishedThisMinute.insert(residentID)
                        return
                    }
                } else {
                    startJourneys(onlyResidentIDs: [residentID],
                                  prepareMarkets: true, planBusDeparture: false)
                    newspaperFinishedThisMinute.insert(residentID)
                    return
                }
            }
            startJourneys(onlyResidentIDs: [residentID],
                          prepareMarkets: false, planBusDeparture: false)
        } else if world.minute >= Balance.dinnerMinute {
            if var job = world.people[index].job,
               job.kind == .builder || [.craftWood, .craftIron, .craftStone].contains(job.kind) {
                job.newspaperLateWorkStartMinute = world.minute
                world.people[index].job = job
                _ = settleNewspaperLateWorkArrival(index, at: Double(world.minute))
            }
            world.people[index].job?.finished = true
        }
        newspaperFinishedThisMinute.insert(world.people[index].id)
    }

    func settleNewspaperLateWorkArrival(_ index: Int, at arrivalMinute: Double) -> Bool {
        guard world.people.indices.contains(index) else { return true }
        guard arrivalMinute.isFinite else {
            world.simulationError = "Invalid newspaper work arrival time for resident \(world.people[index].id)."
            return false
        }
        guard let job = world.people[index].job,
              job.newspaperLateWorkStartMinute != nil,
              job.kind == .builder || [.craftWood, .craftIron, .craftStone].contains(job.kind),
              let buildingID = job.buildingID,
              let buildingPosition = world.buildings.first(where: { $0.id == buildingID })?.position ??
                world.constructionProject(id: buildingID)?.building.position ??
                (world.firstMarketProject?.building.id == buildingID
                    ? world.firstMarketProject?.building.position : nil),
              world.people[index].position == buildingPosition ||
                arrivalMinute >= Double(job.returnMinute) else { return true }

        let standardDuration = Double(max(0, job.returnMinute - Balance.workStartMinute))
        let availableDuration = max(0, Double(job.returnMinute) -
            max(Double(Balance.workStartMinute), arrivalMinute))
        let fraction = standardDuration > 0
            ? min(1, max(0, availableDuration / standardDuration)) : 0
        world.people[index].job?.newspaperLateWorkStartMinute = nil
        world.people[index].job?.newspaperWorkFraction = fraction

        guard [.craftWood, .craftIron, .craftStone].contains(job.kind) else { return true }
        guard job.output >= 0, (job.reservedCraftInput ?? 0) >= 0,
              (job.reservedNails ?? 0) >= 0 else {
            world.simulationError = "Invalid newspaper craft reservation for resident \(world.people[index].id)."
            return false
        }
        let output = Int((Double(job.output) * fraction).rounded(.down))
        let reservedInput = job.reservedCraftInput ?? 0
        let consumedInput = output == 0 ? 0 :
            min(reservedInput, Int((Double(reservedInput) * fraction).rounded(.up)))
        let inputRefund = reservedInput - consumedInput
        let reservedNails = job.reservedNails ?? 0
        let nailsUsed = min(reservedNails, output)
        let nailsRefund = reservedNails - nailsUsed
        let houseID = job.reservedCraftHouseID ?? world.people[index].homeID
        guard let houseIndex = houseID.flatMap({ id in world.houses.firstIndex { $0.id == id } }) else {
            world.simulationError = "Cannot refund unused newspaper craft inputs for resident \(world.people[index].id)."
            return false
        }
        var house = world.houses[houseIndex]
        let currentInput: Int
        switch job.kind {
        case .craftWood: currentInput = house.wood
        case .craftIron: currentInput = house.iron
        default: currentInput = house.stone
        }
        let (restoredInput, inputOverflow) = currentInput.addingReportingOverflow(inputRefund)
        let (restoredNails, nailsOverflow) = house.nails.addingReportingOverflow(nailsRefund)
        guard !inputOverflow, !nailsOverflow else {
            world.simulationError = "Newspaper craft-input refund overflow for resident \(world.people[index].id)."
            return false
        }
        switch job.kind {
        case .craftWood: house.wood = restoredInput
        case .craftIron: house.iron = restoredInput
        default: house.stone = restoredInput
        }
        house.nails = restoredNails
        world.houses[houseIndex] = house
        world.people[index].job?.output = output
        world.people[index].job?.reservedCraftInput = consumedInput
        world.people[index].job?.reservedNails = nailsUsed
        return true
    }
}

import Foundation
import Testing
@testable import GameCore

@Suite struct MarketTests {
    private func fixture() -> World {
        var w = World(seed: 123)
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.buildings.append(.init(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        w.nextID += 1
        w.people[0].skills = [SkillLevel(skill: .trading, level: 10)]
        w.people[1].skills = []
        w.people[2].skills = [SkillLevel(skill: .ironGathering, level: 10), SkillLevel(skill: .farming, level: 1)]
        w.people[3].skills = [SkillLevel(skill: .stoneGathering, level: 10), SkillLevel(skill: .farming, level: 1)]
        w.houses[0].food = 100
        w.houses[1].food = 10
        return w
    }

    private func competingShoppers(seed: UInt64, minute: Int, firstArrival: Double = 0.5, secondArrival: Double = 0.5) throws -> World {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.rng = SplitMix64(seed: seed)
        w.minute = minute
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        w.people[3].isDead = true
        w.houses[1].food = 0
        w.houses[1].budget = Balance.basicMarketPrice
        var house = w.houses[1]
        house.id = w.nextID
        w.nextID += 1
        w.houses.append(house)
        w.people[1].homeID = w.houses[1].id
        w.people[2].homeID = house.id
        let previous = GridPoint(x: market.position.x - 1, y: market.position.y)
        for (i, remaining) in [(1, firstArrival), (2, secondArrival)] {
            w.people[i].job = .init(kind: .errand, buildingID: nil, skill: 0)
            w.people[i].position = previous
            w.people[i].journey = .init(purpose: .shopping, points: [previous, market.position], remainingOnEdge: remaining)
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: 700, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .food,
                  remaining: 1, price: Balance.basicMarketPrice, stall: 0)
        ])
        return w
    }

    @Test func simultaneousShoppersUseSavedRandomOrder() throws {
        var winners: Set<ID> = []
        for seed in 0..<32 {
            let world = try competingShoppers(seed: UInt64(seed), minute: 689)
            let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
            let engine = GameEngine(world: world)
            let replay = GameEngine(world: restored)
            engine.advanceWorkMinute()
            replay.advanceWorkMinute()
            let winner = try #require(engine.world.people.first { $0.carriedAmount == 1 }?.id)
            winners.insert(winner)
            #expect(replay.world.people.first { $0.carriedAmount == 1 }?.id == winner)
            #expect(replay.world.rng == engine.world.rng)
        }
        #expect(winners.count == 2)
    }

    @Test func earlierShopperWinsWithinSameMinute() throws {
        let world = try competingShoppers(seed: 3, minute: 689, firstArrival: 0.8, secondArrival: 0.2)
        let engine = GameEngine(world: world)
        engine.advanceWorkMinute()
        #expect(engine.world.people[1].carriedAmount == 0)
        #expect(engine.world.people[2].carriedAmount == 1)
    }

    @Test func shopperOnlySeesSellerAfterActualArrivalWithinMinute() throws {
        for (sellerTime, shopperTime, expected) in [(0.8, 0.2, 0), (0.2, 0.8, 1)] {
            var world = try competingShoppers(seed: 3, minute: 689, firstArrival: shopperTime)
            let market = try #require(world.buildings.first { $0.type == .market })
            let previous = GridPoint(x: market.position.x - 1, y: market.position.y)
            world.people[2].isDead = true
            world.people[0].position = previous
            world.people[0].journey = .init(purpose: .workplace, points: [previous, market.position], remainingOnEdge: sellerTime)
            world.marketDay?.dynamicStalls = true
            world.marketDay?.offers[0].stall = nil
            let engine = GameEngine(world: world)
            engine.advanceWorkMinute()
            #expect(engine.world.marketDay?.offers[0].sold == expected)
            #expect(engine.world.people[1].carriedAmount == expected)
        }
    }

    @Test func shopperArrivingAfterCutoffReturnsWithoutBuying() throws {
        let world = try competingShoppers(seed: 3, minute: 690)
        let engine = GameEngine(world: world)
        engine.advanceWorkMinute()
        #expect(engine.world.marketDay?.offers[0].remaining == 1)
        for i in [1, 2] {
            #expect(engine.world.people[i].carriedAmount == 0)
            #expect(engine.world.people[i].journey?.purpose == .home)
        }
    }

    @Test func shopperAtExactCutoffCanBuyButLaterArrivalCannot() throws {
        for (minute, elapsed, expected) in [(689, 1.0, 1), (690, 0.01, 0)] {
            var world = try competingShoppers(seed: 3, minute: minute, firstArrival: elapsed)
            world.people[2].isDead = true
            let engine = GameEngine(world: world)
            engine.advanceWorkMinute()
            #expect(engine.world.people[1].carriedAmount == expected)
        }
    }

    private func sellerAndShopper(seed: UInt64, sellerTime: Double, shopperTime: Double) throws -> World {
        var world = try competingShoppers(seed: seed, minute: 689, firstArrival: sellerTime, secondArrival: shopperTime)
        let market = try #require(world.buildings.first { $0.type == .market })
        world.people[1].job = .init(kind: .market, buildingID: market.id, skill: 1)
        world.people[1].journey?.purpose = .workplace
        world.marketDay?.dynamicStalls = true
        world.marketDay?.offers[0].arrivedAt = 680
        let offer = World.MarketOffer(sellerID: world.people[1].id, houseID: world.people[1].homeID!,
                                      resource: .wood, remaining: 1, price: 10)
        world.marketDay?.offers.append(offer)
        return world
    }

    @Test func sellerAndShopperCompeteInPhysicalArrivalOrder() throws {
        for (sellerTime, shopperTime, sellerWins) in [(0.2, 0.8, true), (0.8, 0.2, false)] {
            let world = try sellerAndShopper(seed: 4, sellerTime: sellerTime, shopperTime: shopperTime)
            let engine = GameEngine(world: world)
            engine.advanceWorkMinute()
            #expect(engine.world.people[1].carriedAmount == (sellerWins ? 1 : 0))
            #expect(engine.world.people[2].carriedAmount == (sellerWins ? 0 : 1))
        }
    }

    @Test func simultaneousSellerAndShopperUseSavedSeededOrder() throws {
        var winners: Set<ID> = []
        for seed in 0..<32 {
            let world = try sellerAndShopper(seed: UInt64(seed), sellerTime: 0.5, shopperTime: 0.5)
            let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
            let engine = GameEngine(world: world)
            let replay = GameEngine(world: restored)
            engine.advanceWorkMinute()
            replay.advanceWorkMinute()
            let winner = try #require(engine.world.people.first { $0.carriedAmount == 1 }?.id)
            winners.insert(winner)
            #expect(replay.world.people.first { $0.carriedAmount == 1 }?.id == winner)
            #expect(replay.world.rng == engine.world.rng)
        }
        #expect(winners.count == 2)
    }

    @Test func soldOutStallIsReassignedDuringSamePurchase() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        let personTemplate = w.people[0], houseTemplate = w.houses[0]
        w.people = []; w.houses = []
        var offers: [World.MarketOffer] = []
        for n in 0..<11 {
            var house = houseTemplate
            house.id = w.nextID; w.nextID += 1
            house.food = 0
            w.houses.append(house)
            var person = personTemplate
            person.id = w.nextID; w.nextID += 1
            person.homeID = house.id
            person.job = .init(kind: .market, buildingID: market.id, skill: 1)
            person.position = market.position
            w.people.append(person)
            offers.append(.init(sellerID: person.id, houseID: house.id, resource: .food,
                                remaining: 1, price: 10, arrivedAt: Double(500 + n)))
        }
        var buyerHouse = houseTemplate
        buyerHouse.id = w.nextID; w.nextID += 1
        buyerHouse.food = 0; buyerHouse.budget = 110
        w.houses.append(buyerHouse)
        var buyer = personTemplate
        buyer.id = w.nextID; w.nextID += 1
        buyer.homeID = buyerHouse.id
        buyer.position = market.position
        buyer.job = .init(kind: .errand, buildingID: nil, skill: 0)
        w.people.append(buyer)
        w.minute = 600
        w.marketDay = .init(buildingID: market.id, closeMinute: 1000, offers: offers)
        w.marketDay?.dynamicStalls = true
        let engine = GameEngine(world: w)
        engine.refreshMarketStalls()
        #expect(engine.world.marketDay?.offers.filter { $0.stall != nil }.count == 10)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.buyFood(11)
        restored.buyFood(11)
        #expect(engine.world.people[11].carriedAmount == 11)
        #expect(engine.world.marketDay?.offers.allSatisfy { $0.sold == 1 && $0.stall == nil } == true)
        #expect(engine.world.marketDay?.closeMinute == 600)
        #expect(restored.world.people[11].carriedAmount == 11)
        #expect(restored.world.rng == engine.world.rng)
    }

    @Test func sellerBuysToolUsingProceedsOnlyOnce() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[0].food = 100; w.houses[0].budget = 0
        w.people[0].skills = [.init(skill: .ironGathering, level: 1)]
        for i in [0, 2] {
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 1)
            w.people[i].position = market.position
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 1, proceeds: 600, price: 10),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .luxury,
                  remaining: 2, price: 300, tool: .pickaxe)
        ])
        let engine = GameEngine(world: w)
        engine.buyFood(0, returnHome: false)
        engine.buyFood(0, returnHome: false)
        #expect(engine.world.people[0].carriedTools == [.pickaxe])
        #expect(engine.world.houses[0].budget == 0)
        #expect(engine.world.marketDay?.offers[0].proceeds == 300)
        #expect(engine.world.marketDay?.offers[1].remaining == 1)
    }

    @Test func marketSnapshotRequiresPresentSeller() throws {
        var world = try competingShoppers(seed: 3, minute: 690)
        #expect(world.snapshot().markets.first?.isOpen == true)
        world.people[0].position = world.houses[0].position
        #expect(world.snapshot().markets.first?.isOpen == false)
        world.people[0].position = try #require(world.buildings.first { $0.type == .market }).position
        world.people[0].isDead = true
        #expect(world.snapshot().markets.first?.isOpen == false)
    }

    @Test func queenFirstMarketRequiresDepartureAfterBreakfastAndReturnByDinner() {
        let engine = GameEngine(seed: 123)
        let close = Balance.queenEarliestDepartureMinute + Balance.queenArrivalBeforeClose + 12 + Balance.bridgeTransitionMinutes
        #expect(engine.queenCanReachFirstMarket(close: close, outwardMinutes: 12, returnMinutes: 1))
        #expect(!engine.queenCanReachFirstMarket(close: close, outwardMinutes: 13, returnMinutes: 1))
        let lateClose = Balance.dinnerMinute - 20 + Balance.queenShoppingBeforeClose - Balance.bridgeTransitionMinutes
        #expect(engine.queenCanReachFirstMarket(close: lateClose, outwardMinutes: 12, returnMinutes: 20))
        #expect(!engine.queenCanReachFirstMarket(close: lateClose, outwardMinutes: 12, returnMinutes: 21))
    }

    @Test func queenOpensBridgeBeforeLeavingForMarket() throws {
        var world = fixture()
        let market = try #require(world.buildings.first { $0.type == .market })
        let engine = GameEngine(world: world)
        let travel = Int(ceil(try #require(engine.route(world.main.position, market.position)).minutes))
        let close = 700
        let departure = close - Balance.queenArrivalBeforeClose - travel
        world.minute = departure - Balance.bridgeTransitionMinutes
        world.marketDays = [.init(buildingID: market.id, closeMinute: close, offers: [
            .init(sellerID: world.people[0].id, houseID: world.houses[0].id, resource: .wood,
                  remaining: 5, price: 10, stall: 0)
        ])]
        world.queenMarketTrip = .init(day: world.day, phase: .planned, marketID: market.id, position: world.main.position)
        engine.world = world
        engine.advanceQueenMarketTravel()
        #expect(engine.world.castleBridge.state == .opening)
        #expect(engine.world.queenMarketTrip?.phase == .planned)
        #expect(engine.snapshot.castle.queenPosition == nil)
        engine.world.minute += 1
        engine.advanceCastleBridge()
        engine.advanceQueenMarketTravel()
        #expect(engine.world.castleBridge.state == .open)
        #expect(engine.world.queenMarketTrip?.phase == .outbound)
        #expect(engine.world.queenMarketTrip?.position == world.main.position)
    }

    @Test func queenMarketSnapshotUsesActualPersistedLocation() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.marketDays = [.init(buildingID: market.id, closeMinute: 1000, offers: [],
                              queenArrival: 940, queenReturn: 1005)]
        w.minute = 940
        #expect(w.snapshot().castle.queenTargetBuildingID == nil)
        w.queenMarketTrip = .init(day: w.day, phase: .waiting, marketID: market.id, position: market.position)
        #expect(w.snapshot().castle.queenTargetBuildingID == market.id)
        #expect(w.snapshot().castle.queenActivityText == "At market")
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(w))
        #expect(restored.snapshot().castle.queenTargetBuildingID == market.id)
        w.queenMarketTrip?.phase = .returning
        w.queenMarketTrip?.journey = .init(purpose: .home, points: [market.position, w.main.position])
        #expect(w.snapshot().castle.queenTargetBuildingID == nil)
        #expect(w.snapshot().castle.queenPosition == market.position)
    }

    @Test func maximumRiskOffersNeededHousingMaterialBeforeSurplusFood() {
        var w = fixture()
        w.houses[0].level = 3
        w.houses[0].wood = 20
        w.people[0].skills.append(.init(skill: .buildingEfficiency, level: 1))
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6))
        for h in w.houses { #expect(e.setHouseholdRisk(houseID: h.id, 6)) }
        // A newly adult resident can move without splitting the parent pair.
        e.world.houses[0].level = 3
        var extra = e.world.people[0]
        extra.id = e.world.nextID; e.world.nextID += 1
        extra.wantsOwnHome = true
        e.world.people.append(extra)
        #expect(e.marketOfferResource(0)?.0 == .wood)
    }

    @Test func maximumRiskBuysUpgradeBricksBeforeFood() throws {
        var w = fixture()
        w.houses[1].level = 3
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[1].food = 0; w.houses[1].budget = Balance.brickBasePrice + 2
        for i in [0, 1] {
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 0)
            w.people[i].position = market.position
        }
        let offers: [World.MarketOffer] = [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .food, remaining: 20, price: Balance.basicMarketPrice),
            .init(sellerID: w.people[1].id, houseID: w.houses[0].id, resource: .luxury, remaining: 1, price: Balance.brickBasePrice)
        ]
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: offers, queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[1].id, 6))
        e.buyFood(2)
        #expect(e.world.people[2].carriedBricks == 1)
        #expect(e.world.people[2].carriedAmount == 0)
        #expect(e.world.houses[1].budget == 0)
        #expect(e.world.productSalesToday?.amounts.first(where: { $0.product == .bricks })?.quantity == 1)
    }

    @Test func zeroRiskBuysFoodBeforeUpgradeBricks() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[1].food = 0; w.houses[1].budget = Balance.brickBasePrice + 2
        for i in [0, 1] {
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 0)
            w.people[i].position = market.position
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .food, remaining: 20, price: Balance.basicMarketPrice),
            .init(sellerID: w.people[1].id, houseID: w.houses[0].id, resource: .luxury, remaining: 1, price: Balance.brickBasePrice)
        ], queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        e.buyFood(2)
        #expect(e.world.people[2].carriedAmount > 0)
        #expect(e.world.people[2].carriedBricks == 0)
    }

    @Test func intermediateRiskReservesSomeFoodMoneyBeforeMaterials() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[1].food = 0; w.houses[1].budget = 400
        for i in [0, 1] {
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 0)
            w.people[i].position = market.position
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .food, remaining: 40, price: Balance.basicMarketPrice),
            .init(sellerID: w.people[1].id, houseID: w.houses[0].id, resource: .wood, remaining: 20, price: Balance.basicMarketPrice)
        ], queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(4)); #expect(e.setHouseholdRisk(houseID: w.houses[1].id, 4))
        e.buyFood(2)
        #expect((e.world.people[2].carriedUpgradeWood ?? 0) > 0)
        #expect(e.world.people[2].carriedAmount > 0)
        #expect(e.world.houses[1].budget >= 0)
    }

    @Test func highRiskStartsFirstMarketForHousing() {
        var w = World(seed: 9)
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.day = 2
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        e.prepareFirstMarket()
        #expect(e.world.firstMarketProject != nil)
        #expect(e.world.queenSpent == Balance.firstMarketCost)
    }

    @Test func offersReserveAndQueenDeliversAndPaysOnReturn() throws {
        let engine = GameEngine(world: fixture())
        engine.advance(minutes: Balance.departureMinute)
        let offer = try #require(engine.world.marketDay?.offers.first)
        #expect(offer.resource == .food && offer.price == 11)
        #expect(engine.world.houses[0].food == 40)
        // The queen has not eaten breakfast yet at 06:30 (D-439).
        #expect(engine.snapshot.resourceTotals.first { $0.resource == .food }?.amount == 190)
        let start = engine.world.houses[0].budget
        let close = try #require(engine.world.marketDay?.closeMinute)
        engine.advance(minutes: close - Balance.queenShoppingBeforeClose - engine.world.minute)
        #expect(engine.world.queenSpent > 0)
        #expect(engine.world.houses[0].budget == start)
        #expect(engine.world.marketDay!.queenFood > 0)
        #expect(engine.world.productSalesToday?.amounts.first(where: { $0.product == .food })?.quantity ==
                engine.world.allMarketOffers.filter { $0.resource == .food }.reduce(0) { $0 + $1.sold })
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.productSalesToday == engine.world.productSalesToday)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        restored.advance(minutes: Balance.dinnerMinute - restored.world.minute)
        #expect(engine.world.queenFood > 80)
        #expect(engine.world.houses[0].budget > start)
        #expect(engine.world.queenSpent == restored.world.queenSpent)
        #expect(engine.world.houses.map(\.food) == restored.world.houses.map(\.food))
        #expect(engine.world.rng == restored.world.rng)
        let sales = engine.world.productSalesToday
        engine.advance(minutes: Balance.minutesPerDay - engine.world.minute)
        restored.advance(minutes: Balance.minutesPerDay - restored.world.minute)
        #expect(engine.world.productSalesYesterday == sales)
        #expect(restored.world.productSalesYesterday == sales)
        #expect(engine.world.productStockYesterday?.day == engine.world.day - 1)
        #expect(engine.world.productStockYesterday == restored.world.productStockYesterday)
        #expect(engine.world.productSalesToday?.day == engine.world.day)
        #expect(engine.world.productSalesToday?.amounts.isEmpty == true)
    }

    @Test func workersBuyBeforeQueenAndCarryFoodHome() throws {
        var w = fixture()
        w.people[2].skills = [SkillLevel(skill: .farming, level: 1)]
        w.people[3].skills = [SkillLevel(skill: .farming, level: 1)]
        w.gatherables = []
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.workStartMinute + 40)
        let offer = try #require(engine.world.marketDay?.offers.first)
        #expect(offer.sold > 0)
        #expect(engine.world.queenSpent == 0)
        #expect(engine.world.houses[1].budget < w.houses[1].budget)
        // D-595: carrying the food home takes five times longer.
        engine.advance(minutes: 40)
        #expect(engine.world.queenSpent == 0)
        #expect(engine.world.houses[1].food > 0)
        #expect(engine.world.houses[0].budget == w.houses[0].budget - 2)
        let event = try #require(engine.world.events.first { $0.kind == .marketTrade })
        #expect(event.defaultSeverity == .low)
        #expect(event.facts.contains { $0.key == "seller" && $0.entityID != nil && $0.text != nil })
        #expect(event.facts.contains { $0.key == "buyer" && $0.entityID != nil && $0.text != nil })
        #expect(event.facts.contains { $0.key == "quantity" && ($0.number ?? 0) > 0 })
        #expect(engine.world.events.contains { $0.kind == .marketOpened })
    }

    @Test func hungrySellerBuysFoodWithProceedsAndCarriesItHome() throws {
        var w = fixture()
        w.coops = []
        w.houses[0].food = 0; w.houses[0].wood = 20; w.houses[0].budget = 0
        w.houses[1].food = 100
        let market = try #require(w.buildings.first { $0.type == .market })
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[2].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position; w.people[2].position = market.position
        let e = GameEngine(world: w)
        e.prepareMarketDay()
        let own = try #require(e.world.marketDay?.offers.firstIndex { $0.sellerID == w.people[0].id })
        let other = try #require(e.world.marketDay?.offers.firstIndex { $0.sellerID == w.people[2].id })
        e.world.marketDay?.offers[own].proceeds = 200
        // This scenario requires the hungry seller to shop first; equal
        // arrival times are deliberately randomized by the market.
        e.world.marketDay?.offers[own].arrivedAt = 0
        e.world.marketDay?.offers[other].arrivedAt = 1
        e.refreshMarketStalls()
        e.world.minute = Balance.workStartMinute
        e.advanceMarketMinute()
        #expect(e.world.houses[0].food == 0)
        #expect(e.world.people[0].carriedAmount == 20)
        #expect(e.world.people[0].journey?.purpose == .home)
        #expect(e.world.people[0].job?.kind == .market)
        #expect(e.world.houses[0].budget == 0)
        #expect(e.world.marketDay?.offers[own].proceeds == 20 * (e.world.marketDay?.offers[own].price ?? 0))
        #expect(e.world.marketDay?.offers.first { $0.sellerID == w.people[2].id }?.sold == 20)
        e.advance(minutes: Balance.dinnerMinute - e.world.minute)
        // D-696/D-712: the last whole food item used for dinner can exceed
        // the meal portion; its unused points do not return to the stock.
        #expect(e.world.houses[0].food == 7)
        #expect(e.world.people[0].position == nil)
        #expect(e.world.people[0].workedToday)
    }

    @Test func sellerWaitsForOtherStallAndBuysBeforeQueen() throws {
        var w = fixture()
        w.houses[0].food = 0; w.houses[0].wood = 20
        w.houses[0].budget += 2
        w.houses[1].food = 100
        let market = try #require(w.buildings.first { $0.type == .market })
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[2].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        let e = GameEngine(world: w)
        e.prepareMarketDay()
        e.world.minute = Balance.workStartMinute
        e.advanceMarketMinute()
        #expect(e.world.people[0].carriedAmount == 0)
        let previous = GridPoint(x: market.position.x - 1, y: market.position.y)
        e.world.people[2].position = previous
        e.world.people[2].journey = .init(purpose: .workplace, points: [previous, market.position], remainingOnEdge: 0.5)
        e.world.minute = try #require(e.world.marketDay?.closeMinute) - Balance.queenShoppingBeforeClose - 1
        e.advanceWorkMinute()
        e.world.minute += 1
        e.world.queenMarketTrip = .init(day: e.world.day, phase: .waiting, marketID: market.id, position: market.position)
        e.advanceMarketMinute()
        #expect(e.world.people[0].carriedAmount == 20)
        #expect(e.world.houses[0].budget == 0)
        #expect(e.world.marketDay?.queenShoppingDone == true)
    }

    @Test func lastMarketNeverCollapsesButExtraMarketDoes() throws {
        var w = fixture()
        for i in w.people.indices { w.people[i].skills = [] }
        for i in w.houses.indices { w.houses[i].food = 10_000 }
        let first = try #require(w.buildings.first { $0.type == .market })
        let position = try #require(w.newBuildingPosition())
        w.buildings.append(.init(id: w.nextID, name: "Spare Bazaar", type: .market, position: position))
        w.nextID += 1
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.minutesPerDay)
        #expect(engine.world.buildings.filter { $0.type == .market }.count == 2)
        for _ in 2..<Balance.marketUnusedDaysBeforeCollapse {
            engine.advance(minutes: Balance.minutesPerDay)
            #expect(engine.world.buildings.filter { $0.type == .market }.count == 2)
        }
        engine.advance(minutes: Balance.minutesPerDay)
        // D-432: only one of the two unused markets collapses; the last stays.
        #expect(engine.world.buildings.filter { $0.type == .market }.count == 1)
        #expect(engine.world.events.contains { event in
            event.kind == .buildingCollapse &&
            event.facts.contains { $0.key == "buildingType" && $0.text == BuildingType.market.rawValue }
        })
        engine.advance(minutes: Balance.marketUnusedDaysBeforeCollapse * Balance.minutesPerDay)
        #expect(engine.world.buildings.filter { $0.type == .market }.count == 1)
        _ = first
    }

    @Test func marketHasAtMostTenSalePlaces() {
        #expect(Balance.marketOfferSlots == 10)
        let e = GameEngine(world: fixture())
        #expect(!e.marketPlacesShort())
    }

    @Test func sellerWithoutOfferDoesNotChangeClosingTime() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[1].position = GridPoint(x: 25, y: 25)
        w.houses[1].food = 0
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[2].job = .init(kind: .market, buildingID: market.id, skill: 1)
        let e = GameEngine(world: w)
        let actualReturn = try #require(e.route(market.position, w.houses[0].position))
        let absentReturn = try #require(e.route(market.position, w.houses[1].position))
        #expect(absentReturn.minutes > actualReturn.minutes)
        e.prepareMarketDay()
        let day = try #require(e.world.marketDay)
        #expect(day.offers.map(\.sellerID) == [w.people[0].id])
        #expect(day.closeMinute == Balance.dinnerMinute - Int(ceil(actualReturn.minutes)))
        #expect(e.world.people[2].job == nil)
    }

    @Test func closingReleasesActualSaleAndDeliversOnReturn() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.departureMinute - 1
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[2].job = .init(kind: .errand, buildingID: nil, skill: 0, finished: true)
        w.houses[1].food = 0
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.workStartMinute - w.minute)
        engine.world.queenMarketTrip?.phase = .done
        engine.world.marketDay?.queenShoppingDone = true
        let original = try #require(engine.world.marketDay?.offers.first)
        let sellerFood = engine.world.houses[0].food
        let sellerBudget = engine.world.houses[0].budget
        engine.world.houses[1].budget = original.price * 2
        let previous = GridPoint(x: market.position.x - 1, y: market.position.y)
        engine.world.people[2].position = previous
        engine.world.people[2].job?.finished = false
        engine.world.people[2].journey = .init(purpose: .shopping, points: [previous, market.position], walkingMinutesPerHouseWidth: nil)
        engine.advance(minutes: 1)
        let sale = try #require(engine.world.marketDay?.offers.first)
        #expect(sale.sold == 2)
        #expect(sale.proceeds == original.price * 2)
        let close = try #require(engine.world.marketDay?.closeMinute)
        engine.advance(minutes: close - engine.world.minute)
        #expect(engine.world.marketDay?.offers.isEmpty == true)
        #expect(engine.world.people[0].carriedMarketProperty?.proceeds == sale.proceeds)
        #expect(engine.world.people[0].carriedMarketProperty?.goods.first { $0.product == .food }?.quantity == sale.remaining)
        #expect(engine.world.people[0].journey?.purpose == .home)
        #expect(engine.world.houses[0].food == sellerFood)
        #expect(engine.world.houses[0].budget == sellerBudget)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: Balance.dinnerMinute - 1 - close)
        replay.advance(minutes: Balance.dinnerMinute - 1 - close)
        #expect(engine.world.houses[0].food == sellerFood + sale.remaining)
        #expect(engine.world.houses[0].budget == sellerBudget + sale.proceeds)
        #expect(engine.world.people[0].carriedMarketProperty == nil)
        #expect(replay.world.houses[0].food == engine.world.houses[0].food)
        #expect(replay.world.houses[0].budget == engine.world.houses[0].budget)
    }

    @Test func overdueTravellingSellerReturnsOnTheSameEdge() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        let home = w.houses[0].position
        let engine = GameEngine(world: w)
        let path = try #require(engine.route(home, market.position))
        let next = try #require(path.points.dropFirst().first)
        w.minute = 599
        w.people[0].position = home
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        // D-595: the seller has walked half the first edge and must turn back.
        let firstEdge = w.edgeMinutes(from: path.points[0], to: next)
        w.people[0].journey = .init(purpose: .workplace, points: path.points, remainingOnEdge: firstEdge / 2)
        w.marketDay = .init(buildingID: market.id, closeMinute: 600, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 8, sold: 1, proceeds: 10, price: 10)
        ])
        let e = GameEngine(world: w)
        e.world.people[0].slipDelayUntil = 602
        e.advance(minutes: 1)
        #expect(e.world.people[0].journey?.points.prefix(2) == [next, home])
        #expect(e.world.people[0].carriedMarketProperty?.goods.first { $0.product == .wood }?.quantity == 8)
        #expect(e.world.marketDay?.closeMinute == 600)
        #expect(e.world.houses[0].wood == w.houses[0].wood)
        e.advance(minutes: 4)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == w.houses[0].budget + 10)
    }

    @Test func failedDepartureReleasesGoodsAtHomeWithoutChoosingAnotherJob() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        let home = w.houses[0].position
        for dx in -1...1 {
            for dy in -1...1 where dx != 0 || dy != 0 {
                w.buildings.append(.init(id: w.nextID, name: "Block", type: .school,
                                         position: GridPoint(x: home.x + dx, y: home.y + dy)))
                w.nextID += 1
            }
        }
        w.minute = Balance.departureMinute - 1
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        let e = GameEngine(world: w)
        #expect(e.route(home, market.position) == nil)
        e.advance(minutes: 1)
        #expect(e.world.houses[0].food == w.houses[0].food)
        #expect(e.world.marketDay?.offers.isEmpty == true)
        #expect(e.world.marketDay?.closeMinute == Balance.departureMinute)
        #expect(e.world.people[0].job?.kind == .market)
        #expect(e.world.people[0].job?.finished == true)
        e.advance(minutes: 1)
        #expect(e.world.people[0].position == nil)
        #expect(e.world.houses[0].food == w.houses[0].food)
    }

    @Test func allSellersLeaveWhenMarketCloses() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 599
        for i in [0, 2] {
            w.people[i].position = market.position
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 1, returnMinute: 600)
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: 600, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 8, price: 10, stall: 1),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .iron,
                  remaining: 3, price: 10, stall: 3)
        ])
        let e = GameEngine(world: w)
        e.advance(minutes: 1)
        #expect(e.world.marketDay?.offers.allSatisfy { $0.remaining == 0 && $0.stall == nil } == true)
        #expect(e.world.marketDay?.closeMinute == 600)
        #expect(e.world.people[0].journey?.purpose == .home)
        #expect(e.world.people[2].journey?.purpose == .home)
        #expect(e.world.people[0].carriedMarketProperty?.goods.first { $0.product == .wood }?.quantity == 8)
        #expect(e.world.people[2].carriedMarketProperty?.goods.first { $0.product == .iron }?.quantity == 3)
        e.advance(minutes: 40)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[1].iron == w.houses[1].iron + 3)
    }

    @Test func deathAfterClosingTransfersCarriedGoodsAndProceedsOnce() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.dinnerMinute - 2
        w.houses[0].food = 0
        w.houses[0].housingTaxDebt = 4
        w.people[0].missedMeals = Balance.fatalMissedMeals - 1
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute - 1, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 8, sold: 1, proceeds: 10, price: 10, stall: 1)
        ])
        let e = GameEngine(world: w)
        e.world.people[0].slipDelayUntil = Balance.dinnerMinute + 1
        e.advance(minutes: 1)
        #expect(e.world.people[0].carriedMarketProperty?.goods.first { $0.product == .wood }?.quantity == 8)
        #expect(e.world.people[0].carriedMarketProperty?.proceeds == 10)
        e.advance(minutes: 1)
        #expect(!e.world.people[0].isDead)
        #expect(e.world.people[0].visitorDeferredDinnerDay == w.day)
        e.advance(minutes: 50)
        #expect(e.world.people[0].isDead)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == w.houses[0].budget + 6)
        #expect(e.world.houses[0].housingTaxDebt == 0)
        #expect(e.world.queenEarned == w.queenEarned + 4)
        #expect(e.world.people[0].carriedMarketProperty == nil)
        e.advance(minutes: 1)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == w.houses[0].budget + 6)
    }

    @Test func lateInterruptedSurvivorReturnsAfterDinner() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.dinnerMinute - 2
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute - 1, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 8, sold: 1, proceeds: 10, price: 10)
        ])
        let e = GameEngine(world: w)
        e.world.people[0].slipDelayUntil = Balance.dinnerMinute + 1
        e.advance(minutes: 50)
        #expect(e.world.people[0].journey == nil)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == w.houses[0].budget + 10)
    }

    @Test func marketReturnSurvivesMidnightMorningAssignmentAndReload() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        let neighbor = GridPoint(x: market.position.x - 1, y: market.position.y)
        let home = w.houses[0].position
        let route = try #require(GameEngine(world: w).route(market.position, home))
        var points = [market.position]
        for n in 0..<410 { points.append(n.isMultiple(of: 2) ? neighbor : market.position) }
        points.append(contentsOf: route.points.dropFirst())
        w.minute = Balance.minutesPerDay - 1
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: true)
        w.people[0].journey = .init(purpose: .home, points: points, stepMinutes: Array(repeating: 1, count: points.count - 1), walkingMinutesPerHouseWidth: nil)
        w.people[0].carriedUpgradeWood = 8
        w.marketDay = .init(buildingID: market.id, closeMinute: 1000, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 0, sold: 1, proceeds: 10, price: 10)
        ])
        let e = GameEngine(world: w)
        e.advance(minutes: 1)
        #expect(e.world.day == w.day + 1)
        #expect(e.world.minute == 0)
        #expect(e.world.allMarketOffers.first?.proceeds == 10)
        #expect(e.world.people[0].carriedUpgradeWood == 8)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        e.advance(minutes: Balance.departureMinute)
        replay.advance(minutes: Balance.departureMinute)
        #expect(e.world.people[0].job?.kind == .market)
        #expect(e.world.people[0].job?.finished == true)
        #expect(e.world.people[0].journey?.purpose == .home)
        #expect(e.world.allMarketOffers.filter { $0.sellerID == w.people[0].id }.count == 1)
        #expect(e.world.allMarketOffers.first { $0.sellerID == w.people[0].id }?.proceeds == 10)
        #expect(e.world.people[0].carriedUpgradeWood == 8)
        let beforeBudget = e.world.houses[0].budget
        let beforeWood = e.world.houses[0].wood
        let debt = e.world.houses[0].housingTaxDebt ?? 0
        let continued = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        for engine in [e, replay, continued] { engine.advance(minutes: 50) }
        #expect(e.world.people[0].journey == nil)
        #expect(e.world.houses[0].wood == beforeWood + 8)
        #expect(e.world.houses[0].budget == beforeBudget + max(0, 10 - debt))
        #expect(e.world.allMarketOffers.first { $0.sellerID == w.people[0].id }?.proceeds == 0)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(e.world) == encoder.encode(replay.world))
        #expect(try encoder.encode(e.world) == encoder.encode(continued.world))
    }

    @Test func returningSellerDiesAfterMidnightBeforeArrival() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.minutesPerDay - 1
        w.houses[0].food = 0
        w.people[0].missedMeals = Balance.fatalMissedMeals - 1
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: true)
        let neighbor = GridPoint(x: market.position.x - 1, y: market.position.y)
        var points = [market.position]
        for n in 0..<400 { points.append(n.isMultiple(of: 2) ? neighbor : market.position) }
        w.people[0].journey = .init(purpose: .home, points: points)
        w.people[0].carriedUpgradeWood = 8
        w.marketDay = .init(buildingID: market.id, closeMinute: 1000, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 0, sold: 1, proceeds: 10, price: 10)
        ])
        let e = GameEngine(world: w)
        e.advance(minutes: 1)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        let beforeBudget = e.world.houses[0].budget
        let debt = e.world.houses[0].housingTaxDebt ?? 0
        e.advance(minutes: Balance.breakfastMinute)
        replay.advance(minutes: Balance.breakfastMinute)
        #expect(e.world.people[0].isDead)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == beforeBudget + max(0, 10 - debt))
        #expect(!e.world.allMarketOffers.contains { $0.sellerID == w.people[0].id })
        #expect(replay.world.houses[0].wood == e.world.houses[0].wood)
        #expect(replay.world.houses[0].budget == e.world.houses[0].budget)
    }

    @Test func returningAfterBreakfastDoesNotSellAgainAtDeparture() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        let neighbor = GridPoint(x: market.position.x - 1, y: market.position.y)
        let route = try #require(GameEngine(world: w).route(market.position, w.houses[0].position))
        var points = [market.position]
        for n in 0..<370 { points.append(n.isMultiple(of: 2) ? neighbor : market.position) }
        points.append(contentsOf: route.points.dropFirst())
        w.minute = Balance.minutesPerDay - 1
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: true)
        w.people[0].journey = .init(purpose: .home, points: points, stepMinutes: Array(repeating: 1, count: points.count - 1), walkingMinutesPerHouseWidth: nil)
        w.people[0].carriedUpgradeWood = 8
        w.marketDay = .init(buildingID: market.id, closeMinute: 1000, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 0, sold: 1, proceeds: 10, price: 10)
        ])
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.departureMinute + 1)
        #expect(e.world.people[0].position == nil)
        #expect(e.world.people[0].journey == nil)
        #expect(e.world.people[0].job?.finished == true)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(!e.world.allMarketOffers.contains { $0.sellerID == w.people[0].id })
    }

    @Test func movingAtMidnightDoesNotMoveTheMarketHouseholdsGoods() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        let home = w.houses[0].position
        let route = try #require(GameEngine(world: w).route(market.position, home))
        var destination = w.houses[0]
        destination.id = w.nextID
        w.nextID += 1
        destination.position = GridPoint(x: 12, y: 12)
        destination.food = 0
        destination.wood = 0
        destination.budget = 0
        w.houses.append(destination)
        w.minute = Balance.minutesPerDay - 1
        w.people[0].wantsOwnHome = true
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: true)
        w.people[0].journey = .init(purpose: .home, points: route.points, walkingMinutesPerHouseWidth: nil) // pre-D-595 journey: minutes per edge as saved
        w.people[0].carriedUpgradeWood = 8
        w.marketDay = .init(buildingID: market.id, closeMinute: 1000, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 0, sold: 1, proceeds: 10, price: 10)
        ])
        let e = GameEngine(world: w)
        e.advance(minutes: 1)
        #expect(e.world.people[0].homeID == destination.id)
        let budget = e.world.houses[0].budget
        let debt = e.world.houses[0].housingTaxDebt ?? 0
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        e.advance(minutes: 120) // D-595: the new route to the new home uses the slower pace
        replay.advance(minutes: 120)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == budget + max(0, 10 - debt))
        #expect(e.world.houses[2].wood == 0)
        #expect(e.world.houses[2].budget == 0)
        #expect(e.world.people[0].journey == nil)
        #expect(e.world.people[0].position == nil)
        #expect(replay.world.houses[0].wood == e.world.houses[0].wood)
        #expect(replay.world.houses[0].budget == e.world.houses[0].budget)
    }

    @Test func closedMarketPropertyKeepsItsHouseholdAfterMoveAndReload() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 599
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.marketDay = .init(buildingID: market.id, closeMinute: 600, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 8, sold: 1, proceeds: 10, price: 10)
        ])
        let engine = GameEngine(world: w)
        engine.advance(minutes: 1)
        #expect(engine.world.people[0].carriedMarketProperty?.houseID == w.houses[0].id)
        engine.world.people[0].homeID = w.houses[1].id
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.advance(minutes: 120)
            #expect(game.world.failure == nil)
            #expect(game.world.houses[0].wood == w.houses[0].wood + 8)
            #expect(game.world.houses[0].budget == w.houses[0].budget + 10)
            #expect(game.world.houses[1].wood == w.houses[1].wood)
            #expect(game.world.people[0].marketPropertyBundles.isEmpty)
        }
    }

    @Test func legacyMarketPropertyRecordsHouseholdOnLoad() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 600
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: true)
        w.people[0].journey = .init(purpose: .home, points: [market.position, w.houses[0].position])
        w.people[0].carriedMarketProperty = .init(
            proceeds: 7, goods: [.init(product: .wood, quantity: 2)])
        let legacy = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(w))
        let engine = GameEngine(world: legacy)
        #expect(engine.world.people[0].carriedMarketProperty?.houseID == w.houses[0].id)
        engine.world.people[0].homeID = w.houses[1].id
        engine.advance(minutes: 120)
        #expect(engine.world.failure == nil)
        #expect(engine.world.houses[0].wood == w.houses[0].wood + 2)
        #expect(engine.world.houses[0].budget == w.houses[0].budget + 7)
        #expect(engine.world.houses[1].wood == w.houses[1].wood)
    }

    @Test func carriedMarketPropertyKeepsDifferentHouseholdOwners() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 599
        w.people[0].homeID = w.houses[1].id
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].carriedMarketProperty = .init(
            proceeds: 7, goods: [.init(product: .wood, quantity: 2)], houseID: w.houses[0].id)
        w.marketDay = .init(buildingID: market.id, closeMinute: 600, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[1].id, resource: .luxury,
                  remaining: 1, proceeds: 10, price: 10, product: .furniture,
                  productSubtype: .bed, craftedInventory: [.init(product: .furniture, quantity: 1, subtype: .bed)])
        ])
        let engine = GameEngine(world: w)
        engine.advance(minutes: 1)
        #expect(engine.world.people[0].marketPropertyBundles.count == 2)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.advance(minutes: 120)
            #expect(game.world.failure == nil)
            #expect(game.world.houses[0].wood == w.houses[0].wood + 2)
            #expect(game.world.houses[0].budget == w.houses[0].budget + 7)
            #expect(game.world.houses[1].budget == w.houses[1].budget + 10)
            #expect(game.world.houses[1].identifiedGoods?.contains {
                $0.product == .furniture && $0.subtype == .bed && $0.quantity == 1
            } == true)
            #expect(game.world.people[0].marketPropertyBundles.isEmpty)
        }
    }

    @Test func marketPropertyOfCollapsedHouseGoesToQueen() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 599
        let originalHouse = w.houses[0].id
        w.people[0].homeID = w.houses[1].id
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: true)
        w.people[0].journey = .init(purpose: .home, points: [market.position, w.houses[1].position])
        w.people[0].carriedMarketProperty = .init(
            proceeds: 7, goods: [.init(product: .furniture, quantity: 1, subtype: .bed)],
            houseID: originalHouse)
        w.houses.removeAll { $0.id == originalHouse }
        w.people[1].homeID = w.houses[0].id
        let engine = GameEngine(world: w)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.advance(minutes: 120)
            #expect(game.world.failure == nil)
            #expect(game.world.queenEarned == w.queenEarned + 7)
            #expect(game.world.queenGoods == w.queenGoods + 1)
            #expect(game.world.queenIdentifiedGoods?.contains {
                $0.product == .furniture && $0.subtype == .bed && $0.quantity == 1
            } == true)
            #expect(game.world.people[0].marketPropertyBundles.isEmpty)
        }
    }

    @Test(arguments: [false, true])
    func collapsingHouseTransfersMarketPropertyImmediately(sellerReturning: Bool) throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.day = 20
        w.minute = 600
        let original = w.houses[0]
        w.houses[0].vacantSince = (w.day - 1) * Balance.minutesPerDay + w.minute - Balance.houseVacancyMinutes
        for i in w.people.indices { w.people[i].homeID = w.houses[1].id }
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: sellerReturning)
        if sellerReturning {
            w.people[0].journey = .init(purpose: .home, points: [market.position, w.houses[1].position])
        }
        w.people[0].carriedUpgradeWood = 8
        w.marketDay = .init(buildingID: market.id, closeMinute: 599, offers: [
            .init(sellerID: w.people[0].id, houseID: original.id, resource: .wood,
                  remaining: sellerReturning ? 0 : 3, sold: 1, proceeds: 10, price: 10)
        ])
        w.people[1].carriedMarketProperty = .init(
            proceeds: 7, goods: [.init(product: .furniture, quantity: 1, subtype: .bed)],
            houseID: original.id)
        let engine = GameEngine(world: w)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            let queenBudget = game.world.queenEarned
            let queenWood = game.world.queenWood
            let queenGoods = game.world.queenGoods
            game.updateVacantHouses()
            #expect(game.world.failure == nil)
            #expect(!game.world.houses.contains { $0.id == original.id })
            #expect(game.world.queenEarned == queenBudget + original.budget + 17)
            #expect(game.world.queenWood == queenWood + original.wood + 8 + (sellerReturning ? 0 : 3))
            #expect(game.world.queenGoods == queenGoods + original.goods + 1)
            #expect(game.world.queenIdentifiedGoods?.contains {
                $0.product == .furniture && $0.subtype == .bed && $0.quantity == 1
            } == true)
            #expect(game.world.people[0].journey?.purpose == .home)
            #expect(game.world.people[0].job?.finished == true)
            #expect(game.world.people[0].marketPropertyBundles.isEmpty)
            #expect(game.world.people[1].marketPropertyBundles.isEmpty)
        }
    }

    @Test func collapsingHouseMarketTransferIsAtomicOnOverflow() {
        var w = fixture()
        w.day = 20
        w.minute = 600
        let original = w.houses[0].id
        w.houses[0].vacantSince = (w.day - 1) * Balance.minutesPerDay + w.minute - Balance.houseVacancyMinutes
        for i in w.people.indices { w.people[i].homeID = w.houses[1].id }
        w.people[0].carriedMarketProperty = .init(
            proceeds: 7, goods: [.init(product: .wood, quantity: 1)], houseID: original)
        let engine = GameEngine(world: w)
        engine.world.queenWood = Int.max
        engine.updateVacantHouses()
        #expect(engine.world.failure != nil)
        #expect(engine.world.houses.contains { $0.id == original })
        #expect(engine.world.queenWood == Int.max)
        #expect(engine.world.queenEarned == w.queenEarned)
        #expect(engine.world.people[0].carriedMarketProperty?.proceeds == 7)
    }

    @Test func deathAfterMovingTransfersMarketGoodsToOriginalHousehold() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        let neighbor = GridPoint(x: market.position.x - 1, y: market.position.y)
        var destination = w.houses[0]
        destination.id = w.nextID
        w.nextID += 1
        destination.position = GridPoint(x: 12, y: 12)
        destination.food = 0
        destination.wood = 0
        destination.budget = 0
        w.houses.append(destination)
        w.minute = Balance.minutesPerDay - 1
        w.people[0].wantsOwnHome = true
        w.people[0].missedMeals = Balance.fatalMissedMeals - 1
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1, finished: true)
        var points = [market.position]
        let edgeMinutes = min(w.edgeMinutes(from: market.position, to: neighbor),
                              w.edgeMinutes(from: neighbor, to: market.position))
        let steps = 2 * Int(ceil(Double(Balance.breakfastMinute + 1) / edgeMinutes))
        for n in 0..<steps { points.append(n.isMultiple(of: 2) ? neighbor : market.position) }
        w.people[0].journey = .init(purpose: .home, points: points)
        w.people[0].carriedUpgradeWood = 8
        w.marketDay = .init(buildingID: market.id, closeMinute: 1000, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 0, sold: 1, proceeds: 10, price: 10)
        ])
        let e = GameEngine(world: w)
        e.advance(minutes: 1)
        #expect(e.world.people[0].homeID == destination.id)
        let budget = e.world.houses[0].budget
        let debt = e.world.houses[0].housingTaxDebt ?? 0
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        e.advance(minutes: Balance.breakfastMinute)
        replay.advance(minutes: Balance.breakfastMinute)
        #expect(e.world.people[0].isDead)
        #expect(e.world.people[0].homeID == destination.id)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == budget + max(0, 10 - debt))
        #expect(e.world.houses[2].wood == 0)
        #expect(e.world.houses[2].budget == 0)
        #expect(replay.world.houses[0].wood == e.world.houses[0].wood)
        #expect(replay.world.houses[0].budget == e.world.houses[0].budget)
    }

    @Test func deathDuringMarketWorkSettlesThroughMealProcessing() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.dinnerMinute - 1
        w.houses[0].food = 0
        w.people[0].missedMeals = Balance.fatalMissedMeals - 1
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute + 1, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 8, sold: 1, proceeds: 10, price: 10, stall: 1)
        ])
        let e = GameEngine(world: w)
        e.advance(minutes: 1)
        #expect(e.world.people[0].isDead)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == w.houses[0].budget + 10)
        #expect(e.world.marketDay?.offers.isEmpty == true)
        #expect(e.world.marketDay?.closeMinute == Balance.dinnerMinute)
        e.advance(minutes: 1)
        #expect(e.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(e.world.houses[0].budget == w.houses[0].budget + 10)
    }

    @Test func interruptedSellerAtHomeReleasesReservationImmediately() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        let engine = GameEngine(world: w)
        engine.prepareMarketDay()
        let offer = try #require(engine.world.marketDay?.offers.first)
        #expect(engine.world.houses[0].food == w.houses[0].food - offer.remaining)
        engine.releaseMarketReservation(for: 0)
        engine.releaseMarketReservation(for: 0)
        #expect(engine.world.houses[0].food == w.houses[0].food)
        #expect(engine.world.marketDay?.offers[0].remaining == 0)
        #expect(engine.world.marketDay?.closeMinute == w.minute)
    }

    @Test func interruptedSellerCarriesUnsoldGoodsAndProceedsUntilHome() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 600
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        w.people[1].divineSleeping = true
        w.people[2].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[2].position = market.position
        w.marketDay = .init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .food,
                  remaining: 7, sold: 1, proceeds: 10, price: 10, stall: 0),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .wood,
                  remaining: 3, price: 10, stall: 1)
        ])
        w.marketDay?.dynamicStalls = true
        let engine = GameEngine(world: w)
        engine.releaseMarketReservation(for: 0)
        engine.releaseMarketReservation(for: 0)
        #expect(engine.world.people[0].carriedResource == .food)
        #expect(engine.world.people[0].carriedAmount == 7)
        #expect(engine.world.marketDay?.offers[0].remaining == 0)
        #expect(engine.world.marketDay?.offers[0].proceeds == 10)
        #expect(engine.world.houses[0].food == w.houses[0].food)
        #expect(engine.world.houses[0].budget == w.houses[0].budget)
        let close = try #require(engine.world.marketDay?.closeMinute)
        let home = w.houses[1].position
        let travel = try #require(engine.residentTravelMinutes(from: market.position, to: home, departingAt: close))
        let laterTravel = try #require(engine.residentTravelMinutes(from: market.position, to: home, departingAt: close + 1))
        #expect(Double(close) + travel <= Double(Balance.dinnerMinute))
        #expect(Double(close + 1) + laterTravel > Double(Balance.dinnerMinute))
        engine.world.people[0].job?.finished = true
        engine.send(0, to: w.houses[0].position, purpose: .home)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: 50)
        replay.advance(minutes: 50)
        #expect(engine.world.houses[0].food == w.houses[0].food + 7)
        #expect(engine.world.houses[0].budget == w.houses[0].budget + 10)
        #expect(replay.world.houses[0].food == engine.world.houses[0].food)
        #expect(replay.world.houses[0].budget == engine.world.houses[0].budget)
    }

    @Test func interruptedSellerDeathTransfersGoodsAndProceedsOnce() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 600
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        w.marketDay = .init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 8, sold: 1, proceeds: 10, price: 10, stall: 1)
        ])
        let engine = GameEngine(world: w)
        engine.releaseMarketReservation(for: 0)
        #expect(engine.world.people[0].carriedUpgradeWood == 8)
        #expect(engine.world.houses[0].wood == w.houses[0].wood)
        engine.handleDeathInventory(0)
        engine.world.people[0].isDead = true
        engine.settleMarketReservationOnDeath(for: w.people[0].id)
        engine.settleMarketReservationOnDeath(for: w.people[0].id)
        #expect(engine.world.houses[0].wood == w.houses[0].wood + 8)
        #expect(engine.world.houses[0].budget == w.houses[0].budget + 10)
        #expect(engine.world.people[0].carriedUpgradeWood == nil)
    }

    @Test func interruptedTravellingSellerKeepsEachKindOfUnsoldStock() throws {
        for resource in [ResourceKind.food, .wood, .iron, .stone, .luxury] {
            for kind in (resource == .luxury ? 0...2 : 0...0) {
                var w = fixture()
                let market = try #require(w.buildings.first { $0.type == .market })
                w.minute = 600
                w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
                w.people[0].position = w.houses[0].position
                w.people[0].journey = .init(purpose: .workplace,
                                           points: [w.houses[0].position, market.position], remainingOnEdge: 0.5)
                let offer = World.MarketOffer(sellerID: w.people[0].id, houseID: w.houses[0].id,
                                              resource: resource, remaining: 3, price: 10,
                                              tool: kind == 1 ? .pickaxe : nil,
                                              farmItem: kind == 2 ? .fence : nil)
                w.marketDay = .init(buildingID: market.id, closeMinute: 900, offers: [offer])
                let engine = GameEngine(world: w)
                engine.releaseMarketReservation(for: 0)
                let p = engine.world.people[0]
                switch resource {
                case .food: #expect(p.carriedResource == .food && p.carriedAmount == 3)
                case .wood: #expect(p.carriedUpgradeWood == 3)
                case .iron: #expect(p.carriedUpgradeIron == 3)
                case .stone: #expect(p.carriedCraftStone == 3)
                case .luxury:
                    if kind == 1 { #expect(p.carriedTools == [.pickaxe, .pickaxe, .pickaxe]) }
                    else if kind == 2 { #expect(p.carriedFarmItems == [.fence, .fence, .fence]) }
                    else { #expect(p.carriedBricks == 3) }
                }
                #expect(engine.world.marketDay?.offers[0].remaining == 0)
                #expect(engine.world.marketDay?.closeMinute == 600)
            }
        }
    }

    @Test func soldOutSellerDepartsAndRecalculatesMarketClosing() throws {
        var w = fixture()
        w.coops = []
        w.people[1].divineSleeping = true
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[0].position = GridPoint(x: 15, y: 15)
        // D-595: far enough that the recalculated close still lets the queen
        // shop and return before dinner at the slower pace.
        w.houses[1].position = GridPoint(x: 4, y: 8)
        for i in [0, 2] {
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 1)
            w.people[i].position = market.position
        }
        w.minute = 900
        w.marketDay = .init(buildingID: market.id, closeMinute: 920, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .food,
                  remaining: 0, sold: 1, proceeds: 10, price: 10, stall: 0),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .wood,
                  remaining: 5, price: 10, stall: 1)
        ], queenArrival: 890, queenReturn: 950)
        let e = GameEngine(world: w)
        e.departSoldOutSellers()
        let close = Balance.dinnerMinute - Int(ceil(try #require(e.route(market.position, w.houses[1].position)).minutes))
        #expect(e.world.marketDay?.closeMinute == close)
        #expect(e.world.marketDay?.queenArrival == 890)
        #expect(e.world.marketDay?.queenReturn == close - Balance.queenShoppingBeforeClose +
                Int(ceil(try #require(e.route(market.position, w.main.position)).minutes)) + Balance.bridgeTransitionMinutes)
        #expect(e.world.people[0].journey?.purpose == .home)
        #expect(e.world.people[0].job?.finished == true)
        #expect(e.world.people[0].workedToday)
        #expect(e.world.marketDay?.offers.first { $0.sellerID == w.people[0].id }?.stall == nil)
        #expect(e.world.people[2].job?.returnMinute == close)
        #expect(e.snapshot.market?.stalls[0].sellerID == nil)
        #expect(e.world.houses[0].budget == w.houses[0].budget)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        e.advance(minutes: 150) // D-595: the seller walks home from (15,15) five times slower
        restored.advance(minutes: 150)
        #expect(e.world.marketDay?.queenShoppingDone == false)
        #expect(e.world.houses[0].budget == w.houses[0].budget + 10)
        #expect(restored.world.houses[0].budget == e.world.houses[0].budget)
    }

    @Test func lastSoldOutSellerClosesMarketImmediately() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 900
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        w.marketDay = .init(buildingID: market.id, closeMinute: 1000, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .food,
                  remaining: 0, sold: 1, proceeds: 10, price: 10, stall: 0)
        ], queenArrival: 890, queenReturn: 995)
        let e = GameEngine(world: w)
        e.departSoldOutSellers()
        #expect(e.world.marketDay?.closeMinute == 900)
        #expect(e.world.marketDay?.queenArrival == nil)
        #expect(e.world.marketDay?.queenReturn == nil)
        #expect(e.snapshot.market?.isOpen == false)
    }

    @Test func queenVisitsMarketsSequentiallyAndDeliversAfterReturn() throws {
        var w = fixture()
        let first = try #require(w.buildings.first { $0.type == .market })
        let second = World.Building(id: w.nextID, name: "Second", type: .market,
                                    position: GridPoint(x: 5, y: 4))
        w.nextID += 1
        w.buildings.append(second)
        w.minute = 909
        for (index, market) in [(0, first), (2, second)] {
            w.people[index].job = .init(kind: .market, buildingID: market.id, skill: 1)
            w.people[index].job?.returnMinute = 930
            w.people[index].position = market.position
            w.houses[index / 2].food = 100
        }
        w.marketDays = [
            .init(buildingID: first.id, closeMinute: 920, offers: [
                .init(sellerID: w.people[0].id, houseID: w.houses[0].id,
                      resource: .wood, remaining: 100, price: 10, stall: 1)
            ], queenArrival: 860, queenReturn: 930),
            .init(buildingID: second.id, closeMinute: 930, offers: [
                .init(sellerID: w.people[2].id, houseID: w.houses[1].id,
                      resource: .iron, remaining: 100, price: 10, stall: 2)
            ], queenArrival: 870, queenReturn: 940)
        ]
        w.queenMarketTrip = .init(day: w.day, phase: .waiting, marketID: first.id,
                                  position: first.position, visited: [first.id])
        let engine = GameEngine(world: w)
        engine.advance(minutes: 1)
        #expect(engine.world.marketDays?[0].queenShoppingDone == true)
        #expect(engine.world.marketDays?[1].queenShoppingDone == false)
        #expect(engine.world.queenMarketTrip?.phase == .outbound)
        #expect(engine.world.queenWood == 0)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: 50)
        restored.advance(minutes: 50)
        #expect(engine.world.marketDays?[1].queenShoppingDone == true)
        #expect(engine.world.queenMarketTrip?.visited == [first.id, second.id])
        #expect(engine.world.queenMarketTrip?.phase == .done)
        #expect(engine.world.queenWood > 0 && engine.world.queenIron > 0)
        #expect(engine.world.queenWood == restored.world.queenWood)
        #expect(engine.world.queenIron == restored.world.queenIron)
        #expect(engine.world.rng == restored.world.rng)
    }

    @Test func firstQueenMarketIsSeededAndChosenOnlyOnce() throws {
        var choices = Set<ID>()
        for seed in UInt64(1)...20 {
            var w = fixture()
            let first = try #require(w.buildings.first { $0.type == .market })
            let second = World.Building(id: w.nextID, name: "Second", type: .market,
                                        position: GridPoint(x: 5, y: 4))
            w.nextID += 1
            w.buildings.append(second)
            w.rng = SplitMix64(seed: seed)
            w.houses[1].food = 100
            w.people[0].job = .init(kind: .market, buildingID: first.id, skill: 1)
            w.people[2].job = .init(kind: .market, buildingID: second.id, skill: 1)
            let engine = GameEngine(world: w)
            engine.prepareMarketDay()
            engine.planQueenMarketDay()
            let selected = try #require(engine.world.queenMarketTrip?.marketID)
            choices.insert(selected)
            let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
            #expect(restored.queenMarketTrip?.marketID == selected)
        }
        #expect(choices.count == 2)
    }

    @Test func legacyQueenPurchasesAreDeliveredOnce() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 899
        w.marketDay = .init(buildingID: market.id, closeMinute: 890, offers: [],
                            queenArrival: 830, queenReturn: 900, queenShoppingDone: true,
                            queenFood: 7, queenWood: 2)
        let engine = GameEngine(world: w)
        engine.advance(minutes: 1)
        #expect(engine.world.queenFood == w.queenFood + 7)
        #expect(engine.world.queenWood == 2)
        engine.advance(minutes: 1)
        #expect(engine.world.queenFood == w.queenFood + 7)
        #expect(engine.world.queenWood == 2)
    }

    @Test func queenWaitsForRevisedClosingAfterSellerSellsOut() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[0].position = GridPoint(x: 12, y: 12)
        w.houses[1].position = w.main.position
        w.minute = 900
        for i in [0, 2] {
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 1)
            w.people[i].position = market.position
            w.houses[i / 2].food = 100
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: 920, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood,
                  remaining: 0, sold: 1, proceeds: 10, price: 10, stall: 1),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .iron,
                  remaining: 100, price: 10, stall: 2)
        ], queenArrival: 860, queenReturn: 930)
        w.queenMarketTrip = .init(day: w.day, phase: .waiting, marketID: market.id,
                                  position: market.position, visited: [market.id])
        let engine = GameEngine(world: w)
        engine.departSoldOutSellers()
        let newClose = try #require(engine.world.marketDay?.closeMinute)
        #expect(newClose > 920)
        engine.advance(minutes: 10)
        #expect(engine.world.marketDay?.queenShoppingDone == false)
        #expect(engine.world.queenMarketTrip?.phase == .waiting)
        engine.advance(minutes: newClose - Balance.queenShoppingBeforeClose - engine.world.minute)
        #expect(engine.world.marketDay?.queenShoppingDone == true)
        #expect(engine.world.queenSpent > 0)
    }

    @Test func queenShopsImmediatelyWhenNextMarketIsInFinalTenMinutes() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = 915
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        w.marketDay = .init(buildingID: market.id, closeMinute: 920, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id,
                  resource: .wood, remaining: 100, price: 10, stall: 1)
        ], queenArrival: nil, queenReturn: nil)
        w.queenMarketTrip = .init(day: w.day, phase: .outbound, marketID: market.id,
                                  position: market.position,
                                  journey: .init(purpose: .shopping, points: [market.position]))
        let engine = GameEngine(world: w)
        engine.advance(minutes: 1)
        #expect(engine.world.marketDay?.queenShoppingDone == true)
        #expect(engine.world.queenSpent > 0)
        #expect(engine.world.queenMarketTrip?.visited == [market.id])
    }

    @Test func unclaimedPriorityPlacesGoToWaitingSellers() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market }
        )
        let personTemplate = w.people[0], houseTemplate = w.houses[0]
        w.people = []; w.houses = []
        for _ in 0..<12 {
            var h = houseTemplate
            h.id = w.nextID; w.nextID += 1
            h.food = 10_000
            w.houses.append(h)
            var p = personTemplate
            p.id = w.nextID; w.nextID += 1
            p.homeID = h.id
            p.job = .init(kind: .market, buildingID: market.id, skill: 1)
            w.people.append(p)
        }
        let e = GameEngine(world: w)
        e.prepareMarketDay()
        var offers = try #require(e.world.marketDay?.offers)
        #expect(offers.count == 12)
        #expect(Set(offers.map(\.sellerID)).count == offers.count)
        #expect(offers.allSatisfy { $0.stall == nil })
        for i in e.world.people.indices { e.world.people[i].position = market.position }
        e.refreshMarketStalls()
        offers = try #require(e.world.marketDay?.offers)
        // 12 food sellers: 1 food priority + 6 free + the 3 unclaimed priority places.
        #expect(Set(offers.compactMap(\.stall)) == Set(0..<Balance.marketOfferSlots))
        let stalls = e.snapshot.market?.stalls ?? []
        #expect(stalls.count == 10)
        #expect(stalls.allSatisfy { $0.sellerID != nil && $0.item == "food" })
        #expect(stalls[0].priorityKind == .food && stalls[4].priorityKind == nil)

        let woodSlot = try #require(offers.firstIndex { $0.stall == 1 })
        let displaced = offers[woodSlot].sellerID
        let waiting = try #require(offers.firstIndex { $0.stall == nil })
        e.world.marketDay?.offers[waiting].resource = .wood
        e.refreshMarketStalls()
        offers = try #require(e.world.marketDay?.offers)
        #expect(offers[waiting].stall == 1)
        #expect(offers.first { $0.sellerID == displaced }?.stall == nil)
        #expect(Set(offers.compactMap(\.stall)).count == Balance.marketOfferSlots)

        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world))
        let replay = GameEngine(world: restored)
        let leavingID = try #require(offers.first { $0.stall == 4 }?.sellerID)
        let leaving = try #require(e.world.people.firstIndex { $0.id == leavingID })
        e.world.people[leaving].job?.finished = true
        replay.world.people[leaving].job?.finished = true
        e.refreshMarketStalls()
        replay.refreshMarketStalls()
        #expect(e.world.marketDay?.offers.map(\.stall) == replay.world.marketDay?.offers.map(\.stall))
        #expect(e.world.marketDay?.offers.first { $0.sellerID == displaced }?.stall != nil)
        #expect(e.world.marketDay?.offers.reduce(0) { $0 + $1.remaining } ==
                offers.reduce(0) { $0 + $1.remaining })
    }

    @Test func everyMarketTradesAndSellersUseTheClosestOne() throws {
        var w = fixture()
        let first = try #require(w.buildings.first { $0.type == .market })
        let a = w.houses[0], b = w.houses[1]
        w.buildings.append(.init(id: w.nextID, name: "Second Market", type: .market,
                                 position: GridPoint(x: b.position.x, y: b.position.y + 1)))
        let secondID = w.nextID; w.nextID += 1
        w.buildings[w.buildings.firstIndex { $0.id == first.id }!].position =
            GridPoint(x: a.position.x, y: a.position.y + 1)
        w.houses[0].food = 10_000; w.houses[1].food = 10_000
        let ownerA = w.people.firstIndex { $0.homeID == a.id }!
        let ownerB = w.people.firstIndex { $0.homeID == b.id }!
        w.people[ownerA].job = .init(kind: .market, buildingID: first.id, skill: 1)
        w.people[ownerB].job = .init(kind: .market, buildingID: secondID, skill: 1)
        let e = GameEngine(world: w)
        e.prepareMarketDay()
        let days = try #require(e.world.marketDays)
        #expect(days.count == 2)
        #expect(days.first { $0.buildingID == first.id }?.offers.map(\.sellerID) == [w.people[ownerA].id])
        #expect(days.first { $0.buildingID == secondID }?.offers.map(\.sellerID) == [w.people[ownerB].id])
        let views = e.snapshot.markets
        #expect(views.count == 2 && views.allSatisfy { $0.stalls.count == Balance.marketOfferSlots })
    }

    @Test func collapsedMarketCanBeRebuiltWithStandardCosts() throws {
        var w = World(seed: 9)
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = true
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        let e = GameEngine(world: w)
        let p = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(p.building.type == .market && p.isNew)
        #expect(e.world.queenSpent == Balance.constructionCoinsPerLevel)
        #expect(e.world.queenWood == 0 && e.world.queenIron == 0 && e.world.queenStone == 0)
        e.world.people[0].job = .init(kind: .builder, buildingID: p.building.id, skill: 5)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.buildings.contains { $0.type == .market })
    }

    @Test func firstMarketStartsNextDayAndOpensFollowingDay() throws {
        var world = World(seed: 781)
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
        world.gatherables = []
        for i in world.people.indices { world.people[i].skills = [SkillLevel(skill: .buildingEfficiency, level: 5), SkillLevel(skill: .farming, level: 1)] }
        world.houses[0].food = 100
        world.houses[1].food = 100
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.minutesPerDay + Balance.breakfastMinute - 1)
        #expect(engine.world.firstMarketProject == nil)
        #expect(engine.world.queenSpent == 0)
        engine.advance(minutes: 1)
        #expect(engine.world.firstMarketProject != nil)
        let site = try #require(engine.world.firstMarketProject?.building.position)
        #expect(engine.world.people.contains {
            $0.job?.kind == .builder && $0.job?.buildingID == engine.world.firstMarketProject?.building.id
        })
        #expect(engine.world.roads.contains { abs($0.x - site.x) + abs($0.y - site.y) == 1 })
        #expect(!engine.world.roads.contains(site))
        #expect(engine.world.queenSpent == Balance.firstMarketCost)
        #expect(engine.world.queenWood == 0 && engine.world.queenIron == 0 && engine.world.queenStone == 0)
        #expect(engine.snapshot.market == nil)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: Balance.minutesPerDay - engine.world.minute)
        restored.advance(minutes: Balance.minutesPerDay - restored.world.minute)
        #expect(engine.world.firstMarketBuilt)
        #expect(engine.snapshot.market != nil)
        #expect(engine.world.queenSpent == restored.world.queenSpent)
        #expect(engine.world.rng == restored.world.rng)
    }

    @Test func untrainedSellerOffersOnlySurplusAndMarketClosesForReturn() throws {
        var w = fixture()
        w.people[0].skills = []
        w.people[1].skills = [SkillLevel(skill: .hunting, level: 10)]
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.departureMinute)
        let day = try #require(engine.world.marketDay)
        let offer = try #require(day.offers.first)
        #expect(offer.sellerID == w.people[0].id)
        #expect(offer.price == Balance.basicMarketPrice)
        #expect(engine.world.houses[0].food == 40)
        #expect(engine.snapshot.market?.isOpen == false)
        engine.advance(minutes: Balance.workStartMinute - engine.world.minute)
        #expect(engine.snapshot.market?.isOpen == true)
        engine.advance(minutes: day.closeMinute - engine.world.minute)
        #expect(engine.snapshot.market?.isOpen == false)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.world.people[0].position == nil)
    }

    @Test func noMarketNoTrade() {
        var world = World(seed: 42)
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketEligibleDay = nil
        world.houses = []
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.minutesPerDay)
        #expect(engine.world.queenSpent == 0)
        #expect(engine.world.queenFood == 80)
        #expect(engine.snapshot.market == nil)
    }
    @Test func fullHouseBuysRawMaterialsAndBricksAndDeliversAfterSave() throws {
        var w = fixture()
        w.houses[0].level = 3; w.houses[0].riskLevel = 6; w.generalRiskLevel = 6
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.workStartMinute
        w.coopScheduledDay = w.day
        w.houses[0].food = 30; w.houses[0].budget = 8000
        w.houses[1].food = 30; w.houses[1].wood = 0; w.houses[1].iron = 0; w.houses[1].bricks = 0
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .errand, buildingID: nil, skill: 0)
        w.people[0].job?.finished = true
        for i in [2, 3] {
            w.people[i].position = market.position
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 1)
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: [
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .wood, remaining: 41, price: 10),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .iron, remaining: 20, price: 10),
            .init(sellerID: w.people[3].id, houseID: w.houses[1].id, resource: .luxury, remaining: 20, price: 300)
        ], queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        let need = try #require(e.upgradeShortfall(e.world.houses[0]))
        e.buyFood(0)
        #expect(e.world.people[0].carriedUpgradeWood == need.wood)
        #expect(e.world.people[0].carriedUpgradeIron == need.iron)
        #expect(e.world.people[0].carriedBricks == need.bricks)
        #expect(e.world.houses[0].wood == 0 && e.world.houses[0].iron == 0 && e.world.houses[0].bricks == 0)
        #expect(e.world.houses[0].budget == 8000 - need.wood * 10 - need.iron * 10 - need.bricks * 300)
        #expect(e.world.marketDay?.offers.map(\.sold) == [need.wood, need.iron, need.bricks])
        #expect(e.snapshot.resourceTotals.first { $0.resource == .wood }?.amount == 41)
        #expect(e.snapshot.resourceTotals.first { $0.resource == .iron }?.amount == 20)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        e.advance(minutes: 60); restored.advance(minutes: 60)
        #expect(e.world.houses[0].wood == need.wood && e.world.houses[0].iron == need.iron && e.world.houses[0].bricks == need.bricks)
        #expect(restored.world.houses[0].wood == need.wood && restored.world.houses[0].iron == need.iron && restored.world.houses[0].bricks == need.bricks)
    }

    @Test func upgradeStockIsReservedAndIncomingPurchasesPreventDuplicates() throws {
        var w = fixture()
        w.houses[0].food = 30; w.houses[0].wood = 20; w.houses[0].iron = 20; w.houses[0].bricks = 15
        let e = GameEngine(world: w)
        let requirements = try #require(e.upgradeRequirements(e.world.houses[0]))
        let offer = try #require(e.marketOfferResource(0))
        #expect(offer.0 == .luxury && offer.1 == 15 - requirements.bricks)
        e.world.houses[0].wood = 0; e.world.houses[0].iron = 0; e.world.houses[0].bricks = 0
        e.world.people[1].carriedUpgradeWood = requirements.wood
        e.world.people[1].carriedUpgradeIron = requirements.iron
        e.world.people[1].carriedBricks = requirements.bricks
        let shortfall = try #require(e.upgradeShortfall(e.world.houses[0]))
        #expect(shortfall.wood == 0 && shortfall.iron == 0 && shortfall.bricks == 0)
    }
    @Test func sellerBuysPartialUpgradeStockWithProceedsButNotFromOwnHouse() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[0].food = 100; w.houses[0].budget = 0
        for i in [0, 2] {
            w.people[i].position = market.position
            w.people[i].job = .init(kind: .market, buildingID: market.id, skill: 1)
        }
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: [
            .init(sellerID: w.people[0].id, houseID: w.houses[0].id, resource: .wood, remaining: 2, proceeds: 25, price: 1),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .wood, remaining: 10, price: 10),
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .iron, remaining: 10, price: 100)
        ], queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        let need = try #require(e.upgradeShortfall(e.world.houses[0]))
        #expect(need.wood == 18)
        e.buyFood(0, returnHome: false)
        #expect(e.world.people[0].carriedUpgradeWood == 2)
        #expect(e.world.people[0].carriedUpgradeIron == nil)
        #expect(e.world.marketDay?.offers[0].remaining == 2)
        #expect(e.world.marketDay?.offers[0].proceeds == 5)
        #expect(e.world.marketDay?.offers[1].proceeds == 20)
        #expect(e.world.houses[0].budget == 0)
        #expect(e.upgradeShortfall(e.world.houses[0])?.wood == 16)
        e.buyFood(0, returnHome: false)
        #expect(e.world.people[0].carriedUpgradeWood == 2)
    }

    @Test func fullHouseStartsMarketErrandForAvailableUpgradeMaterials() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.workStartMinute
        w.coopScheduledDay = w.day
        w.houses[0].food = 30; w.houses[0].budget = 200
        w.people[2].position = market.position
        w.people[2].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[2].job?.returnMinute = Balance.dinnerMinute
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: [
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .wood, remaining: 10, price: 10)
        ], queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        e.beginFoodErrand(0)
        #expect(e.world.people[0].shoppedToday)
        #expect(e.world.people[0].journey != nil)
        e.advance(minutes: 120)
        #expect(e.world.houses[0].wood == 10)
        #expect(e.world.houses[0].budget == 100)
        #expect(e.world.marketDay?.offers[0].sold == 10)
    }
    @Test func stalledHouseProjectUsesItsFixedRestartCosts() throws {
        var w = fixture()
        let house = w.houses[0]
        let building = World.Building(id: house.id, name: house.name, type: .house, position: house.position, level: house.level)
        w.constructionProject = .init(building: building, isNew: false, targetLevel: 2, payerHouseID: house.id, wood: 13, iron: 7, masonry: 7, needsRestartPayment: true)
        let e = GameEngine(world: w)
        let required = try #require(e.upgradeRequirements(house))
        #expect(required.wood == 13 && required.iron == 7 && required.bricks == 7)
        e.world.constructionProject?.needsRestartPayment = false
        #expect(e.upgradeRequirements(house) == nil)
    }
    @Test func hungryFarmerPrioritizesFoodWhenNoHouseOffersFood() {
        var w = fixture()
        w.houses[0].food = 0; w.houses[0].wood = 20; w.houses[0].budget = 1000
        w.houses[1].food = 20
        w.people[0].skills = [SkillLevel(skill: .farming, level: 1)]
        w.people[1].skills = [SkillLevel(skill: .hunting, level: 10)]
        w.gatherables.removeAll { $0.kind == .wildAnimal }
        let e = GameEngine(world: w)
        e.assignJobs()
        #expect(e.world.people[0].job?.kind == .plant)
    }
    @Test func brickmakerBuysAndCarriesStoneUntilHome() throws {
        var w = fixture()
        w.houses[0].level = 3; w.houses[0].riskLevel = 6; w.generalRiskLevel = 6
        let market = try #require(w.buildings.first { $0.type == .market })
        w.minute = Balance.workStartMinute
        w.coopScheduledDay = w.day
        w.houses[0].food = 30; w.houses[0].stone = 0; w.houses[0].budget = 1000
        w.people[0].skills = [.init(skill: .stoneWorking, level: Balance.brickCraftMinimumSkill)]
        w.people[0].position = market.position
        w.people[0].job = .init(kind: .errand, buildingID: nil, skill: 0)
        w.people[0].job?.finished = true
        w.people[2].position = market.position
        w.people[2].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: [
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .stone, remaining: 20, price: 10)
        ], queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        e.buyFood(0)
        #expect(e.world.houses[0].stone == 0)
        #expect(e.world.people[0].carriedCraftStone == Balance.craftingInputPerWorker)
        #expect(e.craftStoneShortfall(e.world.houses[0]) == 0)
        #expect(e.snapshot.resourceTotals.first { $0.resource == .stone }?.amount == 20)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        e.advance(minutes: 60); restored.advance(minutes: 60)
        #expect(e.world.houses[0].stone == Balance.craftingInputPerWorker)
        #expect(restored.world.houses[0].stone == Balance.craftingInputPerWorker)
        #expect(e.marketOfferResource(0)?.0 != .stone)
    }
    @Test func hungryHouseholdKeepsCashForFoodBeforeUpgradeMaterials() throws {
        var w = fixture()
        let market = try #require(w.buildings.first { $0.type == .market })
        w.houses[0].food = 0; w.houses[0].budget = 100
        for i in [0, 2] { w.people[i].position = market.position }
        w.people[2].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.marketDay = .init(buildingID: market.id, closeMinute: Balance.dinnerMinute, offers: [
            .init(sellerID: w.people[2].id, houseID: w.houses[1].id, resource: .wood, remaining: 10, price: 10)
        ], queenArrival: nil, queenReturn: nil)
        let e = GameEngine(world: w)
        e.buyFood(0)
        #expect(e.world.houses[0].budget == 98)
        #expect(e.world.people[0].carriedUpgradeWood == nil)
    }
}

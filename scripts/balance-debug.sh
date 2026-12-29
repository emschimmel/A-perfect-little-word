#!/bin/bash
set -eu

# === Instelbare variabelen ===
# Optioneel: lees standaardwaarden uit een md-tabel (zie start-values.md).
# Voorbeeld: CONFIG_MD=start-values.md CONFIG_COLUMN="Laagste moeilijkheid" SEEDS_LIMIT=1 ./scripts/balance-debug.sh
CONFIG_MD="${CONFIG_MD:-}"
CONFIG_COLUMN="${CONFIG_COLUMN:-Laagste moeilijkheid}"
SEEDS_LIMIT="${SEEDS_LIMIT:-}"           # leeg = alle seeds; bv. 1 = één seed per risiconiveau

_md_cfg() {
  local var="$1" fallback="$2"
  local val="$fallback"
  if [ -n "$CONFIG_MD" ]; then
    val="$(python3 - "$CONFIG_MD" "$CONFIG_COLUMN" "$var" "$fallback" <<'PY'
import sys
path, col, var, fallback = sys.argv[1:5]
try:
    lines = open(path, encoding='utf-8').read().splitlines()
except Exception:
    print(fallback); sys.exit(0)
rows = []
for line in lines:
    if line.startswith('|') and '---' not in line:
        rows.append([c.strip() for c in line.strip().strip('|').split('|')])
if not rows:
    print(fallback); sys.exit(0)
header = rows[0]
if col not in header or 'Variabele' not in header:
    print(fallback); sys.exit(0)
col_i = header.index(col)
var_i = header.index('Variabele')
for cells in rows[1:]:
    if len(cells) <= max(col_i, var_i):
        continue
    name = cells[var_i].strip().strip('`').strip()
    if name != var:
        continue
    v = cells[col_i].strip()
    if v.startswith('`') and v.endswith('`'):
        v = v[1:-1]
    if v.lower().startswith('leeg'):
        v = ''
    print(v)
    sys.exit(0)
print(fallback)
PY
)"
  fi
  printf '%s' "$val"
}

SEEDS="${SEEDS:-$(_md_cfg SEEDS "101 102 103 104 105")}"   # 5 seeds per risiconiveau
RISKS="${RISKS:-$(_md_cfg RISKS "0 3 6")}"                 # laag medium hoog (0-6)
DAYS="${DAYS:-$(_md_cfg DAYS "80")}"                        # aantal gesimuleerde dagen
START_FOOD_PER_HOUSE="${START_FOOD_PER_HOUSE-$(_md_cfg START_FOOD_PER_HOUSE "")}"        # leeg = standaard (D-429: bewoners * voedselbehoefte * 4 dagen)
START_WOOD_PER_HOUSE="${START_WOOD_PER_HOUSE:-$(_md_cfg START_WOOD_PER_HOUSE "0")}"         # extra starthout per huishouden
START_STONE_PER_HOUSE="${START_STONE_PER_HOUSE:-$(_md_cfg START_STONE_PER_HOUSE "0")}"        # extra startsteen per huishouden
START_IRON_PER_HOUSE="${START_IRON_PER_HOUSE:-$(_md_cfg START_IRON_PER_HOUSE "0")}"         # extra startijzer per huishouden
START_GOODS_PER_HOUSE="${START_GOODS_PER_HOUSE:-$(_md_cfg START_GOODS_PER_HOUSE "0")}"       # startgoederen per huishouden
START_NAILS_PER_HOUSE="${START_NAILS_PER_HOUSE:-$(_md_cfg START_NAILS_PER_HOUSE "0")}"       # startspijkers per huishouden
START_BRICKS_PER_HOUSE="${START_BRICKS_PER_HOUSE:-$(_md_cfg START_BRICKS_PER_HOUSE "0")}"     # startbakstenen per huishouden
START_WOOL_PER_HOUSE="${START_WOOL_PER_HOUSE:-$(_md_cfg START_WOOL_PER_HOUSE "0")}"         # startwol per huishouden
START_HOUSES="${START_HOUSES:-$(_md_cfg START_HOUSES "2")}"                 # totaal aantal starthaushoudens (min 2)
START_ADULTS_PER_HOUSE="${START_ADULTS_PER_HOUSE:-$(_md_cfg START_ADULTS_PER_HOUSE "2")}"       # volwassenen per huishouden (1 of 2)
EXTRA_HOUSE_RANDOM_OCCUPATIONS="${EXTRA_HOUSE_RANDOM_OCCUPATIONS:-$(_md_cfg EXTRA_HOUSE_RANDOM_OCCUPATIONS "buildingEfficiency farming woodGathering ironGathering stoneGathering hunting")}" # random beroepen voor extra huishoudens
START_HOUSE_LEVEL="${START_HOUSE_LEVEL:-$(_md_cfg START_HOUSE_LEVEL "1")}"               # startniveau van huizen
START_BUILDING_LEVEL="${START_BUILDING_LEVEL:-$(_md_cfg START_BUILDING_LEVEL "1")}"         # startniveau van werkplekken/school/markt (niet hoofdkasteel)
START_MAIN_LEVEL="${START_MAIN_LEVEL:-$(_md_cfg START_MAIN_LEVEL "1")}"                 # startniveau van hoofdkasteel
START_TRADE_SKILL="${START_TRADE_SKILL:-$(_md_cfg START_TRADE_SKILL "10")}"              # startniveau van het beroepsvak
START_BUILDING_SKILL="${START_BUILDING_SKILL:-$(_md_cfg START_BUILDING_SKILL "5")}"         # startniveau bouwvaardigheid
START_MAIN_FOOD="${START_MAIN_FOOD:-$(_md_cfg START_MAIN_FOOD "100")}"                 # startvoedsel in hoofdkasteel/koningin
START_HOUSE_BUDGET="${START_HOUSE_BUDGET-$(_md_cfg START_HOUSE_BUDGET "")}"              # leeg = standaard (starterCoinsPerAdult * starterHouseCapacity)
START_FARMS="${START_FARMS:-$(_md_cfg START_FARMS "0")}"                 # aantal startboerderijen
START_FARM_TYPE="${START_FARM_TYPE:-$(_md_cfg START_FARM_TYPE "grain")}" # type startboerderij: cows,chickens,pigs,goats,sheep,grain,potatoes,corn
START_MARKETS="${START_MARKETS:-$(_md_cfg START_MARKETS "1")}"           # aantal startmarkten
START_OBJECTS_PER_KIND="${START_OBJECTS_PER_KIND:-$(_md_cfg START_OBJECTS_PER_KIND "4")}" # aantal startgrondstofobjecten per soort
START_COOP_HENS="${START_COOP_HENS:-$(_md_cfg START_COOP_HENS "4")}"     # aantal starterhennen (naast 1 haan)
START_COLLAPSE_AFTER_DAYS="${START_COLLAPSE_AFTER_DAYS:-$(_md_cfg START_COLLAPSE_AFTER_DAYS "10")}" # dagen tot instorting bij ongebruik/leegstand
LANGUAGE="${LANGUAGE:-$(_md_cfg LANGUAGE "dutch")}"               # dutch of english

if [ -n "$SEEDS_LIMIT" ]; then
  SEEDS="$(echo "$SEEDS" | awk -v n="$SEEDS_LIMIT" '{for(i=1;i<=NF && i<=n;i++) printf "%s%s",$i,(i<n&&i<NF?" ":""); print ""}')"
fi
# Snelheid is altijd x60 (niet aanpasbaar).

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
TEST_FILE="$ROOT_DIR/GameCore/Tests/GameCoreTests/BalanceDebugRunnerTemp.swift"
DIFFICULTY_LABEL="${DIFFICULTY_LABEL:-${CONFIG_COLUMN:-custom}}"
DIFFICULTY_LABEL_SAFE="$(printf '%s' "$DIFFICULTY_LABEL" | tr ' /' '__' | tr -cd '[:alnum:]_-.')"
DATE_STAMP="$(date +%Y%m%d)"
TIME_STAMP="$(date +%H%M%S)"
RESULT_DIR="${RESULT_DIR:-$ROOT_DIR/scripts/resultaat_${DATE_STAMP}}"
RESULT_FILE="$RESULT_DIR/balance-debug_${TIME_STAMP}_${DIFFICULTY_LABEL_SAFE}.txt"

cleanup() { rm -f "$TEST_FILE"; }
trap cleanup EXIT INT TERM

# --- genereer tijdelijke Swift-test (met @testable GameCore) ---
cat > "$TEST_FILE" <<'SWIFT'
import Testing
@testable import GameCore
import Foundation
import Dispatch
SWIFT

cat >> "$TEST_FILE" <<SWIFT
let CFG_SEEDS: [UInt64] = [$(echo "$SEEDS" | sed 's/ /, /g')]
let CFG_RISKS: [Int] = [$(echo "$RISKS" | sed 's/ /, /g')]
let CFG_DAYS: Int = $DAYS
let CFG_START_FOOD_PER_HOUSE: Int? = $( [ -z "$START_FOOD_PER_HOUSE" ] && echo "nil" || echo "$START_FOOD_PER_HOUSE" )
let CFG_START_WOOD_PER_HOUSE: Int = $START_WOOD_PER_HOUSE
let CFG_START_STONE_PER_HOUSE: Int = $START_STONE_PER_HOUSE
let CFG_START_IRON_PER_HOUSE: Int = $START_IRON_PER_HOUSE
let CFG_START_GOODS_PER_HOUSE: Int = $START_GOODS_PER_HOUSE
let CFG_START_NAILS_PER_HOUSE: Int = $START_NAILS_PER_HOUSE
let CFG_START_BRICKS_PER_HOUSE: Int = $START_BRICKS_PER_HOUSE
let CFG_START_WOOL_PER_HOUSE: Int = $START_WOOL_PER_HOUSE
let CFG_START_HOUSES: Int = max(2, $START_HOUSES)
let CFG_START_ADULTS_PER_HOUSE: Int = min(2, max(1, $START_ADULTS_PER_HOUSE))
let CFG_EXTRA_OCCUPATIONS: [Skill] = [$(echo "$EXTRA_HOUSE_RANDOM_OCCUPATIONS" | awk '{for(i=1;i<=NF;i++){printf ".%s%s", $i, (i<NF?", ":"")} }')]
let CFG_START_HOUSE_LEVEL: Int = max(1, $START_HOUSE_LEVEL)
let CFG_START_BUILDING_LEVEL: Int = max(1, $START_BUILDING_LEVEL)
let CFG_START_MAIN_LEVEL: Int = max(1, $START_MAIN_LEVEL)
let CFG_START_TRADE_SKILL: Int = max(1, $START_TRADE_SKILL)
let CFG_START_BUILDING_SKILL: Int = max(1, $START_BUILDING_SKILL)
let CFG_START_MAIN_FOOD: Int = max(0, $START_MAIN_FOOD)
let CFG_START_HOUSE_BUDGET: Int? = $( [ -z "$START_HOUSE_BUDGET" ] && echo "nil" || echo "$START_HOUSE_BUDGET" )
let CFG_START_FARMS: Int = max(0, $START_FARMS)
let CFG_START_FARM_TYPE_RAW: String = "$START_FARM_TYPE"
let CFG_START_MARKETS: Int = max(1, $START_MARKETS)
let CFG_START_OBJECTS_PER_KIND: Int = max(0, $START_OBJECTS_PER_KIND)
let CFG_START_COOP_HENS: Int = max(0, $START_COOP_HENS)
let CFG_START_COLLAPSE_AFTER_DAYS: Int = max(1, $START_COLLAPSE_AFTER_DAYS)
let CFG_LANGUAGE: NameLanguage = $( [ "$LANGUAGE" = "english" ] && echo ".english" || echo ".dutch" )
SWIFT

cat >> "$TEST_FILE" <<'SWIFT'

struct DaySample {
    var day: Int; var economicValue: Int; var deaths: Int; var births: Int; var movedOut: Int
    var buildingsBuilt: Int; var buildingsUpgraded: Int; var housesBuilt: Int; var busRides: Int
    var queenSpent: Int; var moneyCollected: Int; var foodCollected: Int; var woodCollected: Int
    var ironCollected: Int; var stoneCollected: Int; var missedWorkdays: Int; var restaurantsBuilt: Int
    var farmWorkDays: Int; var newspaperGifts: Int
}
struct RunResult {
    var risk: Int; var seed: UInt64; var samples: [Int: DaySample]; var finalDay: Int
    var gameOver: Bool; var simulationError: String?
    var birthPass: Bool; var deathPass: Bool; var movedOutPass: Bool; var farmPass: Bool
    var buildingsPass: Bool?; var applicable: Int; var passed: Int
}

let progressLock = NSLock()
func elog(_ s: String) {
    progressLock.lock()
    FileHandle.standardError.write(Data((s + "\n").utf8))
    progressLock.unlock()
}

func economicValue(world: World) -> Int {
    var value = 0
    for h in world.houses {
        value += h.budget + h.food + h.wood + h.iron + h.stone + h.goods + h.nails + h.bricks + (h.wool ?? 0)
        value += h.tools.count * 10 + (h.farmItems ?? []).count * 5 + h.level * 40
    }
    value += world.queenSpent + world.queenEarned
    value += world.queenWood + world.queenIron + world.queenStone + world.queenGoods + world.queenNails + world.queenBricks + (world.queenWool ?? 0)
    value += world.queenTools.count * 10
    for b in world.buildings { value += b.level * 50 }
    value += world.mainLevel * 100
    return value
}

func eventEntity(_ event: GameEventView, keys: [String]) -> ID? {
    for k in keys { if let id = event.facts.first(where: { $0.key == k })?.entityID { return id } }
    return event.facts.first(where: { $0.entityID != nil })?.entityID
}

func countNewBuildings(world: World, starterBuildingIDs: Set<ID>, starterHouseIDs: Set<ID>, upToDay: Int) -> (buildings: Int, houses: Int, restaurants: Int, upgrades: Int) {
    var builtBuildings = Set<ID>(); var builtHouses = Set<ID>(); var builtRestaurants = Set<ID>(); var upgraded = Set<ID>()
    for e in world.events where e.day <= upToDay {
        switch e.kind {
        case .buildingCompleted:
            guard let id = eventEntity(e, keys: ["building","subject","id","buildingID"]) else { continue }
            if world.houses.contains(where: { $0.id == id }) || e.facts.contains(where: { $0.key == "type" && $0.text == "house" }) {
                if !starterHouseIDs.contains(id) { builtHouses.insert(id) }
            } else if let b = world.buildings.first(where: { $0.id == id }) {
                if !starterBuildingIDs.contains(id) { builtBuildings.insert(id); if b.type == .restaurant { builtRestaurants.insert(id) } }
            } else if !starterBuildingIDs.contains(id) && !starterHouseIDs.contains(id) {
                let typeText = e.facts.first(where: { $0.key == "type" })?.text ?? ""
                if typeText == "house" { builtHouses.insert(id) } else { builtBuildings.insert(id); if typeText == "restaurant" { builtRestaurants.insert(id) } }
            }
        case .buildingUpgradeCompleted:
            if let id = eventEntity(e, keys: ["building","subject","id","buildingID"]) { upgraded.insert(id) }
        default: break
        }
    }
    for h in world.houses where !starterHouseIDs.contains(h.id) { builtHouses.insert(h.id) }
    for b in world.buildings where !starterBuildingIDs.contains(b.id) { builtBuildings.insert(b.id); if b.type == .restaurant { builtRestaurants.insert(b.id) } }
    return (builtBuildings.count, builtHouses.count, builtRestaurants.count, upgraded.count)
}

func movedOutCount(world: World, starterHouseIDs: Set<ID>, upToDay: Int) -> Int {
    let bornIDs = Set(world.events.filter { $0.kind == .birth && $0.day <= upToDay }.compactMap { eventEntity($0, keys: ["child","subject","person","id"]) })
    guard !bornIDs.isEmpty else { return 0 }
    let adultIDs = Set(world.events.filter { $0.kind == .adulthood && $0.day <= upToDay }.compactMap { eventEntity($0, keys: ["child","subject","person","id"]) })
    var moved = Set<ID>()
    for e in world.events where e.kind == .move && e.day <= upToDay {
        guard let personID = eventEntity(e, keys: ["person","subject","child","id"]) else { continue }
        guard bornIDs.contains(personID), adultIDs.contains(personID) else { continue }
        if let houseID = eventEntity(e, keys: ["house","to","destination","building"]), !starterHouseIDs.contains(houseID) { moved.insert(personID) }
    }
    if moved.isEmpty {
        for person in world.people where bornIDs.contains(person.id) && person.kind == .adult {
            if let home = person.homeID, !starterHouseIDs.contains(home) { moved.insert(person.id) }
        }
    }
    return moved.count
}

func applyStarterSkills(world: inout World) {
    for i in world.people.indices {
        guard world.people[i].kind == .adult else { continue }
        var skills = world.people[i].skills
        if let idx = skills.firstIndex(where: { $0.skill == .buildingEfficiency }) {
            skills[idx].level = CFG_START_BUILDING_SKILL
        } else {
            skills.append(SkillLevel(skill: .buildingEfficiency, level: CFG_START_BUILDING_SKILL))
        }
        for j in skills.indices where skills[j].skill != .buildingEfficiency {
            skills[j].level = CFG_START_TRADE_SKILL
        }
        world.people[i].skills = skills
    }
}

func addExtraHouseholds(world: inout World, count: Int, adultsPerHouse: Int) {
    for i in 0..<count {
        guard let pos = world.newBuildingPosition() else { elog("⚠️ Geen vrije positie voor extra huishouden \(i+1)"); break }
        let houseID = world.nextID; world.nextID += 1
        var house = World.House(id: houseID, name: "ExtraHouse\(i + 1)", position: pos, food: 0,
                                budget: CFG_START_HOUSE_BUDGET ?? (Balance.starterCoinsPerAdult * Balance.starterHouseCapacity), occupiedSince: 0)
        house.level = CFG_START_HOUSE_LEVEL
        house.goods = CFG_START_GOODS_PER_HOUSE
        house.nails = CFG_START_NAILS_PER_HOUSE
        house.bricks = CFG_START_BRICKS_PER_HOUSE
        house.wool = CFG_START_WOOL_PER_HOUSE > 0 ? CFG_START_WOOL_PER_HOUSE : nil
        house.foodProductionToday = 0; house.foodProductionTrackingDay = world.day
        world.houses.append(house)
        let sexes: [Sex] = adultsPerHouse <= 1 ? [.male] : [.male, .female]
        for sex in sexes {
            let personID = world.nextID; world.nextID += 1
            let trade = CFG_EXTRA_OCCUPATIONS[Int.random(in: CFG_EXTRA_OCCUPATIONS.indices, using: &world.rng)]
            let skills = [SkillLevel(skill: .buildingEfficiency, level: CFG_START_BUILDING_SKILL),
                          SkillLevel(skill: trade, level: CFG_START_TRADE_SKILL)]
            world.people.append(World.Person(id: personID, name: "Extra\(personID)", sex: sex, kind: .adult, homeID: houseID, skills: skills))
        }
        let residents = world.people.filter { $0.homeID == houseID }
        if let idx = world.houses.firstIndex(where: { $0.id == houseID }) {
            let defaultFood = residents.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) } * Balance.startFoodDaysPerHouse
            world.houses[idx].food = CFG_START_FOOD_PER_HOUSE ?? defaultFood
            world.houses[idx].wood = CFG_START_WOOD_PER_HOUSE
            world.houses[idx].stone = CFG_START_STONE_PER_HOUSE
            world.houses[idx].iron = CFG_START_IRON_PER_HOUSE
        }
    }
}

func applyStartFarms(world: inout World) {
    let wanted = CFG_START_FARMS
    let existing = world.buildings.filter { $0.type == .farmPlants || $0.type == .farmAnimals }.count
    guard wanted > existing else { return }
    let type = FarmType(rawValue: CFG_START_FARM_TYPE_RAW) ?? .grain
    let isAnimal: Bool = [.cows, .chickens, .pigs, .goats, .sheep].contains(type)
    for i in 0..<(wanted - existing) {
        guard let pos = world.newBuildingPosition() else { elog("⚠️ Geen vrije positie voor startboerderij \(i+1)"); break }
        let id = world.nextID; world.nextID += 1
        var b = World.Building(id: id, name: "StartFarm\(i+1)", type: isAnimal ? .farmAnimals : .farmPlants, position: pos)
        b.level = CFG_START_BUILDING_LEVEL
        b.farmType = type
        world.buildings.append(b)
    }
}

func applyStartMarkets(world: inout World) {
    let wanted = CFG_START_MARKETS
    let existingMarkets = world.buildings.filter { $0.type == .market }
    if existingMarkets.count > wanted {
        let removeIDs = Set(existingMarkets.dropFirst(wanted).map(\.id))
        world.buildings.removeAll { removeIDs.contains($0.id) }
        world.marketDays?.removeAll { removeIDs.contains($0.buildingID) }
        if let active = world.activeMarketDay, let days = world.marketDays, !days.indices.contains(active) {
            world.activeMarketDay = days.isEmpty ? nil : 0
        }
    } else if existingMarkets.count < wanted {
        for i in 0..<(wanted - existingMarkets.count) {
            guard let pos = world.newBuildingPosition() else { elog("⚠️ Geen vrije positie voor startmarkt \(i+1)"); break }
            let id = world.nextID; world.nextID += 1
            var b = World.Building(id: id, name: "StartMarket\(i+1)", type: .market, position: pos)
            b.level = CFG_START_BUILDING_LEVEL
            world.buildings.append(b)
        }
    }
}

func applyStartObjectsPerKind(world: inout World) {
    let wanted = CFG_START_OBJECTS_PER_KIND
    let kinds: [WorkRules.ObjectKind] = [.tree, .wildAnimal, .stone, .iron, .plant]
    var occupied = Set(world.roads)
    occupied.formUnion(world.squareCells)
    occupied.formUnion(world.squareFootpaths ?? [])
    occupied.formUnion(StarterLayout.waterCells)
    if let main = world.buildings.first(where: { $0.type == .main }) {
        occupied.formUnion(StarterLayout.castleBuffer(around: main.position))
        occupied.insert(main.position)
    }
    for h in world.houses { occupied.insert(h.position) }
    for b in world.buildings { occupied.insert(b.position) }
    for g in world.gatherables { occupied.insert(g.position) }

    for kind in kinds {
        let current = world.gatherables.filter { $0.kind == kind }
        if current.count > wanted {
            let removeIDs = Set(current.suffix(current.count - wanted).map(\.id))
            for id in removeIDs {
                if let pos = world.gatherables.first(where: { $0.id == id })?.position { occupied.remove(pos) }
            }
            world.gatherables.removeAll { removeIDs.contains($0.id) }
        }
    }

    var treeRNG = world.fruitTreeRNG ?? FruitTree.initialRNG(seed: world.seed)
    var ordinal = world.gatherables.count + 1000
    for kind in kinds {
        let currentCount = world.gatherables.filter { $0.kind == kind }.count
        guard currentCount < wanted else { continue }
        for _ in 0..<(wanted - currentCount) {
            var position: GridPoint? = nil
            for _ in 0..<1000 {
                let candidate = StarterLayout.resourcePosition(ordinal: ordinal, rng: &world.rng)
                ordinal += 1
                if !occupied.contains(candidate) { position = candidate; break }
            }
            guard let pos = position else { elog("⚠️ Geen vrije positie voor extra grondstof \(kind)"); break }
            occupied.insert(pos)
            let tree = kind == .tree ? FruitTree.draw(using: &treeRNG) : nil
            let id = world.nextID; world.nextID += 1
            world.gatherables.append(World.Gatherable(id: id, kind: kind, position: pos, fruitTree: tree))
        }
    }
    world.fruitTreeRNG = treeRNG
}

func applyStartCoopHens(world: inout World) {
    guard !world.coops.isEmpty else { return }
    let wantedHens = CFG_START_COOP_HENS
    let coopIndex = 0
    let animals = world.coops[coopIndex].animals
    let currentHens = animals.filter { $0.kind == .hen }.count
    if currentHens > wantedHens {
        var remaining = currentHens - wantedHens
        var newAnimals: [World.Chicken] = []
        for a in animals {
            if a.kind == .hen && remaining > 0 { remaining -= 1; continue }
            newAnimals.append(a)
        }
        world.coops[coopIndex].animals = newAnimals
    } else if currentHens < wantedHens {
        for _ in 0..<(wantedHens - currentHens) {
            let id = world.nextID; world.nextID += 1
            world.coops[coopIndex].animals.append(World.Chicken(id: id, name: "Hen\(id)", kind: .hen, birthDay: world.day, birthMinute: world.minute))
        }
    }
}

func applyStartConfig(world: inout World) {
    Balance.debugCollapseAfterDays = CFG_START_COLLAPSE_AFTER_DAYS
    applyStartObjectsPerKind(world: &world)
    applyStartMarkets(world: &world)
    applyStartFarms(world: &world)
    applyStartCoopHens(world: &world)
    if CFG_START_ADULTS_PER_HOUSE < 2 {
        for house in world.houses.prefix(2) {
            let residents = world.people.filter { $0.homeID == house.id && $0.kind == .adult }
            if residents.count > CFG_START_ADULTS_PER_HOUSE {
                let toRemove = residents.suffix(residents.count - CFG_START_ADULTS_PER_HOUSE).map(\.id)
                world.people.removeAll { toRemove.contains($0.id) }
            }
        }
    }
    applyStarterSkills(world: &world)
    world.mainLevel = CFG_START_MAIN_LEVEL
    world.queenFood = CFG_START_MAIN_FOOD
    for i in world.buildings.indices {
        world.buildings[i].level = CFG_START_BUILDING_LEVEL
    }
    for i in world.houses.indices {
        let residents = world.people.filter { $0.homeID == world.houses[i].id }
        let defaultFood = residents.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) } * Balance.startFoodDaysPerHouse
        world.houses[i].food = CFG_START_FOOD_PER_HOUSE ?? defaultFood
        world.houses[i].wood += CFG_START_WOOD_PER_HOUSE
        world.houses[i].stone += CFG_START_STONE_PER_HOUSE
        world.houses[i].iron += CFG_START_IRON_PER_HOUSE
        world.houses[i].goods += CFG_START_GOODS_PER_HOUSE
        world.houses[i].nails += CFG_START_NAILS_PER_HOUSE
        world.houses[i].bricks += CFG_START_BRICKS_PER_HOUSE
        if CFG_START_WOOL_PER_HOUSE > 0 {
            world.houses[i].wool = (world.houses[i].wool ?? 0) + CFG_START_WOOL_PER_HOUSE
        }
        world.houses[i].level = CFG_START_HOUSE_LEVEL
        if let budget = CFG_START_HOUSE_BUDGET {
            world.houses[i].budget = budget
        }
    }
    let extra = CFG_START_HOUSES - world.houses.count
    if extra > 0 { addExtraHouseholds(world: &world, count: extra, adultsPerHouse: CFG_START_ADULTS_PER_HOUSE) }
}

func runSimulation(seed: UInt64, risk: Int, maxDay: Int) -> RunResult {
    let engine = GameEngine(world: World(seed: seed, language: CFG_LANGUAGE))
    applyStartConfig(world: &engine.world)
    _ = engine.setGeneralRisk(risk)
    for h in engine.world.houses { _ = engine.setHouseholdRisk(houseID: h.id, risk) }
    _ = engine.setImmigrationEnabled(false)
    engine.setQueenStrictness(.friendly)

    let starterBuildingIDs = Set(engine.world.buildings.map(\.id))
    let starterHouseIDs = Set(engine.world.houses.map(\.id))
    var samples: [Int: DaySample] = [:]
    var busRides = 0; var moneyCollected = 0; var foodCollected = 0; var woodCollected = 0; var ironCollected = 0; var stoneCollected = 0
    var missedWorkdays = 0; var farmWorkedDaysSet = Set<Int>(); var prevPassengers = Set<ID>()

    func observeBus() {
        var current = Set<ID>()
        for p in engine.world.people { if p.residentBusTrip?.phase == .riding { current.insert(p.id) } }
        busRides += current.subtracting(prevPassengers).count
        prevPassengers = current
    }
    func endOfDayAccounting(day: Int) {
        for p in engine.world.people {
            moneyCollected += p.earnedToday ?? 0
            for prod in (p.productionToday ?? []) {
                switch prod.resource { case .food: foodCollected += prod.amount; case .wood: woodCollected += prod.amount; case .iron: ironCollected += prod.amount; case .stone: stoneCollected += prod.amount; case .luxury: break }
            }
        }
        let becameAdultToday = Set(engine.world.events.filter { $0.kind == .adulthood && $0.day == day }.compactMap { eventEntity($0, keys: ["child","subject","person","id"]) })
        let diedTodayIDs = Set(engine.world.events.filter { $0.kind == .villagerDeath && $0.day == day }.compactMap { eventEntity($0, keys: ["person","subject","id"]) })
        for p in engine.world.people {
            let isAdultKind = p.kind == .adult || becameAdultToday.contains(p.id)
            if !isAdultKind { continue }
            if p.isDead && !diedTodayIDs.contains(p.id) && !becameAdultToday.contains(p.id) { continue }
            let worked = p.workedToday
            // Adult lessons count as attended (not missed workdays); only days with
            // no work and no actual lesson attendance count as missed/unassigned.
            let attendedLesson = (p.schoolLessonAttendance ?? []).contains(where: { $0.day == day && $0.minutes > 0 })
            let attended = (p.schoolAttendedToday == true) || attendedLesson
            if !worked && !attended { missedWorkdays += 1 }
        }
        if engine.world.buildings.contains(where: { ($0.type == .farmPlants || $0.type == .farmAnimals) && $0.farmWorkedDay == day }) { farmWorkedDaysSet.insert(day) }
    }
    func sample(day: Int) {
        let b = engine.world.events.filter { $0.kind == .birth && $0.day <= day }.count
        let d = engine.world.events.filter { $0.kind == .villagerDeath && $0.day <= day }.count
        let built = countNewBuildings(world: engine.world, starterBuildingIDs: starterBuildingIDs, starterHouseIDs: starterHouseIDs, upToDay: day)
        let moved = movedOutCount(world: engine.world, starterHouseIDs: starterHouseIDs, upToDay: day)
        samples[day] = DaySample(day: day, economicValue: economicValue(world: engine.world), deaths: d, births: b, movedOut: moved, buildingsBuilt: built.buildings + built.houses, buildingsUpgraded: built.upgrades, housesBuilt: built.houses, busRides: busRides, queenSpent: engine.world.queenSpent, moneyCollected: moneyCollected, foodCollected: foodCollected, woodCollected: woodCollected, ironCollected: ironCollected, stoneCollected: stoneCollected, missedWorkdays: missedWorkdays, restaurantsBuilt: built.restaurants, farmWorkDays: farmWorkedDaysSet.filter { $0 <= day }.count, newspaperGifts: 0)
    }

    let sampleDays = Set([30,40,50,60])
    var safety = 0
    var lastProgressDay = 0
    let riskName = [0:"Laag",3:"Medium",6:"Hoog"][risk] ?? "\(risk)"
    elog("▶ [\(riskName) seed \(seed)] gestart (huizen=\(engine.world.houses.count), volwassenen=\(engine.world.people.filter{$0.kind == .adult && !$0.isDead}.count))")
    while engine.world.day <= maxDay && !engine.world.gameOver && engine.world.failure == nil && safety < maxDay * 5000 {
        let currentDay = engine.world.day
        let remaining = (Balance.minutesPerDay - 1) - engine.world.minute
        if remaining > 60 { _ = engine.advance(minutes: 60); observeBus(); safety += 1; continue }
        if remaining > 0 { _ = engine.advance(minutes: remaining); observeBus(); safety += 1; continue }
        endOfDayAccounting(day: currentDay)
        if sampleDays.contains(currentDay) { sample(day: currentDay) }
        _ = engine.advance(minutes: 1); observeBus(); safety += 1
        if currentDay - lastProgressDay >= 10 || currentDay == maxDay {
            let births = engine.world.events.filter{$0.kind == .birth}.count
            let deaths = engine.world.events.filter{$0.kind == .villagerDeath}.count
            let adults = engine.world.people.filter{$0.kind == .adult && !$0.isDead}.count
            let children = engine.world.people.filter{$0.kind == .child && !$0.isDead}.count
            elog("  [\(riskName) seed \(seed)] dag \(currentDay)/\(maxDay) | geboorten=\(births) sterfte=\(deaths) volwassenen=\(adults) kinderen=\(children)")
            lastProgressDay = currentDay
        }
        if currentDay >= maxDay { break }
    }
    for d in [30,40,50,60] { if samples[d] == nil { sample(day: min(d, engine.world.day)) } }
    let (birthDeadline, deathDeadline, _, movedDeadline, farmDeadline, farmDaysReq, buildingsReq): (Int, Int, Int?, Int, Int, Int, Int?) = {
        switch risk { case 0: return (30, 80, 60, 60, 20, 1, 2); case 3: return (50, 50, nil, 50, 30, 3, nil); case 6: return (30, 20, nil, 40, 40, 3, nil); default: return (30,80,60,60,20,1,2) }
    }()
    let birthsByDeadline = engine.world.events.filter { $0.kind == .birth && $0.day <= birthDeadline }.count
    let deathsByDeadline = engine.world.events.filter { $0.kind == .villagerDeath && $0.day <= deathDeadline }.count
    let farmDaysByDeadline = farmWorkedDaysSet.filter { $0 <= farmDeadline }.count
    let movedByDeadline = movedOutCount(world: engine.world, starterHouseIDs: starterHouseIDs, upToDay: movedDeadline)
    let buildingsBy60 = countNewBuildings(world: engine.world, starterBuildingIDs: starterBuildingIDs, starterHouseIDs: starterHouseIDs, upToDay: 60)
    let birthPass = birthsByDeadline >= (risk == 0 ? 1 : 2)
    let deathPass = deathsByDeadline == 0
    let movedPass = movedByDeadline >= 1
    let farmPass = farmDaysByDeadline >= farmDaysReq
    let buildingsPass: Bool? = buildingsReq.map { (buildingsBy60.buildings + buildingsBy60.houses) >= $0 }
    let applicable = 4 + (buildingsPass == nil ? 0 : 1)
    var passedCount = [birthPass, deathPass, movedPass, farmPass].filter { $0 }.count
    if let bp = buildingsPass, bp { passedCount += 1 }
    let result = RunResult(risk: risk, seed: seed, samples: samples, finalDay: engine.world.day, gameOver: engine.world.gameOver, simulationError: engine.world.failure, birthPass: birthPass, deathPass: deathPass, movedOutPass: movedPass, farmPass: farmPass, buildingsPass: buildingsPass, applicable: applicable, passed: passedCount)
    let status = (engine.world.failure != nil) ? "FOUT: \(engine.world.failure!)" : (engine.world.gameOver ? "GAME OVER dag \(engine.world.day)" : "klaar dag \(engine.world.day)")
    elog("✔ [\(riskName) seed \(seed)] \(status) | score \(passedCount)/\(applicable) | geboorten=\(engine.world.events.filter { $0.kind == .birth }.count) sterfte=\(engine.world.events.filter { $0.kind == .villagerDeath }.count)")
    return result
}

func fmt(_ v: Double) -> String { if v.rounded() == v { return String(Int(v)) }; return String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }
func avg(_ vals: [Int]) -> Double { vals.isEmpty ? 0 : Double(vals.reduce(0,+)) / Double(vals.count) }

func report(_ results: [RunResult], title: String) -> String {
    var out = "## \(title)\n\n"
    out += "Samenvatting:\n\n| Resultaten | Laag | Medium | Hoog |\n|---|---|---|---|\n"
    func frac(_ risk: Int, _ pred: (RunResult)->Bool) -> String { let rs = results.filter{$0.risk==risk}; return "\(rs.filter(pred).count)/\(rs.count)" }
    func fracOpt(_ risk: Int, _ pred: (RunResult)->Bool?) -> String { let rs = results.filter{$0.risk==risk}; let a = rs.compactMap(pred); if a.isEmpty { return "n.v.t." }; return "\(a.filter{$0}.count)/\(a.count)" }
    out += "| Aantal kinderen geboren regel | \(frac(0,{$0.birthPass})) | \(frac(3,{$0.birthPass})) | \(frac(6,{$0.birthPass})) |\n"
    out += "| Sterfteregel | \(frac(0,{$0.deathPass})) | \(frac(3,{$0.deathPass})) | \(frac(6,{$0.deathPass})) |\n"
    out += "| Aantal kinderen uit huis regel | \(frac(0,{$0.movedOutPass})) | \(frac(3,{$0.movedOutPass})) | \(frac(6,{$0.movedOutPass})) |\n"
    out += "| Aantal gebouwde boerderijen regel | \(frac(0,{$0.farmPass})) | \(frac(3,{$0.farmPass})) | \(frac(6,{$0.farmPass})) |\n"
    out += "| Aantal gebouwen gebouwd regel | \(fracOpt(0,{$0.buildingsPass})) | \(fracOpt(3,{$0.buildingsPass})) | \(fracOpt(6,{$0.buildingsPass})) |\n"
    out += "| Alle toepasselijke regels | \(frac(0,{$0.passed == $0.applicable})) | \(frac(3,{$0.passed == $0.applicable})) | \(frac(6,{$0.passed == $0.applicable})) |\n\n"
    out += "Detail niveau:\n\n| Resultaat | min Laag | avg Laag | max Laag | min Medium | avg Medium | max Medium | min Hoog | avg Hoog | max Hoog |\n|---|---|---|---|---|---|---|---|---|---|\n"
    func row(_ name: String, _ f: (DaySample)->Int, day: Int) { var cols = [name]; for r in [0,3,6] { let vals = results.filter{$0.risk==r}.compactMap { $0.samples[day].map(f) }; if vals.isEmpty { cols += ["-","-","-"] } else { cols += ["\(vals.min()!)", fmt(avg(vals)), "\(vals.max()!)"] } }; out += "| \(cols.joined(separator: " | ")) |\n" }
    func rowDirect(_ name: String, _ f: (RunResult)->Int) { var cols = [name]; for r in [0,3,6] { let vals = results.filter{$0.risk==r}.map(f); if vals.isEmpty { cols+=["-","-","-"] } else { cols += ["\(vals.min()!)", fmt(avg(vals)), "\(vals.max()!)"] } }; out += "| \(cols.joined(separator: " | ")) |\n" }
    rowDirect("Economische waarde") { $0.samples[60]?.economicValue ?? 0 }
    for day in [30,40,50,60] { row("Sterfte tot dag \(day)", { $0.deaths }, day: day) }
    for day in [30,40,50,60] { row("Geboorte tot dag \(day)", { $0.births }, day: day) }
    for day in [30,40,50,60] { row("Aantal kinderen uit huis tot dag \(day)", { $0.movedOut }, day: day) }
    for day in [30,40,50,60] { row("Gebouwen gebouwd tot dag \(day)", { $0.buildingsBuilt }, day: day) }
    for day in [30,40,50,60] { row("Gebouwen geupgrade tot dag \(day)", { $0.buildingsUpgraded }, day: day) }
    for day in [30,40,50,60] { row("Woonhuizen tot dag \(day)", { $0.housesBuilt }, day: day) }
    for day in [30,40,50,60] { row("Busreizen tot dag \(day)", { $0.busRides }, day: day) }
    for day in [30,40,50,60] { row("Koningin geld uitgegeven tot dag \(day)", { $0.queenSpent }, day: day) }
    for day in [30,40,50,60] { row("Geld verzameld tot dag \(day)", { $0.moneyCollected }, day: day) }
    for day in [30,40,50,60] { row("Voedsel verzameld tot dag \(day)", { $0.foodCollected }, day: day) }
    for day in [30,40,50,60] { row("Hout verzameld tot dag \(day)", { $0.woodCollected }, day: day) }
    for day in [30,40,50,60] { row("Ijzer verzameld tot dag \(day)", { $0.ironCollected }, day: day) }
    for day in [30,40,50,60] { row("Steen verzameld tot dag \(day)", { $0.stoneCollected }, day: day) }
    for day in [30,40,50,60] { row("Aantal gemiste werkdagen tot dag \(day)", { $0.missedWorkdays }, day: day) }
    for day in [30,40,50,60] { row("Aantal restaurants gebouwd tot dag \(day)", { $0.restaurantsBuilt }, day: day) }
    for day in [30,40,50,60] { row("Aantal dagen op boerderij gewerkt tot dag \(day)", { $0.farmWorkDays }, day: day) }
    for day in [30,40,50,60] { row("Krant giften tot dag \(day)", { $0.newspaperGifts }, day: day) }
    out += "\nDefinities: aantallen zijn cumulatief. Gebouwen en woonhuizen zijn nieuwe\ngebouwen, exclusief starters; bij upgrades telt elk gebouw maximaal één keer.\nKinderen uit huis in de detailtabel zijn geboren kinderen die na volwassenwording\nnaar een nieuw gebouwd huis verhuisden, ongeacht wie bouwde. Busreizen tellen\ninstapmomenten van bewoners. Geld uitgegeven betreft de koningin; geld verzameld\nbetreft de totale inkomsten van huishoudens. Voedsel, hout, ijzer en steen\nzijn geregistreerde productie, geen voorraden. Boerderijdagen tellen\nkalenderdagen waarop minstens één nieuwe boerderij werd bewerkt. Een gemiste\nwerkdag is een dag waarop een volwassene niet werkte en geen les volgde, ook\nzonder werkopdracht; deels werken telt als gewerkt. Volwassenen die bij het begin\nvan de dag leefden of die dag volwassen werden tellen mee, ook op feestdagen\nen bij zwangerschap of overlijden die dag.\nOpmerking: economische waarde is hier een ruwe proxy (budgetten + koningin-geld + grondstoffen/voorraad-tellingen + gebouwniveau-waarde), geen engine-formule.\n\n"
    out += "Lijst van vroegtijdige game over of simulatiefouten:\n\n| ID | Risico niveau | Dag | Reden |\n|---|---|---|---|\n"
    let names = [0:"Laag",3:"Medium",6:"Hoog"]
    for r in results where r.gameOver || r.simulationError != nil { out += "| \(r.seed) | \(names[r.risk] ?? "\(r.risk)") | \(r.finalDay) | \(r.simulationError ?? "game over") |\n" }
    out += "\nTop 15 van de beste simulaties:\n\nRangschikking op het aantal behaalde toepasselijke benchmarkregels; laag\nheeft vijf regels en medium/hoog vier. Geboorte en sterfte tellen uitsluitend\nmee als behaalde of niet-behaalde drempel, niet als afzonderlijk optimalisatiedoel.\nGelijke aantallen delen een plaats; de volgorde binnen een plaats heeft geen\nbetekenis. Een run met een onmeetbare regel krijgt geen rang.\n\n| Plaats | Risico | Seed | Behaald/toepasselijk | Laatste dag | Geboorten | Sterfte | Nieuwe gebouwen dag 60 | Zelf gebouwd en verhuisd | Boerderijdagen |\n|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|\n"
    let sorted = results.sorted { a, b in if a.passed != b.passed { return a.passed > b.passed }; if a.applicable != b.applicable { return a.applicable > b.applicable }; if a.risk != b.risk { return a.risk < b.risk }; return a.seed < b.seed }
    var place = 1
    for (i, r) in sorted.prefix(15).enumerated() {
        if i > 0 { let prev = sorted[i-1]; if !(prev.passed == r.passed && prev.applicable == r.applicable) { place = i + 1 } }
        let s60 = r.samples[60]
        out += "| \(place) | \(names[r.risk] ?? "?") | \(r.seed) | \(r.passed)/\(r.applicable) | \(r.finalDay) | \(s60?.births ?? 0) | \(s60?.deaths ?? 0) | \(s60?.buildingsBuilt ?? 0) | \(s60?.movedOut ?? 0) | \(s60?.farmWorkDays ?? 0) |\n"
    }
    out += "\n"
    return out
}

@Test func balanceDebugRunner() {
    let names = [0:"Laag",3:"Medium",6:"Hoog"]
    elog("=== Balance debug ===")
    elog("Seeds: \(CFG_SEEDS.map(String.init).joined(separator: ","))  Risico's: \(CFG_RISKS)  Dagen: \(CFG_DAYS)")
    elog("Start: huizen=\(CFG_START_HOUSES) volwassenen/huis=\(CFG_START_ADULTS_PER_HOUSE) huisniveau=\(CFG_START_HOUSE_LEVEL) gebouwniveau=\(CFG_START_BUILDING_LEVEL) hoofdkasteelniveau=\(CFG_START_MAIN_LEVEL) vakskill=\(CFG_START_TRADE_SKILL) bouwskill=\(CFG_START_BUILDING_SKILL)")
    elog("Startvoorraad: voedsel/huis=\(CFG_START_FOOD_PER_HOUSE.map(String.init) ?? "standaard") hoofdvoedsel=\(CFG_START_MAIN_FOOD) budget/huis=\(CFG_START_HOUSE_BUDGET.map(String.init) ?? "standaard") hout=\(CFG_START_WOOD_PER_HOUSE) steen=\(CFG_START_STONE_PER_HOUSE) ijzer=\(CFG_START_IRON_PER_HOUSE) goederen=\(CFG_START_GOODS_PER_HOUSE) spijkers=\(CFG_START_NAILS_PER_HOUSE) bakstenen=\(CFG_START_BRICKS_PER_HOUSE) wol=\(CFG_START_WOOL_PER_HOUSE)")
    elog("Startwereld: boerderijen=\(CFG_START_FARMS) boerderijtype=\(CFG_START_FARM_TYPE_RAW) markten=\(CFG_START_MARKETS) objecten/soort=\(CFG_START_OBJECTS_PER_KIND) kippen=\(CFG_START_COOP_HENS) instort-dagen=\(CFG_START_COLLAPSE_AFTER_DAYS)")
    elog("Snelheid: x60 (vast)")
    elog("")

    var all: [RunResult] = []
    for risk in CFG_RISKS {
        let name = names[risk] ?? "\(risk)"
        elog("── Risico \(name) (\(risk)): \(CFG_SEEDS.count) runs parallel ──")
        let group = DispatchGroup()
        let queue = DispatchQueue(label: "balance.risk.\(risk)", attributes: .concurrent)
        let lock = NSLock()
        var results: [RunResult] = []
        for seed in CFG_SEEDS {
            group.enter()
            queue.async {
                let r = runSimulation(seed: seed, risk: risk, maxDay: CFG_DAYS)
                lock.lock(); results.append(r); lock.unlock()
                group.leave()
            }
        }
        group.wait()
        results.sort { $0.seed < $1.seed }
        all.append(contentsOf: results)
        // Print intermediate table after this risk level
        print("\n=== Tussenstand na risico \(name) ===\n")
        print(report(all, title: "Tussenstand (risico's tot en met \(name))"))
        fflush(stdout)
    }

    print("\n=== EINDRESULTAAT ===\n")
    print(report(all, title: "Eindresultaat"))
    fflush(stdout)
}
SWIFT

# --- run ---
mkdir -p "$RESULT_DIR"
echo "==> Balance debug starten (output in template-formaat; voortgang op stderr)..." >&2
echo "==> Resultaat wordt opgeslagen in: $RESULT_FILE" >&2
D=/Library/Developer/CommandLineTools
F=$D/Library/Developer/Frameworks
L=$D/Library/Developer/usr/lib
cd "$ROOT_DIR"
TMP_RESULT="$RESULT_FILE.tmp.$$"
swift test --package-path GameCore -c release --filter balanceDebugRunner \
  -Xswiftc -F -Xswiftc $F \
  -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $L | tee "$TMP_RESULT"
STATUS=${PIPESTATUS[0]}
if [ "$STATUS" -eq 0 ] && [ -s "$TMP_RESULT" ]; then
  mv "$TMP_RESULT" "$RESULT_FILE"
  echo "==> Resultaat opgeslagen: $RESULT_FILE" >&2
else
  rm -f "$TMP_RESULT"
  echo "==> Geen resultaatbestand weggeschreven (run mislukt of lege output)." >&2
fi
exit $STATUS

import GameCore

struct WalkSceneFingerprint: Hashable {
    private struct Building: Hashable {
        let id: ID
        let type: String
        let level: Int
        let position: GridPoint
        let appearance: BuildingAppearance
        let farmType: String?

        init(_ value: BuildingView) {
            id = value.id
            type = value.type.rawValue
            level = value.level
            position = value.position
            appearance = value.appearance
            farmType = value.farmType?.rawValue
        }
    }

    private struct House: Hashable {
        let id: ID
        let capacity: Int
        let residentIDs: [ID]
        let appearance: BuildingAppearance

        init(_ value: HouseView) {
            id = value.id
            capacity = value.capacity
            residentIDs = value.residentIDs
            appearance = value.appearance
        }
    }

    private struct Person: Hashable {
        let id: ID
        let name: String
        let sex: String
        let kind: String
        let age: Int?
        let isDead: Bool
        let activity: String
        let skills: [String]
        let homeID: ID?
        let workplaceID: ID?
        let studyingSkill: String?
        let atBuildingPosition: Bool
        let insideBuildingID: ID?
        let isTanned: Bool
        let fairSouvenir: FairSouvenirKind?
        let dinnerLocation: String?
        let knownParentIDs: [ID]?
        let knownSiblingID: ID?
        let knownFamilyHomeID: ID?
        let knownAdoptiveHomeID: ID?

        init(_ value: WorkerView, buildingPosition: GridPoint?) {
            id = value.id
            name = value.name
            sex = value.sex.rawValue
            kind = value.kind.rawValue
            age = value.age
            isDead = value.isDead
            activity = value.activity.rawValue
            skills = value.skills.map { "\($0.skill.rawValue):\($0.level)" }
            homeID = value.homeID
            workplaceID = value.workplaceID
            studyingSkill = value.studyingSkill?.rawValue
            atBuildingPosition = buildingPosition.map {
                value.position == $0 && value.route.isEmpty
            } ?? false
            insideBuildingID = value.insideBuildingID
            isTanned = value.isTanned
            fairSouvenir = value.fairSouvenir
            dinnerLocation = value.dinnerLocation?.rawValue
            knownParentIDs = value.knownParentIDs
            knownSiblingID = value.knownSiblingID
            knownFamilyHomeID = value.knownFamilyHomeID
            knownAdoptiveHomeID = value.knownAdoptiveHomeID
        }
    }

    private struct Animal: Hashable {
        let id: ID
        let name: String?
        let kind: String
        let isOutside: Bool
        let homeID: ID?

        init(_ value: AnimalView) {
            id = value.id
            name = value.name
            kind = value.kind.rawValue
            isOutside = value.position != nil
            homeID = value.homeID
        }
    }

    private struct School: Hashable {
        let buildingID: ID
        let teacherIDs: [ID]
        let pupilIDs: [ID]
        let playgroundIDs: [ID]

        init(_ value: SchoolView?) {
            buildingID = value?.buildingID ?? 0
            teacherIDs = value?.teacherIDs ?? []
            pupilIDs = value?.pupilIDs ?? []
            playgroundIDs = value?.playgroundIDs ?? []
        }
    }

    private struct Castle: Hashable {
        let id: ID
        let name: String
        let level: Int
        let position: GridPoint
        let bridge: String
        let queenRoom: String
        let queenActivity: String
        let queenTargetBuildingID: ID?
        let queenPosition: GridPoint?
        let carriagePosition: GridPoint?
        let carriageIsParked: Bool
        let appearance: BuildingAppearance
        let rooms: [String]
        let jesterRoom: String?
        let jesterAnimation: String?
        let stable: String?

        init(_ value: CastleView) {
            id = value.id
            name = value.name
            level = value.level
            position = value.position
            bridge = value.bridge.rawValue
            queenRoom = value.queenRoom.rawValue
            queenActivity = value.queenActivityText
            queenTargetBuildingID = value.queenTargetBuildingID
            queenPosition = value.queenPosition
            carriagePosition = value.carriagePosition
            carriageIsParked = WalkCarriageRideState.isParked(value)
            appearance = value.appearance
            rooms = value.rooms.map {
                "\($0.room.rawValue):\($0.staff.map { "\($0.role.rawValue)=\($0.count)" }.joined(separator: ",")):\($0.chestCount)"
            }
            jesterRoom = value.jester?.room.rawValue
            jesterAnimation = value.jester?.animation?.rawValue
            stable = value.stable.map { stable in
                "\(stable.name):\(stable.horses.map { "\($0.id)=\($0.homeStall):\($0.location.rawValue)" }.joined(separator: ",")):\(stable.keeper.id):\(stable.keeper.name):\(stable.keeper.location.rawValue)"
            }
        }
    }

    private struct BalconyVillage: Hashable {
        struct Building: Hashable {
            let position: GridPoint
            let appearance: BuildingAppearance
        }

        struct Resident: Hashable {
            let id: ID
            let position: GridPoint
            let kind: String
            let fairSouvenir: FairSouvenirKind?
        }

        let houses: [Building]
        let buildings: [Building]
        let roads: [GridPoint]
        let station: Building?
        let residents: [Resident]

        init(_ snapshot: WorldSnapshot) {
            houses = snapshot.houses.map { Building(position: $0.position, appearance: $0.appearance) }
            buildings = snapshot.buildings.map { Building(position: $0.position, appearance: $0.appearance) }
            roads = snapshot.roads
            station = snapshot.trainStation.map { Building(position: $0.position, appearance: $0.appearance) }
            residents = snapshot.workers.compactMap {
                guard !$0.isDead, let position = $0.position else { return nil }
                return Resident(id: $0.id, position: position, kind: $0.kind.rawValue,
                                fairSouvenir: $0.fairSouvenir)
            }
        }
    }

    private enum Context: Hashable {
        case building(id: ID, isHouse: Bool, isSchool: Bool, floor: Int, barn: Bool)
        case castle(place: String, title: String)
        case market(id: ID)
    }

    private let context: Context
    private let style: String
    private let language: String?
    private let isNight: Bool
    private let season: SeasonView
    private let isGameOver: Bool
    private let building: Building?
    private let house: House?
    private let school: School
    private let coopBirds: [String]
    private let coopEggsUncollected: Int?
    private let coopEggsIncubating: Int?
    private let market: MarketView?
    private let castle: Castle?
    private let balconyVillage: BalconyVillage?
    private let queenIsInside: Bool
    private let workers: [Person]
    private let animals: [Animal]
    private let huntAnimalTargets: [String]
    private let huntSearchItems: [String]

    static func building(snapshot: WorldSnapshot, id: ID, isHouse: Bool, isSchool: Bool,
                         floor: Int, barn: Bool, style: VisualStyle, language: String) -> Self {
        let building = snapshot.buildings.first { $0.id == id }
        let house = snapshot.houses.first { $0.id == id }
        let school = snapshot.school.flatMap { $0.buildingID == id ? $0 : nil }
        let listedIDs = Set((house?.residentIDs ?? []) +
                            (school?.teacherIDs ?? []) + (school?.pupilIDs ?? []) +
                            (school?.playgroundIDs ?? []))
        let workers = snapshot.workers.filter {
            $0.insideBuildingID == id || listedIDs.contains($0.id) ||
                ($0.workplaceID == id && $0.activity == .farming && $0.position == building?.position)
        }
        let coop = snapshot.coops.first { $0.buildingID == id }
        let birds = coop?.animals.map {
            "\($0.id ?? 0):\($0.name):\($0.isRooster):\($0.isChick):\($0.motherName ?? ""):\($0.isBroody):\($0.isLaying.map(String.init) ?? "unknown"):\($0.nestBox.map(String.init) ?? "unknown"):\($0.layingDueMinute.map(String.init) ?? "unknown"):\($0.layingVisitStartMinute.map(String.init) ?? "unknown"):\($0.broodyEggCount.map(String.init) ?? "unknown")"
        } ?? []
        let coopBirdIDs = Set(coop?.animals.compactMap(\.id) ?? [])
        let animals = snapshot.animals.filter { $0.homeID == id || coopBirdIDs.contains($0.id) }
        let buildingPosition = building?.position
        return Self(
            context: .building(id: id, isHouse: isHouse, isSchool: isSchool, floor: floor, barn: barn),
            style: style.rawValue, language: language, isNight: isNight(snapshot.dayProgress),
            season: snapshot.season, isGameOver: snapshot.isGameOver,
            building: building.map(Building.init), house: house.map(House.init),
            school: School(school), coopBirds: birds,
            coopEggsUncollected: coop?.eggsUncollected, coopEggsIncubating: coop?.eggsIncubating,
            market: nil, castle: nil, balconyVillage: nil,
            queenIsInside: QueenNavigationDestination.isInside(id, in: snapshot),
            workers: workers.map { Person($0, buildingPosition: buildingPosition) },
            animals: animals.map(Animal.init),
            huntAnimalTargets: snapshot.scavengerHunt?.quests.compactMap {
                guard $0.targetID == id, !$0.isCompleted,
                      let key = $0.targetKey, key.hasPrefix("farmAnimal:") else { return nil }
                return key
            } ?? [],
            huntSearchItems: snapshot.scavengerHunt?.searchItems.compactMap {
                guard $0.buildingID == id, $0.floor == floor, !$0.isCollected,
                      let position = $0.position else { return nil }
                return "\($0.id):\($0.kindKey):\(position.x):\(position.y)"
            } ?? []
        )
    }

    static func castle(snapshot: WorldSnapshot, place: String, title: String, style: VisualStyle) -> Self {
        let workers = snapshot.workers.filter { $0.insideBuildingID == snapshot.castle.id }
        return Self(
            context: .castle(place: place, title: title), style: style.rawValue, language: nil,
            isNight: isNight(snapshot.dayProgress), season: snapshot.season, isGameOver: snapshot.isGameOver,
            building: nil, house: nil, school: School(nil), coopBirds: [],
            coopEggsUncollected: nil, coopEggsIncubating: nil, market: nil,
            castle: Castle(snapshot.castle),
            balconyVillage: place == CastleRoom.balcony.rawValue ? BalconyVillage(snapshot) : nil,
            queenIsInside: false,
            workers: workers.map { Person($0, buildingPosition: nil) },
            animals: [], huntAnimalTargets: [], huntSearchItems: []
        )
    }

    static func market(snapshot: WorldSnapshot, id: ID, style: VisualStyle) -> Self {
        let market = snapshot.markets.first { $0.buildingID == id }
        let sellerIDs = Set(market?.workerIDs ?? [])
        let workers = snapshot.workers.filter { sellerIDs.contains($0.id) }
        let building = snapshot.buildings.first { $0.id == id }
        return Self(
            context: .market(id: id), style: style.rawValue, language: nil,
            isNight: isNight(snapshot.dayProgress), season: snapshot.season, isGameOver: snapshot.isGameOver,
            building: building.map(Building.init), house: nil, school: School(nil), coopBirds: [],
            coopEggsUncollected: nil, coopEggsIncubating: nil,
            market: market, castle: nil, balconyVillage: nil,
            queenIsInside: QueenNavigationDestination.isInside(id, in: snapshot),
            workers: workers.map { Person($0, buildingPosition: building?.position) },
            animals: [], huntAnimalTargets: [], huntSearchItems: []
        )
    }

    private static func isNight(_ progress: Double) -> Bool {
        progress < 7.0 / 24 || progress >= 19.0 / 24
    }
}

import Foundation

/// Presentation supplied by the App for one visibly distinct search object.
/// The clearance is in the map's house-width coordinates.
public struct ScavengerSearchPresentation: Sendable {
    public let kindKey: String
    public let displayKey: String

    public init(kindKey: String, displayKey: String) {
        self.kindKey = kindKey
        self.displayKey = displayKey
    }
}

struct ScavengerPlacementProof {
    let worldState: Data
    let candidates: [GridPoint]
    let fallbackPositions: [GridPoint]
    let presentations: [ScavengerSearchPresentation]
    let clearance: Double
    let starts: [GridPoint]
    let telephoneAvailable: Bool
}

public enum ScavengerPlacementInstallationError: Error, Equatable, Sendable {
    case map(OutdoorWalkPlacementError)
    case closedBridgeAndPresentationNotProven
    case invalidPresentations
    case squareComponentNotProven
    case insufficientCandidates
}

/// Only world-derived inputs that can affect static scene geometry or Walk
/// starts. Presentation-only changes outside World still require explicit
/// invalidation by the integrating application.
private struct OutdoorPlacementWorldGeometry: Encodable {
    struct Building: Encodable {
        let id: ID
        let type: BuildingType
        let position: GridPoint
        let level: Int
        let appearance: BuildingAppearance?
        let farmType: FarmType?

        init(_ building: World.Building) {
            id = building.id
            type = building.type
            position = building.position
            level = building.level
            appearance = building.appearance
            farmType = building.farmType
        }
    }

    struct House: Encodable {
        let id: ID
        let position: GridPoint
        let level: Int
        let appearance: BuildingAppearance?
        let hasChild: Bool
    }

    struct Gatherable: Encodable {
        let id: ID
        let kind: WorkRules.ObjectKind
        let position: GridPoint
    }

    let main: Building
    let houses: [House]
    let buildings: [Building]
    let gatherables: [Gatherable]
    let roads: [GridPoint]
    let squareCells: [GridPoint]
    let plannedBuildings: [Building]
    let bridge: DrawbridgeState?
    let season: Season

    init(_ world: World, closedBridge: Bool = false) {
        main = Building(world.main)
        houses = world.houses.map {
            let house = $0
            return House(id: house.id, position: house.position, level: house.level,
                         appearance: house.appearance,
                         hasChild: world.people.contains {
                             !$0.isDead && $0.kind == .child && $0.homeID == house.id
                         })
        }.sorted { $0.id < $1.id }
        buildings = world.buildings.map(Building.init).sorted { $0.id < $1.id }
        gatherables = world.gatherables.map {
            Gatherable(id: $0.id, kind: $0.kind, position: $0.position)
        }.sorted { $0.id < $1.id }
        roads = StarterLayout.sorted(Set(world.roads))
        squareCells = StarterLayout.sorted(Set(world.squareCells))
        plannedBuildings = [
            world.firstMarketProject?.building,
            world.constructionProject.flatMap { $0.isNew ? $0.building : nil },
            world.deferredConstructionProject.flatMap { $0.isNew ? $0.building : nil }
        ].compactMap { $0 }.map(Building.init).sorted { $0.id < $1.id }
        bridge = closedBridge ? nil : world.castleBridge.state
        season = WorldCalendar.season(day: world.day)
    }
}

extension GameEngine {
    /// Installs the current closed-bridge Walk projection for practical outdoor
    /// placement. This does not certify complete scene coverage or visibility.
    @discardableResult
    public func installScavengerHuntWalkProjection(
        _ map: OutdoorWalkMap, starts: [GridPoint],
        presentations: [ScavengerSearchPresentation], clearance: Double,
        maximumCells: Int, telephoneAvailable: Bool = false,
        fallbackClearance: Double? = nil
    ) -> Result<Void, ScavengerPlacementInstallationError> {
        scavengerPlacementProof = nil
        scavengerBoundaryLastAttempt = nil
        guard presentations.count >= min(Balance.scavengerDailyQuestCount, Balance.scavengerMinimumFindCount),
              presentations.allSatisfy({ !$0.kindKey.isEmpty && !$0.displayKey.isEmpty }),
              Set(presentations.map(\.kindKey)).count == presentations.count,
              Set(presentations.map(\.displayKey)).count == presentations.count else {
            return .failure(.invalidPresentations)
        }
        let validated: OutdoorWalkMap
        switch map.validatingObservedSpawnPositions(starts) {
        case .success(let value): validated = value
        case .failure(let error): return .failure(.map(error))
        }
        guard clearance.isFinite, clearance > 0,
              fallbackClearance.map({ $0.isFinite && $0 > 0 && $0 <= clearance }) ?? true else {
            return .failure(.map(.invalidClearance))
        }
        var choices: [(candidates: [GridPoint], fallback: [GridPoint], separation: Double)] = []
        for requestedClearance in [clearance, fallbackClearance].compactMap({ $0 }) {
            let candidates: [GridPoint]
            switch validated.safePlacementCandidates(
                clearance: requestedClearance, maximumCandidateCells: maximumCells,
                maximumVisitedCellsPerRoute: maximumCells
            ) {
            case .success(let value): candidates = value
            case .failure(let error): return .failure(.map(error))
            }
            let separation = max(requestedClearance, validated.visitorRadius)
            var fallback: [GridPoint] = []
            for count in stride(from: Balance.scavengerDailyPotentialPlacementCount, through: 1, by: -1) {
                if let positions = ScavengerPlacementSelection.select(
                    from: candidates, count: count, clearance: separation
                ) {
                    fallback = positions
                    break
                }
            }
            choices.append((candidates, fallback, separation))
            if fallback.count == Balance.scavengerDailyPotentialPlacementCount &&
                candidates.count >= Balance.scavengerDailyCandidateCount { break }
        }
        guard let choice = choices.max(by: {
            $0.fallback.count == $1.fallback.count
                ? $0.candidates.count < $1.candidates.count
                : $0.fallback.count < $1.fallback.count
        }) else {
            return .failure(.insufficientCandidates)
        }
        guard let state = outdoorWalkPlacementWorldState(closedBridge: true) else {
            return .failure(.map(.worldStateUnavailable))
        }
        scavengerPlacementProof = ScavengerPlacementProof(
            worldState: state, candidates: choice.candidates, fallbackPositions: choice.fallback,
            presentations: presentations, clearance: choice.separation, starts: starts,
            telephoneAvailable: telephoneAvailable)
        retryBlockedScavengerHuntGenerationIfPossible()
        reconcileScavengerBoundary()
        return .success(())
    }

    /// D-638–D-640: install the SAME outdoor walking geometry, but with the
    /// drawbridge closed, even when it is currently open. The App must use
    /// this map and exactly these starts for its restricted Walk spawn logic.
    /// The attestation also covers scene completeness, visibility, item size,
    /// non-confusion and click reach for every candidate with this clearance.
    /// It is not a substitute for actually integrating the rendered scene.
    @discardableResult
    public func installScavengerHuntPlacementMap(
        _ map: OutdoorWalkMap,
        validSpawnPositions: [GridPoint]?,
        geometryCompleteness: OutdoorWalkInputCompleteness,
        spawnCompleteness: OutdoorWalkInputCompleteness,
        closedBridgeAndPresentation: OutdoorWalkInputCompleteness,
        presentations: [ScavengerSearchPresentation],
        clearance: Double,
        maximumCandidateCells: Int,
        maximumVisitedCellsPerRoute: Int
    ) -> Result<Void, ScavengerPlacementInstallationError> {
        scavengerPlacementProof = nil
        scavengerBoundaryLastAttempt = nil
        guard case .complete = closedBridgeAndPresentation else {
            return .failure(.closedBridgeAndPresentationNotProven)
        }
        guard presentations.count >= min(Balance.scavengerDailyQuestCount, Balance.scavengerMinimumFindCount),
              presentations.allSatisfy({ !$0.kindKey.isEmpty && !$0.displayKey.isEmpty }),
              Set(presentations.map(\.kindKey)).count == presentations.count,
              Set(presentations.map(\.displayKey)).count == presentations.count else {
            return .failure(.invalidPresentations)
        }
        let validated: OutdoorWalkMap
        switch map.validatingPlacementInputs(validSpawnPositions: validSpawnPositions,
                    geometryCompleteness: geometryCompleteness, spawnCompleteness: spawnCompleteness) {
        case .success(let value): validated = value
        case .failure(let error): return .failure(.map(error))
        }
        guard maximumVisitedCellsPerRoute > 0 else { return .failure(.map(.invalidSearchLimit)) }
        // Every start must belong to one square-connected component, not just
        // to an arbitrary mutually connected island.
        guard let starts = validated.validSpawnPositions,
              world.squareCells.contains(where: { square in
                  validated.canReachAll(starts, from: square,
                                        maximumVisitedCells: maximumVisitedCellsPerRoute)
              }) else { return .failure(.squareComponentNotProven) }
        let candidates: [GridPoint]
        switch validated.safePlacementCandidates(clearance: clearance,
                    maximumCandidateCells: maximumCandidateCells,
                    maximumVisitedCellsPerRoute: maximumVisitedCellsPerRoute) {
        case .success(let result): candidates = result
        case .failure(let error): return .failure(.map(error))
        }
        let effectiveClearance = max(clearance, validated.visitorRadius)
        var fallbackPositions: [GridPoint]?
        for count in stride(from: Balance.scavengerDailyPotentialPlacementCount,
                            through: Balance.scavengerMinimumFindCount, by: -1) {
            if let positions = ScavengerPlacementSelection.select(
                from: candidates, count: count, clearance: effectiveClearance
            ) {
                fallbackPositions = positions
                break
            }
        }
        guard let fallbackPositions else {
            return .failure(.insufficientCandidates)
        }
        guard let state = outdoorWalkPlacementWorldState(closedBridge: true) else {
            return .failure(.map(.worldStateUnavailable))
        }
        scavengerPlacementProof = ScavengerPlacementProof(
            worldState: state, candidates: candidates, fallbackPositions: fallbackPositions,
            presentations: presentations, clearance: effectiveClearance, starts: starts,
            telephoneAvailable: false)
        retryBlockedScavengerHuntGenerationIfPossible()
        reconcileScavengerBoundary()
        return .success(())
    }

    func currentScavengerPlacementProof() -> ScavengerPlacementProof? {
        guard let proof = scavengerPlacementProof,
              let current = outdoorWalkPlacementWorldState(closedBridge: true),
              current == proof.worldState else { return nil }
        return proof
    }

    /// Installs transient shared geometry and the complete possible outdoor
    /// spawn set for the current world geometry. The integrating App must derive
    /// these from the same model it uses for walking, not candidate positions.
    /// Completeness is an integration attestation, not something GameCore can
    /// verify from rectangles alone. A failed installation clears an old map.
    ///
    /// Invalidate or reinstall whenever scene geometry or spawn behavior
    /// changes independently of World (including presentation settings).
    @discardableResult
    public func installOutdoorWalkMapForPlacement(
        _ map: OutdoorWalkMap,
        validSpawnPositions: [GridPoint]?,
        geometryCompleteness: OutdoorWalkInputCompleteness,
        spawnCompleteness: OutdoorWalkInputCompleteness
    ) -> Result<Void, OutdoorWalkPlacementError> {
        outdoorWalkPlacementMap = nil
        scavengerPlacementProof = nil
        let validated: OutdoorWalkMap
        switch map.validatingPlacementInputs(
            validSpawnPositions: validSpawnPositions,
            geometryCompleteness: geometryCompleteness,
            spawnCompleteness: spawnCompleteness
        ) {
        case .success(let value): validated = value
        case .failure(let error): return .failure(error)
        }
        guard let state = outdoorWalkPlacementWorldState() else {
            return .failure(.worldStateUnavailable)
        }
        outdoorWalkPlacementMap = (validated, state)
        return .success(())
    }

    /// Discards non-persisted geometry when the shared scene inputs change.
    public func invalidateOutdoorWalkMapForPlacement() {
        outdoorWalkPlacementMap = nil
        scavengerPlacementProof = nil
    }

    /// Returns only candidates proven against every declared spawn and the
    /// installed geometry. This query does not advance RNG or mutate World;
    /// future generation can sample its stable y/x order using saved RNG.
    public func outdoorWalkSafePlacementCandidates(
        clearance: Double, maximumCandidateCells: Int, maximumVisitedCellsPerRoute: Int
    ) -> Result<[GridPoint], OutdoorWalkPlacementError> {
        guard let installed = outdoorWalkPlacementMap else { return .failure(.mapNotInstalled) }
        guard let state = outdoorWalkPlacementWorldState() else { return .failure(.worldStateUnavailable) }
        guard state == installed.worldState else { return .failure(.staleWorldState) }
        return installed.map.safePlacementCandidates(
            clearance: clearance, maximumCandidateCells: maximumCandidateCells,
            maximumVisitedCellsPerRoute: maximumVisitedCellsPerRoute
        )
    }

    func outdoorWalkPlacementWorldState(closedBridge: Bool = false) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(OutdoorPlacementWorldGeometry(world, closedBridge: closedBridge))
    }
}

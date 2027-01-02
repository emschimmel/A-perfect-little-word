import Foundation
import GameCore
import Testing
@testable import APerfectLittleWorld

struct WalkBusRouteTests {
    @MainActor @Test func markersUseSnapshotNamesPositionsAndLocalizedFallbacks() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.houses[0].name = "Huis 123"
        snapshot.buildings[0].name = nil
        let suite = "WalkBusRouteTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        for language in Preferences.Language.allCases {
            preferences.language = language
            let markers = WalkBusMapPresentation.markers(snapshot: snapshot, preferences: preferences)
            let house = try #require(markers.first { $0.id == "house:\(snapshot.houses[0].id)" })
            #expect(house.name == "Huis 123")
            #expect(house.position == snapshot.houses[0].position)
            #expect(house.symbol == DetailPresentation.buildingIcon(.house))
            let building = try #require(markers.first { $0.id == "building:\(snapshot.buildings[0].id)" })
            #expect(building.name == preferences.text(AppLocalization.PresentationKeys.buildingType(snapshot.buildings[0].type)))
            #expect(building.symbol == DetailPresentation.buildingIcon(snapshot.buildings[0].type))
            #expect(markers.contains { $0.id == "castle" && $0.name == snapshot.castle.name })
            #expect(Set(markers.map(\.id)).count == markers.count)
        }
        snapshot.buildings[0].name = "Werkplaats"
        #expect(WalkBusMapPresentation.markers(snapshot: snapshot, preferences: preferences)
            .first { $0.id == "building:\(snapshot.buildings[0].id)" }?.name == "Werkplaats")
    }

    @Test func pointsIncludeEveryRoadRouteStopAndBuilding() {
        var snapshot = MockWorldSnapshot.make()
        let road = GridPoint(x: -99, y: 7)
        let route = GridPoint(x: 12, y: 90)
        let stop = GridPoint(x: 41, y: 42)
        snapshot.roads.append(road)
        #expect(WalkBusMapPresentation.roads(snapshot: snapshot) == snapshot.roads)
        let points = WalkBusMapPresentation.points(snapshot: snapshot, route: [route], stops: [stop])
        for point in snapshot.roads + [route, stop, snapshot.castle.position] +
            snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) {
            #expect(points.contains(point))
        }
    }

    @Test func viewportZoomsCentersOriginAndPansAllPointsTogether() {
        let start = GridPoint(x: 0, y: 0)
        let end = GridPoint(x: 100, y: 100)
        let size = CGSize(width: 500, height: 420)
        let base = WalkBusMapViewport(points: [start, end], focus: start, size: size, pan: .zero)
        #expect(base.scale >= WalkBusMapMarkerLayout.minimumCellSize)
        #expect(base.point(start) == CGPoint(x: 250, y: 210))
        let pan = WalkBusMapViewport.add(CGSize(width: 20, height: -30), CGSize(width: -5, height: 7))
        let moved = WalkBusMapViewport(points: [start, end], focus: start, size: size, pan: pan)
        for point in [start, end] {
            #expect(moved.point(point).x - base.point(point).x == 15)
            #expect(moved.point(point).y - base.point(point).y == -23)
        }
        #expect(moved.scale == base.scale)
        let empty = WalkBusMapViewport(points: [], focus: nil, size: .zero, pan: .zero)
        #expect(empty.scale.isFinite && empty.point(start).x.isFinite)
        #expect(empty.scale <= 96)
    }

    @Test func adjacentIconAndLabelBoundsStaySeparateAtMinimumScaleAndWhenPanned() {
        let cells = (0...2).flatMap { y in (0...2).map { x in GridPoint(x: x, y: y) } }
        let far = GridPoint(x: 100, y: 100)
        for pan in [CGSize.zero, CGSize(width: 23, height: -19)] {
            let viewport = WalkBusMapViewport(points: cells + [far], focus: cells[0],
                                              size: CGSize(width: 500, height: 420), pan: pan)
            #expect(viewport.scale == WalkBusMapMarkerLayout.minimumCellSize)
            let bounds = cells.map { cell in
                let point = viewport.point(cell)
                return [WalkBusMapMarkerLayout.iconRect(at: point),
                        WalkBusMapMarkerLayout.labelRect(at: point)]
            }
            for first in bounds.indices {
                for second in bounds.indices where second > first {
                    for a in bounds[first] {
                        for b in bounds[second] {
                            #expect(!a.intersects(b))
                        }
                    }
                }
            }
            #expect(WalkBusMapMarkerLayout.labelWidth > WalkBusMapMarkerLayout.iconSize * 2)
        }
    }

    @Test func popupRetainsStopSelectionButNotInteriorAction() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/APerfectLittleWorld/Features/WalkAround/WalkBusRoute.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        #expect(text.contains("choose(stop.buildingID)"))
        #expect(text.contains("guard !isDragging else { return }"))
        #expect(text.contains(".disabled(isOrigin)"))
        #expect(!text.contains("showRideInterior"))
        #expect(!text.contains("WalkBusRideScene("))
    }
}

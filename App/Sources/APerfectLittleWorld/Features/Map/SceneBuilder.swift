import AppKit
import SceneKit
import GameCore

enum SeasonalScenery {
    static func isDecoration(_ node: SCNNode) -> Bool {
        ["weatherFootprint", "weatherPuddle", "weatherSplash", "weatherSnowball",
         "springWildflower", "autumnWindLeaf", "skyBalloon", FairStationDecoration.nodeName].contains(node.name ?? "")
    }

    static func showsFeastDecorations(_ snapshot: WorldSnapshot) -> Bool {
        snapshot.feast?.decorationsAndMusicActive == true
    }

    /// Decorative sky balloons: only in clear/good weather.
    /// Visual-only ambient detail; no simulation state or save data.
    static func showsSkyBalloons(_ snapshot: WorldSnapshot) -> Bool {
        snapshot.season.weather == .sunny || snapshot.season.weather == .heatwave
    }
}

struct SceneBuilder {
    private static let castleMoatRadius: Float = 1.75
    private static let castleMoatRadiusX: Float = 1.85
    let snapshot: WorldSnapshot
    let style: VisualStyle
    var telephoneBoothPositions: [TelephoneBoothPosition]? = nil
    var language: Preferences.Language = .defaultLanguage
    var railConnection: LANRailConnection? = nil
    private let scene = SCNScene()

    func build() -> SCNScene {
        let root = scene.rootNode
        let railPlacements = railConnection?.placements() ?? []
        // Search objects are snapshot-owned, not newly generated scenery.
        for item in snapshot.scavengerHunt?.searchItems ?? [] where !item.isCollected && item.buildingID == nil {
            guard let position = item.position else { continue }
            let marker = ScavengerSearchPresentationCatalog.marker(for: item)
            marker.position = SCNVector3(CGFloat(position.x), 0, CGFloat(position.y))
            root.addChildNode(marker)
        }
        var cells = snapshot.roads + snapshot.squareCells + snapshot.squareFootpaths +
            snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) +
            snapshot.gatherables.map(\.position) +
            (snapshot.trainStation.map { [$0.position] } ?? []) + [snapshot.castle.position]
        for remotePlacement in railPlacements {
            cells += [
                remotePlacement.station,
                GridPoint(x: remotePlacement.bounds.minX, y: remotePlacement.bounds.minY),
                GridPoint(x: remotePlacement.bounds.maxX, y: remotePlacement.bounds.maxY)
            ]
        }
        let xs = cells.map(\.x), zs = cells.map(\.y)
        let centerX = Float((xs.min() ?? 0) + (xs.max() ?? 10)) / 2
        let centerZ = Float((zs.min() ?? 0) + (zs.max() ?? 8)) / 2
        let sunlight = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        let castleX = Float(snapshot.castle.position.x), castleZ = Float(snapshot.castle.position.y)
        let ground = Palette.ground(snapshot.season)
        let pondX = castleX - 12
        let pondZ = castleZ + 12
        let pondOpeningRadiusX: Float = 3.2
        let pondOpeningRadiusZ: Float = 1.8
        let radiusX = Self.castleMoatRadiusX
        let radiusZ = Self.castleMoatRadius
        let extent: Float = 1500
        for (width, depth, x, z): (Float, Float, Float, Float) in [
            (extent - radiusX, extent * 2, castleX - (extent + radiusX) / 2, castleZ),
            (extent - radiusX, extent * 2, castleX + (extent + radiusX) / 2, castleZ),
            (radiusX * 2, extent - radiusZ, castleX, castleZ - (extent + radiusZ) / 2),
            (radiusX * 2, extent - radiusZ, castleX, castleZ + (extent + radiusZ) / 2)
        ] {
            let minX = x - width / 2, maxX = x + width / 2
            let minZ = z - depth / 2, maxZ = z + depth / 2
            if minX < pondX - pondOpeningRadiusX, maxX > pondX + pondOpeningRadiusX,
               minZ < pondZ - pondOpeningRadiusZ, maxZ > pondZ + pondOpeningRadiusZ {
                groundAroundWater(root, minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ,
                                 pondX: pondX, pondZ: pondZ,
                                 radiusX: pondOpeningRadiusX, radiusZ: pondOpeningRadiusZ,
                                 color: ground)
            } else {
                box(root, CGFloat(width), 0.1, CGFloat(depth), x, -0.07, z, ground).name = "ground"
            }
        }
        groundAroundWater(root, minX: castleX - radiusX, maxX: castleX + radiusX,
                          minZ: castleZ - radiusZ, maxZ: castleZ + radiusZ,
                          pondX: castleX, pondZ: castleZ, radiusX: radiusX, radiusZ: radiusZ,
                          color: ground)
        box(root, CGFloat(radiusX * 2), 0.1, CGFloat(radiusZ * 2), castleX, -0.19, castleZ, ground).name = "moatGround"
        let square = Set(snapshot.squareCells)
        let roadCells = Set(snapshot.roads)
        func isNearMoat(_ cell: GridPoint) -> Bool {
            let dx = abs(Float(cell.x) - castleX)
            let dz = abs(Float(cell.y) - castleZ)
            return hypot(max(0, dx - 0.5) / radiusX, max(0, dz - 0.5) / radiusZ) < 1
        }
        let sidewalkCells = Set(snapshot.roads.filter { !square.contains($0) && !isNearMoat($0) })
        let ordinaryRoads = Set(roadCells.filter { !square.contains($0) && !isNearMoat($0) })
        roadPavement(root, cells: ordinaryRoads,
                     color: snapshot.season.hasSnowCover ? "#cbd2d3" : "#45494d")
        for cell in Set(snapshot.roads + snapshot.squareCells).sorted(by: {
            $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
        }) {
            let isSquare = square.contains(cell)
            let color = snapshot.season.hasSnowCover ? (isSquare ? "#d8e1e2" : "#cbd2d3") : (isSquare ? "#b7b0a4" : "#45494d")
            let nearMoat = isNearMoat(cell)
            if !isSquare && !nearMoat {
                continue
            }
            let tile = nearMoat
                ? roadAroundMoat(root, cell: cell, castleX: castleX, castleZ: castleZ, color: Palette.color(color))
                : box(root, 1, 0.035, 1, Float(cell.x), 0.01, Float(cell.y), Palette.color(color))
            tile.name = isSquare ? "square" : "road"
            if isSquare && !nearMoat {
                for i: Float in [-0.25, 0.25] {
                    box(tile, 0.97, 0.008, 0.02, 0, 0.023, i, Palette.color(snapshot.season.hasSnowCover ? "#c7d1d1" : "#918a7f"))
                    box(tile, 0.02, 0.008, 0.97, i, 0.023, 0, Palette.color(snapshot.season.hasSnowCover ? "#c7d1d1" : "#918a7f"))
                }
            }
        }
        for cell in snapshot.squareFootpaths {
            let horizontal = square.contains { $0.y == cell.y && abs($0.x - cell.x) == 1 }
            let path = box(root, horizontal ? 1 : 0.3, 0.025, horizontal ? 0.3 : 1,
                           Float(cell.x), 0.012, Float(cell.y),
                           Palette.color(snapshot.season.hasSnowCover ? "#d8e1e2" : "#b7b0a4"))
            path.name = "squareFootpath"
        }
        var sidewalkRoads = roadCells
        if let service = snapshot.busService {
            sidewalkRoads.insert(service.station)
            let dx = service.station.x - service.stationRoad.x
            let dy = service.station.y - service.stationRoad.y
            for side in [-1, 1] {
                var adjacentRoad = service.stationRoad
                adjacentRoad.x += dy * side
                adjacentRoad.y -= dx * side
                guard roadCells.contains(adjacentRoad) else { continue }
                var adjacentStation = service.station
                adjacentStation.x += dy * side
                adjacentStation.y -= dx * side
                sidewalkRoads.insert(adjacentStation)
            }
        }
        roadSidewalks(root, cells: sidewalkCells, roads: sidewalkRoads)
        castleMoat(root, x: castleX, z: castleZ)
        castle(root, x: castleX, z: castleZ, light: sunlight)
        // Drawbridge: hinged at the hilltop edge; lowered, its deck top runs
        // from the hill path surface down onto the bank road (DrawbridgeGeometry).
        let bridge = SCNNode()
        bridge.name = "drawbridge"
        bridge.position = SCNVector3(castleX, Float(DrawbridgeGeometry.hingeHeight),
                                     castleZ + Float(DrawbridgeGeometry.hingeOffset))
        root.addChildNode(bridge)
        let deckLength = DrawbridgeGeometry.length
        box(bridge, DrawbridgeGeometry.deckWidth, DrawbridgeGeometry.deckThickness, deckLength,
            0, 0, Float(deckLength / 2), Palette.color("#a77a4e"))
        bridge.eulerAngles.x = DrawbridgeGeometry.angle(for: snapshot.castle.bridge)
        bridgeLever(root, x: castleX + 0.58, y: 0.25, z: castleZ + 0.55,
                    side: "castle", bridgeOpen: snapshot.castle.bridge == .opening ||
                        snapshot.castle.bridge == .open)
        bridgeLever(root, x: castleX + 0.58, y: 0,
                    z: castleZ + Float(DrawbridgeGeometry.bankOffset + 0.08),
                    side: "bank", bridgeOpen: snapshot.castle.bridge == .opening ||
                        snapshot.castle.bridge == .open)
        // A flat approach crosses the hilltop from the door to the hinge.
        let approachColor = Palette.color(snapshot.season.hasSnowCover ? "#e5e9e7" : "#c5a77d")
        box(root, DrawbridgeGeometry.deckWidth, 0.008, 0.42,
            castleX, 0.254, castleZ + 0.75, approachColor).name = "castleHillPath"
        // Keep this decorative pond anchored to the fixed castle position.
        // Gatherable replenishment and later village growth must not move it;
        // it remains presentation-only geometry, with no gameplay obstacle.
        let pondGroup = SCNNode()
        pondGroup.name = "pondGroup"
        root.addChildNode(pondGroup)
        let bed = SCNNode(geometry: SCNCylinder(radius: 2.2, height: 0.05))
        bed.geometry?.firstMaterial?.diffuse.contents = Palette.color("#594b3b")
        bed.scale = SCNVector3(1.35, 1, 0.75); bed.position = SCNVector3(pondX, -0.095, pondZ)
        bed.name = "pondBed"; pondGroup.addChildNode(bed)
        let rim = SCNNode(geometry: SCNTorus(ringRadius: 2.2, pipeRadius: 0.12))
        rim.geometry?.firstMaterial?.diffuse.contents = Palette.color("#819b84")
        rim.scale = SCNVector3(1.35, 1, 0.75); rim.position = SCNVector3(pondX, -0.14, pondZ)
        rim.name = "pondRim"; pondGroup.addChildNode(rim)
        let pond = SCNNode(geometry: SCNCylinder(radius: 2.2, height: 0.02))
        pond.geometry?.firstMaterial?.diffuse.contents = Palette.color(snapshot.season.isPondFrozen ? "#d4eef4" : "#279fc4")
        if !snapshot.season.isPondFrozen {
            pond.geometry?.firstMaterial?.transparency = 0.28
            pond.geometry?.firstMaterial?.writesToDepthBuffer = false
            pond.geometry?.firstMaterial?.specular.contents = Palette.color("#d5f5ff")
            pond.geometry?.firstMaterial?.shininess = 0.7
        }
        pond.scale = SCNVector3(1.35, 1, 0.75); pond.position = SCNVector3(pondX, -0.06, pondZ)
        pond.name = "pond"; pondGroup.addChildNode(pond)
        pondReeds(pondGroup, x: pondX, z: pondZ)
        if !snapshot.season.isPondFrozen {
            pondFish(pondGroup, x: pondX, z: pondZ)
            pondDucks(pondGroup, x: pondX, z: pondZ)
            if snapshot.season.hasPondSwimmers {
                for (index, point) in [(-0.75 as Float, 0.45 as Float), (0.55, -0.35), (0.95, 0.7)].enumerated() {
                    let ripple = SCNCylinder(radius: 0.22, height: 0.012)
                    ripple.firstMaterial?.diffuse.contents = Palette.color("#c6e8e8")
                    ripple.firstMaterial?.transparency = 0.72
                    let ring = SCNNode(geometry: ripple)
                    ring.name = "pondSwimmerRipple"
                    ring.scale = SCNVector3(1.35, 1, 0.75)
                    ring.position = SCNVector3(pondX + point.0, -0.045, pondZ + point.1)
                    ring.eulerAngles.y = CGFloat(index) * 0.35
                    pondGroup.addChildNode(ring)
                }
            }
        } else {
            for i in 0..<3 {
                let crack = box(pondGroup, 0.7, 0.02, 0.025, pondX - 1.0 + Float(i) * 0.7, -0.045, pondZ, Palette.color("#ffffff"))
                crack.eulerAngles.y = CGFloat(i) * 0.4
            }
            frozenPondSkatingMarks(pondGroup, x: pondX, z: pondZ)
        }
        if snapshot.season.hasSnowCover {
            winterActivityVignette(root, x: castleX + 10, z: castleZ + 7)
        }
        for house in snapshot.houses {
            building(root, position: house.position, name: "house:\(house.id)", appearance: house.appearance,
                     type: .house, light: sunlight, buildingID: house.id, displayName: house.name)
        }
        for item in snapshot.buildings {
            building(root, position: item.position, name: "building:\(item.id)", appearance: item.appearance,
                     type: item.type, light: sunlight, buildingID: item.id,
                     displayName: item.name.flatMap { $0.isEmpty ? nil : $0 }
                        ?? AppLocalization.string(AppLocalization.PresentationKeys.buildingType(item.type), language: language))
        }
        if let station = snapshot.trainStation {
            building(root, position: station.position, name: "trainStation:\(station.id)",
                     appearance: station.appearance, type: .house, light: sunlight,
                     displayName: AppLocalization.string("station.train.name", language: language),
                     selectable: false)
            if let stationNode = root.childNode(withName: "trainStation:\(station.id)", recursively: false) {
                let board = SCNNode()
                board.name = "trainStationBoard"
                board.position = SCNVector3(0.39, 0.72, 0.61)
                stationNode.addChildNode(board)
                box(board, 0.34, 0.30, 0.04, 0, 0, 0, Palette.color("#72533a"))
                box(board, 0.29, 0.25, 0.02, 0, 0, 0.025, Palette.color("#e4ead7"))
                box(board, 0.23, 0.018, 0.02, 0, 0, 0.04, Palette.color("#496b9b"))
                for x: Float in [-0.10, 0, 0.10] {
                    box(board, 0.035, 0.035, 0.025, x, 0, 0.05, Palette.color("#b04739"))
                }
                if snapshot.fair?.isFairWeek == true {
                    stationNode.addChildNode(FairStationDecoration.make())
                }
            }
        }
        if let railConnection, !railPlacements.isEmpty {
            multiplayerRailLink(root, connection: railConnection, placements: railPlacements,
                                localStation: snapshot.trainStation,
                                light: sunlight, season: snapshot.season)
        }
        if let hotel = snapshot.hotel {
            hotelExterior(root, hotel: hotel, light: sunlight)
        }
        let boothPositions = telephoneBoothPositions ?? TelephoneBoothLayout.positions(in: snapshot)
        telephoneBooths(root, positions: boothPositions)
        let lampPositions = StreetLampLayout.positions(in: snapshot)
        streetLamps(root, positions: lampPositions, lit: sunlight < 0.1)
        var decorationOccupied = Set(snapshot.roads + snapshot.squareCells + snapshot.squareFootpaths +
            snapshot.castleClearance +
            snapshot.houses.map(\.position) +
                                     snapshot.buildings.map(\.position) +
                                     snapshot.gatherables.map(\.position) + snapshot.meadows.map(\.position) +
                                     (snapshot.trainStation.map { [$0.position] } ?? []) +
                                     [snapshot.castle.position])
        for meadow in snapshot.meadows {
            let (approachY, overflow) = meadow.position.y.addingReportingOverflow(1)
            if !overflow {
                decorationOccupied.insert(GridPoint(x: meadow.position.x, y: approachY))
            }
        }
        if let hotel = snapshot.hotel { decorationOccupied.insert(hotel.position) }
        for booth in boothPositions {
            var adjacent = booth.road
            adjacent.x += booth.offsetX
            adjacent.y += booth.offsetY
            decorationOccupied.insert(adjacent)
        }

        if let site = FairSiteScenery.site(in: snapshot) {
            root.addChildNode(FairSiteScenery.make(snapshot: snapshot, site: site))
            for dy in 0..<site.depth {
                for dx in 0..<site.width {
                    let (x, ox) = site.origin.x.addingReportingOverflow(dx)
                    let (y, oy) = site.origin.y.addingReportingOverflow(dy)
                    if !ox && !oy { decorationOccupied.insert(GridPoint(x: x, y: y)) }
                }
            }
            decorationOccupied.formUnion(FairSiteScenery.entranceApproachCells(site))
        }
        busStation(root, occupied: &decorationOccupied)
        feastDecorations(root, occupied: &decorationOccupied)
        festivalFireworks(root)
        skyBalloons(root)
        bannerBalloon(root)
        funnyFlyer(root)
        feastStalls(root, occupied: &decorationOccupied)
        busStops(root)
        houseGardens(root, occupied: &decorationOccupied)
        schoolPlayground(root, occupied: &decorationOccupied)
        parks(root, occupied: &decorationOccupied)
        meadows(root)
        villageDecorations(root, occupied: &decorationOccupied)
        gatherableObjects(root)
        for worker in snapshot.workers where !worker.isDead {
            if let position = worker.position { villager(root, worker: worker, position: position) }
        }
        if let position = snapshot.feast?.queenPosition ?? snapshot.castle.queenPosition {
            let queen = SCNNode(); queen.name = "queen"
            queen.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(queen)
            let selectable = SCNNode(); selectable.name = "villagerDirection"; queen.addChildNode(selectable)
            selectable.scale = SCNVector3(0.4, 0.4, 0.4)
            let hitTarget = SCNNode(); hitTarget.name = "select:__queen__"; selectable.addChildNode(hitTarget)
            cylinder(hitTarget, 0.2, 0.55, 0, 0.28, 0, Palette.color("#9b4aaf"))
            let head = SCNNode(geometry: SCNSphere(radius: 0.19))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f2c9a2")
            head.position = SCNVector3(0, 0.74, 0); hitTarget.addChildNode(head)
            cylinder(hitTarget, 0.16, 0.09, 0, 0.94, 0, Palette.color("#e5b94c"))
        }
        if let position = snapshot.feast?.jesterPosition {
            feastJester(root, position: position)
        }
        if let position = RoyalCarriageVisual.mapPosition(for: snapshot.castle) {
            let carriage = SCNNode()
            carriage.name = "carriage"
            carriage.position = SCNVector3(Float(position.x), 0, Float(position.y))
            let model = RoyalCarriageVisual.make()
            model.name = "carriageDirection"
            model.scale = SCNVector3(1, 1, 1)
            carriage.addChildNode(model)
            let selectable = SCNNode()
            selectable.name = "select:__queen__"
            selectable.scale = SCNVector3(1, 1, 1)
            let hitArea = SCNCylinder(radius: 0.48, height: 0.9)
            hitArea.firstMaterial?.diffuse.contents = Palette.color("#d8ad40")
            hitArea.firstMaterial?.transparency = 0.001
            let hitNode = SCNNode(geometry: hitArea)
            hitNode.position.y = 0.45
            selectable.addChildNode(hitNode)
            carriage.addChildNode(selectable)
            root.addChildNode(carriage)
        }
        for animal in snapshot.animals {
            if let position = animal.position { animalFigure(root, animal: animal, position: position) }
        }
        WalkHitchingPostLayout.addPosts(to: root, snapshot: snapshot)
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = MapSceneView.initialZoom
        camera.zFar = 5000
        let cameraNode = SCNNode(); cameraNode.name = "mapCamera"; cameraNode.camera = camera
        cameraNode.position = SCNVector3(centerX + 18, 24, centerZ + 25)
        cameraNode.look(at: SCNVector3(centerX, 0, centerZ))
        root.addChildNode(cameraNode)
        weather(root, x: centerX, z: centerZ)
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
        Palette.apply(style: style, weather: snapshot.season.weather, to: scene)
        return scene
    }

    private func hotelExterior(_ root: SCNNode, hotel: VisitorHotelState, light: Double) {
        let group = SCNNode()
        group.name = "select:__hotel__"
        group.position = SCNVector3(Float(hotel.position.x), 0, Float(hotel.position.y))
        let dx = hotel.entranceRoad.x - hotel.position.x
        let dz = hotel.entranceRoad.y - hotel.position.y
        group.eulerAngles.y = atan2(CGFloat(dx), CGFloat(dz))
        group.scale = SCNVector3(0.64, 0.64, 0.64)
        root.addChildNode(group)
        let wall = Palette.color("#dfc5a0")
        let roofColor = Palette.color("#804639")
        let width: CGFloat = 1.15
        let bodyHeight: CGFloat = 1.77
        // Use the same two-floor wall, inset windows, roof and chimney as a house.
        fourSidedBuildingBody(group, width: width, depth: 1.1, wall: wall, light: light,
                              height: bodyHeight, bottom: 0.45, floors: 2)
        roof(group, radius: width * 0.82, height: 0.7, x: 0,
             y: Float(bodyHeight + 0.34), z: 0, color: roofColor)
        box(group, 0.16, 0.45, 0.16, -0.35, 1.54, -0.15, Palette.color("#976956"))
        themedDetails(group, type: .house, index: 4)
        box(group, 0.30, 0.70, 0.05, 0, 0.35, 0.59, Palette.color("#704731")).name = "hotelEntrance"
        if snapshot.season.hasSnowCover {
            roof(group, radius: width * 0.83, height: 0.72, x: 0,
                 y: Float(bodyHeight + 0.36), z: 0, color: Palette.color("#f0f7f7"))
        }
        nameplate(group, name: AppLocalization.string("hotel.name", language: language),
                  x: 0, y: 0.82, z: 0.64, width: 0.84, height: 0.18)
    }

    private func telephoneBooths(_ root: SCNNode, positions: [TelephoneBoothPosition]) {
        let frame = Palette.color("#9b3432")
        let glass = Palette.color("#c5e1e3")
        for position in positions {
            let booth = SCNNode()
            booth.name = "telephoneBooth:\(position.road.x):\(position.road.y)"
            booth.position = SCNVector3(Float(position.road.x) + Float(position.offsetX) *
                                         Float(PedestrianRouteProjection.sidewalkOffset),
                                        0, Float(position.road.y) + Float(position.offsetY) *
                                         Float(PedestrianRouteProjection.sidewalkOffset))
            let scale = WalkAvatar.height * 1.2 / 0.27
            booth.scale = SCNVector3(scale, scale, scale)
            booth.position.y = 0.0075 * scale
            root.addChildNode(booth)
            box(booth, 0.115, 0.015, 0.115, 0, 0, 0, frame)
            box(booth, 0.13, 0.025, 0.13, 0, 0.25, 0, frame)
            for x: Float in [-0.05, 0.05] {
                for z: Float in [-0.05, 0.05] {
                    box(booth, 0.015, 0.24, 0.015, x, 0.125, z, frame)
                }
            }

            let back = box(booth, 0.095, 0.16, 0.008, 0, 0.14, -0.05, glass)
            back.geometry?.firstMaterial?.transparency = 0.7
            for x: Float in [-0.05, 0.05] {
                let side = box(booth, 0.008, 0.16, 0.095, x, 0.14, 0, glass)
                side.geometry?.firstMaterial?.transparency = 0.7
            }
            box(booth, 0.095, 0.02, 0.012, 0, 0.225, 0.051, Palette.color("#f4e4cc"))
            booth.eulerAngles.y = atan2(CGFloat(-position.offsetX), CGFloat(-position.offsetY))
        }
    }

    private func streetLamps(_ root: SCNNode, positions: [SidewalkLocation], lit: Bool) {
        for position in positions {
            streetLamp(root,
                       x: Float(position.road.x) + Float(position.offsetX) *
                            Float(PedestrianRouteProjection.sidewalkOffset),
                       z: Float(position.road.y) + Float(position.offsetY) *
                            Float(PedestrianRouteProjection.sidewalkOffset),
                       lit: lit)
        }
    }

    private func parks(_ root: SCNNode, occupied: inout Set<GridPoint>) {
        let roads = snapshot.roads.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        let desiredCount = (snapshot.houses.count + 4) / 5
        var count = 0
        for road in roads where count < desiredCount {
            for (dx, dz) in [(0, -2), (2, 0), (0, 2), (-2, 0)] {
                var center = road
                center.x += dx
                center.y += dz
                var cells: [GridPoint] = []
                for x in -1...1 {
                    for z in -1...1 {
                        var cell = center
                        cell.x += x
                        cell.y += z
                        cells.append(cell)
                    }
                }
                guard cells.allSatisfy({ !occupied.contains($0) }),
                      abs(center.x - snapshot.castle.position.x) > 2 ||
                        abs(center.y - snapshot.castle.position.y) > 2 else { continue }
                occupied.formUnion(cells)
                let park = SCNNode()
                park.name = "walkPark:\(center.x):\(center.y)"
                park.position = SCNVector3(Float(center.x), 0, Float(center.y))
                root.addChildNode(park)
                let path = box(park, 1.8, 0.006, 0.34, 0, -0.016, 0, Palette.color("#d0c3a9"))
                path.name = "parkPath"
                for (index, z): (Int, Float) in [(0, -0.65), (1, 0.65)] {
                    let bench = SCNNode()
                    bench.name = "walkParkBench:\(center.x):\(center.y):\(index)"
                    bench.position = SCNVector3(0, 0, z)
                    if index == 1 { bench.eulerAngles.y = .pi }
                    park.addChildNode(bench)
                    box(bench, 0.55, 0.045, 0.19, 0, 0.13, 0, Palette.color("#b48152")).name = "walkSeatSurface"
                    box(bench, 0.55, 0.21, 0.045, 0, 0.25, -0.075, Palette.color("#a37045"))
                    for x: Float in [-0.2, 0.2] {
                        box(bench, 0.05, 0.12, 0.05, x, 0.06, 0, Palette.color("#73543c"))
                    }
                }
                // Add water to alternate existing parks, without changing their
                // reserved cells, bench names, positions or seating interaction.
                if count.isMultiple(of: 2) {
                    parkPond(park)
                }
                for x: Float in [-1, 1] {
                    for z: Float in [-1, 1] {
                        let shrub = SCNNode(geometry: SCNSphere(radius: 0.16))
                        shrub.name = "parkShrub"
                        shrub.position = SCNVector3(x, 0.16, z)
                        shrub.geometry?.firstMaterial?.diffuse.contents = Palette.foliage(snapshot.season, index: count)
                        park.addChildNode(shrub)
                        let flower = SCNNode(geometry: SCNSphere(radius: 0.045))
                        flower.position = SCNVector3(x + 0.18, 0.08, z)
                        flower.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e68ca6")
                        park.addChildNode(flower)
                    }
                }
                count += 1
                break
            }
        }
    }

    private func funnyFlyer(_ root: SCNNode) {
        guard SeasonalScenery.showsSkyBalloons(snapshot) else { return } // sunny/good weather, visual-only
        let cells = snapshot.roads + snapshot.houses.map(\.position) + snapshot.buildings.map(\.position)
        let xs = cells.map(\.x)
        let ys = cells.map(\.y)
        let minX = Float(xs.min() ?? 0)
        let maxX = Float(xs.max() ?? 10)
        let minY = Float(ys.min() ?? 0)
        let maxY = Float(ys.max() ?? 8)
        let centerX = (minX + maxX) / 2
        let centerZ = (minY + maxY) / 2

        let flyer = SCNNode()
        flyer.name = "funnyFlyer"
        flyer.position = SCNVector3(centerX, 5.5, centerZ)
        root.addChildNode(flyer)

        let body = SCNNode(geometry: SCNSphere(radius: 0.18))
        body.scale = SCNVector3(1.2, 0.9, 1.4)
        body.geometry?.firstMaterial?.diffuse.contents = Palette.color("#7fd7ff")
        flyer.addChildNode(body)
        let wingL = SCNNode(geometry: SCNBox(width: 0.45, height: 0.02, length: 0.18, chamferRadius: 0.01))
        wingL.position = SCNVector3(-0.25, 0.05, 0)
        wingL.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffd36a")
        flyer.addChildNode(wingL)
        let wingR = SCNNode(geometry: SCNBox(width: 0.45, height: 0.02, length: 0.18, chamferRadius: 0.01))
        wingR.position = SCNVector3(0.25, 0.05, 0)
        wingR.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffd36a")
        flyer.addChildNode(wingR)
        let beak = SCNNode(geometry: SCNCone(topRadius: 0.01, bottomRadius: 0.04, height: 0.1))
        beak.position = SCNVector3(0, 0, 0.24)
        beak.eulerAngles.x = .pi / 2
        beak.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ff9b5e")
        flyer.addChildNode(beak)

        // Inspired by OpenSC2K moving/maxis_man.rs: roam around targets in a loop; visual-only.
        let loop = SCNAction.repeatForever(.sequence([
            .group([.moveBy(x: 2.5, y: 0.2, z: 1.5, duration: 3.0), .rotateTo(x: 0, y: 0.4, z: 0, duration: 0.4)]),
            .group([.moveBy(x: -1.0, y: -0.1, z: 2.0, duration: 3.0), .rotateTo(x: 0, y: 2.2, z: 0, duration: 0.4)]),
            .group([.moveBy(x: -2.5, y: 0.1, z: -1.0, duration: 3.0), .rotateTo(x: 0, y: 3.8, z: 0, duration: 0.4)]),
            .group([.moveBy(x: 1.0, y: -0.2, z: -2.5, duration: 3.0), .rotateTo(x: 0, y: 5.4, z: 0, duration: 0.4)])
        ]))
        flyer.runAction(loop, forKey: "funnyFlyerRoam")
        let flap = SCNAction.sequence([
            .rotateBy(x: 0, y: 0, z: 0.25, duration: 0.18),
            .rotateBy(x: 0, y: 0, z: -0.5, duration: 0.36),
            .rotateBy(x: 0, y: 0, z: 0.25, duration: 0.18)
        ])
        wingL.runAction(.repeatForever(flap), forKey: "flap")
        let flapR = SCNAction.sequence([
            .rotateBy(x: 0, y: 0, z: -0.25, duration: 0.18),
            .rotateBy(x: 0, y: 0, z: 0.5, duration: 0.36),
            .rotateBy(x: 0, y: 0, z: -0.25, duration: 0.18)
        ])
        wingR.runAction(.repeatForever(flapR), forKey: "flap")
    }

    private func bannerBalloon(_ root: SCNNode) {
        let feastActive = SeasonalScenery.showsFeastDecorations(snapshot)
        let fairOpen = snapshot.fair?.isOpen == true
        guard feastActive || fairOpen else { return }

        let cells = snapshot.roads + snapshot.houses.map(\.position) + snapshot.buildings.map(\.position)
        let xs = cells.map(\.x)
        let ys = cells.map(\.y)
        let minX = Float(xs.min() ?? 0)
        let maxX = Float(xs.max() ?? 10)
        let minY = Float(ys.min() ?? 0)
        let maxY = Float(ys.max() ?? 8)
        let centerZ = (minY + maxY) / 2

        let node = SCNNode()
        node.name = "skyBalloon"
        node.position = SCNVector3(minX - 2, 6.2, centerZ)
        root.addChildNode(node)

        let body = SCNNode()
        body.name = "skyBalloon"
        node.addChildNode(body)

        let balloon = SCNNode(geometry: SCNSphere(radius: 0.34))
        balloon.name = "skyBalloon"
        balloon.scale = SCNVector3(1.0, 1.15, 1.0)
        balloon.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ff7ab6")
        balloon.geometry?.firstMaterial?.emission.contents = Palette.color("#ff7ab6").withAlphaComponent(0.08)
        body.addChildNode(balloon)

        let basket = SCNNode(geometry: SCNBox(width: 0.12, height: 0.09, length: 0.12, chamferRadius: 0.01))
        basket.name = "skyBalloon"
        basket.position = SCNVector3(0, -0.45, 0)
        basket.geometry?.firstMaterial?.diffuse.contents = Palette.color("#9a6a45")
        body.addChildNode(basket)

        let banner = SCNNode(geometry: SCNBox(width: 1.2, height: 0.35, length: 0.02, chamferRadius: 0.01))
        banner.name = "skyBalloon"
        banner.position = SCNVector3(-1.1, -0.15, 0)
        banner.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff4b8")
        body.addChildNode(banner)

        let bannerLine = SCNNode(geometry: SCNCylinder(radius: 0.008, height: 0.8))
        bannerLine.name = "skyBalloon"
        bannerLine.position = SCNVector3(-0.45, -0.2, 0)
        bannerLine.eulerAngles.z = .pi / 2
        bannerLine.geometry?.firstMaterial?.diffuse.contents = Palette.color("#d8ccb8")
        body.addChildNode(bannerLine)

        let distance = (maxX - minX) + 8
        let fly = SCNAction.moveBy(x: CGFloat(distance), y: 0, z: 0.8, duration: 40)
        let reset = SCNAction.moveBy(x: CGFloat(-distance), y: 0, z: -0.8, duration: 0)
        node.runAction(.repeatForever(.sequence([fly, reset])), forKey: "bannerBalloonFly")
        let bob = SCNAction.sequence([
            .moveBy(x: 0, y: 0.12, z: 0, duration: 2.2),
            .moveBy(x: 0, y: -0.12, z: 0, duration: 2.2)
        ])
        bob.timingMode = .easeInEaseOut
        body.runAction(.repeatForever(bob), forKey: "bannerBalloonBob")
    }

    private func festivalFireworks(_ root: SCNNode) {
        let feastActive = SeasonalScenery.showsFeastDecorations(snapshot)
        let fairOpen = snapshot.fair?.isOpen == true
        guard feastActive || fairOpen else { return }

        let cells = snapshot.roads + snapshot.houses.map(\.position) + snapshot.buildings.map(\.position)
        let xs = cells.map(\.x)
        let ys = cells.map(\.y)
        let centerX = Float(((xs.min() ?? 0) + (xs.max() ?? 10))) / 2
        let centerZ = Float(((ys.min() ?? 0) + (ys.max() ?? 8))) / 2

        let fireworks = SCNNode()
        fireworks.name = "festivalFireworks"
        root.addChildNode(fireworks)

        let colors = ["#ff5f6d", "#ffd166", "#7ae7ff", "#95f28f", "#ff9fe0", "#ffffff"]
        let positions: [(Float, Float, Float)] = [
            (centerX - 2.5, 4.8, centerZ - 1.5),
            (centerX + 2.0, 5.4, centerZ + 1.0),
            (centerX, 5.8, centerZ - 2.5),
            (centerX + 1.2, 6.1, centerZ - 0.5)
        ]

        for (index, pos) in positions.enumerated() {
            let color = Palette.color(colors[index % colors.count])
            let burst = SCNNode()
            burst.name = "festivalFireworks"
            burst.position = SCNVector3(pos.0, pos.1, pos.2)
            fireworks.addChildNode(burst)

            let delay = TimeInterval(index) * 0.9
            let wait = SCNAction.wait(duration: delay)
            let cycle = SCNAction.run { [weak burst] _ in
                guard let burst else { return }
                Self.makeFireworkBurst(in: burst, color: color)
            }
            let pause = SCNAction.wait(duration: 2.8)
            burst.runAction(.repeatForever(.sequence([wait, cycle, pause, .wait(duration: 1.2)])), forKey: "fireworkBurst")
        }
    }

    private static func makeFireworkBurst(in node: SCNNode, color: NSColor) {
        for direction in 0..<10 {
            let angle = (Float(direction) / 10.0) * .pi * 2
            let spark = SCNNode(geometry: SCNSphere(radius: 0.07))
            spark.geometry?.firstMaterial?.diffuse.contents = color
            spark.geometry?.firstMaterial?.emission.contents = color
            spark.position = SCNVector3(0, 0, 0)
            node.addChildNode(spark)

            let distance: Float = 0.9
            let dx = cos(angle) * distance
            let dy = sin(angle) * distance * 0.7
            let dz = sin(angle * 1.3) * 0.35
            let expand = SCNAction.moveBy(x: CGFloat(dx), y: CGFloat(dy), z: CGFloat(dz), duration: 0.9)
            expand.timingMode = .easeOut
            let fade = SCNAction.fadeOut(duration: 0.8)
            let group = SCNAction.group([expand, fade])
            let cleanup = SCNAction.removeFromParentNode()
            spark.runAction(.sequence([group, cleanup]))
        }
    }

    private func skyBalloons(_ root: SCNNode) {
        guard SeasonalScenery.showsSkyBalloons(snapshot) else { return }

        let cells = snapshot.roads + snapshot.houses.map(\.position) + snapshot.buildings.map(\.position)
        let xs = cells.map(\.x)
        let ys = cells.map(\.y)
        let minX = Float(xs.min() ?? 0)
        let maxX = Float(xs.max() ?? 10)
        let minY = Float(ys.min() ?? 0)
        let maxY = Float(ys.max() ?? 8)
        let spanX = max(8, maxX - minX + 4)
        let spanY = max(6, maxY - minY + 4)

        // Deterministic visual placement from snapshot time and castle position.
        // Movement pattern inspired by OpenSC2K moving-things motion (directional drift).
        let progress = snapshot.dayProgress.isFinite ? min(1, max(0, snapshot.dayProgress)) : 0
        let minute = min(1439, Int(progress * 1440))
        let period = WorldCalendar.periodIndex(day: snapshot.day, minute: minute)
        let colors = ["#ff6f91", "#6fd3ff", "#ffe066", "#8ee38a", "#ffb45e", "#c89cff"]
        let count = 3

        let container = SCNNode()
        container.name = "skyBalloons"
        root.addChildNode(container)

        for index in 0..<count {
            let seed = ((snapshot.castle.position.x &* 31 &+ snapshot.castle.position.y &* 17
                         &+ snapshot.day &* 31 &+ index &* 17 &+ period &* 13) & Int.max) % 1_000_000
            let lane = Float((seed % 100)) / 100.0
            let laneY = Float(((seed / 100) % 100)) / 100.0
            let startX = minX - spanX * 0.35 + lane * spanX * 1.7
            let startZ = minY - spanY * 0.20 + laneY * spanY * 1.4
            let height: Float = 4.8 + Float(index) * 0.55 + Float((seed / 7) % 5) * 0.08
            let color = colors[(abs(seed) + index) % colors.count]

            let balloon = SCNNode()
            balloon.name = "skyBalloon"
            balloon.position = SCNVector3(startX, height, startZ)
            container.addChildNode(balloon)

            let body = SCNNode()
            body.name = "skyBalloon"
            balloon.addChildNode(body)

            let envelope = SCNNode(geometry: SCNSphere(radius: 0.42))
            envelope.name = "skyBalloon"
            envelope.position = SCNVector3(0, 0.42, 0)
            envelope.scale = SCNVector3(1.0, 1.18, 1.0)
            envelope.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
            envelope.geometry?.firstMaterial?.emission.contents = Palette.color(color).withAlphaComponent(0.08)
            body.addChildNode(envelope)

            let knot = SCNNode(geometry: SCNCone(topRadius: 0.04, bottomRadius: 0.11, height: 0.14))
            knot.name = "skyBalloon"
            knot.position = SCNVector3(0, -0.02, 0)
            knot.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e8d9c2")
            body.addChildNode(knot)

            let basket = SCNNode(geometry: SCNBox(width: 0.16, height: 0.12, length: 0.16, chamferRadius: 0.015))
            basket.name = "skyBalloon"
            basket.position = SCNVector3(0, -0.32, 0)
            basket.geometry?.firstMaterial?.diffuse.contents = Palette.color("#9a6a45")
            body.addChildNode(basket)

            for (dx, dz): (Float, Float) in [(-0.055, -0.055), (0.055, -0.055), (-0.055, 0.055), (0.055, 0.055)] {
                let rope = SCNNode(geometry: SCNCylinder(radius: 0.006, height: 0.28))
                rope.name = "skyBalloon"
                rope.position = SCNVector3(dx, -0.16, dz)
                rope.geometry?.firstMaterial?.diffuse.contents = Palette.color("#d8ccb8")
                body.addChildNode(rope)
            }

            // Slow drift across the village and gentle bobbing.
            // Drift pattern inspired by OpenSC2K moving-things motion (directional step over the map).
            let driftDistance = spanX * 0.55 + Float(index) * 0.8
            let driftSeconds = TimeInterval(55 + index * 12)
            let drift = SCNAction.moveBy(x: CGFloat(driftDistance), y: 0, z: CGFloat((index % 2 == 0 ? 0.35 : -0.25)), duration: driftSeconds)
            let reset = SCNAction.moveBy(x: CGFloat(-driftDistance), y: 0, z: CGFloat((index % 2 == 0 ? -0.35 : 0.25)), duration: 0)
            balloon.runAction(.repeatForever(.sequence([drift, reset])), forKey: "skyBalloonDrift")

            let bobUp = SCNAction.moveBy(x: 0, y: 0.12, z: 0, duration: 2.4 + Double(index) * 0.25)
            bobUp.timingMode = .easeInEaseOut
            let bobDown = SCNAction.moveBy(x: 0, y: -0.12, z: 0, duration: 2.4 + Double(index) * 0.25)
            bobDown.timingMode = .easeInEaseOut
            body.runAction(.repeatForever(.sequence([bobUp, bobDown])), forKey: "skyBalloonBob")
        }
    }

    private func feastDecorations(_ root: SCNNode, occupied: inout Set<GridPoint>) {
        guard SeasonalScenery.showsFeastDecorations(snapshot) else { return }
        let roads = snapshot.roads.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        guard !roads.isEmpty else { return }

        let decor = SCNNode()
        decor.name = "feastDecorations"
        root.addChildNode(decor)

        // Garlands / colored lights across a few road points.
        let anchors = Array(roads.prefix(8))
        for (index, road) in anchors.enumerated() {
            let pole = SCNNode(); pole.position = SCNVector3(Float(road.x) - 0.4, 0, Float(road.y) - 0.4); decor.addChildNode(pole)
            box(pole, 0.04, 0.9, 0.04, 0, 0.45, 0, Palette.color("#8a6a4a"))
            let bulbColors = ["#ff7a7a", "#ffd36a", "#7ad0ff", "#9dff9d", "#ff9fe0"]
            for i in 0..<5 {
                let bulb = SCNNode(geometry: SCNSphere(radius: 0.035))
                bulb.geometry?.firstMaterial?.diffuse.contents = Palette.color(bulbColors[(index + i) % bulbColors.count])
                bulb.geometry?.firstMaterial?.emission.contents = Palette.color(bulbColors[(index + i) % bulbColors.count])
                bulb.position = SCNVector3(Float(i) * 0.18, 0.85 - Float(i % 2) * 0.06, 0)
                pole.addChildNode(bulb)
            }
            if index % 2 == 0 {
                let balloonColors = ["#ff6f91", "#6fd3ff", "#ffe066"]
                for (b, color) in balloonColors.enumerated() {
                    let balloon = SCNNode(geometry: SCNSphere(radius: 0.09))
                    balloon.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
                    balloon.position = SCNVector3(0.05 + Float(b) * 0.08, 1.0 + Float(b) * 0.08, 0.05)
                    pole.addChildNode(balloon)
                    box(pole, 0.005, 0.25, 0.005, 0.05 + Float(b) * 0.08, 0.9 + Float(b) * 0.04, 0.05, Palette.color("#ddd8cf"))
                }
            }
        }

    }

    private func feastStalls(_ root: SCNNode, occupied: inout Set<GridPoint>) {
        guard let feast = snapshot.feast else { return }
        for stall in feast.stalls.sorted(by: { $0.id < $1.id }) {
            let point = stall.position
            let node = SCNNode()
            node.name = "feastStall:\(stall.id)"
            node.position = SCNVector3(Float(point.x), 0, Float(point.y))
            root.addChildNode(node)
            occupied.insert(point)

            let canopy = stall.isFoodStall ? "#a65b48" : "#c99b45"
            for x: Float in [-0.38, 0.38] {
                for z: Float in [-0.30, 0.30] {
                    box(node, 0.045, 1.05, 0.045, x, 0.525, z, Palette.color("#775b40"))
                }
            }
            box(node, 1.0, 0.08, 0.82, 0, 0.73, 0, Palette.color(canopy))
            box(node, 0.92, 0.36, 0.16, 0, 0.30, 0.24, Palette.color("#9b704b"))
            box(node, 0.98, 0.06, 0.18, 0, 0.50, 0.24, Palette.color("#d0ae7c"))

            if stall.isFoodStall {
                let colors = ["#d9b45a", "#9d3e35", "#79a75a"]
                for index in 0..<3 {
                    let basket = SCNNode(geometry: SCNSphere(radius: 0.12))
                    basket.name = "feastFoodDisplay"
                    basket.position = SCNVector3(-0.25 + Float(index) * 0.25, 0.61, 0.12)
                    basket.geometry?.firstMaterial?.diffuse.contents = Palette.color(colors[index])
                    node.addChildNode(basket)
                }
            } else {
                for index in 0..<min(max(0, stall.remaining), 3) {
                    let parcel = box(node, 0.18, 0.16, 0.16, -0.22 + Float(index) * 0.22,
                                    0.62, 0.12, Palette.color("#b58455"))
                    parcel.name = "feastGoodsDisplay"
                }
            }
        }
    }

    private func feastJester(_ root: SCNNode, position: GridPoint) {
        let jester = SCNNode()
        jester.name = "feastJester"
        jester.position = SCNVector3(Float(position.x), 0, Float(position.y))
        root.addChildNode(jester)
        cylinder(jester, 0.15, 0.54, 0, 0.30, 0, Palette.color("#6a4fa3"))
        let head = SCNNode(geometry: SCNSphere(radius: 0.17))
        head.position = SCNVector3(0, 0.70, 0)
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#edc19a")
        jester.addChildNode(head)
        for side: Float in [-1, 1] {
            let bell = SCNNode(geometry: SCNSphere(radius: 0.065))
            bell.position = SCNVector3(side * 0.17, 0.92, 0)
            bell.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e7bd46")
            jester.addChildNode(bell)
        }
    }

    private func busStation(_ root: SCNNode, occupied: inout Set<GridPoint>) {
        guard let service = snapshot.busService else { return }
        let center = service.station
        let dx = center.x - service.stationRoad.x
        let dz = center.y - service.stationRoad.y
        for offset in -1...1 {
            var cell = center
            cell.x -= dz * offset
            cell.y += dx * offset
            occupied.insert(cell)
        }

        let station = SCNNode()
        station.name = "busStation"
        station.position = SCNVector3(Float(center.x), 0, Float(center.y))
        station.eulerAngles.y = atan2(CGFloat(dx), CGFloat(dz))
        root.addChildNode(station)

        let roads = Set(snapshot.roads)
        var parallel = service.stationRoad
        parallel.x += dz
        parallel.y -= dx
        let parkingSide: Float = roads.contains(parallel) ? 1 : -1
        let shelterX = -parkingSide * 1.04

        // Continue the two lanes into the station rather than adding a bay
        // alongside the carriageway.
        let roadColor = snapshot.season.hasSnowCover ? "#cbd2d3" : "#45494d"
        box(station, 2.0, 0.03, 1.14, parkingSide * 0.5, 0.015, 0,
            Palette.color(roadColor)).name = "busStationParking"
        box(station, 0.85, 0.04, 1.2, shelterX, 0.02, 0, Palette.color("#cfc7b5")).name = "busStationPlatform"

        // Shelter
        let shelter = SCNNode()
        shelter.name = "busStopShelter"
        shelter.position = SCNVector3(shelterX, 0, -0.1)
        station.addChildNode(shelter)
        for (x, z): (Float, Float) in [(-0.35, -0.2), (0.35, -0.2), (-0.35, 0.2), (0.35, 0.2)] {
            box(shelter, 0.05, 0.55, 0.05, x, 0.275, z, Palette.color("#8a8f94"))
        }
        box(shelter, 0.82, 0.05, 0.5, 0, 0.58, 0, Palette.color("#9ea6ad")).name = "busShelterRoof"
        box(shelter, 0.72, 0.25, 0.03, 0, 0.38, -0.2, Palette.color("#dceef7")).name = "busShelterGlass"
        box(shelter, 0.5, 0.08, 0.18, 0, 0.18, 0.02, Palette.color("#7d5b42")).name = "busBenchSeat"
        box(shelter, 0.5, 0.18, 0.04, 0, 0.28, -0.07, Palette.color("#8a6648")).name = "busBenchBack"

        // Stop sign (clickable as station stop)
        let sign = SCNNode()
        sign.name = "busStop:0"
        sign.position = SCNVector3(shelterX, 0, 0.45)
        station.addChildNode(sign)
        box(sign, 0.04, 0.7, 0.04, 0, 0.35, 0, Palette.color("#8a8f94"))
        let signBoard = box(sign, 0.28, 0.18, 0.03, 0, 0.74, 0, Palette.color("#2f6fb0"))
        signBoard.name = "busStopBoard"
        let text = SCNText(string: "BUS", extrusionDepth: 0.01)
        text.font = NSFont.systemFont(ofSize: 0.08, weight: .bold)
        text.flatness = 0.2
        text.firstMaterial?.diffuse.contents = Palette.color("#f6fbff")
        let textNode = SCNNode(geometry: text)
        let (minV, maxV) = text.boundingBox
        let textWidth = maxV.x - minV.x
        let textHeight = maxV.y - minV.y
        textNode.scale = SCNVector3(0.7, 0.7, 0.7)
        textNode.position = SCNVector3(-textWidth * 0.35, 0.71 - textHeight * 0.35, 0.02)
        sign.addChildNode(textNode)

        busVehicle(root, service: service, index: 0)
        if let second = service.secondBus {
            var secondService = service
            secondService.position = second.position
            secondService.route = second.route
            secondService.routeProgress = second.routeProgress
            secondService.routeStepMinutes = second.routeStepMinutes
            secondService.waitingMinutes = second.waitingMinutes
            secondService.passengerIDs = second.passengerIDs
            busVehicle(root, service: secondService, index: 1)
        }
    }

    private func busVehicle(_ root: SCNNode, service: BusServiceView, index: Int) {
        let busRoot = SCNNode()
        busRoot.name = index == 0 ? "bus" : "bus:1"
        let parkedOffsetX = index == 1 && service.route.isEmpty && service.position == service.station
            ? -Float(service.station.y - service.stationRoad.y) * 0.5 : 0
        let parkedOffsetZ = index == 1 && service.route.isEmpty && service.position == service.station
            ? Float(service.station.x - service.stationRoad.x) * 0.5 : 0
        busRoot.position = SCNVector3(Float(service.position.x) + parkedOffsetX, 0.03,
                                      Float(service.position.y) + parkedOffsetZ)
        root.addChildNode(busRoot)
        let direction = SCNNode()
        direction.name = "busDirection"
        let stationNormalX = service.station.x - service.stationRoad.x
        let stationNormalZ = service.station.y - service.stationRoad.y
        direction.eulerAngles.y = atan2(CGFloat(stationNormalX), CGFloat(stationNormalZ))
        busRoot.addChildNode(direction)
        let bus = SCNNode()
        bus.name = "busModel"
        bus.eulerAngles.y = -.pi / 2
        direction.addChildNode(bus)

        // The window openings must not have an opaque body behind them.
        let bodyColor = Palette.color("#4f8fcb")
        box(bus, 1.05, 0.18, 0.52, 0, 0.22, 0, bodyColor).name = "busBody"
        box(bus, 1.05, 0.08, 0.52, 0, 0.59, 0, Palette.color("#e7f1f8")).name = "busRoof"
        box(bus, 1.07, 0.06, 0.54, 0, 0.13, 0, Palette.color("#3f6f9f")).name = "busSkirt"
        for x: Float in [-0.48, -0.23, -0.01, 0.21, 0.48] {
            for z: Float in [-0.24, 0.24] {
                box(bus, 0.05, 0.24, 0.04, x, 0.43, z, bodyColor).name = "busWindowPillar"
            }
        }
        func glass(_ node: SCNNode) {
            node.geometry?.firstMaterial?.transparency = 0.45
            node.geometry?.firstMaterial?.isDoubleSided = true
            node.geometry?.firstMaterial?.writesToDepthBuffer = false
        }
        // Seats and windows share the dimensions of the exterior shell.
        box(bus, 0.96, 0.03, 0.44, 0, 0.16, 0, Palette.color("#7b8a95")).name = "busInteriorFloor"
        for sx: Float in [-0.28, -0.06, 0.16] {
            for z: Float in [-0.12, 0.12] {
                box(bus, 0.14, 0.04, 0.16, sx, 0.23, z, Palette.color("#6f8fa8")).name = "busSeat"
                box(bus, 0.035, 0.20, 0.16, sx - 0.065, 0.33, z,
                    Palette.color("#597d9d")).name = "busSeatBack"
                box(bus, 0.04, 0.07, 0.04, sx, 0.18, z,
                    Palette.color("#535f68")).name = "busSeatSupport"
            }
        }
        for (x, width): (Float, CGFloat) in [(-0.355, 0.20), (-0.12, 0.17), (0.10, 0.17), (0.345, 0.22)] {
            for z: Float in [-0.26, 0.26] {
                let window = box(bus, width, 0.24, 0.008, x, 0.43, z, Palette.color("#cfe8f7"))
                window.name = "busWindow"
                glass(window)
            }
        }
        for (x, name): (Float, String) in [(0.525, "busWindshield"), (-0.525, "busRearWindow")] {
            let window = box(bus, 0.008, 0.24, 0.52, x, 0.43, 0, Palette.color("#d8eefb"))
            window.name = name
            glass(window)
        }
        box(bus, 0.02, 0.24, 0.02, 0.43, 0.43, 0.27, Palette.color("#7aa4c8")).name = "busDoorFrame"
        // Headlights / taillights
        for z: Float in [-0.16, 0.16] {
            box(bus, 0.015, 0.06, 0.08, 0.535, 0.20, z, Palette.color("#fff2a8")).name = "busHeadlight"
            box(bus, 0.015, 0.05, 0.07, -0.535, 0.20, z, Palette.color("#e06a5a")).name = "busTaillight"
        }
        // Wheels
        for (x, z): (Float, Float) in [(-0.32, 0.24), (0.32, 0.24), (-0.32, -0.24), (0.32, -0.24)] {
            let wheel = SCNNode(geometry: SCNCylinder(radius: 0.095, height: 0.06))
            wheel.geometry?.firstMaterial?.diffuse.contents = Palette.color("#2e2e2e")
            wheel.eulerAngles.x = .pi / 2
            wheel.position = SCNVector3(x, 0.095, z)
            bus.addChildNode(wheel)
            let hub = SCNNode(geometry: SCNCylinder(radius: 0.04, height: 0.062))
            hub.geometry?.firstMaterial?.diffuse.contents = Palette.color("#bfc7cf")
            hub.eulerAngles.x = .pi / 2
            hub.position = SCNVector3(x, 0.095, z)
            bus.addChildNode(hub)
        }

        // NPC driver (cosmetic, no identity).
        let driver = SCNNode()
        driver.name = "busDriver"
        driver.position = SCNVector3(0.34, 0.28, -0.10)
        bus.addChildNode(driver)
        let skin = Palette.color("#e8c39a")
        let uniform = Palette.color("#5f79a8")
        let dark = Palette.color("#3b4652")
        box(driver, 0.10, 0.14, 0.08, 0, 0.11, 0, uniform).name = "busDriverBody"
        box(driver, 0.04, 0.05, 0.10, -0.025, 0.02, 0.04, dark).name = "busDriverLeg"
        box(driver, 0.04, 0.05, 0.10, 0.025, 0.02, 0.04, dark).name = "busDriverLeg"
        box(driver, 0.03, 0.10, 0.03, -0.06, 0.11, 0.05, uniform).name = "busDriverArm"
        box(driver, 0.03, 0.10, 0.03, 0.06, 0.11, 0.05, uniform).name = "busDriverArm"
        let dHead = SCNNode(geometry: SCNSphere(radius: 0.045))
        dHead.geometry?.firstMaterial?.diffuse.contents = skin
        dHead.position = SCNVector3(0, 0.22, 0)
        driver.addChildNode(dHead)
        box(driver, 0.10, 0.02, 0.10, 0, 0.265, 0, dark).name = "busDriverCap"
        box(driver, 0.09, 0.05, 0.09, 0, 0.245, 0, dark).name = "busDriverCapTop"
        box(driver, 0.10, 0.015, 0.05, 0, 0.255, 0.04, dark).name = "busDriverCapBrim"
        let wheel = SCNNode(geometry: SCNTorus(ringRadius: 0.04, pipeRadius: 0.006))
        wheel.geometry?.firstMaterial?.diffuse.contents = dark
        wheel.position = SCNVector3(0, 0.12, 0.11)
        wheel.eulerAngles.x = .pi / 2
        driver.addChildNode(wheel)
        let visitorRiding: Bool = {
            if case .bus(let action) = snapshot.visitorAction {
                return action.phase == .riding && (action.busIndex ?? 0) == index
            }
            return false
        }()
        let workersByID = Dictionary(snapshot.workers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let residents = (service.passengerIDs ?? []).compactMap { workersByID[$0] }
        // A nil entry represents the visitor, not an anonymous resident.
        var passengers: [WorkerView?] = residents.map { Optional($0) }
        if visitorRiding { passengers.insert(nil, at: 0) }
        let passengerSeats: [SCNVector3] = [
            SCNVector3(-0.28, 0.32, -0.12), SCNVector3(-0.28, 0.32, 0.12),
            SCNVector3(-0.06, 0.32, -0.12), SCNVector3(-0.06, 0.32, 0.12),
            SCNVector3(0.16, 0.32, -0.12), SCNVector3(0.16, 0.32, 0.12)
        ]
        for (seat, worker) in passengers.prefix(passengerSeats.count).enumerated() {
            let passenger = SCNNode()
            passenger.name = worker.map { "busPassenger:\($0.id)" } ?? "busVisitor"
            passenger.position = passengerSeats[seat]
            bus.addChildNode(passenger)
            let head = SCNNode(geometry: SCNSphere(radius: 0.04))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color(worker.map { WorkerFigureAppearance.skinHex(for: $0) } ?? "#e8c39a")
            head.position.y = 0.10
            passenger.addChildNode(head)
            box(passenger, 0.07, 0.10, 0.06, 0, 0.035, 0,
                Palette.color(worker.map { WorkerFigureAppearance.clothingHex(for: $0) } ?? "#66819e"))
            if let worker {
                let scale = WorkerFigureAppearance.childScale(for: worker)
                passenger.scale = SCNVector3(scale, scale, scale)
                if let souvenir = worker.fairSouvenir {
                    let holder = SCNNode()
                    holder.scale = SCNVector3(0.18, 0.18, 0.18)
                    FairSouvenirScenery.add(to: holder, kind: souvenir, partyHatCenterY: 0.93)
                    passenger.addChildNode(holder)
                }
            }
        }
    }

    private func busStops(_ root: SCNNode) {
        for stop in snapshot.busService?.stops ?? [] {
            let sign = SCNNode()
            sign.name = "busStop:\(stop.buildingID)"
            sign.position = SCNVector3(
                Float(stop.road.x) + Float(stop.offsetX) * Float(PedestrianRouteProjection.sidewalkOffset),
                0,
                Float(stop.road.y) + Float(stop.offsetY) * Float(PedestrianRouteProjection.sidewalkOffset))
            root.addChildNode(sign)
            box(sign, 0.025, 0.42, 0.025, 0, 0.21, 0, Palette.color("#8a8f94"))
            box(sign, 0.18, 0.12, 0.025, 0, 0.44, 0, Palette.color("#2f6fb0"))
            box(sign, 0.11, 0.045, 0.008, 0, 0.45, 0.017, Palette.color("#f6fbff"))
            for x: Float in [-0.035, 0.035] {
                box(sign, 0.018, 0.018, 0.01, x, 0.42, 0.018, Palette.color("#263b4a"))
            }
            sign.eulerAngles.y = atan2(CGFloat(-stop.offsetX), CGFloat(-stop.offsetY))
        }
    }

    func buildMeadowScene(for meadow: MeadowView, unavailableHorseIDs: Set<ID> = []) -> SCNScene {
        let meadowScene = SCNScene()
        _ = Palette.configureLighting(scene: meadowScene, snapshot: snapshot, style: style)
        meadowScene.rootNode.addChildNode(meadowNode(meadow, unavailableHorseIDs: unavailableHorseIDs))

        let camera = SCNNode()
        camera.name = "meadowCamera"
        let lens = SCNCamera()
        lens.fieldOfView = 42
        lens.zNear = 0.01
        camera.camera = lens
        camera.position = SCNVector3(2.2, 1.9, 3.1)
        camera.look(at: SCNVector3(0, 0.2, 0))
        meadowScene.rootNode.addChildNode(camera)
        return meadowScene
    }

    private func meadows(_ root: SCNNode) {
        for meadow in snapshot.meadows {
            let selectable = SCNNode()
            selectable.name = "select:meadow:\(meadow.id)"
            selectable.position = SCNVector3(Float(meadow.position.x), 0, Float(meadow.position.y))
            selectable.addChildNode(meadowNode(meadow))
            root.addChildNode(selectable)
        }
    }

    private func meadowNode(_ meadow: MeadowView, unavailableHorseIDs: Set<ID> = []) -> SCNNode {
        let group = SCNNode()
        group.name = "walkMeadow:\(meadow.id)"

        // D-720: cow-farm meadow layout.
        box(group, 1.48, 0.12, 1.48, 0, 0.06, 0, Palette.color("#8a6a4d")).name = "meadowGround"
        box(group, 1.3, 0.06, 1.3, 0, 0.14, 0, Palette.color(snapshot.season.hasSnowCover ? "#d6e5dc" : "#91bd72")).name = "meadowGrass"
        for side: Float in [-0.66, 0.66] {
            for y: Float in [0.27, 0.43] {
                box(group, 0.055, 0.055, 1.32, side, y, 0, Palette.color("#b38c5d")).name = "meadowFenceRail"
                if side > 0 {
                    for x: Float in [-0.555, 0.555] {
                        box(group, 0.21, 0.055, 0.055, x, y, side, Palette.color("#b38c5d")).name = "meadowFenceRail"
                    }
                } else {
                    box(group, 1.32, 0.055, 0.055, 0, y, side, Palette.color("#b38c5d")).name = "meadowFenceRail"
                }
            }
            for along: Float in [-0.66, 0, 0.66] {
                box(group, 0.075, 0.38, 0.075, side, 0.34, along, Palette.color("#98724c")).name = "meadowFencePost"
                if along == 0 && side < 0 {
                    box(group, 0.075, 0.38, 0.075, along, 0.34, side, Palette.color("#98724c")).name = "meadowFencePost"
                }
            }
        }
        for x: Float in [-0.45, 0.45] {
            box(group, 0.075, 0.38, 0.075, x, 0.34, 0.66, Palette.color("#98724c")).name = "meadowFenceGatePost"
        }
        // Closed street-side gate between the gate posts.
        for y: Float in [0.27, 0.43] {
            box(group, 0.83, 0.055, 0.05, 0, y, 0.66, Palette.color("#8a6443")).name = "meadowFenceGate"
        }
        let brace = box(group, 0.88, 0.045, 0.04, 0, 0.35, 0.66, Palette.color("#8a6443"))
        brace.name = "meadowFenceGate"
        brace.eulerAngles.z = atan2(0.16, 0.83)

        let stable = SCNNode()
        stable.name = "walkMeadowStable:\(meadow.id)"
        stable.position = SCNVector3(-0.42, 0.18, -0.42)
        stable.scale = SCNVector3(1.1, 2.8, 1.1)
        group.addChildNode(stable)
        fourSidedBuildingBody(stable, width: 0.42, depth: 0.35,
                              wall: Palette.color("#b89a74"), light: snapshot.dayProgress > 7.0/24 && snapshot.dayProgress < 19.0/24 ? 1.0 : 0.7,
                              height: 0.38, bottom: 0.15, thickness: 0.045,
                              windowWidth: 0.10, windowHeight: 0.10,
                              centersBySide: [[], [0], [0], [0]])
        roof(stable, radius: 0.34, height: 0.24, x: 0, y: 0.49, z: 0,
             color: Palette.color(snapshot.season.hasSnowCover ? "#f0f7f7" : "#8b3a2f"))
        box(stable, 0.25, 0.25, 0.025, 0, 0.125, 0.19, Palette.color("#714b33"))

        let horsePositions: [(Float, Float)] = [(-0.05, 0.18), (0.28, -0.05), (0.05, 0.42)]
        for (index, pos) in horsePositions.enumerated() {
            guard meadow.horseNames.indices.contains(index) else { break }
            let id = meadow.horseIDs.indices.contains(index) ? meadow.horseIDs[index] : Int64(index)
            guard !unavailableHorseIDs.contains(id) else { continue }
            let horse = Self.meadowHorse(name: meadow.horseNames[index], id: id)
            horse.position = SCNVector3(pos.0, 0.18, pos.1)
            group.addChildNode(horse)
        }
        return group
    }

    static func meadowHorse(name: String, id: Int64) -> SCNNode {
        let horse = SCNNode()
        horse.name = "walkMeadowHorse:\(id)"
        let colors = [
            ("#8a5a3a", "#3f2a1d"), ("#b07a52", "#3f2a1d"), ("#6f4a34", "#3f2a1d"),
            ("#393431", "#211d1a"), ("#d5c8ae", "#aaa395"), ("#c49b5c", "#e7d8b5")
        ]
        let colorIndex = Int((id % Int64(colors.count) + Int64(colors.count)) % Int64(colors.count))
        let coat = Palette.color(colors[colorIndex].0)
        let mane = Palette.color(colors[colorIndex].1)
        let hoof = Palette.color("#2e2521")
        let muzzle = Palette.color("#d8c2a8")
        @discardableResult
        func oval(_ parent: SCNNode, _ name: String, _ size: SCNVector3,
                  _ position: SCNVector3, _ color: NSColor) -> SCNNode {
            let geometry = SCNSphere(radius: 1)
            geometry.firstMaterial?.diffuse.contents = color
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.scale = size
            node.position = position
            parent.addChildNode(node)
            return node
        }
        @discardableResult
        func capsule(_ parent: SCNNode, _ name: String, radius: CGFloat, height: CGFloat,
                     position: SCNVector3, color: NSColor) -> SCNNode {
            let geometry = SCNCapsule(capRadius: radius, height: height)
            geometry.firstMaterial?.diffuse.contents = color
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = position
            parent.addChildNode(node)
            return node
        }

        oval(horse, "horseBody", SCNVector3(0.115, 0.105, 0.195),
             SCNVector3(0, 0.27, 0), coat)
        let neck = oval(horse, "horseNeck", SCNVector3(0.075, 0.155, 0.082),
                        SCNVector3(0, 0.37, 0.135), coat)
        neck.eulerAngles.x = 0.32
        let crest = capsule(horse, "horseMane", radius: 0.031, height: 0.21,
                            position: SCNVector3(0, 0.40, 0.075), color: mane)
        crest.eulerAngles.x = 0.32
        let tail = capsule(horse, "horseTail", radius: 0.024, height: 0.20,
                           position: SCNVector3(0, 0.20, -0.20), color: mane)
        tail.eulerAngles.x = -0.30

        let head = SCNNode()
        head.name = "horseHead"
        head.position = SCNVector3(0, 0.48, 0.21)
        horse.addChildNode(head)
        let face = oval(head, "horseFace", SCNVector3(0.066, 0.075, 0.13),
                        SCNVector3(0, -0.015, 0.055), coat)
        face.eulerAngles.x = -0.24
        oval(head, "horseMuzzle", SCNVector3(0.054, 0.047, 0.050),
             SCNVector3(0, -0.052, 0.16), muzzle)
        for side: CGFloat in [-1, 1] {
            let ear = capsule(head, "horseEar", radius: 0.014, height: 0.075,
                              position: SCNVector3(side * 0.041, 0.08, -0.015), color: coat)
            ear.eulerAngles.z = -side * 0.18
            oval(head, "horseEye", SCNVector3(0.009, 0.012, 0.009),
                 SCNVector3(side * 0.062, 0.005, 0.075), Palette.color("#211a18"))
            oval(head, "horseNostril", SCNVector3(0.006, 0.008, 0.008),
                 SCNVector3(side * 0.046, -0.049, 0.175), hoof)
        }
        for (x, z): (CGFloat, CGFloat) in [(-0.07, 0.13), (0.07, 0.13), (-0.07, -0.13), (0.07, -0.13)] {
            let leg = SCNNode()
            leg.name = "horseLeg"
            leg.position = SCNVector3(x, 0.25, z)
            horse.addChildNode(leg)
            capsule(leg, "horseUpperLeg", radius: 0.027, height: 0.14,
                    position: SCNVector3(0, -0.06, 0), color: coat)
            capsule(leg, "horseLowerLeg", radius: 0.019, height: 0.13,
                    position: SCNVector3(0, -0.17, 0.005), color: coat)
            oval(leg, "horseHoof", SCNVector3(0.027, 0.019, 0.034),
                 SCNVector3(0, -0.23, 0.012), hoof)
        }
        return horse
    }

    private func parkPond(_ park: SCNNode) {
        let pond = SCNNode()
        pond.name = "parkPond"
        pond.position = SCNVector3(0.82, 0, 0)
        park.addChildNode(pond)

        // WalkCollision visits park meshes above 0.13: the visible raised bank
        // deliberately encloses the water and both ducks, without a new
        // collision API or a simulation obstacle.
        let bank = cylinder(pond, 0.34, 0.15, 0, 0.065, 0, Palette.color("#819b84"))
        bank.name = "parkPondBank"
        bank.scale = SCNVector3(1, 1, 0.85)
        let water = cylinder(pond, 0.30, 0.012, 0, 0.145, 0,
                             Palette.color(snapshot.season.isPondFrozen ? "#d4eef4" : "#79c5df"))
        water.name = "parkPondWater"
        water.scale = SCNVector3(1, 1, 0.85)

        for index in 0..<2 {
            let orbit = SCNNode()
            orbit.name = "parkDuckOrbit"
            let duration = (12 + Double(index) * 3) * VisualMovement.realTimeScale
            // Parks are rebuilt on snapshots. Anchor the orbit to game time so
            // rebuilding cannot restart a slow swim before it makes progress.
            let gameSeconds = VisualMovement.minute(snapshot) * Balance.realSecondsPerDay / Double(Balance.minutesPerDay)
            orbit.eulerAngles.y = CGFloat(index) * .pi +
                CGFloat(gameSeconds.truncatingRemainder(dividingBy: duration) / duration * 2 * .pi)
            pond.addChildNode(orbit)

            let duck = SCNNode()
            duck.name = "decorativeParkDuck"
            duck.position = SCNVector3(0.12, 0.18, 0)
            orbit.addChildNode(duck)
            let body = SCNNode(geometry: SCNSphere(radius: 0.075))
            body.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f6f0dc")
            body.scale = SCNVector3(1.1, 0.65, 1.35)
            duck.addChildNode(body)
            let head = SCNNode(geometry: SCNSphere(radius: 0.043))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f6f0dc")
            head.position = SCNVector3(0, 0.075, 0.065)
            duck.addChildNode(head)
            box(duck, 0.045, 0.018, 0.05, 0, 0.065, 0.115, Palette.color("#e7a44d"))
            for x: Float in [-0.035, 0.035] {
                let eye = SCNNode(geometry: SCNSphere(radius: 0.008))
                eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#373331")
                eye.position = SCNVector3(x, 0.085, 0.083)
                duck.addChildNode(eye)
            }
            if !snapshot.season.isPondFrozen {
                let swim = SCNAction.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0,
                                                              duration: duration / max(snapshot.speed, 1)))
                orbit.runAction(swim, forKey: "parkDuckSwim")
            }
        }
    }

    // Merge adjacent cells into non-overlapping rectangles. Unlike overlapping
    // per-cell planes, their shared edges cannot z-fight at a junction.
    private func roadPavement(_ root: SCNNode, cells: Set<GridPoint>, color: String) {
        var remaining = cells
        for start in cells.sorted(by: { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }) {
            guard remaining.contains(start) else { continue }
            var endX = start.x
            var next = start
            next.x += 1
            while remaining.contains(next) {
                endX = next.x
                next.x += 1
            }
            var endY = start.y
            while true {
                let row = endY + 1
                let complete = (start.x...endX).allSatisfy { x in
                    var point = start
                    point.x = x
                    point.y = row
                    return remaining.contains(point)
                }
                guard complete else { break }
                endY = row
            }
            for y in start.y...endY {
                for x in start.x...endX {
                    var point = start
                    point.x = x
                    point.y = y
                    remaining.remove(point)
                }
            }
            let minX = CGFloat(start.x) - 0.5
            let maxX = CGFloat(endX) + 0.5
            let minY = CGFloat(start.y) - 0.5
            let maxY = CGFloat(endY) + 0.5
            let geometry = SCNPlane(width: maxX - minX, height: maxY - minY)
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            geometry.firstMaterial?.isDoubleSided = true
            let node = SCNNode(geometry: geometry)
            node.name = "road"
            // Roads entering the square tuck underneath its top face.
            node.position = SCNVector3((minX + maxX) / 2, 0.0225, (minY + maxY) / 2)
            node.eulerAngles.x = -.pi / 2
            root.addChildNode(node)
        }
    }

    private func roadSidewalks(_ root: SCNNode, cells: Set<GridPoint>, roads: Set<GridPoint>) {
        struct Strip {
            let horizontal: Bool
            let fixed: CGFloat
            let start: CGFloat
            let end: CGFloat
            let side: Int
            let cell: GridPoint
        }

        let width = CGFloat(PedestrianRouteProjection.sidewalkWidth)
        let offset = CGFloat(PedestrianRouteProjection.sidewalkOffset)
        let capInset: CGFloat = 0

        var strips: [Strip] = []
        for cell in cells.sorted(by: { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }) {
            func hasRoad(_ dx: Int, _ dz: Int) -> Bool {
                var point = cell
                point.x += dx
                point.y += dz
                return roads.contains(point)
            }
            for (dx, dz) in [(0, -1), (0, 1), (-1, 0), (1, 0)] where !hasRoad(dx, dz) {
                let horizontal = dz != 0
                let before = horizontal ? !hasRoad(-1, 0) : !hasRoad(0, -1)
                let after = horizontal ? !hasRoad(1, 0) : !hasRoad(0, 1)
                let startInset = before ? capInset : 0
                let endInset = after ? capInset : 0
                let center = horizontal ? CGFloat(cell.x) : CGFloat(cell.y)
                strips.append(Strip(
                    horizontal: horizontal,
                    fixed: (horizontal ? CGFloat(cell.y) : CGFloat(cell.x)) +
                        CGFloat(horizontal ? dz : dx) * offset,
                    start: center - 0.5 + startInset,
                    end: center + 0.5 - endInset,
                    side: horizontal ? dz : dx,
                    cell: cell
                ))
            }
        }

        let horizontal = strips.filter(\.horizontal)
        let vertical = strips.filter { !$0.horizontal }
        let sidewalk = snapshot.season.hasSnowCover ? "#e1e7e5" : "#aaa9a4"
        let joint = snapshot.season.hasSnowCover ? "#c8d1d0" : "#777b78"
        let curb = snapshot.season.hasSnowCover ? "#d3dedd" : "#8e918d"

        func addPlane(_ name: String, horizontal: Bool, fixed: CGFloat,
                      start: CGFloat, end: CGFloat, thickness: CGFloat, y: CGFloat, color: String) {
            guard end - start > 0.00001 else { return }
            let geometry = SCNPlane(
                width: horizontal ? end - start : thickness,
                height: horizontal ? thickness : end - start
            )
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            geometry.firstMaterial?.isDoubleSided = true
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = horizontal
                ? SCNVector3((start + end) / 2, y, fixed)
                : SCNVector3(fixed, y, (start + end) / 2)
            node.eulerAngles.x = -.pi / 2
            root.addChildNode(node)
        }

        for strip in horizontal {
            var spans = [(strip.start, strip.end)]
            for corner in vertical where strip.fixed + width / 2 > corner.start &&
                strip.fixed - width / 2 < corner.end {
                let cutStart = corner.fixed - width / 2
                let cutEnd = corner.fixed + width / 2
                spans = spans.flatMap { start, end -> [(CGFloat, CGFloat)] in
                    guard cutStart < end, cutEnd > start else { return [(start, end)] }
                    return [(start, min(end, cutStart)), (max(start, cutEnd), end)]
                        .filter { $0.1 - $0.0 > 0.00001 }
                }
            }
            for (start, end) in spans {
                addPlane("sidewalk", horizontal: true, fixed: strip.fixed, start: start, end: end,
                         thickness: width, y: 0.030, color: sidewalk)
                let curbPosition = strip.fixed - CGFloat(strip.side) * (width / 2 - 0.006)
                addPlane("sidewalkCurb", horizontal: true, fixed: curbPosition, start: start, end: end,
                         thickness: 0.012, y: 0.032, color: curb)
                for jointOffset in [-0.375, -0.125, 0.125, 0.375] {
                    let jointX = CGFloat(strip.cell.x) + jointOffset
                    guard jointX > start + 0.005, jointX < end - 0.005 else { continue }
                    addPlane("sidewalkJoint", horizontal: false, fixed: jointX,
                             start: strip.fixed - width / 2, end: strip.fixed + width / 2,
                             thickness: 0.009, y: 0.031, color: joint)
                }
            }
        }

        for strip in vertical {
            addPlane("sidewalk", horizontal: false, fixed: strip.fixed, start: strip.start, end: strip.end,
                     thickness: width, y: 0.030, color: sidewalk)
            let curbPosition = strip.fixed - CGFloat(strip.side) * (width / 2 - 0.006)
            addPlane("sidewalkCurb", horizontal: false, fixed: curbPosition,
                     start: strip.start, end: strip.end, thickness: 0.012, y: 0.032, color: curb)
            for jointOffset in [-0.375, -0.125, 0.125, 0.375] {
                let jointZ = CGFloat(strip.cell.y) + jointOffset
                guard jointZ > strip.start + 0.005, jointZ < strip.end - 0.005 else { continue }
                addPlane("sidewalkJoint", horizontal: true, fixed: jointZ,
                         start: strip.fixed - width / 2, end: strip.fixed + width / 2,
                         thickness: 0.009, y: 0.031, color: joint)
            }
        }
    }

    private func villageDecorations(_ root: SCNNode, occupied: inout Set<GridPoint>) {
        let roads = snapshot.roads.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        let directions = [(0, -1), (1, 0), (0, 1), (-1, 0)]
        for (index, road) in roads.enumerated() {
            guard index.isMultiple(of: 4) else { continue }
            for (dx, dy) in directions {
                var point = road
                point.x += dx
                point.y += dy
                guard !occupied.contains(point),
                      abs(point.x - snapshot.castle.position.x) + abs(point.y - snapshot.castle.position.y) > 1 else { continue }
                occupied.insert(point)
                let x = Float(point.x)
                let z = Float(point.y)
                garden(root, x: x, z: z, index: index)
                break
            }
        }
    }

    private func roadAroundMoat(_ root: SCNNode, cell: GridPoint, castleX: Float, castleZ: Float, color: NSColor) -> SCNNode {
        let node = SCNNode()
        node.position = SCNVector3(Float(cell.x), 0.01, Float(cell.y))
        root.addChildNode(node)
        let stripWidth: Float = 1 / 32
        let radiusX = Self.castleMoatRadiusX
        let radiusZ = Self.castleMoatRadius
        for index in 0..<32 {
            let left = Float(cell.x) - 0.5 + Float(index) * stripWidth
            let right = left + stripWidth
            let nearestX = max(0, max(left - castleX, castleX - right))
            let excluded = radiusZ * sqrt(max(0, 1 - (nearestX / radiusX) * (nearestX / radiusX)))
            let bottom = Float(cell.y) - 0.5
            let top = bottom + 1
            let intervals = nearestX < radiusX
                ? [(bottom, min(top, castleZ - excluded)), (max(bottom, castleZ + excluded), top)]
                : [(bottom, top)]
            for (start, end) in intervals where end > start {
                let geometry = SCNBox(width: CGFloat(stripWidth), height: 0.035, length: CGFloat(end - start), chamferRadius: 0)
                geometry.firstMaterial?.diffuse.contents = color
                let strip = SCNNode(geometry: geometry)
                strip.position = SCNVector3(left + stripWidth / 2 - Float(cell.x), 0, (start + end) / 2 - Float(cell.y))
                node.addChildNode(strip)
            }
        }
        return node
    }

    private func bridgeLever(_ root: SCNNode, x: Float, y: Float, z: Float,
                             side: String, bridgeOpen: Bool) {
        let lever = SCNNode()
        lever.name = "bridgeLever:\(side)"
        lever.position = SCNVector3(x, y, z)
        root.addChildNode(lever)
        let hitWidth: CGFloat = side == "castle" ? 0.1 : 0.42
        let hitTarget = SCNNode(geometry: SCNBox(width: hitWidth, height: 0.42, length: hitWidth,
                                                 chamferRadius: 0))
        hitTarget.name = "bridgeLeverHitTarget"
        hitTarget.position = SCNVector3(0, 0.19, 0)
        hitTarget.geometry?.firstMaterial?.diffuse.contents = NSColor.clear
        hitTarget.geometry?.firstMaterial?.transparency = 0.001
        hitTarget.geometry?.firstMaterial?.writesToDepthBuffer = false
        lever.addChildNode(hitTarget)
        box(lever, 0.09, 0.08, 0.09, 0, 0.04, 0, Palette.color("#635343"))
        let arm = SCNNode()
        arm.name = "bridgeLeverArm"
        arm.position = SCNVector3(0, 0.08, 0)
        arm.eulerAngles.x = bridgeOpen ? -0.35 : 0.35
        lever.addChildNode(arm)
        box(arm, 0.035, 0.16, 0.035, 0, 0.07, 0, Palette.color("#d9aa48"))
        box(arm, 0.065, 0.045, 0.065, 0, 0.15, -0.02, Palette.color("#a94033"))
    }

    private func castleMoat(_ root: SCNNode, x: Float, z: Float) {
        let water = cylinder(root, CGFloat(Self.castleMoatRadius), 0.025, x, -0.095, z, Palette.color("#528fa0"))
        water.name = "castleMoatWater"
        water.scale.x = CGFloat(Self.castleMoatRadiusX / Self.castleMoatRadius)
        let bank = SCNNode(geometry: SCNTube(innerRadius: CGFloat(Self.castleMoatRadius) - 0.02,
                                             outerRadius: CGFloat(Self.castleMoatRadius), height: 0.14))
        bank.name = "ground"
        bank.geometry?.firstMaterial?.diffuse.contents = Palette.color("#806d50")
        bank.position = SCNVector3(x, -0.09, z)
        bank.scale.x = CGFloat(Self.castleMoatRadiusX / Self.castleMoatRadius)
        root.addChildNode(bank)
        // The front edge meets the bridge hinge while the top supports the towers.
        let hill = SCNCone(topRadius: 0.86, bottomRadius: 0.96, height: 0.27)
        hill.firstMaterial?.diffuse.contents = Palette.color(snapshot.season.hasSnowCover ? "#dce9df" : "#85ae68")
        let hillNode = SCNNode(geometry: hill)
        hillNode.name = "castleHill"
        hillNode.position = SCNVector3(x, 0.115, z - 0.2)
        hillNode.scale.x = 1.52
        hillNode.scale.z = 1.33
        root.addChildNode(hillNode)
        for side: Float in [-1, 1] {
            let crocodile = SCNNode()
            crocodile.name = "decorativeMoatCrocodile"
            crocodile.position = SCNVector3(x + side * 1.48, -0.092,
                                           z + (side < 0 ? 0.50 : -0.55))
            crocodile.eulerAngles.y = CGFloat(side) * 0.45
            root.addChildNode(crocodile)
            let body = SCNNode(geometry: SCNSphere(radius: 0.09))
            body.geometry?.firstMaterial?.diffuse.contents = Palette.color("#537b52")
            body.scale = SCNVector3(0.65, 0.35, 1.5)
            crocodile.addChildNode(body)
            let snout = SCNNode(geometry: SCNSphere(radius: 0.045))
            snout.geometry?.firstMaterial?.diffuse.contents = Palette.color("#537b52")
            snout.position = SCNVector3(0, 0.01, 0.13)
            snout.scale = SCNVector3(0.8, 0.45, 1.4)
            crocodile.addChildNode(snout)
            let tail = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.045, height: 0.19))
            tail.name = "crocodileTail"
            tail.geometry?.firstMaterial?.diffuse.contents = Palette.color("#537b52")
            tail.position = SCNVector3(0, 0, -0.2)
            tail.eulerAngles.x = -.pi / 2
            crocodile.addChildNode(tail)
            for side: Float in [-1, 1] {
                let eye = SCNNode(geometry: SCNSphere(radius: 0.018))
                eye.name = "crocodileEye"
                eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e4c96b")
                eye.position = SCNVector3(side * 0.028, 0.035, 0.085)
                crocodile.addChildNode(eye)
                let pupil = SCNNode(geometry: SCNSphere(radius: 0.008))
                pupil.geometry?.firstMaterial?.diffuse.contents = Palette.color("#273b2b")
                pupil.position = SCNVector3(side * 0.028, 0.049, 0.092)
                crocodile.addChildNode(pupil)
                let nostril = SCNNode(geometry: SCNSphere(radius: 0.007))
                nostril.geometry?.firstMaterial?.diffuse.contents = Palette.color("#273b2b")
                nostril.position = SCNVector3(side * 0.018, 0.029, 0.178)
                crocodile.addChildNode(nostril)
            }
            for z: Float in [-0.12, -0.06, 0] {
                let ridge = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.014, height: 0.035))
                ridge.geometry?.firstMaterial?.diffuse.contents = Palette.color("#365b3c")
                ridge.position = SCNVector3(0, 0.035, z)
                crocodile.addChildNode(ridge)
            }
        }
        VisualMovement.updateMoatCrocodiles(in: root, minute: VisualMovement.minute(snapshot))
    }

    private func streetLamp(_ root: SCNNode, x: Float, z: Float, lit: Bool) {
        let lamp = SCNNode(); lamp.name = "streetLamp"
        lamp.position = SCNVector3(x, 0, z); root.addChildNode(lamp)
        let metal = Palette.color("#5e645d")
        cylinder(lamp, 0.11, 0.08, 0, 0.04, 0, metal)
        cylinder(lamp, 0.045, 0.95, 0, 0.51, 0, metal)
        let glass = box(lamp, 0.2, 0.25, 0.2, 0, 1.08, 0, Palette.color(lit ? "#ffe5a0" : "#cbdedb"))
        glass.name = "lampGlass"
        if lit {
            glass.geometry?.firstMaterial?.emission.contents = Palette.color("#c1883d")
            let light = SCNLight()
            light.type = .omni
            light.color = Palette.color("#ffce80")
            light.intensity = 500
            light.attenuationStartDistance = 0.35
            light.attenuationEndDistance = 2.2
            let source = SCNNode()
            source.name = "streetLampLight"
            source.light = light
            source.position = SCNVector3(0, 1.08, 0)
            lamp.addChildNode(source)
        }
        roof(lamp, radius: 0.19, height: 0.16, x: 0, y: 1.28, z: 0, color: metal)
    }

    private func garden(_ root: SCNNode, x: Float, z: Float, index: Int) {
        let garden = SCNNode(); garden.name = "villageGarden"
        garden.position = SCNVector3(x, 0, z); root.addChildNode(garden)
        for (offset, radius): (Float, CGFloat) in [(-0.15, 0.16), (0.03, 0.2), (0.2, 0.14)] {
            let shrub = SCNNode(geometry: SCNSphere(radius: radius))
            shrub.name = "villageGardenShrub"
            shrub.geometry?.firstMaterial?.diffuse.contents = snapshot.season.hasSnowCover
                ? Palette.color("#cedfd9") : Palette.foliage(snapshot.season, index: index)
            shrub.position = SCNVector3(offset, Float(radius) * 0.65, 0)
            garden.addChildNode(shrub)
        }
        if !snapshot.season.hasSnowCover {
            for offset: Float in [-0.12, 0.12] {
                let flower = SCNNode(geometry: SCNSphere(radius: 0.045))
                flower.geometry?.firstMaterial?.diffuse.contents = Palette.color(offset < 0 ? "#f5d477" : "#df8195")
                flower.position = SCNVector3(offset, 0.13, 0.17)
                garden.addChildNode(flower)
            }
        }
    }
    @discardableResult private func box(_ parent: SCNNode, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: NSColor) -> SCNNode {
        let chamfer = min(0.08, min(w, min(h, d)) / 2)
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: chamfer))
        node.geometry?.firstMaterial?.diffuse.contents = color
        node.position = SCNVector3(x, y, z); parent.addChildNode(node); return node
    }
    @discardableResult private func cylinder(_ parent: SCNNode, _ radius: CGFloat, _ height: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: NSColor) -> SCNNode {
        let node = SCNNode(geometry: SCNCylinder(radius: radius, height: height))
        node.geometry?.firstMaterial?.diffuse.contents = color
        node.position = SCNVector3(x, y, z); parent.addChildNode(node); return node
    }
    private func roof(_ parent: SCNNode, radius: CGFloat, height: CGFloat, x: Float, y: Float, z: Float, color: NSColor, segments: Int = 4) {
        let shape = SCNCone(topRadius: 0, bottomRadius: radius, height: height); shape.radialSegmentCount = segments
        let node = SCNNode(geometry: shape); node.geometry?.firstMaterial?.diffuse.contents = color
        node.position = SCNVector3(x, y, z); if segments == 4 { node.eulerAngles.y = .pi / 4 }; parent.addChildNode(node)
    }
    // Solid rear volume plus a front wall assembled around rectangular openings.
    // Unchamfered pieces meet flush; the inset panes remain selectable through
    // the same building ancestor as the original solid wall.
    private func windowedBody(_ parent: SCNNode, width: CGFloat, height: CGFloat, depth: CGFloat,
                              bottom: CGFloat, wall: NSColor, windows: [(CGFloat, CGFloat)],
                              windowBottom: CGFloat, windowHeight: CGFloat) {
        let frontDepth: CGFloat = 0.16
        func part(_ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) {
            let geometry = SCNBox(width: w, height: h, length: d, chamferRadius: 0)
            geometry.firstMaterial?.diffuse.contents = wall
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(x, y, z)
            parent.addChildNode(node)
        }
        let frontZ = depth / 2 - frontDepth / 2
        part(width, height, depth - frontDepth, 0, bottom + height / 2, -frontDepth / 2)
        part(width, windowBottom - bottom, frontDepth, 0, (bottom + windowBottom) / 2, frontZ)
        let top = bottom + height
        let windowTop = windowBottom + windowHeight
        part(width, top - windowTop, frontDepth, 0, (top + windowTop) / 2, frontZ)
        var left = -width / 2
        for (center, windowWidth) in windows.sorted(by: { $0.0 < $1.0 }) {
            let edge = center - windowWidth / 2
            part(edge - left, windowHeight, frontDepth, (left + edge) / 2,
                 windowBottom + windowHeight / 2, frontZ)
            left = center + windowWidth / 2
        }
        part(width / 2 - left, windowHeight, frontDepth, (left + width / 2) / 2,
             windowBottom + windowHeight / 2, frontZ)
    }

    private func insetWindow(_ parent: SCNNode, x: CGFloat, y: CGFloat, z: CGFloat,
                             width: CGFloat, height: CGFloat, color: NSColor,
                             barColor: NSColor? = nil, lit: Bool = false) {
        func panel(_ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat,
                   _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: NSColor) {
            let geometry = SCNBox(width: w, height: h, length: d, chamferRadius: 0)
            geometry.firstMaterial?.diffuse.contents = color
            if name == "window" && lit { geometry.firstMaterial?.emission.contents = Palette.color("#d89936") }
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x, y, z)
            parent.addChildNode(node)
        }
        panel("window", width, height, 0.01, x, y, z, color)
        if let barColor {
            panel("windowMullion", 0.018, height, 0.01, x, y, z + 0.012, barColor)
            panel("windowMullion", width, 0.018, 0.01, x, y, z + 0.012, barColor)
        }
    }

    private func fourSidedBuildingBody(_ parent: SCNNode, width: CGFloat, depth: CGFloat,
                                       wall: NSColor, light: Double,
                                       height: CGFloat = 1.05, bottom: CGFloat = 0.45,
                                       thickness: CGFloat = 0.16, windowWidth: CGFloat = 0.23,
                                       windowHeight: CGFloat = 0.25,
                                       centersBySide: [[CGFloat]]? = nil,
                                       windowColor: NSColor? = nil,
                                       finish: Palette.WallFinish? = nil,
                                       floors: Int = 1,
                                       frontPassage: (width: CGFloat, height: CGFloat)? = nil) {
        func part(_ node: SCNNode, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat,
                  _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, facade: Bool = false) {
            let geometry = SCNBox(width: w, height: h, length: d, chamferRadius: 0)
            geometry.firstMaterial?.diffuse.contents = wall
            let piece = SCNNode(geometry: geometry)
            piece.position = SCNVector3(x, y, z)
            node.addChildNode(piece)
            if facade, let finish {
                exteriorWallFinish(piece, width: w, height: h, depth: d,
                                   centerX: x, centerY: y, finish: finish, color: wall)
            }
        }
        let coreWidth = width - thickness * 2
        if let passage = frontPassage {
            let sideWidth = (coreWidth - passage.width) / 2
            let openingHeight = min(height, passage.height)
            for side: CGFloat in [-1, 1] {
                part(parent, sideWidth, openingHeight, depth - thickness * 2,
                     side * (passage.width + sideWidth) / 2, openingHeight / 2, 0)
            }
            if height > openingHeight {
                part(parent, coreWidth, height - openingHeight, depth - thickness * 2,
                     0, (height + openingHeight) / 2, 0)
            }
        } else {
            part(parent, coreWidth, height, depth - thickness * 2, 0, height / 2, 0)
        }
        for side in 0..<4 {
            let facade = SCNNode()
            facade.name = "windowedFacade:\(side)"
            facade.eulerAngles.y = CGFloat(side) * .pi / 2
            let span = side.isMultiple(of: 2) ? width : depth - thickness * 2
            let outward = side.isMultiple(of: 2) ? depth / 2 : width / 2
            facade.position = SCNVector3(sin(CGFloat(side) * .pi / 2) * (outward - thickness / 2),
                                         0, cos(CGFloat(side) * .pi / 2) * (outward - thickness / 2))
            parent.addChildNode(facade)
            if side == 0, let passage = frontPassage {
                let sideWidth = (span - passage.width) / 2
                let openingHeight = min(height, passage.height)
                for direction: CGFloat in [-1, 1] {
                    part(facade, sideWidth, openingHeight, thickness,
                         direction * (passage.width + sideWidth) / 2, openingHeight / 2, 0, facade: true)
                }
                if height > openingHeight {
                    part(facade, span, height - openingHeight, thickness,
                         0, (height + openingHeight) / 2, 0, facade: true)
                }
                continue
            }
            let centers = centersBySide?[side] ?? (side.isMultiple(of: 2) ? [-0.37, 0.37] : [-0.22, 0.22])
            let floorCount = max(1, floors)
            let floorHeight = height / CGFloat(floorCount)
            for floor in 0..<floorCount {
                let floorBottom = CGFloat(floor) * floorHeight
                let floorTop = floorBottom + floorHeight
                let bandBottom = floor == 0 ? bottom : floorBottom + max(0.08, floorHeight * 0.18)
                let bandTop = min(floorTop - 0.06, bandBottom + windowHeight)
                let bandHeight = max(0.12, bandTop - bandBottom)
                part(facade, span, bandBottom - floorBottom, thickness, 0, floorBottom + (bandBottom - floorBottom) / 2, 0, facade: true)
                part(facade, span, floorTop - bandTop, thickness, 0, bandTop + (floorTop - bandTop) / 2, 0, facade: true)
                var edge = -span / 2
                for center in centers {
                    let next = center - windowWidth / 2
                    part(facade, next - edge, bandHeight, thickness, (edge + next) / 2,
                         bandBottom + bandHeight / 2, 0, facade: true)
                    edge = center + windowWidth / 2
                    insetWindow(facade, x: center, y: bandBottom + bandHeight / 2, z: -thickness * 0.22,
                                width: windowWidth, height: bandHeight,
                                color: windowColor ?? Palette.color(light < 0.1 ? "#ffdc7f" : "#b4dce6"),
                                barColor: Palette.color("#76543d"), lit: windowColor == nil && light < 0.1)
                }
                part(facade, span / 2 - edge, bandHeight, thickness, (edge + span / 2) / 2,
                     bandBottom + bandHeight / 2, 0, facade: true)
            }
        }
    }

    private func exteriorWallFinish(_ wall: SCNNode, width: CGFloat, height: CGFloat, depth: CGFloat,
                                    centerX: CGFloat, centerY: CGFloat,
                                    finish: Palette.WallFinish, color: NSColor) {
        let seamColor = color.blended(withFraction: finish == .iron ? 0.42 : 0.28,
                                      of: Palette.color("#302820")) ?? color
        let spacing: CGFloat = finish == .iron ? 0.25 : 0.12
        let left = centerX - width / 2, right = centerX + width / 2
        let low = centerY - height / 2, high = centerY + height / 2
        let name = finish == .wood ? "exteriorWoodSeam" : (finish == .brick ? "exteriorBrickMortar" : "exteriorIronSeam")

        func seam(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
            let geometry = SCNBox(width: width, height: height, length: 0.004, chamferRadius: 0)
            geometry.firstMaterial?.diffuse.contents = seamColor
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x - centerX, y - centerY, depth / 2 + 0.002)
            wall.addChildNode(node)
        }

        let firstRow = Int(floor(low / spacing))
        let lastRow = Int(ceil(high / spacing))
        for row in firstRow...lastRow {
            let y = CGFloat(row) * spacing
            if y > low + 0.004 && y < high - 0.004 {
                seam(x: centerX, y: y, width: width, height: 0.006)
            }
            guard finish != .wood else { continue }
            let rowBottom = max(low, y), rowTop = min(high, y + spacing)
            guard rowTop - rowBottom > 0.01 else { continue }
            let jointSpacing: CGFloat = finish == .brick ? 0.24 : 0.35
            let offset = finish == .brick && !row.isMultiple(of: 2) ? jointSpacing / 2 : 0
            let firstJoint = Int(floor((left - offset) / jointSpacing))
            let lastJoint = Int(ceil((right - offset) / jointSpacing))
            for joint in firstJoint...lastJoint {
                let x = CGFloat(joint) * jointSpacing + offset
                if x > left + 0.004 && x < right - 0.004 {
                    seam(x: x, y: (rowBottom + rowTop) / 2, width: 0.006, height: rowTop - rowBottom)
                }
            }
        }
    }

    private func multiplayerRailLink(_ root: SCNNode, connection: LANRailConnection,
                                    placements: [LANRemoteVillagePlacement], localStation: TrainStationView?,
                                    light: Double, season: SeasonView) {
        guard let localStation else { return }
        let ordered = placements.sorted { $0.station.x < $1.station.x }
        guard ordered.count > 1,
              ordered.allSatisfy({ $0.station.y == localStation.position.y }) else { return }
        for placement in ordered where placement.isConnected &&
            placement.participantID != connection.localParticipantID {
            let remoteBounds = placement.bounds
            let remote = SCNNode()
            remote.name = "multiplayerRemoteLayout"
            root.addChildNode(remote)

            let width = CGFloat(Double(remoteBounds.maxX) - Double(remoteBounds.minX) + 1)
            let depth = CGFloat(Double(remoteBounds.maxY) - Double(remoteBounds.minY) + 1)
            let centerX = Float((Double(remoteBounds.minX) + Double(remoteBounds.maxX)) / 2)
            let centerZ = Float((Double(remoteBounds.minY) + Double(remoteBounds.maxY)) / 2)
            box(remote, width, 0.025, depth, centerX, -0.015, centerZ,
                Palette.color(season.hasSnowCover ? "#c8d7ce" : "#7d9a6d")).name = "multiplayerRemoteFootprint"
            for (edgeWidth, edgeDepth, x, z): (CGFloat, CGFloat, Float, Float) in [
                (width, 0.08, centerX, Float(remoteBounds.minY)),
                (width, 0.08, centerX, Float(remoteBounds.maxY)),
                (0.08, depth, Float(remoteBounds.minX), centerZ),
                (0.08, depth, Float(remoteBounds.maxX), centerZ)
            ] {
                box(remote, edgeWidth, 0.04, edgeDepth, x, 0.005, z,
                    Palette.color(season.hasSnowCover ? "#87958d" : "#526c4b"))
            }
            building(remote, position: placement.station,
                     name: "multiplayerRemoteStation:\(placement.participantID)",
                     appearance: localStation.appearance, type: .house, light: light,
                     displayName: placement.name, selectable: false)
        }

        let track = SCNNode()
        track.name = "multiplayerRailLink"
        root.addChildNode(track)
        guard let first = ordered.first, let last = ordered.last else { return }
        let trackStart = Float(first.station.x) + 0.42
        let trackEnd = Float(last.station.x) - 0.42
        guard trackEnd > trackStart else { return }
        let laneOffsets: [Float] = [-0.38, 0.38]
        let railOffsets: [Float] = [-0.11, 0.11]
        for lane in laneOffsets {
            for rail in railOffsets {
                box(track, CGFloat(trackEnd - trackStart + 0.04), 0.07, 0.07,
                    (trackStart + trackEnd) / 2, 0.055, Float(localStation.position.y) + lane + rail,
                    Palette.color("#3b3b38"))
            }
        }
        for (left, right) in zip(ordered, ordered.dropFirst()) {
            let fromX = Float(left.station.x) + 0.42
            let toX = Float(right.station.x) - 0.42
            let railLength = toX - fromX
            guard railLength > 0 else { continue }
            let sleeperCount = min(512, max(1, Int(ceil(Double(railLength) / 0.8))))
            for index in 0...sleeperCount {
                let progress = Float(index) / Float(sleeperCount)
                let x = fromX + railLength * progress
                for lane in laneOffsets {
                    box(track, 0.55, 0.05, 0.34, x, 0.025, Float(localStation.position.y) + lane,
                        Palette.color("#70553c"))
                }
            }
            let crossoverLength = min(1.6, railLength / 3)
            for centerX in [fromX + crossoverLength / 2, toX - crossoverLength / 2] {
                let laneDistance = Double(laneOffsets[1] - laneOffsets[0])
                let crossoverRailLength = hypot(Double(crossoverLength), laneDistance)
                for laneChange: Float in [-1, 1] {
                    for railOffset in railOffsets {
                        let rail = box(track, CGFloat(crossoverRailLength), 0.07, 0.07, centerX, 0.06,
                                       Float(localStation.position.y) + railOffset, Palette.color("#3b3b38"))
                        rail.eulerAngles.y = CGFloat(-atan2(laneChange * Float(laneDistance), crossoverLength))
                    }
                }
            }
        }

    }

    private func building(_ root: SCNNode, position: GridPoint, name: String, appearance: BuildingAppearance,
                          type: BuildingType, light: Double, buildingID: ID? = nil,
                          displayName: String?, selectable: Bool = true) {
        let group = SCNNode(); group.position = SCNVector3(Float(position.x), 0, Float(position.y))
        group.name = selectable ? "select:" + name : name
        let mapScale: Float = type == .chickenCoop ? 0.52 : 0.64
        group.scale = SCNVector3(mapScale, mapScale, mapScale)
        if type != .market, let facing = buildingRoadFacing(at: position) {
            group.eulerAngles.y = facing
        }
        root.addChildNode(group)
        let wall = Palette.color(appearance.wallColorHex)
        if type == .market {
            market(group, layout: appearance.layoutIndex, color: wall)
            let entrance = SCNNode()
            entrance.name = "marketNameEntrance"
            entrance.eulerAngles.y = buildingRoadFacing(at: position) ?? 0
            group.addChildNode(entrance)
            if displayName != nil {
                for side: Float in [-1, 1] {
                    box(entrance, 0.045, 0.9, 0.045, side * 0.49, 0.45, 0.72, Palette.color("#80583d"))
                }
            }
            nameplate(entrance, name: displayName, x: 0, y: 0.91, z: 0.72, width: 1.08, height: 0.23)
            return
        }
        if type == .chickenCoop {
            chickenCoop(group, buildingID: buildingID, wall: wall,
                        roofColor: Palette.color(appearance.roofColorHex ?? "#8b3a2f"), light: light)
            nameplate(group, name: displayName, x: 0, y: 1.0, z: 0.25, width: 0.86, height: 0.2)
            return
        }
        if type == .farmPlants {
            let farmType = snapshot.buildings.first(where: { $0.id == buildingID })?.farmType
            plantFarm(group, appearance: appearance, farmType: farmType, light: light)
            nameplate(group, name: displayName, x: -0.49, y: 1.0, z: -0.26, width: 0.45, height: 0.12)
            return
        }
        if type == .farmAnimals {
            let farmType = snapshot.buildings.first(where: { $0.id == buildingID })?.farmType
            animalFarm(group, appearance: appearance, farmType: farmType, light: light)
            nameplate(group, name: displayName, x: -0.49, y: 1.0, z: -0.26, width: 0.45, height: 0.12)
            return
        }
        let width: CGFloat = type == .school ? 1.55 : 1.15
        let buildingLevel = buildingID.flatMap { id in
            snapshot.buildings.first(where: { $0.id == id })?.level
                ?? snapshot.houses.first(where: { $0.id == id })?.level
        } ?? 1
        let floors: Int
        if type == .school {
            floors = 4
        } else if type == .house {
            let capacity = buildingID.flatMap { id in
                snapshot.houses.first { $0.id == id }?.capacity
            } ?? 2
            floors = BuildingInteriorBuilder.houseFloorCount(capacity: capacity)
        } else if type == .restaurant {
            floors = buildingLevel >= 20 ? 2 : 1
        } else {
            switch buildingLevel {
            case ...1: floors = 1
            case 2...3: floors = 2
            default: floors = 3
            }
        }
        let bodyHeight: CGFloat = 1.05 + CGFloat(floors - 1) * 0.72
        let centersBySide: [[CGFloat]]? = type == .school
            ? [[-0.48, 0, 0.48], [-0.22, 0.22], [-0.48, 0, 0.48], [-0.22, 0.22]]
            : nil
        fourSidedBuildingBody(group, width: width, depth: 1.1, wall: wall, light: light,
                              height: bodyHeight, bottom: 0.45,
                              centersBySide: centersBySide,
                              finish: Palette.wallFinish(for: type), floors: floors)
        if let roofHex = appearance.roofColorHex {
            if type == .school {
                box(group, width + 0.1, 0.12, 1.2, 0, Float(bodyHeight + 0.06), 0, Palette.color(roofHex)).name = "schoolFlatRoof"
            } else {
                roof(group, radius: width * 0.82, height: 0.7, x: 0, y: Float(bodyHeight + 0.34), z: 0, color: Palette.color(roofHex))
            }
        }
        box(group, 0.26, 0.7, 0.04, 0, 0.35, 0.57, Palette.color("#80583d")).name = "walkEntrance"
        if type == .school {
            let bellTarget = SCNNode()
            bellTarget.name = "schoolExteriorBellHitTarget"
            group.addChildNode(bellTarget)
            let bellShape = SCNCone(topRadius: 0.055, bottomRadius: 0.14, height: 0.19)
            bellShape.firstMaterial?.diffuse.contents = Palette.color("#e9c977")
            let bell = SCNNode()
            bell.name = "schoolExteriorBell"
            bell.position = SCNVector3(0.46, 0.92, 0.67)
            bellTarget.addChildNode(bell)
            bell.addChildNode(SCNNode(geometry: bellShape))
            cylinder(bell, 0.14, 0.035, 0, -0.10, 0, Palette.color("#b78736"))
            let clapper = SCNNode(geometry: SCNSphere(radius: 0.035))
            clapper.geometry?.firstMaterial?.diffuse.contents = Palette.color("#80583d")
            clapper.position = SCNVector3(0, -0.135, 0)
            bell.addChildNode(clapper)
            box(bellTarget, 0.045, 0.16, 0.05, 0.46, 1.06, 0.60, Palette.color("#80583d"))
            box(bellTarget, 0.19, 0.04, 0.16, 0.46, 1.045, 0.64, Palette.color("#80583d"))
        } else if appearance.roofColorHex != nil {
            box(group, 0.16, 0.45, 0.16, -0.35, Float(bodyHeight + 0.49), -0.15, Palette.color("#976956"))
        }
        if snapshot.season.hasSnowCover && appearance.roofColorHex != nil {
            if type == .school {
                box(group, width + 0.1, 0.035, 1.2, 0, Float(bodyHeight + 0.1375), 0,
                    Palette.color("#f0f7f7")).name = "schoolRoofSnow"
            } else {
                roof(group, radius: width * 0.83, height: 0.72, x: 0,
                     y: Float(bodyHeight + 0.36), z: 0, color: Palette.color("#f0f7f7"))
            }
        }
        buildingLayout(group, index: appearance.layoutIndex, width: width, bodyHeight: bodyHeight, wall: wall,
                       roofColor: appearance.roofColorHex.map { Palette.color($0) })
        buildingDetails(group, type: type)
        if type == .restaurant {
            let level = buildingID.flatMap { id in snapshot.buildings.first(where: { $0.id == id })?.level } ?? 1
            let terraceDinners = snapshot.restaurantDinners.filter {
                $0.restaurantID == buildingID && $0.terrace
            }
            if let off = restaurantTerraceOffset(position: position, level: level,
                                                 hasTerraceDinner: !terraceDinners.isEmpty) {
                let wood = Palette.color("#80583d")
                let terrace = SCNNode(); terrace.name = "restaurantTerrace"
                terrace.position = SCNVector3(off.dx, 0, off.dz)
                group.addChildNode(terrace)
                box(terrace, 0.92, 0.04, 0.92, 0, 0.02, 0, Palette.color("#cdbb9b")).name = "terraceFloor"
                for (bx, bz, bw, bd): (Float, Float, CGFloat, CGFloat) in [(0, -0.44, 0.92, 0.04), (0, 0.44, 0.92, 0.04), (-0.44, 0, 0.04, 0.92), (0.44, 0, 0.04, 0.92)] {
                    box(terrace, bw, 0.18, bd, bx, 0.11, bz, Palette.color("#8a684d"))
                }
                // A terrace reservation establishes a table, but neither a
                // specific table assignment nor physical guest attendance.
                for tx in [Float(-0.22), Float(0.22)].prefix(terraceDinners.count) {
                    let t = SCNNode(); t.position = SCNVector3(tx, 0, 0); terrace.addChildNode(t)
                    box(t, 0.28, 0.03, 0.22, 0, 0.22, 0, wood)
                    for (lx, lz): (Float, Float) in [(-0.11, -0.08), (0.11, -0.08), (-0.11, 0.08), (0.11, 0.08)] {
                        box(t, 0.03, 0.22, 0.03, lx, 0.11, lz, wood)
                    }
                    box(t, 0.24, 0.03, 0.08, 0, 0.14, -0.12, wood)
                    box(t, 0.24, 0.03, 0.08, 0, 0.14, 0.12, wood)
                }
            }
            if level >= 20 {
                let upper = SCNNode()
                upper.name = "restaurantUpperFloor"
                upper.position = SCNVector3(0, 0.48, 0)
                group.addChildNode(upper)
                box(upper, 0.88, 0.04, 0.88, 0, 0.02, 0, Palette.color("#cdbb9b"))
                for step in 0..<5 {
                    let y = Float(step) * 0.085
                    let stair = box(group, 0.14, 0.07, 0.24, 0.32, y + 0.035,
                                    0.34 - Float(step) * 0.12, Palette.color("#8a684d"))
                    stair.name = "restaurantStair"
                }
                let upperDinners = snapshot.restaurantDinners.filter {
                    $0.restaurantID == buildingID && ($0.floor ?? 0) == 1
                }
                if !upperDinners.isEmpty {
                    let table = SCNNode()
                    table.position = SCNVector3(0, 0, 0)
                    upper.addChildNode(table)
                    box(table, 0.28, 0.03, 0.22, 0, 0.22, 0, Palette.color("#80583d"))
                    for (lx, lz): (Float, Float) in
                        [(-0.11, -0.08), (0.11, -0.08), (-0.11, 0.08), (0.11, 0.08)] {
                        box(table, 0.03, 0.22, 0.03, lx, 0.11, lz, Palette.color("#80583d"))
                    }
                }
            }
        }
        let themedIndex = type == .house ? (appearance.houseSkinIndex ?? appearance.layoutIndex) : appearance.layoutIndex
        themedDetails(group, type: type, index: themedIndex)
        professionSign(group, type: type, bodyHeight: bodyHeight)
        nameplate(group, name: displayName, x: 0, y: 0.82,
                  z: appearance.layoutIndex == 1 ? 1.02 : 0.64, width: 0.84, height: 0.18)
        if type == .house, let buildingID,
           let language = snapshot.houses.first(where: { $0.id == buildingID })?.immigrantLanguage {
            immigrantLanguageFlag(group, language: language)
        }
    }

    /// A physical plaque on the entrance, not a camera-facing label. A missing
    /// optional building name stays missing; the map does not invent a name.
    private func nameplate(_ parent: SCNNode, name: String?, x: Float, y: Float, z: Float,
                           width: CGFloat, height: CGFloat) {
        guard let name, !name.isEmpty else { return }
        let plaque = box(parent, width, height, 0.04, x, y, z, Palette.color("#fff3d4"))
        plaque.name = "buildingNameplate"
        let text = SCNText(string: name, extrusionDepth: 0)
        text.font = .systemFont(ofSize: 24, weight: .bold)
        text.firstMaterial?.diffuse.contents = Palette.color("#26213a")
        text.firstMaterial?.lightingModel = .constant
        let (lower, upper) = text.boundingBox
        let textWidth = upper.x - lower.x, textHeight = upper.y - lower.y
        guard textWidth > 0, textHeight > 0 else { return }
        let scale = min(width * 0.9 / textWidth, height * 0.7 / textHeight)
        let label = SCNNode(geometry: text)
        label.name = "buildingNameplateText"
        label.scale = SCNVector3(scale, scale, scale)
        label.position = SCNVector3(-(lower.x + upper.x) * scale / 2,
                                    -(lower.y + upper.y) * scale / 2, 0.025)
        plaque.addChildNode(label)
    }

    private func buildingRoadFacing(at position: GridPoint) -> CGFloat? {
        let roads = Set(snapshot.roads)
        // Prefer an adjoining road and keep ties stable across scene rebuilds.
        let sides: [(dx: Int, dy: Int, angle: CGFloat)] = [
            (0, 1, 0), (1, 0, .pi / 2), (-1, 0, -.pi / 2), (0, -1, .pi)
        ]
        for side in sides {
            var adjacent = position
            adjacent.x += side.dx
            adjacent.y += side.dy
            if roads.contains(adjacent) { return side.angle }
        }

        // Face the nearest road without altering the saved village layout.
        guard let nearest = roads.filter({ $0 != position }).min(by: {
            let a = abs($0.x - position.x) + abs($0.y - position.y)
            let b = abs($1.x - position.x) + abs($1.y - position.y)
            return a == b ? ($0.y == $1.y ? $0.x < $1.x : $0.y < $1.y) : a < b
        }) else { return nil }
        let dx = nearest.x - position.x, dy = nearest.y - position.y
        if abs(dx) > abs(dy) { return dx > 0 ? .pi / 2 : -.pi / 2 }
        return dy > 0 ? 0 : .pi
    }

    private func immigrantLanguageFlag(_ group: SCNNode, language: String) {
        let code = language.replacingOccurrences(of: "_", with: "-")
            .split(separator: "-", maxSplits: 1).first.map(String.init)?.lowercased() ?? language.lowercased()
        let x: Float = 0.49
        let z: Float = 0.67
        cylinder(group, 0.018, 0.5, x, 1.58, z, Palette.color("#79583e"))

        func flag(_ color: String, xOffset: Float = 0, yOffset: Float = 0,
                  width: CGFloat = 0.32, height: CGFloat = 0.22) {
            box(group, width, height, 0.018, x + xOffset, 1.72 + yOffset, z,
                Palette.color(color)).name = "immigrantLanguageFlag"
        }
        func horizontal(_ colors: [String]) {
            for (index, color) in colors.enumerated() {
                let stripeHeight: CGFloat = 0.22 / CGFloat(colors.count)
                flag(color, yOffset: Float(0.11 - stripeHeight * (CGFloat(index) + 0.5)),
                     height: stripeHeight)
            }
        }
        func vertical(_ colors: [String]) {
            for (index, color) in colors.enumerated() {
                let stripeWidth: CGFloat = 0.32 / CGFloat(colors.count)
                flag(color, xOffset: Float(-0.16 + stripeWidth * (CGFloat(index) + 0.5)),
                     width: stripeWidth)
            }
        }

        switch code {
        case "nl": horizontal(["#ae1c28", "#ffffff", "#21468b"])
        case "de": horizontal(["#111111", "#dd0000", "#ffce00"])
        case "es": horizontal(["#aa151b", "#f1bf00", "#aa151b"])
        case "fr": vertical(["#0055a4", "#ffffff", "#ef4135"])
        case "it": vertical(["#009246", "#ffffff", "#ce2b37"])
        case "ja":
            flag("#ffffff")
            let sun = SCNSphere(radius: 0.07)
            sun.firstMaterial?.diffuse.contents = Palette.color("#bc002d")
            let disk = SCNNode(geometry: sun)
            disk.scale = SCNVector3(1, 1, 0.12)
            disk.position = SCNVector3(x, 1.72, z + 0.025)
            group.addChildNode(disk)
        default:
            vertical(["#4f74a3", "#ffffff", "#d5a843"])
            let label = SCNText(string: String(code.prefix(2)).uppercased(), extrusionDepth: 0.002)
            label.font = NSFont.systemFont(ofSize: 0.18, weight: .bold)
            label.firstMaterial?.diffuse.contents = Palette.color("#222222")
            let letters = SCNNode(geometry: label)
            letters.scale = SCNVector3(0.55, 0.55, 0.55)
            letters.position = SCNVector3(x - 0.07, 1.68, z + 0.025)
            group.addChildNode(letters)
        }
    }

    private func plantFarm(_ group: SCNNode, appearance: BuildingAppearance, farmType: FarmType?, light: Double) {
        let soil = Palette.color(snapshot.season.hasSnowCover ? "#cbd2c8" : "#805b3c")
        let furrow = Palette.color(snapshot.season.hasSnowCover ? "#a8b8a8" : "#a87b50")
        let plants = Palette.color(snapshot.season.hasSnowCover ? "#8ba88a" : "#69a44f")
        let border = Palette.color(appearance.wallColorHex)
        box(group, 1.48, 0.12, 1.48, 0, 0.06, 0, border).name = "plantFarmBorder"
        box(group, 1.34, 0.06, 1.34, 0, 0.14, 0, soil).name = "plantFarmSoil"

        let rows = SCNNode()
        rows.name = "plantFarmRows"
        if !appearance.layoutIndex.isMultiple(of: 2) { rows.eulerAngles.y = .pi / 2 }
        group.addChildNode(rows)
        for z: Float in [-0.48, -0.16, 0.16, 0.48] {
            box(rows, 1.2, 0.045, 0.18, 0, 0.19, z, furrow)
            for x: Float in [-0.45, -0.15, 0.15, 0.45] {
                let plant: SCNNode
                if let farmType {
                    plant = FarmVisuals.crop(farmType, scale: 0.28)
                    plant.position = SCNVector3(x, 0.22, z)
                } else {
                    plant = SCNNode(geometry: SCNSphere(radius: 0.105))
                    plant.geometry?.firstMaterial?.diffuse.contents = plants
                    plant.scale = SCNVector3(1, 0.7, 1)
                    plant.position = SCNVector3(x, 0.27, z)
                }
                plant.name = "plantFarmCrop"
                rows.addChildNode(plant)
            }
        }
        farmShed(group, appearance: appearance, light: light)
    }

    private func animalFarm(_ group: SCNNode, appearance: BuildingAppearance, farmType: FarmType?, light: Double) {
        box(group, 1.48, 0.12, 1.48, 0, 0.06, 0, Palette.color(appearance.wallColorHex))
        box(group, 1.3, 0.06, 1.3, 0, 0.14, 0, Palette.color(snapshot.season.hasSnowCover ? "#d6e5dc" : "#91bd72"))
        for side: Float in [-0.66, 0.66] {
            for y: Float in [0.27, 0.43] {
                box(group, 0.055, 0.055, 1.32, side, y, 0, Palette.color("#b38c5d")).name = "farmFenceRail"
                box(group, 1.32, 0.055, 0.055, 0, y, side, Palette.color("#b38c5d")).name = "farmFenceRail"
            }
            for along: Float in [-0.66, 0, 0.66] {
                box(group, 0.075, 0.38, 0.075, side, 0.34, along, Palette.color("#98724c")).name = "farmFencePost"
                if along == 0 {
                    box(group, 0.075, 0.38, 0.075, along, 0.34, side, Palette.color("#98724c")).name = "farmFencePost"
                }
            }
        }
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        if let farmType, !dark {
            // Illustrative livestock fit entirely inside the rails and clear
            // the shed; actual snapshot animals retain their own map routes.
            for (x, z): (Float, Float) in [(-0.34, 0), (0.32, -0.04), (0, 0.36)] {
                let animal = FarmVisuals.animal(farmType, scale: 0.22)
                animal.position = SCNVector3(x, 0.18, z)
                group.addChildNode(animal)
            }
        }
        farmShed(group, appearance: appearance, light: light)
    }

    private func farmShed(_ group: SCNNode, appearance: BuildingAppearance, light: Double) {
        let shed = SCNNode()
        shed.name = "farmShed"
        shed.position = SCNVector3(-0.49, 0.18, -0.48)
        shed.scale = SCNVector3(1, 2.8, 1)
        group.addChildNode(shed)
        fourSidedBuildingBody(shed, width: 0.42, depth: 0.35,
                              wall: Palette.color(appearance.wallColorHex), light: light,
                              height: 0.38, bottom: 0.15, thickness: 0.045,
                              windowWidth: 0.10, windowHeight: 0.10,
                              centersBySide: [[], [0], [0], [0]])
        roof(shed, radius: 0.34, height: 0.24, x: 0, y: 0.49, z: 0,
             color: Palette.color(snapshot.season.hasSnowCover ? "#f0f7f7" : (appearance.roofColorHex ?? "#8b3a2f")))
        box(shed, 0.25, 0.25, 0.025, 0, 0.125, 0.19, Palette.color("#714b33"))
    }

    private func schoolPlayground(_ root: SCNNode, occupied: inout Set<GridPoint>) {
        guard let school = snapshot.school,
              let building = snapshot.buildings.first(where: { $0.id == school.buildingID && $0.type == .school }) else { return }

        let offsets = [(0, 1), (1, 0), (0, -1), (-1, 0),
                       (1, 1), (1, -1), (-1, -1), (-1, 1)]
        guard let offset = offsets.first(where: { offset in
            let x = building.position.x + offset.0
            let y = building.position.y + offset.1
            return !occupied.contains(where: { $0.x == x && $0.y == y })
        }) else { return }
        var playgroundPoint = building.position
        playgroundPoint.x += offset.0
        playgroundPoint.y += offset.1
        occupied.insert(playgroundPoint)

        let yard = SCNNode()
        yard.name = "schoolPlayground"
        yard.position = SCNVector3(Float(building.position.x + offset.0), 0, Float(building.position.y + offset.1))
        root.addChildNode(yard)
        box(yard, 0.82, 0.035, 0.82, 0, 0.02, 0, Palette.color(snapshot.season.hasSnowCover ? "#e5e9d8" : "#b9d994"))
        let wood = Palette.color("#8a6546")
        for side: Float in [-1, 1] {
            for along: Float in [-0.36, 0, 0.36] {
                box(yard, 0.055, 0.3, 0.055, side * 0.42, 0.17, along, wood)
                box(yard, 0.055, 0.3, 0.055, along, 0.17, side * 0.42, wood)
            }
            box(yard, 0.05, 0.08, 0.78, side * 0.42, 0.24, 0, wood)
            box(yard, 0.78, 0.08, 0.05, 0, 0.24, side * 0.42, wood)
        }

        // A swing and slide make this clearly a playground without adding
        // simulated children or placing anything on a road cell.
        let frame = Palette.color("#d66d73")
        for side: Float in [-1, 1] {
            let support = box(yard, 0.045, 0.62, 0.045, -0.22 + side * 0.12, 0.34, -0.12, frame)
            support.eulerAngles.z = CGFloat(side) * 0.18
        }
        box(yard, 0.46, 0.055, 0.055, -0.22, 0.66, -0.12, frame)
        let swing = SCNNode()
        swing.name = "walkPlayground:swing:\(school.buildingID)"
        swing.position = SCNVector3(-0.22, 0.66, -0.12)
        yard.addChildNode(swing)
        for x: Float in [-0.07, 0.07] {
            box(swing, 0.025, 0.36, 0.025, x, -0.21, 0, Palette.color("#d9bd77"))
        }
        box(swing, 0.2, 0.045, 0.14, 0, -0.39, 0, Palette.color("#e8a84a"))

        let slideGroup = SCNNode()
        slideGroup.name = "walkPlayground:slide:\(school.buildingID)"
        yard.addChildNode(slideGroup)
        box(slideGroup, 0.055, 0.45, 0.055, 0.2, 0.25, 0.12, Palette.color("#4e9bb5"))
        box(slideGroup, 0.055, 0.45, 0.055, 0.38, 0.25, 0.12, Palette.color("#4e9bb5"))
        let slide = box(slideGroup, 0.26, 0.055, 0.48, 0.29, 0.2, 0.36, Palette.color("#e47d67"))
        slide.eulerAngles.x = -0.34
    }

    private func houseGardens(_ root: SCNNode, occupied: inout Set<GridPoint>) {
        let offsets = [(0, -1), (1, 0), (-1, 0), (0, 1)]
        for house in snapshot.houses.sorted(by: { $0.id < $1.id }) {
            guard let offset = offsets.first(where: { dx, dy in
                var point = house.position
                point.x += dx
                point.y += dy
                return !occupied.contains(point)
            }) else { continue }
            var point = house.position
            point.x += offset.0
            point.y += offset.1
            occupied.insert(point)
            let yard = SCNNode()
            yard.name = "houseGarden:\(house.id)"
            yard.position = SCNVector3(Float(point.x), 0, Float(point.y))
            root.addChildNode(yard)
            let path = box(root, offset.0 == 0 ? 0.18 : 0.3, 0.02,
                           offset.1 == 0 ? 0.18 : 0.3,
                           Float(house.position.x) + Float(offset.0) * 0.5, 0.025,
                           Float(house.position.y) + Float(offset.1) * 0.5, Palette.color("#cfbb96"))
            path.name = "houseGardenPath:\(house.id)"
            box(yard, 0.84, 0.025, 0.84, 0, 0.015, 0,
                Palette.color(snapshot.season.hasSnowCover ? "#e5e9d8" : "#b8d993"))
            let hasChild = snapshot.workers.contains {
                !$0.isDead && $0.kind == .child && $0.homeID == house.id
            }
            let wood = Palette.color("#80583d")
            for side: Float in [-1, 1] {
                for along: Float in [-0.4, 0, 0.4] {
                    if !(along == 0 && Float(offset.0) == -side) {
                        box(yard, 0.035, 0.3, 0.035, side * 0.4, 0.15, along, wood)
                    }
                    if !(along == 0 && Float(offset.1) == -side) {
                        box(yard, 0.035, 0.3, 0.035, along, 0.15, side * 0.4, wood)
                    }
                }
                for height: Float in [0.1, 0.23] {
                    if Float(offset.0) == -side {
                        for along: Float in [-0.25, 0.25] {
                            box(yard, 0.025, 0.025, 0.3, side * 0.4, height, along, wood)
                        }
                    } else {
                        box(yard, 0.025, 0.025, 0.8, side * 0.4, height, 0, wood)
                    }
                    if Float(offset.1) == -side {
                        for along: Float in [-0.25, 0.25] {
                            box(yard, 0.3, 0.025, 0.025, along, height, side * 0.4, wood)
                        }
                    } else {
                        box(yard, 0.8, 0.025, 0.025, 0, height, side * 0.4, wood)
                    }
                }
            }
            if hasChild {
                let frame = Palette.color("#d66d73")
                for side: Float in [-1, 1] {
                    let support = box(yard, 0.04, 0.55, 0.04, side * 0.23, 0.29, -0.12, frame)
                    support.eulerAngles.z = CGFloat(side) * -0.15
                }
                box(yard, 0.55, 0.04, 0.04, 0, 0.57, -0.12, frame)
                for x: Float in [-0.08, 0.08] {
                    box(yard, 0.018, 0.32, 0.018, x, 0.39, -0.12, wood)
                }
                box(yard, 0.22, 0.035, 0.12, 0, 0.22, -0.12, wood)
                box(yard, 0.34, 0.08, 0.26, 0.1, 0.07, 0.23, Palette.color("#d8bb80"))
                let bench = SCNNode()
                bench.name = "walkParkBench:house:\(house.id)"
                bench.position = SCNVector3(-0.2, 0, 0.23)
                yard.addChildNode(bench)
                box(bench, 0.22, 0.035, 0.13, 0, 0.22, 0, wood).name = "walkSeatSurface"
                for x: Float in [-0.08, 0.08] {
                    box(bench, 0.025, 0.2, 0.025, x, 0.11, 0, wood)
                }
            } else {
                cylinder(yard, 0.11, 0.05, -0.21, 0.26, -0.12, Palette.color("#484844"))
                let bench = SCNNode()
                bench.name = "walkParkBench:house:\(house.id)"
                bench.position = SCNVector3(0.19, 0, 0.18)
                yard.addChildNode(bench)
                for side: Float in [-1, 1] {
                    box(yard, 0.035, 0.23, 0.035, -0.21 + side * 0.065, 0.12, -0.12, wood)
                    box(bench, 0.05, 0.15, 0.05, side * 0.11, 0.08, 0, wood)
                }
                box(bench, 0.3, 0.05, 0.14, 0, 0.17, 0, wood).name = "walkSeatSurface"
                box(bench, 0.3, 0.18, 0.04, 0, 0.27, 0.05, wood)
            }
            let diners = snapshot.workers.filter {
                $0.homeID == house.id && $0.dinnerLocation == .garden
            }.sorted { $0.id < $1.id }
            if !diners.isEmpty {
                box(yard, 0.32, 0.035, 0.18, 0, 0.19, 0, wood).name = "gardenDinnerTable"
                for (index, diner) in diners.enumerated() {
                    villager(root, worker: diner, position: house.position)
                    if let figure = root.childNode(withName: "workerID:\(diner.id)", recursively: false) {
                        let column = Float(index / 2) * 0.12 - 0.12
                        let row: Float = index.isMultiple(of: 2) ? -0.14 : 0.14
                        figure.position = SCNVector3(Float(point.x) + column, 0, Float(point.y) + row)
                        figure.childNode(withName: "villagerDirection", recursively: false)?.eulerAngles.y = row < 0 ? 0 : .pi
                    }
                }
            }
        }
    }

    private func chickenCoop(_ parent: SCNNode, buildingID: ID?, wall: NSColor, roofColor: NSColor?, light: Double) {
        let wood = Palette.color("#76543d")
        let darkWood = Palette.color("#573e30")
        let floor = Palette.color("#d9c18c")
        let group = SCNNode(); group.position = SCNVector3(0, 0, -0.34); parent.addChildNode(group)

        // Low, broad walls and a steep two-plane roof distinguish the coop
        // from the village's ordinary gable-roofed houses.
        let windowColor = Palette.color(light < 0.1 ? "#252d31" : "#a8d3dd")
        fourSidedBuildingBody(group, width: 1.18, depth: 1.06, wall: wall, light: light,
                              height: 1.05, bottom: 0.59, windowWidth: 0.32,
                              windowHeight: 0.26, centersBySide: [[-0.4], [0], [-0.3, 0.3], [0]],
                              windowColor: windowColor, finish: .wood)
        // SCNPyramid starts at y = 0 (unlike the centred roof boxes), and
        // narrows in depth as well as width. Use a constant-depth gable whose
        // upper edges follow the undersides of the two actual roof panels.
        let roofAngle: CGFloat = 0.62
        let roofCenterX: CGFloat = 0.3, roofCenterY: CGFloat = 1.25
        let roofThickness: CGFloat = 0.11, halfWallWidth: CGFloat = 1.18 / 2
        let roofSlope = tan(roofAngle)
        let gablePeak = roofCenterY + roofCenterX * roofSlope
            - roofThickness / (2 * cos(roofAngle)) + 0.005
        let gableBase = gablePeak - halfWallWidth * roofSlope
        let gableHeight = gablePeak - gableBase
        let gablePath = NSBezierPath()
        gablePath.move(to: NSPoint(x: -halfWallWidth, y: -gableHeight / 2))
        gablePath.line(to: NSPoint(x: 0, y: gableHeight / 2))
        gablePath.line(to: NSPoint(x: halfWallWidth, y: -gableHeight / 2))
        gablePath.close()
        for z: Float in [-0.45, 0.45] {
            let gable = SCNShape(path: gablePath, extrusionDepth: 0.16)
            gable.firstMaterial?.diffuse.contents = wall
            let wallPiece = SCNNode(geometry: gable)
            wallPiece.name = "coopGableWall"
            wallPiece.position = SCNVector3(0, gableBase + gableHeight / 2, CGFloat(z))
            group.addChildNode(wallPiece)
        }
        box(group, 1.08, 0.045, 0.96, 0, 0.045, 0, floor)
        if let roofColor {
            let leftRoof = box(group, 0.82, roofThickness, 1.28, -Float(roofCenterX), Float(roofCenterY), 0, roofColor)
            leftRoof.eulerAngles.z = roofAngle
            let rightRoof = box(group, 0.82, roofThickness, 1.28, Float(roofCenterX), Float(roofCenterY), 0, roofColor)
            rightRoof.eulerAngles.z = -roofAngle
            // The chamfered slopes leave a slit at their meeting edge.
            let ridge = SCNNode(geometry: SCNBox(width: 0.16, height: 0.08, length: 1.28, chamferRadius: 0))
            ridge.geometry?.firstMaterial?.diffuse.contents = roofColor
            ridge.position = SCNVector3(0, 1.51, 0)
            group.addChildNode(ridge)
            if snapshot.season.hasSnowCover {
                let snow = Palette.color("#f0f7f7")
                let leftSnow = box(group, 0.82, 0.035, 1.28, -0.34, 1.31, 0, snow)
                leftSnow.name = "coopRoofSnow"
                leftSnow.eulerAngles.z = 0.62
                let rightSnow = box(group, 0.82, 0.035, 1.28, 0.34, 1.31, 0, snow)
                rightSnow.name = "coopRoofSnow"
                rightSnow.eulerAngles.z = -0.62
                let snowRidge = SCNNode(geometry: SCNBox(width: 0.16, height: 0.06, length: 1.28, chamferRadius: 0))
                snowRidge.name = "coopRoofSnow"
                snowRidge.geometry?.firstMaterial?.diffuse.contents = snow
                snowRidge.position = SCNVector3(0, 1.56, 0)
                group.addChildNode(snowRidge)
            }
        }

        // Main entrance, small chicken pop-hole, and ramp.
        box(group, 0.31, 0.85, 0.035, 0, 0.425, 0.55, wood)
        box(group, 0.22, 0.19, 0.035, 0.39, 0.18, 0.55, darkWood)
        let ramp = box(group, 0.25, 0.045, 0.3, 0.39, 0.08, 0.6, wood)
        ramp.eulerAngles.x = -0.24
        for rung: Float in [0.52, 0.61, 0.7] {
            box(group, 0.27, 0.025, 0.035, 0.39, 0.12 - (rung - 0.52) * 0.22, rung, Palette.color("#c19a67"))
        }

        // A cross-barred window and visible nest boxes read as coop fixtures;
        // no decorative animal or stockpile is fabricated.
        if let buildingID,
           let coop = snapshot.coops.first(where: { $0.buildingID == buildingID }) {
            // Foraging birds appear in animals; birds inside the coop do not.
            // Use the coop's actual membership instead of looking for nil
            // positions in an array that omits indoor chickens altogether.
            let outdoorIDs = Set(snapshot.animals.map(\.id))
            let indoorBirds = coop.animals.filter {
                guard let id = $0.id else { return false }
                return !outdoorIDs.contains(id)
            }
            for (index, animal) in indoorBirds.prefix(3).enumerated() {
                let x = -0.48 + Float(index) * 0.08
                let birdColor = Palette.color(animal.isChick ? "#f8d85c" :
                                              animal.isRooster ? "#c87853" : "#efe1be")
                let body = SCNNode(geometry: SCNSphere(radius: animal.isChick ? 0.055 : 0.07))
                body.name = "coopAnimalDisplay"
                body.geometry?.firstMaterial?.diffuse.contents = birdColor
                body.scale = SCNVector3(1, 0.78, 0.55)
                body.position = SCNVector3(x, 0.48, 0.49)
                group.addChildNode(body)
                let head = SCNNode(geometry: SCNSphere(radius: 0.045))
                head.name = "coopAnimalDisplay"
                head.geometry?.firstMaterial?.diffuse.contents = birdColor
                head.position = SCNVector3(x + 0.025, 0.55, 0.49)
                group.addChildNode(head)
                if animal.isRooster {
                    let comb = SCNNode(geometry: SCNSphere(radius: 0.025))
                    comb.name = "coopAnimalDisplay"
                    comb.geometry?.firstMaterial?.diffuse.contents = Palette.color("#d94949")
                    comb.position = SCNVector3(x + 0.025, 0.59, 0.49)
                    group.addChildNode(comb)
                }
            }
        }
        box(group, 0.28, 0.2, 0.22, -0.46, 0.2, -0.25, wood)
        box(group, 0.2, 0.09, 0.12, -0.46, 0.35, -0.25, Palette.color("#cfad70"))
        cylinder(group, 0.035, 0.62, 0.35, 0.45, -0.36, wood)

        // The run faces the nearest road without changing the engine position.
        let fence = Palette.color("#9b7049")
        box(parent, 1.15, 0.035, 0.63, 0, 0.025, 0.57, Palette.color("#b8c982")).name = "coopRun"
        for side: Float in [-1, 1] {
            for z: Float in [0.28, 0.86] {
                box(parent, 0.045, 0.3, 0.045, side * 0.57, 0.15, z, fence)
            }
            box(parent, 0.045, 0.06, 0.62, side * 0.57, 0.25, 0.57, fence)
        }
        box(parent, 1.18, 0.06, 0.045, 0, 0.25, 0.86, fence)

        // The raised sign is attached to the coop itself: no map cell or
        // simulated building position is moved to make it visible.
        let sign = SCNNode()
        sign.name = "chickenCoopSign"
        group.addChildNode(sign)
        for side: Float in [-1, 1] {
            box(sign, 0.045, 0.54, 0.045, side * 0.42, 1.31, 0.57, darkWood)
        }
        let plaque = box(sign, 1.22, 0.3, 0.07, 0, 1.63, 0.57, darkWood)
        plaque.name = "chickenCoopNamePlaque"

        let emblem = SCNNode(geometry: SCNSphere(radius: 0.105))
        emblem.name = "chickenCoopEmblem"
        emblem.position = SCNVector3(0, 1.64, 0.635)
        emblem.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff2d6")
        sign.addChildNode(emblem)
        box(sign, 0.07, 0.075, 0.06, 0, 1.76, 0.635, Palette.color("#cb5550"))
        box(sign, 0.07, 0.045, 0.06, 0.10, 1.63, 0.64, Palette.color("#e7ad4a"))
    }

    private func market(_ group: SCNNode, layout: Int, color: NSColor) {
        let wood = Palette.color("#80583d")
        let produce = [Palette.color("#d77851"), Palette.color("#e5c25e"), Palette.color("#82a75e")]
        box(group, 1.42, 0.08, 1.28, 0, 0.04, 0, Palette.color("#c7b497")).name = "marketGround"
        // The six arrangements are open-air counters, not a roof or enclosed building.
        let arrangements: [[(Float, Float, Bool)]] = [
            [(-0.4, 0, false), (0.4, 0, false)],
            [(-0.4, -0.25, false), (0.4, 0.25, false)],
            [(-0.35, -0.3, true), (0.35, 0.3, true)],
            [(-0.4, -0.22, false), (0.4, -0.22, false), (0, 0.38, true)],
            [(-0.4, 0, false), (0.4, 0, false), (0, -0.4, true)],
            [(-0.38, -0.28, true), (0.38, -0.28, true), (0, 0.32, true)]
        ]
        let chosen = (0..<arrangements.count).contains(layout) ? layout : 0
        for (index, (x, z, sideways)) in arrangements[chosen].enumerated() {
            let stall = SCNNode(); stall.position = SCNVector3(x, 0, z)
            if sideways { stall.eulerAngles.y = .pi / 2 }
            group.addChildNode(stall)
            box(stall, 0.48, 0.09, 0.28, 0, 0.43, 0, color).name = "marketCounter"
            for side: Float in [-1, 1] {
                box(stall, 0.07, 0.4, 0.07, side * 0.19, 0.21, 0, wood)
            }
            for item in 0..<3 {
                let good = SCNNode(geometry: SCNSphere(radius: 0.065))
                good.geometry?.firstMaterial?.diffuse.contents = produce[(index + item) % produce.count]
                good.position = SCNVector3(-0.14 + Float(item) * 0.14, 0.54, 0)
                stall.addChildNode(good)
            }
        }
    }

    private func buildingLayout(_ group: SCNNode, index: Int, width: CGFloat, bodyHeight: CGFloat,
                                wall: NSColor, roofColor: NSColor?) {
        let wood = Palette.color("#80583d")
        let roofTint = roofColor.map { snapshot.season.hasSnowCover ? Palette.color("#f0f7f7") : $0 }
        switch index {
        case 1:
            // A covered entrance, with a clear view of the existing door.
            for side: Float in [-1, 1] {
                box(group, 0.08, 0.86, 0.08, side * 0.35, 0.43, 0.84, wall)
            }
            if let roofTint { box(group, 0.86, 0.12, 0.48, 0, 0.91, 0.75, roofTint) }
        case 2:
            box(group, 0.4, 0.68, 0.65, Float(width / 2) + 0.14, 0.34, -0.12, wall)
            if let roofTint {
                roof(group, radius: 0.52, height: 0.35, x: Float(width / 2) + 0.14, y: 0.85, z: -0.12, color: roofTint)
            }
        case 3:
            let dormer = SCNNode(); dormer.position = SCNVector3(0, bodyHeight - 0.03, 0.38); group.addChildNode(dormer)
            box(dormer, 0.4, 0.4, 0.34, 0, 0.2, 0, wall)
            if let roofTint {
                roof(group, radius: 0.36, height: 0.3, x: 0, y: Float(bodyHeight + 0.52), z: 0.38, color: roofTint)
            }
        case 4:
            let bay = SCNNode(); bay.position = SCNVector3(-Float(width / 2), 0.3, 0.5); group.addChildNode(bay)
            windowedBody(bay, width: 0.3, height: 0.5, depth: 0.28, bottom: 0, wall: wall,
                         windows: [(0, 0.2)], windowBottom: 0.18, windowHeight: 0.22)
            if let roofTint { box(group, 0.38, 0.09, 0.36, -Float(width / 2), 0.84, 0.5, roofTint) }
            insetWindow(bay, x: 0, y: 0.29, z: 0.05, width: 0.2, height: 0.22,
                        color: Palette.color("#b4dce6"), barColor: wood)
        case 5:
            box(group, 0.86, 0.1, 0.32, 0, 0.94, 0.68, wall)
            for side: Float in [-1, 1] {
                box(group, 0.06, 0.3, 0.06, side * 0.38, 1.12, 0.81, wood)
            }
            box(group, 0.82, 0.06, 0.06, 0, 1.26, 0.81, wood)
        default: break
        }
    }

    private func buildingDetails(_ group: SCNNode, type: BuildingType) {
        let wood = Palette.color("#80583d"), metal = Palette.color("#87939a")
        switch type {
        case .chickenCoop:
            // Coop details are built by chickenCoop() so the fixtures remain
            // visible against its distinct low walls and steep roof.
            break
        case .woodGathererOffice, .woodWorker:
            for y: Float in [0.13, 0.27, 0.41] {
                let log = cylinder(group, 0.11, 0.48, 0.67, y, 0.22, wood)
                log.eulerAngles.x = .pi / 2
            }
            if type == .woodWorker {
                box(group, 0.3, 0.06, 0.22, -0.62, 0.4, 0.35, wood)
                box(group, 0.05, 0.4, 0.05, -0.62, 0.2, 0.35, wood)
                let saw = SCNNode(); saw.name = "woodSaw"
                saw.position = SCNVector3(-0.43, 0.64, 0.57)
                saw.eulerAngles.z = -0.25
                group.addChildNode(saw)
                box(saw, 0.33, 0.1, 0.025, 0, 0, 0, metal)
                for i in 0..<7 {
                    let tooth = SCNNode(geometry: SCNPyramid(width: 0.045, height: 0.045, length: 0.025))
                    tooth.geometry?.firstMaterial?.diffuse.contents = metal
                    tooth.position = SCNVector3(-0.14 + Float(i) * 0.045, -0.065, 0)
                    tooth.eulerAngles.z = .pi
                    saw.addChildNode(tooth)
                }
                box(saw, 0.09, 0.16, 0.04, -0.2, 0.025, 0, wood)
            } else {
                let axe = box(group, 0.06, 0.44, 0.06, -0.55, 0.27, 0.61, wood)
                axe.eulerAngles.z = -0.35
                box(group, 0.21, 0.12, 0.06, -0.47, 0.46, 0.61, metal)
            }
        case .ironGathererOffice, .stoneGathererOffice:
            let ore = type == .ironGathererOffice ? metal : Palette.color("#b5aba0")
            for (x, z): (Float, Float) in [(0.56, 0.52), (0.68, 0.36), (0.51, 0.3)] {
                if type == .ironGathererOffice {
                    let nugget = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.13, height: 0.25))
                    nugget.geometry?.firstMaterial?.diffuse.contents = Palette.color("#647985")
                    nugget.position = SCNVector3(x, 0.125, z)
                    nugget.eulerAngles.z = 0.2
                    group.addChildNode(nugget)
                    box(group, 0.035, 0.10, 0.025, x, 0.15, z + 0.1, Palette.color("#c5d3d5"))
                } else {
                    box(group, 0.22, 0.18, 0.2, x, 0.12, z, ore)
                }
            }
            if type == .ironGathererOffice {
                let handle = box(group, 0.06, 0.5, 0.06, -0.55, 0.3, 0.6, wood)
                handle.eulerAngles.z = -0.35
                let pick = SCNNode(); pick.name = "gathererPickaxe"
                pick.position = SCNVector3(-0.46, 0.52, 0.6)
                pick.eulerAngles.z = 0.2
                group.addChildNode(pick)
                box(pick, 0.16, 0.06, 0.06, 0, 0, 0, metal)
                for side: Float in [-1, 1] {
                    let tip = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.035, height: 0.16))
                    tip.geometry?.firstMaterial?.diffuse.contents = metal
                    tip.position = SCNVector3(side * 0.15, -0.015, 0)
                    tip.eulerAngles.z = CGFloat(side) * -.pi / 2 - CGFloat(side) * 0.2
                    pick.addChildNode(tip)
                }
                // Illustrative hard hats on a wall shelf, not worker equipment.
                let hats = SCNNode(); hats.name = "ironOfficeExteriorHelmets"
                hats.position = SCNVector3(0.39, 0.7, 0.63)
                group.addChildNode(hats)
                box(hats, 0.35, 0.035, 0.16, 0, -0.045, 0, wood)
                for x: Float in [-0.085, 0.085] {
                    let helmet = SCNNode(geometry: SCNSphere(radius: 0.075))
                    helmet.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e8bf48")
                    helmet.scale = SCNVector3(1, 0.65, 1)
                    helmet.position = SCNVector3(x, 0.015, 0)
                    hats.addChildNode(helmet)
                    cylinder(hats, 0.09, 0.018, x, -0.015, 0, Palette.color("#d8a936"))
                }
            } else {
                // A broad mallet, rather than the iron office's pointed pick.
                let hammer = SCNNode(); hammer.name = "stoneOfficeExteriorHammer"
                hammer.position = SCNVector3(-0.48, 0.48, 0.62)
                hammer.eulerAngles.z = -0.25
                group.addChildNode(hammer)
                box(hammer, 0.075, 0.82, 0.075, 0, 0, 0, wood)
                box(hammer, 0.38, 0.20, 0.14, 0, 0.38, 0, Palette.color("#777c7d"))
                for x: Float in [-0.15, 0.15] {
                    box(hammer, 0.035, 0.21, 0.15, x, 0.38, 0, metal)
                }
            }
        case .forge:
            box(group, 0.28, 0.18, 0.22, 0.65, 0.27, 0.35, metal)
            box(group, 0.15, 0.24, 0.15, 0.65, 0.12, 0.35, wood)
            let furnace = SCNNode(); furnace.name = "forgeFurnace"
            furnace.position = SCNVector3(-0.48, 0, 0.48); group.addChildNode(furnace)
            let brick = Palette.color("#9b6954")
            box(furnace, 0.3, 0.08, 0.25, 0, 0.04, 0, brick)
            box(furnace, 0.07, 0.3, 0.25, -0.115, 0.23, 0, brick)
            box(furnace, 0.07, 0.3, 0.25, 0.115, 0.23, 0, brick)
            box(furnace, 0.16, 0.3, 0.07, 0, 0.23, -0.09, brick)
            box(furnace, 0.3, 0.08, 0.25, 0, 0.42, 0, brick)
            box(furnace, 0.15, 0.22, 0.14, 0, 0.57, -0.02, brick)
            let embers = box(furnace, 0.14, 0.035, 0.13, 0, 0.11, 0.03, Palette.color("#ef7d35"))
            embers.geometry?.firstMaterial?.emission.contents = Palette.color("#b9451e")
        case .stoneMasonry:
            for (x, y): (Float, Float) in [(0.55, 0.12), (0.75, 0.12), (0.65, 0.3)] {
                box(group, 0.19, 0.16, 0.22, x, y, 0.35, Palette.color("#b5aba0"))
            }
            box(group, 0.06, 0.38, 0.06, -0.55, 0.25, 0.62, wood)
            box(group, 0.22, 0.1, 0.08, -0.55, 0.44, 0.62, metal)
        case .huntingOffice:
            for side: Float in [-1, 1] {
                let antler = box(group, 0.06, 0.27, 0.06, side * 0.16, 1.0, 0.6, wood)
                antler.eulerAngles.z = CGFloat(side) * -0.55
            }
            box(group, 0.2, 0.12, 0.08, 0, 0.89, 0.6, wood)
            // A non-graphic, decorative rabbit hanging from a facade bracket.
            // It is not a gatherable, animal or indication of collected stock.
            let display = SCNNode(); display.name = "huntingOfficeHangingRabbit"
            display.position = SCNVector3(0.43, 0, 0.66)
            group.addChildNode(display)
            box(display, 0.19, 0.045, 0.08, 0, 1.08, -0.02, wood)
            cylinder(display, 0.012, 0.19, 0, 0.98, 0, Palette.color("#d3bd8f"))
            let body = SCNNode(geometry: SCNSphere(radius: 0.12))
            body.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b99a79")
            body.scale = SCNVector3(0.72, 1.25, 0.58)
            body.position = SCNVector3(0, 0.77, 0)
            display.addChildNode(body)
            let head = SCNNode(geometry: SCNSphere(radius: 0.07))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b99a79")
            head.position = SCNVector3(0, 0.59, 0)
            display.addChildNode(head)
            for side: Float in [-1, 1] {
                let ear = box(display, 0.035, 0.14, 0.035, side * 0.035, 0.50, 0, Palette.color("#b99a79"))
                ear.eulerAngles.z = CGFloat(side) * 0.18
                let foot = box(display, 0.035, 0.10, 0.035, side * 0.04, 0.91, 0, Palette.color("#b99a79"))
                foot.eulerAngles.z = CGFloat(side) * -0.18
            }
        case .farmPlants:
            break
        case .farmAnimals:
            for x: Float in [-0.7, -0.4] {
                box(group, 0.06, 0.4, 0.06, x, 0.2, 0.78, wood)
            }
            box(group, 0.36, 0.06, 0.06, -0.55, 0.28, 0.78, wood)
            box(group, 0.36, 0.06, 0.06, -0.55, 0.13, 0.78, wood)
        case .school:
            box(group, 0.28, 0.24, 0.05, 0, 1.05, 0.58, Palette.color("#597d65"))
            box(group, 0.16, 0.025, 0.02, 0, 1.05, 0.62, Palette.color("#f4e9d3"))
        case .restaurant:
            let table = SCNNode(); table.name = "restaurantExteriorTable"
            table.position = SCNVector3(0.55, 0, 0.62); group.addChildNode(table)
            box(table, 0.34, 0.04, 0.24, 0, 0.24, 0, wood)
            for (x, z): (Float, Float) in [(-0.13, -0.09), (0.13, -0.09), (-0.13, 0.09), (0.13, 0.09)] {
                box(table, 0.04, 0.24, 0.04, x, 0.12, z, wood)
            }
            box(table, 0.26, 0.015, 0.18, 0, 0.265, 0, Palette.color("#f2e6d0"))
            let sign = SCNNode(); sign.name = "restaurantSign"
            sign.position = SCNVector3(-0.55, 0, 0.62); group.addChildNode(sign)
            box(sign, 0.05, 0.55, 0.05, 0, 0.275, 0, wood)
            box(sign, 0.28, 0.18, 0.04, 0, 0.56, 0, Palette.color("#7a4b2f"))
            box(sign, 0.20, 0.03, 0.05, 0, 0.56, 0.01, Palette.color("#f5e7c8"))
        case .main, .house, .market: break
        }
    }

    private func restaurantTerraceOffset(position: GridPoint, level: Int,
                                         hasTerraceDinner: Bool) -> (dx: Float, dz: Float)? {
        guard level >= 10 || hasTerraceDinner else { return nil }
        var blocked = Set(snapshot.houses.map(\.position))
        blocked.formUnion(snapshot.buildings.map(\.position))
        blocked.formUnion(snapshot.roads)
        blocked.formUnion(snapshot.squareCells)
        blocked.formUnion(snapshot.squareFootpaths)
        blocked.insert(snapshot.castle.position)
        // Prefer south/east/west/north; deterministic.
        let candidates: [(Int, Int)] = [(0, 1), (1, 0), (-1, 0), (0, -1)]
        for (dx, dz) in candidates {
            var p = position
            p.x += dx
            p.y += dz
            if !blocked.contains(p) { return (Float(dx), Float(dz)) }
        }
        return nil
    }

    private func professionSign(_ group: SCNNode, type: BuildingType, bodyHeight: CGFloat) {
        let color: NSColor
        switch type {
        case .woodWorker: color = Palette.color("#64f6a2")
        case .forge: color = Palette.color("#ff9971")
        case .stoneMasonry: color = Palette.color("#8bd5ff")
        case .woodGathererOffice: color = Palette.color("#7df6a6")
        case .ironGathererOffice: color = Palette.color("#8de9ff")
        case .stoneGathererOffice: color = Palette.color("#ffd27a")
        case .huntingOffice: color = Palette.color("#ff9da8")
        default: return
        }
        let sign = SCNNode(); sign.name = "professionSign:\(type.rawValue)"
        let isOffice = [.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice].contains(type)
        sign.position = SCNVector3(0, isOffice ? bodyHeight + 0.73 : 1.07, isOffice ? 0.43 : 0.64)
        group.addChildNode(sign)
        if isOffice {
            for side: Float in [-1, 1] {
                let hunting = type == .huntingOffice
                box(sign, 0.035, hunting ? 0.64 : 0.42, 0.035,
                    side * 0.25, hunting ? -0.43 : -0.32, -0.03, Palette.color("#584e45"))
            }
        }
        box(sign, 0.65, 0.3, 0.07, 0, 0, 0, Palette.color("#384348"))
        func stroke(_ w: CGFloat, _ h: CGFloat, _ x: Float, _ y: Float, angle: CGFloat = 0) {
            let part = box(sign, w, h, 0.04, x, y, 0.065, color)
            part.eulerAngles.z = angle
            part.geometry?.firstMaterial?.emission.contents = color
        }
        switch type {
        case .woodWorker:
            stroke(0.06, 0.19, 0, 0)
            stroke(0.22, 0.06, 0, 0.07)
            stroke(0.14, 0.06, 0, 0.015)
        case .forge:
            stroke(0.28, 0.07, 0, 0.03)
            stroke(0.10, 0.12, 0, -0.035)
            stroke(0.22, 0.05, 0, -0.1)
        case .stoneMasonry:
            stroke(0.3, 0.05, 0, 0.065)
            stroke(0.3, 0.05, 0, -0.005)
            stroke(0.3, 0.05, 0, -0.075)
            stroke(0.04, 0.08, -0.06, 0.035)
            stroke(0.04, 0.08, 0.07, -0.04)
        case .woodGathererOffice:
            stroke(0.045, 0.18, 0, -0.025)
            stroke(0.14, 0.045, -0.045, 0.025, angle: -0.65)
            stroke(0.14, 0.045, 0.045, 0.025, angle: 0.65)
            stroke(0.11, 0.045, 0, 0.09)
        case .ironGathererOffice:
            stroke(0.045, 0.20, 0, 0, angle: -0.35)
            stroke(0.23, 0.045, 0.035, 0.07, angle: 0.18)
        case .stoneGathererOffice:
            stroke(0.24, 0.05, 0, -0.07)
            stroke(0.18, 0.05, 0, 0.07)
            stroke(0.05, 0.13, -0.11, 0, angle: -0.35)
            stroke(0.05, 0.13, 0.11, 0, angle: 0.35)
        case .huntingOffice:
            stroke(0.045, 0.20, 0, 0)
            stroke(0.14, 0.04, -0.045, 0.04, angle: -0.7)
            stroke(0.14, 0.04, 0.045, 0.04, angle: 0.7)
            stroke(0.12, 0.04, 0, -0.07)
        default: break
        }
    }

    private func themedDetails(_ group: SCNNode, type: BuildingType, index: Int) {
        guard (1...5).contains(index) else { return }
        let detail = SCNNode()
        detail.name = "themedDesign:\(type.rawValue):\(index)"
        group.addChildNode(detail)
        let wood = Palette.color("#795438")
        let stone = Palette.color("#b5aaa0")
        let green = Palette.color("#6a9857")
        let gold = Palette.color("#e3c677")

        if type == .house {
            switch index {
            case 1:
                for x: Float in [-0.52, 0.52] {
                    box(detail, 0.07, 0.94, 0.03, x, 0.53, 0.6, wood)
                }
                box(detail, 1.08, 0.07, 0.03, 0, 0.95, 0.6, wood)
                for side: Float in [-1, 1] {
                    let beam = box(detail, 0.06, 0.43, 0.03, side * 0.26, 0.28, 0.6, wood)
                    beam.eulerAngles.z = CGFloat(side) * 0.85
                }
            case 2:
                for row in 0..<3 {
                    for column in 0..<4 {
                        let x = -0.46 + Float(column) * 0.29 + (row.isMultiple(of: 2) ? 0 : 0.07)
                        box(detail, 0.23, 0.08, 0.035, x, 0.07 + Float(row) * 0.1, 0.6, stone)
                    }
                }
            case 3:
                for side: Float in [-1, 1] {
                    box(detail, 0.09, 0.3, 0.035, side * 0.54, 0.67, 0.61, green)
                    box(detail, 0.12, 0.4, 0.12, side * 0.58, 0.2, 0.4, wood)
                    let shrub = SCNNode(geometry: SCNSphere(radius: 0.15))
                    shrub.geometry?.firstMaterial?.diffuse.contents = green
                    shrub.position = SCNVector3(side * 0.58, 0.48, 0.4)
                    detail.addChildNode(shrub)
                }
            case 4:
                for side: Float in [-1, 1] {
                    box(detail, 0.3, 0.12, 0.15, side * 0.37, 0.48, 0.65, wood)
                    for offset: Float in [-0.08, 0, 0.08] {
                        let flower = SCNNode(geometry: SCNSphere(radius: 0.045))
                        flower.geometry?.firstMaterial?.diffuse.contents = Palette.color(offset == 0 ? "#f5d477" : "#dc7188")
                        flower.position = SCNVector3(side * 0.37 + offset, 0.58, 0.66)
                        detail.addChildNode(flower)
                    }
                }
            case 5:
                for side: Float in [-1, 1] {
                    box(detail, 0.07, 0.75, 0.07, side * 0.5, 0.38, 0.76, wood)
                }
                box(detail, 1.08, 0.08, 0.12, 0, 0.75, 0.76, wood)
                box(detail, 0.22, 0.18, 0.05, 0, 1.08, 0.59, gold)
            default: break
            }
            return
        }

        let count = index
        switch type {
        case .woodGathererOffice, .woodWorker:
            for i in 0..<count {
                let log = cylinder(detail, 0.065, 0.35, -0.72, 0.08 + Float(i) * 0.13, -0.25, wood)
                log.eulerAngles.x = .pi / 2
            }
        case .ironGathererOffice, .stoneGathererOffice, .stoneMasonry:
            let material = type == .ironGathererOffice ? Palette.color("#78828c") : stone
            for i in 0..<count {
                box(detail, 0.18, 0.14, 0.2, -0.72, 0.08 + Float(i) * 0.14, -0.2, material)
            }
        case .forge:
            for i in 0..<count {
                box(detail, 0.08, 0.28, 0.08, -0.72, 0.15 + Float(i) * 0.14, -0.2,
                    i.isMultiple(of: 2) ? Palette.color("#d97b43") : Palette.color("#8a9297"))
            }
        case .huntingOffice:
            for i in 0..<count {
                let arrow = box(detail, 0.035, 0.42, 0.035, -0.72 + Float(i) * 0.08, 0.28, -0.25, wood)
                arrow.eulerAngles.z = -0.2
                box(detail, 0.08, 0.08, 0.04, -0.68 + Float(i) * 0.08, 0.49, -0.25, gold)
            }
        case .chickenCoop:
            for i in 0..<count {
                cylinder(detail, 0.1, 0.08, -0.7, 0.07 + Float(i) * 0.09, -0.25, gold)
            }
            box(detail, 0.35, 0.07, 0.05, -0.7, 0.18, 0.18, wood)
        case .farmPlants, .farmAnimals:
            switch index {
            case 1:
                cylinder(detail, 0.19, 0.75, -0.72, 0.38, -0.2, stone)
                roof(detail, radius: 0.24, height: 0.22, x: -0.72, y: 0.86, z: -0.2, color: gold, segments: 12)
            case 2:
                cylinder(detail, 0.16, 0.7, -0.72, 0.35, -0.2, stone)
                let blades = SCNNode(); blades.name = "windmillBlades"; blades.position = SCNVector3(-0.72, 0.66, 0.01)
                detail.addChildNode(blades)
                box(blades, 0.65, 0.07, 0.05, 0, 0, 0, wood)
                box(blades, 0.07, 0.65, 0.05, 0, 0, 0, wood)
                cylinder(blades, 0.07, 0.08, 0, 0, 0, gold).eulerAngles.x = .pi / 2
            case 3:
                for row in 0..<3 {
                    for column in 0..<(3 - row) {
                        box(detail, 0.22, 0.16, 0.26, -0.9 + Float(column) * 0.24 + Float(row) * 0.12,
                            0.08 + Float(row) * 0.16, -0.2, gold)
                    }
                }
            case 4:
                for x: Float in [-0.92, -0.65, -0.38] {
                    box(detail, 0.06, 0.34, 0.06, x, 0.17, -0.12, wood)
                }
                box(detail, 0.6, 0.06, 0.06, -0.65, 0.25, -0.12, wood)
                box(detail, 0.6, 0.06, 0.06, -0.65, 0.12, -0.12, wood)
            case 5:
                box(detail, 0.5, 0.55, 0.48, -0.74, 0.275, -0.22, Palette.color("#b77960"))
                roof(detail, radius: 0.43, height: 0.3, x: -0.74, y: 0.69, z: -0.22, color: wood)
                box(detail, 0.18, 0.28, 0.04, -0.74, 0.14, 0.04, wood)
            default: break
            }
        case .school:
            for i in 0..<count {
                box(detail, 0.1, 0.2, 0.12, -0.67 + Float(i) * 0.12, 0.23, 0.6,
                    i.isMultiple(of: 2) ? Palette.color("#d77867") : Palette.color("#6c9bb2"))
            }
            box(detail, 0.7, 0.06, 0.16, -0.42, 0.11, 0.62, wood)
        case .restaurant:
            for i in 0..<min(count, 3) {
                box(detail, 0.18, 0.05, 0.18, -0.72, 0.05 + Float(i) * 0.06, -0.2, Palette.color("#efe6d6"))
            }
        case .main, .house, .market: break
        }
    }
    private func castle(_ root: SCNNode, x: Float, z: Float, light: Double) {
        let group = SCNNode(); group.name = "select:__castle__"; group.position = SCNVector3(x, 0.25, z); group.scale = SCNVector3(0.5, 0.45, 0.45); root.addChildNode(group)
        let wall = Palette.color(snapshot.castle.appearance.wallColorHex)
        let roofColor = snapshot.castle.appearance.roofColorHex.map { Palette.color($0) }
        let body = SCNNode()
        body.name = "castleMainBody"
        body.position.z = -0.5
        group.addChildNode(body)
        // Two visible floors (ground + first floor), towers above.
        fourSidedBuildingBody(body, width: 3.4, depth: 3.4, wall: wall, light: light,
                              height: 1.65, bottom: 0.95, frontPassage: (1.8, 2.1))
        fourSidedBuildingBody(body, width: 3.2, depth: 3.2, wall: wall, light: light,
                              height: 3.1, bottom: 2.2, frontPassage: (1.8, 2.1))
        // Keep the decorative floor line clear of the carriage passage.
        for side: Float in [-1, 1] {
            box(body, 0.825, 0.08, 3.45, side * 1.3125, 1.65, 0,
                wall.blended(withFraction: 0.18, of: .black) ?? wall)
        }
        for side: Float in [-1, 1] {
            box(group, 0.12, 2.1, 0.1, side * 0.96, 1.05, 1.24,
                Palette.color("#6f4d39")).name = "castleEntrance"
            let door = SCNNode()
            door.name = side < 0 ? "castleDoor:left" : "castleDoor:right"
            door.position = SCNVector3(side * 0.90, 0, 1.25)
            group.addChildNode(door)
            box(door, 0.90, 1.85, 0.08, -side * 0.45, 0.925, 0,
                Palette.color("#6f4d39")).name = "castleDoorPanel"
            for height: Float in [0.35, 1.40] {
                box(door, 0.85, 0.06, 0.02, -side * 0.45, height, 0.05,
                    Palette.color("#49372c"))
            }
            insetWindow(group, x: CGFloat(side) * 1.25, y: 1.07, z: 1.21,
                        width: 0.23, height: 0.25,
                        color: Palette.color(light < 0.1 ? "#ffdc7f" : "#b4dce6"),
                        barColor: Palette.color("#76543d"), lit: light < 0.1)
            insetWindow(group, x: CGFloat(side) * 1.25, y: 2.32, z: 1.11,
                        width: 0.23, height: 0.25,
                        color: Palette.color(light < 0.1 ? "#ffdc7f" : "#b4dce6"),
                        barColor: Palette.color("#76543d"), lit: light < 0.1)
        }
        box(group, 2.04, 0.12, 0.1, 0, 2.16, 1.24, Palette.color("#6f4d39")).name = "castleEntrance"
        nameplate(group, name: snapshot.castle.name, x: 0, y: 3.25, z: 1.62, width: 1.7, height: 0.38)
        let entranceTarget = SCNNode(geometry: SCNPlane(width: 1.6, height: 2.4))
        entranceTarget.name = "castleEntranceTarget"
        entranceTarget.position = SCNVector3(0, 1.3, 1.4)
        entranceTarget.geometry?.firstMaterial?.diffuse.contents = NSColor.clear
        entranceTarget.geometry?.firstMaterial?.transparency = 0.001
        entranceTarget.geometry?.firstMaterial?.isDoubleSided = true
        entranceTarget.geometry?.firstMaterial?.writesToDepthBuffer = false
        group.addChildNode(entranceTarget)
        for side: Float in [-1, 1] {
            // Towers: 2 storeys + roof.
            cylinder(group, 0.72, 1.8, side * 1.85, 0.9, 0.55, wall)
            cylinder(group, 0.72, 1.2, side * 1.85, 2.4, 0.55, wall)
            cylinder(group, 0.72, 0.8, side * 1.85, 3.4, 0.55, wall)
            let radius: CGFloat = 0.72
            let halfOpening: CGFloat = 0.12
            let angle = asin(halfOpening / radius)
            let path = NSBezierPath()
            path.move(to: NSPoint(x: -halfOpening, y: 0.5))
            path.line(to: NSPoint(x: halfOpening, y: 0.5))
            for step in 0...64 {
                let a = angle + (2 * CGFloat.pi - 2 * angle) * CGFloat(step) / 64
                path.line(to: NSPoint(x: radius * sin(a), y: radius * cos(a)))
            }
            path.close()
            let middle = SCNNode(geometry: SCNShape(path: path, extrusionDepth: 0.35))
            middle.geometry?.firstMaterial?.diffuse.contents = wall
            middle.position = SCNVector3(side * 1.85, 1.8, 0.55)
            middle.eulerAngles.x = .pi / 2
            group.addChildNode(middle)
            // Tower windows on 2 levels
            for (wy, wz): (CGFloat, CGFloat) in [(1.2, 1.2), (2.45, 1.2)] {
                insetWindow(group, x: CGFloat(side) * 1.85, y: wy, z: wz, width: 0.24, height: 0.38,
                            color: Palette.color(light < 0.1 ? "#ffdc7f" : "#a6d7e3"), lit: light < 0.1)
            }
            if let roofColor { roof(group, radius: 0.9, height: 1.25, x: side * 1.85, y: 4.35, z: 0.55, color: roofColor, segments: 12) }
            cylinder(group, 0.08, 0.9, side * 1.85, 4.9, 0.55, Palette.color("#aa8d55"))
            box(group, 0.6, 0.32, 0.03, side * 1.85 + 0.28, 5.1, 0.55, Palette.color("#c65c63"))
        }
        if let roofColor {
            let mainRoof = SCNNode()
            mainRoof.scale.z = 1.3
            body.addChildNode(mainRoof)
            roof(mainRoof, radius: 2.25, height: 0.9, x: 0, y: 3.3, z: 0, color: roofColor)
            if snapshot.season.hasSnowCover {
                roof(mainRoof, radius: 2.27, height: 0.92, x: 0, y: 3.33, z: 0, color: Palette.color("#f0f7f7"))
            }
        }
        let index = snapshot.castle.appearance.layoutIndex
        let layoutRoof = snapshot.season.hasSnowCover && roofColor != nil ? Palette.color("#f0f7f7") : roofColor
        switch index {
        case 1:
            for side: Float in [-1, 1] {
                box(group, 0.24, 2.1, 0.24, side * 1.08, 1.05, 1.4, wall)
            }
            if let layoutRoof { box(group, 2.4, 0.18, 0.65, 0, 2.2, 1.35, layoutRoof) }
        case 2:
            cylinder(group, 0.52, 2.0, -1.65, 1.0, -0.7, wall)
            if let layoutRoof { roof(group, radius: 0.65, height: 0.85, x: -1.65, y: 2.42, z: -0.7, color: layoutRoof, segments: 12) }
        case 3:
            box(group, 0.85, 0.8, 0.7, 0, 2.4, 0, wall)
            if let layoutRoof { roof(group, radius: 0.8, height: 0.6, x: 0, y: 3.1, z: 0, color: layoutRoof) }
        case 4:
            for side: Float in [-1, 1] {
                box(group, 0.42, 0.5, 0.3, side * 1.15, 1.75, 1.13, wall)
                if let layoutRoof { box(group, 0.5, 0.1, 0.4, side * 1.15, 2.05, 1.15, layoutRoof) }
            }
        case 5:
            box(group, 2.2, 0.15, 0.5, 0, 2.25, 1.25, wall)
            for side: Float in [-1, 1] {
                box(group, 0.13, 0.45, 0.13, side * 1.0, 2.5, 1.43, wall)
            }
            box(group, 2.1, 0.1, 0.13, 0, 2.75, 1.43, wall)
        default: break
        }
        if index > 0 {
            for side: Float in [-1, 1] {
                let poleX = side * (0.8 + Float(index % 2) * 0.2)
                cylinder(group, 0.045, 0.7, poleX, 2.85, 0.85, Palette.color("#aa8d55"))
                box(group, 0.34, 0.22, 0.04, poleX + 0.16, 3.08, 0.85, Palette.color(index.isMultiple(of: 2) ? "#587fc1" : "#c65c63"))
            }
        }
    }
    private func tree(_ root: SCNNode, x: Float, z: Float, index: Int) {
        cylinder(root, 0.16, 1.2, x, 0.6, z, Palette.color("#8c684c"))
        if snapshot.season.season == .winter {
            for side: Float in [-1, 1] {
                let branch = box(root, 0.1, 0.8, 0.1, x + side * 0.2, 1.2, z, Palette.color("#8c684c"))
                branch.eulerAngles.z = CGFloat(side) * 0.55
                let twig = box(root, 0.055, 0.48, 0.055, x + side * 0.38, 1.52, z, Palette.color("#8c684c"))
                twig.eulerAngles.z = CGFloat(side) * 0.8
                let rearBranch = box(root, 0.075, 0.62, 0.075, x, 1.18, z + side * 0.16, Palette.color("#8c684c"))
                rearBranch.eulerAngles.x = CGFloat(side) * -0.5
                if snapshot.season.hasSnowCover {
                    let snow = box(root, 0.12, 0.045, 0.12, x + side * 0.2, 1.25, z, Palette.color("#f3f9f8"))
                    snow.name = "winterBranchSnow"
                    let snowTwig = box(root, 0.22, 0.04, 0.08, x + side * 0.38, 1.59, z, Palette.color("#f3f9f8"))
                    snowTwig.eulerAngles.z = CGFloat(side) * -0.25
                }
            }
            if snapshot.season.hasSnowCover {
                let cap = SCNNode(geometry: SCNSphere(radius: 0.18))
                cap.name = "winterTreeSnow"
                cap.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f3f9f8")
                cap.scale = SCNVector3(1.1, 0.25, 1.1)
                cap.position = SCNVector3(x, 1.22, z)
                root.addChildNode(cap)
            }
        } else {
            let crown = SCNNode(geometry: SCNSphere(radius: 0.7)); crown.geometry?.firstMaterial?.diffuse.contents = Palette.foliage(snapshot.season, index: index)
            crown.position = SCNVector3(x, 1.55, z); root.addChildNode(crown)
            if snapshot.season.hasBirdNests {
                springBirdNest(root, x: x, z: z)
            }
        }
        if snapshot.season.hasFallenLeaves {
            for i in 0..<7 {
                let angle = Float(i) * 2.399 + Float(index) * 0.37
                let distance = 0.48 + Float(i % 3) * 0.18
                let leaf = SCNNode(geometry: SCNSphere(radius: 0.105))
                leaf.name = "autumnLeaf"
                leaf.geometry?.firstMaterial?.diffuse.contents = Palette.foliage(snapshot.season, index: index + i)
                leaf.scale = SCNVector3(1.7, 0.18, 0.72)
                leaf.position = SCNVector3(x + cos(angle) * distance, 0.045, z + sin(angle) * distance)
                leaf.eulerAngles.y = CGFloat(angle)
                root.addChildNode(leaf)
            }
            let wind = SCNNode()
            wind.name = "autumnWindLeaves"
            root.addChildNode(wind)
            for i in 0..<3 {
                let leaf = SCNNode(geometry: SCNSphere(radius: 0.055))
                leaf.name = "autumnWindLeaf"
                leaf.geometry?.firstMaterial?.diffuse.contents = Palette.foliage(snapshot.season, index: index + i)
                leaf.scale = SCNVector3(1.5, 0.14, 0.7)
                leaf.position = SCNVector3(x - 0.7 + Float(i) * 0.25, 0.35 + Float(i) * 0.28, z + 0.5)
                wind.addChildNode(leaf)
                let drift = SCNAction.sequence([
                    .moveBy(x: 0.7, y: 0.18, z: 0.15, duration: 1.8),
                    .moveBy(x: -0.7, y: -0.18, z: -0.15, duration: 1.8)
                ])
                leaf.runAction(.repeatForever(drift), forKey: "autumnLeafDrift")
            }
        }
        if snapshot.season.season == .spring {
            let colors = ["#f3d16f", "#e98faa", "#ece5f2"]
            for i in 0..<6 {
                let angle = Float(i) * 2.399 + Float(index) * 0.37
                let distance = 0.65 + Float(i % 2) * 0.18
                let flower = SCNNode(geometry: SCNSphere(radius: 0.055))
                flower.name = "springWildflower"
                flower.geometry?.firstMaterial?.diffuse.contents = Palette.color(colors[i % colors.count])
                flower.scale = SCNVector3(1, 0.55, 1)
                flower.position = SCNVector3(x + cos(angle) * distance, 0.045, z + sin(angle) * distance)
                root.addChildNode(flower)
            }
        }
    }

    private func springBirdNest(_ root: SCNNode, x: Float, z: Float) {
        let twig = Palette.color("#8c684c")
        let nestCenter = SCNVector3(x, 2.03, z + 0.22)
        let bowl = SCNNode(geometry: SCNSphere(radius: 0.19))
        bowl.name = "springBirdNest"
        bowl.geometry?.firstMaterial?.diffuse.contents = Palette.color("#9c7245")
        bowl.scale = SCNVector3(1.0, 0.32, 0.78)
        bowl.position = nestCenter
        root.addChildNode(bowl)

        // Interwoven-looking twig rims make the engine-indicated nest legible.
        for index in 0..<6 {
            let twigNode = box(root, 0.28, 0.035, 0.035, Float(nestCenter.x), Float(nestCenter.y) + Float(index % 2) * 0.025,
                               Float(nestCenter.z), twig)
            twigNode.eulerAngles.y = CGFloat(index) * .pi / 6
            twigNode.name = "springNestTwig"
        }
    }

    private func groundAroundWater(
        _ root: SCNNode,
        minX: Float,
        maxX: Float,
        minZ: Float,
        maxZ: Float,
        pondX: Float,
        pondZ: Float,
        radiusX: Float,
        radiusZ: Float,
        color: NSColor
    ) {
        func slab(minX: Float, maxX: Float, minZ: Float, maxZ: Float) {
            guard maxX > minX, maxZ > minZ else { return }
            box(root, CGFloat(maxX - minX), 0.1, CGFloat(maxZ - minZ),
                (minX + maxX) / 2, -0.07, (minZ + maxZ) / 2, color).name = "ground"
        }

        let openingMinX = pondX - radiusX, openingMaxX = pondX + radiusX
        let openingMinZ = pondZ - radiusZ, openingMaxZ = pondZ + radiusZ
        slab(minX: minX, maxX: openingMinX, minZ: minZ, maxZ: maxZ)
        slab(minX: openingMaxX, maxX: maxX, minZ: minZ, maxZ: maxZ)
        slab(minX: openingMinX, maxX: openingMaxX, minZ: minZ, maxZ: openingMinZ)
        slab(minX: openingMinX, maxX: openingMaxX, minZ: openingMaxZ, maxZ: maxZ)

        let corners: [(start: Double, end: Double, x: Float, z: Float)] = [
            (0, .pi / 2, 1, 1),
            (.pi / 2, .pi, -1, 1),
            (.pi, 3 * .pi / 2, -1, -1),
            (3 * .pi / 2, 2 * .pi, 1, -1)
        ]
        for corner in corners {
            let vertices = [SCNVector3(corner.x * radiusX, 0, corner.z * radiusZ)] +
                (0...16).map { step in
                    let angle = corner.start + (corner.end - corner.start) * Double(step) / 16
                    return SCNVector3(radiusX * Float(cos(angle)), 0, radiusZ * Float(sin(angle)))
                }
            var indices: [Int32] = []
            for index in 1..<(vertices.count - 1) {
                indices.append(contentsOf: [0, Int32(index), Int32(index + 1)])
            }
            let geometry = SCNGeometry(
                sources: [SCNGeometrySource(vertices: vertices)],
                elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
            )
            let material = SCNMaterial()
            material.diffuse.contents = color
            material.isDoubleSided = true
            geometry.materials = [material]
            let bank = SCNNode(geometry: geometry)
            bank.name = "ground"
            bank.position = SCNVector3(pondX, -0.02, pondZ)
            root.addChildNode(bank)
        }
    }

    private func pondReeds(_ root: SCNNode, x: Float, z: Float) {
        let reeds = SCNNode()
        reeds.name = "pondReeds"
        reeds.position = SCNVector3(x, -0.05, z)
        root.addChildNode(reeds)
        for (index, offset): (Int, Float) in [-0.24 as Float, 0, 0.24].enumerated() {
            let height = 0.48 + CGFloat(index % 2) * 0.13
            cylinder(reeds, 0.025, height, 2.64 + offset, Float(height / 2), 0.42 + offset * 0.5,
                     Palette.color("#719b62"))
            let tip = SCNNode(geometry: SCNCapsule(capRadius: 0.055, height: 0.19))
            tip.geometry?.firstMaterial?.diffuse.contents = Palette.color("#8b6749")
            tip.position = SCNVector3(2.64 + offset, Float(height), 0.42 + offset * 0.5)
            reeds.addChildNode(tip)
        }
    }

    private func pondFish(_ root: SCNNode, x: Float, z: Float) {
        let pondFish = SCNNode()
        pondFish.name = "pondFish"
        pondFish.position = SCNVector3(x, 0, z)
        root.addChildNode(pondFish)
        let colors = ["#f5a66b", "#86c9ed", "#a3d891"]
        for index in 0..<3 {
            let orbit = SCNNode()
            orbit.name = "fishOrbit"
            orbit.eulerAngles.y = CGFloat(index) * 2.1
            pondFish.addChildNode(orbit)

            let fish = SCNNode()
            fish.name = "cosmeticPondFish"
            fish.position = SCNVector3(0.65 + Float(index) * 0.32, -0.11, 0)
            fish.eulerAngles.y = .pi
            orbit.addChildNode(fish)
            let color = Palette.color(colors[index])
            let body = SCNNode(geometry: SCNSphere(radius: 0.14))
            body.geometry?.firstMaterial?.diffuse.contents = color
            body.scale = SCNVector3(0.65, 0.35, 1.3)
            fish.addChildNode(body)
            let tail = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.11, height: 0.19))
            tail.geometry?.firstMaterial?.diffuse.contents = color
            tail.position = SCNVector3(0, 0, -0.22)
            tail.eulerAngles.x = -.pi / 2
            fish.addChildNode(tail)
            let eye = SCNNode(geometry: SCNSphere(radius: 0.018))
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#493d43")
            eye.position = SCNVector3(0.065, 0.03, 0.10)
            fish.addChildNode(eye)

        }
        VisualMovement.updateFish(in: pondFish, minute: VisualMovement.minute(snapshot))
    }

    private func pondDucks(_ root: SCNNode, x: Float, z: Float) {
        let ducks = SCNNode()
        ducks.name = "pondDucks"
        ducks.position = SCNVector3(x, 0, z)
        root.addChildNode(ducks)
        for index in 0..<2 {
            let orbit = SCNNode()
            orbit.name = "duckOrbit"
            orbit.eulerAngles.y = CGFloat(index) * .pi + 0.4
            ducks.addChildNode(orbit)

            let duck = SCNNode()
            duck.name = "pondDuck"
            duck.position = SCNVector3(1.05 + Float(index) * 0.25, -0.05, 0.15 * Float(index == 0 ? 1 : -1))
            orbit.addChildNode(duck)

            let body = SCNNode(geometry: SCNSphere(radius: 0.11))
            body.scale = SCNVector3(1.1, 0.72, 1.35)
            body.geometry?.firstMaterial?.diffuse.contents = Palette.color(index == 0 ? "#f2e36b" : "#f6f1df")
            duck.addChildNode(body)

            let head = SCNNode(geometry: SCNSphere(radius: 0.065))
            head.position = SCNVector3(0, 0.1, 0.1)
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color(index == 0 ? "#f2d84a" : "#f6f1df")
            duck.addChildNode(head)

            let beak = SCNNode(geometry: SCNCone(topRadius: 0.01, bottomRadius: 0.035, height: 0.08))
            beak.position = SCNVector3(0, 0.09, 0.18)
            beak.eulerAngles.x = .pi / 2
            beak.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e39a3a")
            duck.addChildNode(beak)

            let swim = SCNAction.rotateBy(x: 0, y: CGFloat(index == 0 ? -1 : 1) * .pi * 2, z: 0, duration: 18 + Double(index) * 4)
            orbit.runAction(.repeatForever(swim), forKey: "pondDuckSwim")
            let bob = SCNAction.sequence([
                .moveBy(x: 0, y: 0.015, z: 0, duration: 1.2),
                .moveBy(x: 0, y: -0.015, z: 0, duration: 1.2)
            ])
            bob.timingMode = .easeInEaseOut
            duck.runAction(.repeatForever(bob), forKey: "pondDuckBob")
        }
    }

    private func frozenPondSkatingMarks(_ root: SCNNode, x: Float, z: Float) {
        for (index, offset): (Int, Float) in [(-0.48 as Float), (0.48 as Float)].enumerated() {
            let loop = SCNTorus(ringRadius: 0.76, pipeRadius: 0.018)
            loop.firstMaterial?.diffuse.contents = Palette.color("#ffffff")
            loop.firstMaterial?.transparency = 0.42
            let track = SCNNode(geometry: loop)
            track.name = "cosmeticSkatingTrack"
            track.scale = SCNVector3(1.0, 0.72, 0.82)
            track.eulerAngles.x = .pi / 2
            track.eulerAngles.z = CGFloat(index) * 0.28
            track.position = SCNVector3(x + offset, -0.045, z)
            root.addChildNode(track)
        }
    }

    private func winterActivityVignette(_ root: SCNNode, x: Float, z: Float) {
        let snow = Palette.color("#edf5fa")
        let wood = Palette.color("#9a6948")
        let hill = SCNNode(geometry: SCNSphere(radius: 1))
        hill.name = "cosmeticSleddingHill"
        hill.geometry?.firstMaterial?.diffuse.contents = snow
        hill.scale = SCNVector3(1.35, 0.32, 0.9)
        hill.position = SCNVector3(x, 0.08, z)
        root.addChildNode(hill)

        // An empty wooden sled is the only moving prop; no rider/person is
        // fabricated. SceneKit actions pause with `scene.isPaused` from the snapshot.
        let sled = SCNNode()
        sled.name = "cosmeticSled"
        sled.position = SCNVector3(x - 0.42, 0.28, z - 0.12)
        root.addChildNode(sled)
        for side: Float in [-1, 1] {
            let runner = box(sled, 0.065, 0.045, 0.58, side * 0.13, 0, 0, wood)
            runner.eulerAngles.x = -0.035
            box(sled, 0.045, 0.23, 0.045, side * 0.13, 0.12, 0.1, wood)
        }
        for crossbar: Float in [-0.12, 0.12] {
            box(sled, 0.32, 0.04, 0.07, 0, 0.19, crossbar, Palette.color("#bd8b5b"))
        }
        let sledPath = SCNAction.sequence([
            .moveBy(x: 0.68, y: -0.06, z: 0.38, duration: 3.2),
            .moveBy(x: -0.68, y: 0.06, z: -0.38, duration: 0.01)
        ])
        sled.runAction(.repeatForever(sledPath))

        // Snowballs and two low snow forts suggest play without creating
        // participants or any gameplay entities.
        for side: Float in [-1, 1] {
            let fort = SCNNode(geometry: SCNSphere(radius: 0.28))
            fort.name = "cosmeticSnowFort"
            fort.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f8fbfc")
            fort.scale = SCNVector3(1.25, 0.62, 0.85)
            fort.position = SCNVector3(x + side * 1.0, 0.11, z + 0.9)
            root.addChildNode(fort)
        }
        for index in 0..<5 {
            let ball = SCNNode(geometry: SCNSphere(radius: 0.075))
            ball.name = "cosmeticSnowball"
            ball.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffffff")
            ball.position = SCNVector3(x - 0.25 + Float(index) * 0.16, 0.08, z + 0.52 + Float(index % 2) * 0.12)
            root.addChildNode(ball)
        }
    }

    private func gatherableObjects(_ root: SCNNode) {
        let villageCells = snapshot.roads + snapshot.houses.map(\.position) +
            snapshot.buildings.map(\.position) + [snapshot.castle.position]
        let minX = villageCells.map(\.x).min() ?? snapshot.castle.position.x
        let maxX = villageCells.map(\.x).max() ?? snapshot.castle.position.x
        let minY = villageCells.map(\.y).min() ?? snapshot.castle.position.y
        let maxY = villageCells.map(\.y).max() ?? snapshot.castle.position.y
        for (index, object) in snapshot.gatherables.enumerated() {
            if object.kind == .wildAnimal,
               (minX...maxX).contains(object.position.x),
               (minY...maxY).contains(object.position.y) {
                continue
            }
            let x = Float(object.position.x)
            let z = Float(object.position.y)
            let marker = SCNNode()
            marker.name = "gatherableID:\(object.id)"
            marker.position = SCNVector3(x, 0, z)
            root.addChildNode(marker)
            let model = SCNNode()
            model.name = "gatherableKind:\(object.kind.rawValue)"
            marker.addChildNode(model)

            switch object.kind {
            case .tree:
                // Map trees now come only from the engine's gatherable list;
                // no second decorative tree scatter can mask or duplicate them.
                tree(model, x: 0, z: 0, index: index)
                if object.bearsFruit == true, let kind = object.treeKind, kind != .ordinary {
                    let color = Palette.color(kind == .apple ? "#e44537" : "#d4c83c")
                    for (x, y, z): (Float, Float, Float) in [
                        (-0.3, 1.65, 0.3), (0.3, 1.8, 0.25), (0, 1.55, -0.32)
                    ] {
                        let fruit = SCNNode(geometry: SCNSphere(radius: 0.095))
                        fruit.name = "gatherableFruit"
                        fruit.geometry?.firstMaterial?.diffuse.contents = color
                        fruit.position = SCNVector3(x, y, z)
                        model.addChildNode(fruit)
                    }
                }
            case .stone:
                let stone = Palette.color("#aaa9a1")
                for (offset, size): ((Float, Float, Float), CGFloat) in [
                    ((-0.1, 0, 0), 0.19), ((0.09, 0.02, 0.03), 0.15), ((0, 0.11, -0.02), 0.14)
                ] {
                    let rock = SCNPyramid(width: size * 1.4, height: size * 1.35, length: size * 1.3)
                    rock.firstMaterial?.diffuse.contents = stone
                    let node = SCNNode(geometry: rock)
                    node.name = "gatherableStone"
                    node.position = SCNVector3(offset.0, offset.1 + Float(size) * 0.5, offset.2)
                    node.eulerAngles.y = CGFloat(index) * 0.43
                    model.addChildNode(node)
                }
            case .iron:
                let ore = Palette.color("#707b82")
                let glint = Palette.color("#c5d3d5")
                for (offset, radius): ((Float, Float, Float), CGFloat) in [
                    ((-0.09, 0.07, 0), 0.13), ((0.08, 0.08, 0.04), 0.15), ((0, 0.19, -0.02), 0.12)
                ] {
                    let crystal = SCNCone(topRadius: 0, bottomRadius: radius, height: radius * 2.2)
                    crystal.radialSegmentCount = 5
                    crystal.firstMaterial?.diffuse.contents = ore
                    let node = SCNNode(geometry: crystal)
                    node.name = "gatherableIron"
                    node.position = SCNVector3(offset.0, offset.1, offset.2)
                    node.eulerAngles.z = -0.18
                    model.addChildNode(node)
                }
                box(model, 0.035, 0.1, 0.035, 0.025, 0.19, 0.13, glint).name = "gatherableIronGlint"
            case .plant:
                let winter = snapshot.season.season == .winter
                let stem = Palette.color(winter ? "#82795b" : "#527b45")
                let leaf = Palette.color(winter ? "#91a489" : "#79ad5d")
                for side: Float in [-1, 1] {
                    cylinder(model, 0.025, 0.34, side * 0.07, 0.17, 0, stem)
                    let blade = box(model, 0.22, 0.055, 0.09, side * 0.11, 0.23, 0, leaf)
                    blade.eulerAngles.z = CGFloat(side) * 0.42
                    if snapshot.season.hasSnowCover {
                        let snow = box(model, 0.17, 0.035, 0.095, side * 0.11, 0.265, 0, Palette.color("#f3f9f8"))
                        snow.name = "winterPlantSnow"
                        snow.eulerAngles.z = CGFloat(side) * 0.2
                    }
                }
                let top = SCNSphere(radius: 0.075)
                top.firstMaterial?.diffuse.contents = Palette.color(winter ? "#c4b99a" : "#e6c86f")
                let flower = SCNNode(geometry: top)
                flower.name = "gatherablePlantFlower"
                flower.position = SCNVector3(0, 0.38, 0)
                model.addChildNode(flower)
                if snapshot.season.hasSnowCover {
                    let cap = SCNNode(geometry: SCNSphere(radius: 0.08))
                    cap.name = "winterPlantSnow"
                    cap.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f3f9f8")
                    cap.scale = SCNVector3(1, 0.3, 1)
                    cap.position = SCNVector3(0, 0.44, 0)
                    model.addChildNode(cap)
                }
            case .wildAnimal:
                wildAnimal(model, variant: Int(UInt64(bitPattern: object.id) % 4))
                model.eulerAngles.y = CGFloat(UInt64(bitPattern: object.id) % 8) * .pi / 4
            }
        }
    }

    private func wildAnimal(_ model: SCNNode, variant: Int) {
        let coat = Palette.color(["#b98c61", "#c5b5a1", "#705342", "#85705c"][variant])
        let dark = Palette.color("#302b29")
        let pale = Palette.color("#eadac6")
        func oval(_ name: String, _ radius: CGFloat, _ x: Float, _ y: Float, _ z: Float,
                  _ scale: SCNVector3, _ color: NSColor) {
            let sphere = SCNSphere(radius: radius)
            sphere.firstMaterial?.diffuse.contents = color
            let node = SCNNode(geometry: sphere)
            node.name = name
            node.position = SCNVector3(x, y, z)
            node.scale = scale
            model.addChildNode(node)
        }
        let deer = variant == 0, rabbit = variant == 1, boar = variant == 2, bird = variant == 3
        let bodyY: Float = deer ? 0.39 : rabbit ? 0.15 : boar ? 0.23 : 0.16
        let headY: Float = deer ? 0.54 : rabbit ? 0.22 : boar ? 0.27 : 0.24
        oval("gatherableWildAnimal", 0.16, 0, bodyY, 0,
             SCNVector3(bird ? 0.7 : 0.85, bird ? 0.7 : 0.8, deer ? 1.45 : 1.2), coat)
        oval("wildlifeHead", bird ? 0.065 : 0.09, 0, headY, 0.2, SCNVector3(1, 1, 1), coat)
        for side: Float in [-1, 1] {
            oval("wildlifeEye", 0.012, side * 0.055, headY + 0.025, 0.266, SCNVector3(1, 1, 1), dark)
            if !bird {
                let earHeight: Float = rabbit ? 0.16 : 0.07
                oval("wildlifeEar", 0.045, side * 0.06, headY + earHeight, 0.19,
                     SCNVector3(0.6, rabbit ? 2.4 : 1, 0.45), coat)
                if deer {
                    let antler = cylinder(model, 0.012, 0.14, side * 0.07, headY + 0.16, 0.17, pale)
                    antler.eulerAngles.z = CGFloat(side) * -0.3
                    let branch = cylinder(model, 0.008, 0.08, side * 0.095, headY + 0.18, 0.17, pale)
                    branch.eulerAngles.z = CGFloat(side) * -0.75
                }
                for z: Float in [-0.13, 0.12] {
                    let height: CGFloat = deer ? 0.32 : rabbit ? 0.08 : 0.14
                    cylinder(model, deer ? 0.018 : 0.03, height, side * 0.09, Float(height / 2), z, dark).name = "wildlifeLeg"
                }
            } else {
                oval("wildlifeWing", 0.09, side * 0.09, bodyY, 0, SCNVector3(0.35, 0.7, 1.3), pale)
                cylinder(model, 0.008, 0.07, side * 0.04, 0.035, 0, dark)
            }
        }
        if bird {
            let beak = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.03, height: 0.08))
            beak.name = "wildlifeBeak"
            beak.geometry?.firstMaterial?.diffuse.contents = Palette.color("#dca43c")
            beak.position = SCNVector3(0, headY, 0.29)
            beak.eulerAngles.x = .pi / 2
            model.addChildNode(beak)
        } else {
            oval("wildlifeMuzzle", boar ? 0.07 : 0.045, 0, headY - 0.025, 0.28,
                 SCNVector3(1, 0.7, 0.7), boar ? pale : coat)
            oval("wildlifeNose", 0.018, 0, headY - 0.02, 0.32, SCNVector3(1.2, 0.7, 0.5), dark)
            oval("wildlifeTail", rabbit ? 0.05 : 0.025, 0, bodyY + 0.04, -0.2,
                 SCNVector3(1, 1, 1), rabbit ? pale : coat)
            if boar {
                for side: Float in [-1, 1] {
                    let tusk = cylinder(model, 0.009, 0.07, side * 0.06, headY - 0.01, 0.27, pale)
                    tusk.eulerAngles.z = CGFloat(side) * -0.45
                }
            }
        }
    }

    private func weather(_ root: SCNNode, x: Float, z: Float) {
        guard snapshot.season.weather == .rain || snapshot.season.weather == .storm || snapshot.season.weather == .snow else { return }
        let snow = snapshot.season.weather == .snow
        let storm = snapshot.season.weather == .storm
        let particles = SCNParticleSystem()
        particles.birthRate = snow ? 300 : (storm ? 850 : 500)
        particles.particleLifeSpan = snow ? 7 : 2.5
        particles.particleSize = snow ? 0.12 : (storm ? 0.055 : 0.04)
        particles.particleColor = snow ? .white : Palette.color(storm ? "#91acc0" : "#aac9e0")
        particles.emitterShape = SCNBox(width: 35, height: 0.1, length: 35, chamferRadius: 0)
        particles.birthLocation = .volume
        particles.birthDirection = .constant
        particles.emittingDirection = SCNVector3(0, -1, 0)
        particles.particleVelocity = snow ? 2 : 8
        particles.spreadingAngle = snow ? 15 : (storm ? 13 : 4)
        let emitter = SCNNode(); emitter.name = "weather"; emitter.position = SCNVector3(x, 12, z)
        if storm { emitter.eulerAngles.z = -0.12 }
        emitter.addParticleSystem(particles); root.addChildNode(emitter)
    }
    private func animalFigure(_ root: SCNNode, animal: AnimalView, position: GridPoint) {
        let carrier = SCNNode(); carrier.name = "animalID:\(animal.id)"
        carrier.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(carrier)
        let direction = SCNNode(); direction.name = "animalDirection"; carrier.addChildNode(direction)
        let model = SCNNode(); model.name = "animalVisual"; direction.addChildNode(model)
        if animal.kind == .mouse {
            model.scale = SCNVector3(0.9, 0.9, 0.9)
        }
        let color: NSColor
        let size: CGFloat
        let catHash = UInt64(bitPattern: animal.id) &* 0x9E3779B97F4A7C15
        let catCoats = ["#d4864a", "#a14b29", "#f4dca8", "#21140f", "#b88662", "#714021"]
        switch animal.kind {
        case .cat: color = Palette.color(catCoats[Int((catHash >> 32) % UInt64(catCoats.count))]); size = 0.18
        case .mouse: color = Palette.color("#858585"); size = 0.10
        case .rooster: color = Palette.color("#c87853"); size = 0.15
        case .hen: color = Palette.color("#efe1be"); size = 0.14
        case .chick: color = Palette.color("#f8d85c"); size = 0.11
        }
        func oval(_ name: String, _ radius: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat,
                  _ scale: SCNVector3, _ color: NSColor) {
            let node = SCNNode(geometry: SCNSphere(radius: radius))
            node.name = name
            node.geometry?.firstMaterial?.diffuse.contents = color
            node.position = SCNVector3(x, y, z)
            node.scale = scale
            model.addChildNode(node)
        }
        let dark = Palette.color("#493d43")
        let pink = Palette.color("#eaa5a5")
        oval("animal:\(animal.kind.rawValue)", size, 0, size * 1.05, 0,
             SCNVector3(1, 0.9, 1.25), color)
        oval("animalHead", size * 0.7, 0, size * 1.65, size * 0.8,
             SCNVector3(1, 1, 1), color)
        if animal.kind == .cat {
            let pattern = Int((catHash >> 40) % 4)
            let marking = Palette.color(pattern == 1 ? "#f7e5c4" : "#55301d")
            if pattern == 1 || pattern == 2 {
                for side: CGFloat in [-1, 1] {
                    oval("catCoatPatch", size * 0.43, side * size * 0.97, size * 1.17, -size * 0.08,
                         SCNVector3(0.14, 0.8, 1.3), marking)
                }
            } else if pattern == 3 {
                for z: CGFloat in [-0.5, 0.1, 0.7] {
                    let backHeight = size * (1.05 + 0.9 * sqrt(1 - (z / 1.25) * (z / 1.25)))
                    oval("catTabbyStripe", size * 0.42, 0, backHeight, size * z,
                         SCNVector3(1.3, 0.12, 0.25), marking)
                }
            }
        }
        if animal.kind == .cat || animal.kind == .mouse {
            let cat = animal.kind == .cat
            for side: Float in [-1, 1] {
                let x = CGFloat(side) * size
                if cat {
                    let ear = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: size * 0.3, height: size * 0.65))
                    ear.name = "animalEar"
                    ear.geometry?.firstMaterial?.diffuse.contents = color
                    ear.position = SCNVector3(x * 0.48, size * 2.25, size * 0.78)
                    model.addChildNode(ear)
                } else {
                    oval("animalEar", size * 0.42, x * 0.52, size * 2.12, size * 0.72,
                         SCNVector3(1, 1, 0.45), color)
                    oval("earInner", size * 0.25, x * 0.52, size * 2.12, size * 0.91,
                         SCNVector3(1, 1, 0.3), pink)
                }
                for z: CGFloat in [-0.7, 0.7] {
                    oval("animalPaw", size * 0.25, x * 0.65, size * 0.25, size * z,
                         SCNVector3(1, 0.65, 1.25), color)
                }
            }
            let tail = SCNNode(geometry: SCNCapsule(capRadius: size * (cat ? 0.13 : 0.08), height: size * 1.7))
            tail.name = "animalTail"
            tail.geometry?.firstMaterial?.diffuse.contents = cat ? color : pink
            tail.position = SCNVector3(0, size * (cat ? 1.35 : 0.8), -size * 1.55)
            tail.eulerAngles.x = cat ? -0.65 : -.pi / 2.5
            model.addChildNode(tail)
            oval("animalNose", size * 0.12, 0, size * 1.5, size * 1.5,
                 SCNVector3(1, 0.7, 0.6), pink)
        } else {
            let wingColor = Palette.color(animal.kind == .rooster ? "#e59a65" : animal.kind == .hen ? "#ddc99f" : "#ffe993")
            let tailColor = animal.kind == .rooster ? Palette.color("#397b78") : wingColor
            for side: Float in [-1, 1] {
                let x = CGFloat(side) * size
                oval("birdWing", size * 0.5, x * 0.86, size * 1.15, -size * 0.12,
                     SCNVector3(0.48, 0.8, 1.15), wingColor)
                oval("birdFoot", size * 0.2, x * 0.42, size * 0.1, size * 0.34,
                     SCNVector3(0.75, 0.45, 1.5), Palette.color("#e9a43c"))
            }
            oval("birdTail", size * 0.48, 0, size * 1.6, -size * 1.05,
                 SCNVector3(0.8, 1, 0.7), tailColor)
            let beak = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: size * 0.3, height: size * 0.6)); beak.name = "birdBeak"
            beak.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e9a43c")
            beak.position = SCNVector3(0, size * 1.55, size * 1.55); beak.eulerAngles.x = .pi / 2; model.addChildNode(beak)
            if animal.kind == .rooster {
                for z: CGFloat in [0.45, 0.75, 1.05] {
                    oval("roosterComb", size * 0.25, 0, size * 2.33, size * z,
                         SCNVector3(0.65, 1, 1), Palette.color("#d94949"))
                }
                oval("roosterWattle", size * 0.17, 0, size * 1.25, size * 1.42,
                     SCNVector3(0.7, 1.25, 0.7), Palette.color("#d94949"))
            }
        }
        for side: Float in [-1, 1] {
            oval("animalEye", size * 0.10, CGFloat(side) * size * 0.3, size * 1.8, size * 1.4,
                 SCNVector3(1, 1, 1), dark)
        }
        if animal.kind != .mouse {
            // Adult worker bounds, excluding umbrellas: capsule bottom -0.01
            // to hair top 0.88 + 0.18 * 0.34, at the normal 0.42 scale.
            let adultHeight: CGFloat = 0.42 * (0.88 + 0.18 * 0.34 + 0.01)
            let ratio: CGFloat = animal.kind == .cat ? 0.5 : (animal.kind == .chick ? 0.2 : 0.4)
            let (lower, upper) = model.boundingBox
            let height = upper.y - lower.y
            if height > 0 {
                let scale = adultHeight * ratio / height
                model.scale = SCNVector3(scale, scale, scale)
                model.position.y = -lower.y * scale
            }
        }
    }
    private func villager(_ root: SCNNode, worker: WorkerView, position: GridPoint) {
        let carrier = SCNNode(); carrier.name = "workerID:\(worker.id)"
        carrier.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(carrier)
        let direction = SCNNode(); direction.name = "villagerDirection"
        carrier.addChildNode(direction)
        // Map figures are visual only; table navigation handles follow (build plan).
        let group = SCNNode(); group.name = "mapFigure:worker:\(worker.id)"
        direction.addChildNode(group)
        if snapshot.feast?.residentsCelebrate == true,
           worker.route.count <= 1,
           snapshot.feast?.stalls.contains(where: { $0.sellerID == worker.id }) != true {
            let dance = SCNAction.repeatForever(.sequence([
                .moveBy(x: 0, y: 0.08, z: 0, duration: 0.24),
                .moveBy(x: 0, y: -0.08, z: 0, duration: 0.24),
            ]))
            group.runAction(dance, forKey: "feastDance")
        }
        // A grid cell is one house-width; figures must fit beside a house or stall.
        let scale: Float = 0.42 * WorkerFigureAppearance.childScale(for: worker)
        group.scale = SCNVector3(scale, scale, scale)
        let body = cylinder(group, 0.2, 0.55, 0, 0.28, 0, Palette.color(WorkerFigureAppearance.clothingHex(for: worker)))
        body.name = "workerWalkBody"
        for side: Float in [-1, 1] {
            let leg = SCNNode(geometry: SCNCapsule(capRadius: 0.055, height: 0.34))
            leg.name = side < 0 ? "workerWalkLeg:left" : "workerWalkLeg:right"
            leg.geometry?.firstMaterial?.diffuse.contents = Palette.color("#65575b")
            leg.position = SCNVector3(side * 0.13, 0.16, 0)
            group.addChildNode(leg)
            box(group, 0.09, 0.06, 0.15, side * 0.13, 0.025, 0.045, Palette.color("#493d43"))
                .name = side < 0 ? "workerWalkFoot:left" : "workerWalkFoot:right"
            let arm = SCNNode(geometry: SCNCapsule(capRadius: 0.065, height: 0.34))
            arm.name = side < 0 ? "workerWalkArm:left" : "workerWalkArm:right"
            arm.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.skinHex(for: worker))
            arm.position = SCNVector3(side * 0.23, 0.37, 0.015)
            arm.eulerAngles.z = CGFloat(side) * 0.16
            let isWorking = [.gatheringWood, .gatheringIron, .gatheringStone, .craftingWood,
                             .craftingIron, .craftingStone, .building, .upgrading, .farming,
                             .gatheringPlants, .hunting, .trading, .buyingFood, .collectingEggs].contains(worker.activity)
            if isWorking && worker.route.count <= 1 { arm.eulerAngles.x = -0.35 }
            group.addChildNode(arm)
            let hand = SCNNode(geometry: SCNSphere(radius: 0.06))
            hand.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.skinHex(for: worker))
            hand.position = SCNVector3(side * 0.24, 0.18, 0.015)
            group.addChildNode(hand)
        }
        let head = SCNNode(geometry: SCNSphere(radius: 0.19)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.skinHex(for: worker))
        head.position = SCNVector3(0, 0.74, 0); group.addChildNode(head)
        let hairColor = Palette.color(WorkerFigureAppearance.hairHex)
        let hair = SCNNode(geometry: SCNSphere(radius: 0.18))
        hair.geometry?.firstMaterial?.diffuse.contents = hairColor
        hair.scale = SCNVector3(1, 0.34, 1)
        hair.position = SCNVector3(0, 0.88, -0.025); group.addChildNode(hair)
        for side: Float in [-1, 1] {
            let lock = SCNNode(geometry: SCNSphere(radius: 0.075))
            lock.geometry?.firstMaterial?.diffuse.contents = hairColor
            lock.position = SCNVector3(side * 0.115, 0.84, -0.06)
            group.addChildNode(lock)
        }
        for side: Float in [-1, 1] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.018))
            eye.name = "villagerEye"
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#3a3040")
            eye.position = SCNVector3(side * 0.065, 0.76, 0.175); group.addChildNode(eye)
        }
        for x: Float in [-0.045, 0, 0.045] {
            let smile = SCNNode(geometry: SCNSphere(radius: 0.012))
            smile.geometry?.firstMaterial?.diffuse.contents = Palette.color("#864f4a")
            smile.position = SCNVector3(x, x == 0 ? 0.69 : 0.70, 0.18)
            group.addChildNode(smile)
        }
        FairSouvenirScenery.add(to: group, kind: worker.fairSouvenir)
        if worker.hasUmbrella {
            cylinder(group, 0.03, 0.65, 0.2, 0.85, 0, Palette.color("#735c54"))
            roof(group, radius: 0.5, height: 0.25, x: 0.2, y: 1.22, z: 0, color: Palette.color("#d87783"), segments: 12)
        }
    }
}

enum FairSouvenirScenery {
    static func add(to group: SCNNode, kind: FairSouvenirKind?, partyHatCenterY: CGFloat = 1.08) {
        switch kind {
        case .balloon:
            let string = SCNNode(geometry: SCNCylinder(radius: 0.008, height: 0.68))
            string.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ece5dd")
            string.position = SCNVector3(0.35, 0.53, 0.04)
            group.addChildNode(string)
            let balloon = SCNNode(geometry: SCNSphere(radius: 0.16))
            balloon.name = "fairSouvenirBalloon"
            balloon.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e85b83")
            balloon.scale = SCNVector3(0.85, 1.15, 0.85)
            balloon.position = SCNVector3(0.35, 0.94, 0.04)
            group.addChildNode(balloon)
        case .cuddlyToy:
            let toy = SCNNode()
            toy.name = "fairSouvenirToy"
            toy.position = SCNVector3(0.34, 0.22, 0.12)
            group.addChildNode(toy)
            let body = SCNNode(geometry: SCNSphere(radius: 0.12))
            body.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b78762")
            body.scale = SCNVector3(0.85, 1.2, 0.75)
            toy.addChildNode(body)
            let head = SCNNode(geometry: SCNSphere(radius: 0.095))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b78762")
            head.position.y = 0.15
            toy.addChildNode(head)
            for side: Float in [-1, 1] {
                let ear = SCNNode(geometry: SCNSphere(radius: 0.04))
                ear.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b78762")
                ear.position = SCNVector3(side * 0.07, 0.22, 0)
                toy.addChildNode(ear)
            }
        case .partyHat:
            let hat = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.16, height: 0.3))
            hat.name = "fairSouvenirHat"
            hat.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e9ad45")
            hat.position = SCNVector3(0, partyHatCenterY, 0)
            group.addChildNode(hat)
        case nil:
            break
        }
    }
}

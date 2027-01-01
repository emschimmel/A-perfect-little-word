import AppKit
import GameCore
import SceneKit

/// Presentation on an engine-reserved plot; access is controlled by MapScene.
enum FairSiteScenery {
    static let nodeName = "fairSite"
    static let barrierName = "fairSiteWalkBarrier"
    static let gateName = "fairSiteGate"
    static let obstacleName = "fairSiteObstacle"

    struct Entrance {
        let x: CGFloat
        let edgeZ: CGFloat
        var outside: SCNVector3 { SCNVector3(x, 0.32, edgeZ - 0.8) }
        var inside: SCNVector3 { SCNVector3(x, 0.32, edgeZ + 0.5) }
    }

    /// A narrow gap in the north fence, in the clear strip between the rides.
    static func entrance(_ site: FairSiteView) -> Entrance? {
        let left = CGFloat(site.coasterCenter.x) + CGFloat(FairRideNodeBuilder.coasterBounds.maxX)
        let right = CGFloat(site.carouselCenter.x) - CGFloat(FairRideNodeBuilder.carouselRadius)
        let edgeZ = CGFloat(site.origin.y) - 0.5
        let x = (left + right) / 2
        guard right - left >= 0.7,
              x - 0.45 > CGFloat(site.origin.x) - 0.5,
              x + 0.45 < CGFloat(site.origin.x) - 0.5 + CGFloat(site.width),
              CGFloat(site.coasterCenter.y) + CGFloat(FairRideNodeBuilder.coasterBounds.minZ) > edgeZ + 0.5,
              CGFloat(site.carouselCenter.y) - CGFloat(FairRideNodeBuilder.carouselRadius) > edgeZ + 0.5
        else { return nil }
        return Entrance(x: x, edgeZ: edgeZ)
    }

    /// Grid cells just north of the gate opening. Decorations such as park
    /// benches must not occupy them: admission requires a clear approach to
    /// `Entrance.outside`. Presentation spacing only, not an access route.
    static func entranceApproachCells(_ site: FairSiteView) -> [GridPoint] {
        guard let entrance = entrance(site) else { return [] }
        // Gate offsets from the site's west edge; small even for distant sites.
        let west = CGFloat(site.origin.x) - 0.5
        let first = (entrance.x - 0.45 - west).rounded(.down)
        let last = (entrance.x + 0.45 - west).rounded(.down)
        guard first.isFinite, last.isFinite, first >= 0, last >= first,
              last < CGFloat(site.width) else { return [] }
        var cells: [GridPoint] = []
        for dx in Int(first)...Int(last) {
            for dy in 1...2 {
                let (x, ox) = site.origin.x.addingReportingOverflow(dx)
                let (y, oy) = site.origin.y.subtractingReportingOverflow(dy)
                if !ox && !oy { cells.append(GridPoint(x: x, y: y)) }
            }
        }
        return cells
    }

    static func site(in snapshot: WorldSnapshot) -> FairSiteView? {
        guard snapshot.schemaVersion >= 85, snapshot.fair?.isFairWeek == true,
              let availability = snapshot.fair?.siteAvailability,
              availability.status == .reserved, let site = availability.site,
              (1...64).contains(site.width), (1...64).contains(site.depth) else { return nil }
        let minX = Double(site.origin.x) - 0.5, minZ = Double(site.origin.y) - 0.5
        let maxX = minX + Double(site.width), maxZ = minZ + Double(site.depth)
        let cx = Double(site.coasterCenter.x), cz = Double(site.coasterCenter.y)
        let mx = Double(site.carouselCenter.x), mz = Double(site.carouselCenter.y)
        let castleX = Double(snapshot.castle.position.x), castleZ = Double(snapshot.castle.position.y)
        // Fail closed if a future contract cannot accommodate these unscaled models.
        guard minX >= castleX - 1500, maxX <= castleX + 1500,
              minZ >= castleZ - 1500, maxZ <= castleZ + 1500,
              cx + Double(FairRideNodeBuilder.coasterBounds.minX) >= minX,
              cx + Double(FairRideNodeBuilder.coasterBounds.maxX) <= maxX,
              cz + Double(FairRideNodeBuilder.coasterBounds.minZ) >= minZ,
              cz + Double(FairRideNodeBuilder.coasterBounds.maxZ) <= maxZ,
              mx - Double(FairRideNodeBuilder.carouselRadius) >= minX,
              mx + Double(FairRideNodeBuilder.carouselRadius) <= maxX,
              mz - Double(FairRideNodeBuilder.carouselRadius) >= minZ,
              mz + Double(FairRideNodeBuilder.carouselRadius) <= maxZ,
              (mx - Double(FairRideNodeBuilder.carouselRadius) > cx + Double(FairRideNodeBuilder.coasterBounds.maxX) ||
               mx + Double(FairRideNodeBuilder.carouselRadius) < cx + Double(FairRideNodeBuilder.coasterBounds.minX) ||
               mz - Double(FairRideNodeBuilder.carouselRadius) > cz + Double(FairRideNodeBuilder.coasterBounds.maxZ) ||
               mz + Double(FairRideNodeBuilder.carouselRadius) < cz + Double(FairRideNodeBuilder.coasterBounds.minZ)),
              site.width >= 8, site.depth >= 9 else { return nil }
        return site
    }

    @MainActor static func permitsRemoteAction(_ action: RemoteFairAction, snapshot: WorldSnapshot,
                                    x: Double, z: Double) -> Bool {
        guard x.isFinite, z.isFinite, snapshot.fair?.isOpen == true,
              let site = site(in: snapshot) else { return false }
        let visitor = SCNVector3(x, 0, z)
        switch action {
        case .admission:
            guard let gate = entrance(site), z < Double(gate.edgeZ) else { return false }
            return WalkGathering.inReach(SCNVector3(gate.x, 0, gate.edgeZ), visitor: visitor)
        case .food(let side):
            guard contains(visitor, site: site, margin: 0),
                  snapshot.fair?.foodStalls?.contains(where: {
                      $0.side == side && $0.isStaffed
                  }) == true else { return false }
            let stallZ = Double(site.origin.y) + Double(site.depth) - 1
            guard z < stallZ,
                  Double(site.coasterCenter.y) + Double(FairRideNodeBuilder.coasterBounds.maxZ) <
                    stallZ - Double(FairFoodStallScenery.depth) / 2,
                  Double(site.carouselCenter.y) + Double(FairRideNodeBuilder.carouselRadius) <
                    stallZ - Double(FairFoodStallScenery.depth) / 2 else { return false }
            let stallX = Double(site.origin.x) + (side == .west ? 2 : 4)
            let halfWidth = Double(FairFoodStallScenery.width) / 2
            let halfDepth = Double(FairFoodStallScenery.depth) / 2
            let nearest = SCNVector3(min(max(x, stallX - halfWidth), stallX + halfWidth), 0,
                                     min(max(z, stallZ - halfDepth), stallZ + halfDepth))
            return WalkGathering.inReach(nearest, visitor: visitor)
        case .ride(let attraction):
            guard snapshot.schemaVersion >= 90, let rides = snapshot.fair?.residentRides,
                  rides.active == nil else { return false }
            return permitsRideBoarding(attraction, site: site, x: x, z: z)
        case .rideFinish:
            return false
        }
    }

    static func permitsRideBoarding(_ attraction: FairWalkAttraction, site: FairSiteView,
                                    x: Double, z: Double) -> Bool {
        guard x.isFinite, z.isFinite, let gate = entrance(site),
              contains(SCNVector3(x, 0, z), site: site, margin: 0) else { return false }
        let stationZ = attraction == .rollerCoaster ? site.coasterCenter.y : site.carouselCenter.y
        return abs(x - Double(gate.x)) <= 0.35 && abs(z - Double(stationZ)) <= 0.5
    }

    static func hash(_ snapshot: WorldSnapshot, into hasher: inout Hasher) {
        guard let site = site(in: snapshot) else { hasher.combine(false); return }
        hasher.combine(true)
        hasher.combine(site.origin); hasher.combine(site.width); hasher.combine(site.depth)
        hasher.combine(site.coasterCenter); hasher.combine(site.carouselCenter)
        hasher.combine(snapshot.fair?.attractionNames?.rollerCoaster)
        hasher.combine(snapshot.fair?.attractionNames?.carousel)
        for product in snapshot.fair?.stallProducts ?? [] {
            hasher.combine(product.side)
            hasher.combine(product.product)
        }
        for stall in snapshot.fair?.foodStalls ?? [] {
            hasher.combine(stall.side)
            hasher.combine(stall.staffID)
            hasher.combine(stall.isStaffed)
            hasher.combine(stall.isOpen)
            hasher.combine(stall.staffing?.residentID)
        }
    }

    static func make(snapshot: WorldSnapshot, site: FairSiteView) -> SCNNode {
        let root = SCNNode()
        root.name = nodeName
        let centerX = Double(site.origin.x) + Double(site.width - 1) / 2
        let centerZ = Double(site.origin.y) + Double(site.depth - 1) / 2
        root.position = SCNVector3(centerX, 0, centerZ)

        @discardableResult
        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ depth: CGFloat,
                 _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: String) -> SCNNode {
            let geometry = SCNBox(width: width, height: height, length: depth, chamferRadius: 0)
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x, y, z)
            root.addChildNode(node)
            return node
        }

        let width = CGFloat(site.width), depth = CGFloat(site.depth)
        // The existing ground remains intact; this thin overlay is only scenery.
        box("fairSiteSurface", width, 0.025, depth, 0, 0.004, 0, "#cbb992")
        if let entrance = entrance(site) {
            let gateX = entrance.x - CGFloat(centerX)
            let leftWidth = gateX - 0.45 + width / 2
            let rightWidth = width / 2 - gateX - 0.45
            box("fairSiteFence", leftWidth, 1.15, 0.12,
                -width / 2 + leftWidth / 2, 0.575, -depth / 2 + 0.06, "#8d6044")
            box("fairSiteFence", rightWidth, 1.15, 0.12,
                gateX + 0.45 + rightWidth / 2, 0.575, -depth / 2 + 0.06, "#8d6044")
            box(gateName, 0.9, 0.95, 0.12, gateX, 0.475, -depth / 2 + 0.06, "#c05e48")
        } else {
            box("fairSiteFence", width, 1.15, 0.12, 0, 0.575, -depth / 2 + 0.06, "#8d6044")
        }
        box("fairSiteFence", width, 1.15, 0.12, 0, 0.575, depth / 2 - 0.06, "#8d6044")
        for x in [-width / 2 + 0.06, width / 2 - 0.06] {
            box("fairSiteFence", 0.12, 1.15, depth, x, 0.575, 0, "#8d6044")
        }
        // The full footprint blocks ground movement and jumping; no gap implies access.
        let barrier = box(barrierName, width, 3, depth, 0, 1.5, 0, "#ffffff")
        barrier.opacity = 0

        let bounds = FairRideNodeBuilder.coasterBounds
        let coasterBarrier = box(obstacleName, CGFloat(bounds.maxX - bounds.minX), 3,
                                 CGFloat(bounds.maxZ - bounds.minZ),
                                 CGFloat(site.coasterCenter.x) - CGFloat(centerX) + CGFloat(bounds.minX + bounds.maxX) / 2,
                                 1.5, CGFloat(site.coasterCenter.y) - CGFloat(centerZ), "#ffffff")
        coasterBarrier.opacity = 0
        let carouselBarrier = box(obstacleName, CGFloat(FairRideNodeBuilder.carouselRadius * 2), 3,
                                  CGFloat(FairRideNodeBuilder.carouselRadius * 2),
                                  CGFloat(site.carouselCenter.x) - CGFloat(centerX), 1.5,
                                  CGFloat(site.carouselCenter.y) - CGFloat(centerZ), "#ffffff")
        carouselBarrier.opacity = 0

        let coaster = FairRideNodeBuilder.makeCoaster()
        coaster.position = SCNVector3(Double(site.coasterCenter.x) - centerX, 0,
                                      Double(site.coasterCenter.y) - centerZ)
        addNameplate(snapshot.fair?.attractionNames?[.rollerCoaster], to: coaster,
                     x: 4.20, y: 1.5, facing: .pi / 2)
        root.addChildNode(coaster)
        let carousel = FairRideNodeBuilder.makeCarousel()
        carousel.position = SCNVector3(Double(site.carouselCenter.x) - centerX, 0,
                                       Double(site.carouselCenter.y) - centerZ)
        addNameplate(snapshot.fair?.attractionNames?[.carousel], to: carousel,
                     x: -1.60, y: 1.5, facing: -.pi / 2)
        root.addChildNode(carousel)
        // Use the back strip only when the projected ride footprints do not touch it.
        let stallZ = Double(site.origin.y) + Double(site.depth) - 1
        if Double(site.coasterCenter.y) + Double(FairRideNodeBuilder.coasterBounds.maxZ) < stallZ - Double(FairFoodStallScenery.depth) / 2,
           Double(site.carouselCenter.y) + Double(FairRideNodeBuilder.carouselRadius) < stallZ - Double(FairFoodStallScenery.depth) / 2 {
            for (offset, appearance): (Double, FairFoodStallScenery.Appearance) in [(2, .red), (4, .teal)] {
                // D-932: the second (east) stall exists only once the engine has opened it.
                if appearance == .teal, snapshot.fair?.foodStalls?.contains(where: { $0.side == .east && $0.isOpen == true }) != true { continue }
                if let stall = FairFoodStallScenery.make(snapshot: snapshot, appearance: appearance) {
                    stall.position = SCNVector3(Double(site.origin.x) + offset - centerX, 0, stallZ - centerZ)
                    root.addChildNode(stall)
                    let obstacle = box(obstacleName, FairFoodStallScenery.width, 3,
                                       FairFoodStallScenery.depth, stall.position.x, 1.5,
                                       stall.position.z, "#ffffff")
                    obstacle.opacity = 0
                }
            }
        }
        return root
    }

    private static func addNameplate(_ name: String?, to parent: SCNNode,
                                     x: CGFloat, y: CGFloat, facing: CGFloat) {
        guard let name, !name.isEmpty else { return }
        let width: CGFloat = 1.0, height: CGFloat = 0.22
        let board = SCNBox(width: width, height: height, length: 0.04, chamferRadius: 0.02)
        board.firstMaterial?.diffuse.contents = Palette.color("#fff3d4")
        let plaque = SCNNode(geometry: board)
        plaque.name = "fairAttractionNameplate"
        plaque.position = SCNVector3(x, y, 0)
        plaque.eulerAngles.y = facing
        parent.addChildNode(plaque)

        let text = SCNText(string: name, extrusionDepth: 0)
        text.font = .systemFont(ofSize: 24, weight: .bold)
        text.firstMaterial?.diffuse.contents = Palette.color("#26213a")
        text.firstMaterial?.lightingModel = .constant
        let (lower, upper) = text.boundingBox
        let textWidth = upper.x - lower.x, textHeight = upper.y - lower.y
        guard textWidth > 0, textHeight > 0 else { return }
        let scale = min(width * 0.9 / textWidth, height * 0.7 / textHeight)
        let label = SCNNode(geometry: text)
        label.name = "fairAttractionNameplateText"
        label.scale = SCNVector3(scale, scale, scale)
        label.position = SCNVector3(-(lower.x + upper.x) * scale / 2,
                                    -(lower.y + upper.y) * scale / 2, 0.025)
        plaque.addChildNode(label)
    }

    /// The transient visitor is not part of the engine's reservation check.
    static func contains(_ position: SCNVector3, site: FairSiteView, margin: CGFloat) -> Bool {
        let minX = CGFloat(site.origin.x) - 0.5 - margin
        let minZ = CGFloat(site.origin.y) - 0.5 - margin
        return position.x >= minX && position.x <= minX + CGFloat(site.width) + 2 * margin &&
            position.z >= minZ && position.z <= minZ + CGFloat(site.depth) + 2 * margin
    }

    static func nearestOutside(_ position: SCNVector3, site: FairSiteView,
                               allows: (CGFloat, CGFloat) -> Bool) -> SCNVector3? {
        let minX = CGFloat(site.origin.x) - 0.5, minZ = CGFloat(site.origin.y) - 0.5
        let maxX = minX + CGFloat(site.width), maxZ = minZ + CGFloat(site.depth)
        var candidates: [SCNVector3] = []
        for gap: CGFloat in [1, 2, 3] {
            for dx in 0...site.width {
                let x = minX + CGFloat(dx)
                candidates.append(SCNVector3(x, position.y, minZ - gap))
                candidates.append(SCNVector3(x, position.y, maxZ + gap))
            }
            for dz in 0...site.depth {
                let z = minZ + CGFloat(dz)
                candidates.append(SCNVector3(minX - gap, position.y, z))
                candidates.append(SCNVector3(maxX + gap, position.y, z))
            }
        }
        return candidates.filter { allows($0.x, $0.z) }.min {
            hypot($0.x - position.x, $0.z - position.z) < hypot($1.x - position.x, $1.z - position.z)
        }
    }
}

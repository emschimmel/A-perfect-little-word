import AppKit
import SceneKit

/// Independent presentation prototypes. One scene unit is one map grid cell
/// (one standard house-width); +Y is up and +Z is map grid Y.
///
/// The caller owns site selection, fair-week visibility and style application.
/// These nodes do not provide boarding, collision, train safety or ride logic.
enum FairRideNodeBuilder {
    static let coasterName = "fairCoaster"
    static let coasterCarName = "fairCoasterCar"
    static let carouselName = "fairCarousel"
    static let carouselRotatingName = "fairCarouselRotating"
    static let seatAnchorName = "fairRideSeatAnchor"
    static let boardingGateName = "fairCoasterBoardingGate"

    // Conservative local X/Z extents, including the coaster's station platform.
    // These are model dimensions, not an approved fair site or access route.
    static let coasterBounds = (minX: Float(-3.55), maxX: Float(4.35),
                                minZ: Float(-2.40), maxZ: Float(2.40))
    static let carouselRadius: Float = 1.75

    private static let trackRadiusX: Float = 3.2
    private static let trackRadiusZ: Float = 2.05
    private static let railOffset: Float = 0.16
    private static let trackSegments = 64

    /// Local centreline position. Phase 0 is the stationary car at the
    /// platform, facing +Z. This is geometry data, not a validated ride path.
    static func coasterTrackPoint(phase: Float) -> SCNVector3 {
        let angle = phase * 2 * Float.pi
        let height = 0.45 + 0.55 * (1 - cos(angle)) + 0.11 * (1 - cos(2 * angle))
        return SCNVector3(trackRadiusX * cos(angle), height, trackRadiusZ * sin(angle))
    }

    struct FairResidentRiderPose {
        private struct Part {
            let node: SCNNode
            let position: SCNVector3
            let angles: SCNVector3
        }

        let worker: SCNNode
        private let direction: SCNNode
        private let directionAngles: SCNVector3
        private let parts: [Part]

        init?(worker: SCNNode) {
            guard let direction = worker.childNode(withName: "villagerDirection", recursively: false),
                  let figure = direction.childNodes.first(where: { $0.name?.hasPrefix("mapFigure:worker:") == true })
            else { return nil }
            let names = ["workerWalkLeg:left", "workerWalkLeg:right",
                         "workerWalkFoot:left", "workerWalkFoot:right",
                         "workerWalkArm:left", "workerWalkArm:right"]
            let nodes = names.compactMap { figure.childNode(withName: $0, recursively: false) }
            guard nodes.count == names.count else { return nil }
            self.worker = worker
            self.direction = direction
            directionAngles = direction.eulerAngles
            parts = nodes.map { Part(node: $0, position: $0.position, angles: $0.eulerAngles) }
        }

        func seat(at anchor: SCNNode, in root: SCNNode) {
            worker.position = anchor.convertPosition(SCNVector3Zero, to: root)
            let forward = anchor.convertVector(SCNVector3(0, 0, 1), to: root)
            direction.eulerAngles.y = atan2(forward.x, forward.z)
            for part in parts {
                guard let name = part.node.name else { continue }
                if name.hasPrefix("workerWalkLeg:") {
                    part.node.position = SCNVector3(part.position.x, 0.02, 0.13)
                    part.node.eulerAngles.x = .pi / 2
                } else if name.hasPrefix("workerWalkFoot:") {
                    part.node.position = SCNVector3(part.position.x, -0.02, 0.30)
                } else {
                    part.node.eulerAngles.x = 0
                }
            }
        }

        func restore() {
            direction.eulerAngles = directionAngles
            for part in parts {
                part.node.position = part.position
                part.node.eulerAngles = part.angles
            }
        }
    }

    static func makeCoaster() -> SCNNode {
        let root = SCNNode()
        root.name = coasterName
        let railColor = Palette.color("#b84d38")
        let sleeperColor = Palette.color("#79543d")
        let supportColor = Palette.color("#ae8c67")

        for index in 0..<trackSegments {
            let a = Float(index) / Float(trackSegments)
            let b = Float(index + 1) / Float(trackSegments)
            for side: Float in [-1, 1] {
                let rail = beam(from: railPoint(phase: a, side: side),
                                to: railPoint(phase: b, side: side),
                                width: 0.065, height: 0.065, color: railColor)
                rail.name = "fairCoasterRail"
                root.addChildNode(rail)
            }
            if index.isMultiple(of: 4) {
                let left = railPoint(phase: a, side: -1)
                let right = railPoint(phase: a, side: 1)
                let sleeper = beam(from: left, to: right, width: 0.075,
                                   height: 0.045, color: sleeperColor)
                sleeper.name = "fairCoasterSleeper"
                root.addChildNode(sleeper)
                for point in [left, right] {
                    let supportHeight = CGFloat(max(0.01, point.y - 0.04))
                    let support = box(0.065, supportHeight, 0.065, supportColor)
                    support.name = "fairCoasterSupport"
                    support.position = SCNVector3(point.x, supportHeight / 2, point.z)
                    root.addChildNode(support)
                }
            }
        }

        // Platform on the outside of the station straight; open at both ends.
        let platform = box(0.80, 0.16, 1.20, Palette.color("#d0ac7d"))
        platform.name = "fairCoasterPlatform"
        platform.position = SCNVector3(3.92, 0.08, 0)
        root.addChildNode(platform)

        // Visible boarding frame at the aisle edge of the platform. The car and
        // rails are more than reach distance from most of the boarding strip;
        // these posts are within it. The posts flank the camera's boarding path
        // and the bar stays above it; the nameplate rests on the bar.
        let boarding = SCNNode()
        boarding.name = boardingGateName
        boarding.position = SCNVector3(4.15, 0.16, 0)
        root.addChildNode(boarding)
        for z: CGFloat in [-0.5, 0.5] {
            let post = box(0.06, 1.23, 0.12, Palette.color("#e8b94f"))
            post.name = "fairCoasterBoardingPost"
            post.position = SCNVector3(0, 0.615, z)
            boarding.addChildNode(post)
        }
        let bar = box(0.06, 0.08, 1.12, Palette.color("#b84d38"))
        bar.name = "fairCoasterBoardingBar"
        bar.position = SCNVector3(0, 1.19, 0)
        boarding.addChildNode(bar)

        let car = SCNNode()
        car.name = coasterCarName
        car.position = coasterTrackPoint(phase: 0)
        root.addChildNode(car)
        let body = box(0.44, 0.19, 0.62, Palette.color("#e8b94f"))
        body.name = "fairCoasterCarBody"
        body.position.y = 0.15
        car.addChildNode(body)
        let back = box(0.44, 0.32, 0.07, Palette.color("#9b4332"))
        back.position = SCNVector3(0, 0.34, -0.26)
        car.addChildNode(back)
        let seat = SCNNode()
        seat.name = seatAnchorName
        seat.position = SCNVector3(0, 0.26, 0)
        car.addChildNode(seat)
        return root
    }

    static func makeCarousel() -> SCNNode {
        let root = SCNNode()
        root.name = carouselName
        let rotating = SCNNode()
        rotating.name = carouselRotatingName
        root.addChildNode(rotating)

        let platform = cylinder(radius: 1.65, height: 0.20, color: Palette.color("#b85a42"))
        platform.name = "fairCarouselPlatform"
        platform.position.y = 0.10
        rotating.addChildNode(platform)
        let trim = cylinder(radius: 1.68, height: 0.05, color: Palette.color("#ead299"))
        trim.position.y = 0.21
        rotating.addChildNode(trim)

        let column = cylinder(radius: 0.16, height: 2.05, color: Palette.color("#e4c782"))
        column.position.y = 1.225
        rotating.addChildNode(column)
        let roof = SCNCone(topRadius: 0, bottomRadius: 1.75, height: 0.75)
        roof.radialSegmentCount = 16
        roof.firstMaterial?.diffuse.contents = Palette.color("#b9473e")
        let roofNode = SCNNode(geometry: roof)
        roofNode.name = "fairCarouselRoof"
        roofNode.position.y = 2.47
        rotating.addChildNode(roofNode)
        let roofTrim = cylinder(radius: 1.75, height: 0.09, color: Palette.color("#f0d7a2"))
        roofTrim.position.y = 2.13
        rotating.addChildNode(roofTrim)

        let horseColors = ["#f3e8cd", "#d9aa75", "#ede0cb", "#b8825b"]
        for index in 0..<8 {
            let angle = Float(index) * 2 * .pi / 8
            let horse = SCNNode()
            horse.name = "fairCarouselHorse:\(index)"
            horse.position = SCNVector3(1.05 * cos(angle), 0, 1.05 * sin(angle))
            // The horse's nose points along the circular tangent.
            horse.eulerAngles.y = CGFloat(-angle)
            rotating.addChildNode(horse)
            let pole = cylinder(radius: 0.035, height: 1.90, color: Palette.color("#ddbb68"))
            pole.position.y = 1.17
            horse.addChildNode(pole)
            let color = Palette.color(horseColors[index % horseColors.count])
            let body = box(0.30, 0.28, 0.56, color)
            body.position.y = 0.83
            horse.addChildNode(body)
            let head = box(0.23, 0.31, 0.20, color)
            head.position = SCNVector3(0, 1.02, 0.24)
            horse.addChildNode(head)
            let saddle = box(0.32, 0.06, 0.22, Palette.color("#6f729b"))
            saddle.position.y = 1.00
            horse.addChildNode(saddle)
            for x: Float in [-0.10, 0.10] {
                for z: Float in [-0.18, 0.18] {
                    let leg = box(0.07, 0.30, 0.07, color)
                    leg.position = SCNVector3(x, 0.56, z)
                    horse.addChildNode(leg)
                }
            }
            let seat = SCNNode()
            seat.name = seatAnchorName
            seat.position = SCNVector3(0, 1.04, 0)
            horse.addChildNode(seat)
        }
        return root
    }

    private static func railPoint(phase: Float, side: Float) -> SCNVector3 {
        let angle = phase * 2 * Float.pi
        // Outward horizontal normal of the ellipse, independent of elevation.
        let nx = cos(angle) / trackRadiusX
        let nz = sin(angle) / trackRadiusZ
        let length = sqrt(nx * nx + nz * nz)
        let centre = coasterTrackPoint(phase: phase)
        let offsetX = CGFloat(side * railOffset * nx / length)
        let offsetZ = CGFloat(side * railOffset * nz / length)
        return SCNVector3(centre.x + offsetX, centre.y, centre.z + offsetZ)
    }

    private static func box(_ width: CGFloat, _ height: CGFloat, _ length: CGFloat,
                            _ color: NSColor) -> SCNNode {
        let geometry = SCNBox(width: width, height: height, length: length, chamferRadius: 0)
        geometry.firstMaterial?.diffuse.contents = color
        return SCNNode(geometry: geometry)
    }

    private static func cylinder(radius: CGFloat, height: CGFloat, color: NSColor) -> SCNNode {
        let geometry = SCNCylinder(radius: radius, height: height)
        geometry.radialSegmentCount = 16
        geometry.firstMaterial?.diffuse.contents = color
        return SCNNode(geometry: geometry)
    }

    /// A box along the line between two points, centred on their midpoint.
    private static func beam(from: SCNVector3, to: SCNVector3, width: CGFloat,
                             height: CGFloat, color: NSColor) -> SCNNode {
        let dx = to.x - from.x, dy = to.y - from.y, dz = to.z - from.z
        let length = sqrt(dx * dx + dy * dy + dz * dz)
        let node = box(width, height, CGFloat(length), color)
        node.position = SCNVector3((from.x + to.x) / 2, (from.y + to.y) / 2,
                                   (from.z + to.z) / 2)
        node.look(at: to)
        return node
    }
}

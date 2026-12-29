import Foundation
import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct RoadSquareDepthTests {
    private func point(_ x: Int, _ y: Int) throws -> GridPoint {
        try JSONDecoder().decode(GridPoint.self, from: Data("{\"x\":\(x),\"y\":\(y)}".utf8))
    }

    @Test
    @MainActor
    func widenedRoadsStayBelowSquareAndMoatApproachAcrossSceneRebuilds() throws {
        var snapshot = GameEngine(seed: 0).snapshot
        let castle = snapshot.castle.position
        let square = try point(castle.x + 10, castle.y + 10)
        snapshot.squareCells = [square]
        snapshot.roads = try [
            square, point(square.x - 1, square.y), point(square.x + 1, square.y),
            point(square.x, square.y - 1), point(square.x, square.y + 1),
            point(castle.x, castle.y + 1), point(castle.x, castle.y + 2),
            point(castle.x, castle.y + 3)
        ]

        for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
            for progress in [0.25, 0.5] {
                snapshot.dayProgress = progress
                let root = SceneBuilder(snapshot: snapshot, style: style).build().rootNode
                let roads = root.childNodes.filter { $0.name == "road" && $0.geometry is SCNPlane }
                let squareTile = try #require(root.childNodes.first { $0.name == "square" })
                let box = try #require(squareTile.geometry as? SCNBox)
                let squareTop = squareTile.position.y + box.height / 2
                var squareOverlaps = 0
                for road in roads {
                    let plane = try #require(road.geometry as? SCNPlane)
                    let overlaps = abs(road.position.x - CGFloat(square.x)) < (plane.width + box.width) / 2
                        && abs(road.position.z - CGFloat(square.y)) < (plane.height + box.length) / 2
                    if overlaps {
                        squareOverlaps += 1
                    }
                    #expect(road.position.y < squareTop - 0.004)
                }
                // The widened footprint now stops at the square edge. If a
                // road plane ever overlaps it again, the depth check above
                // keeps it below the square's differently coloured top.
                #expect(squareOverlaps == 0)

                let moatTile = try #require(root.childNodes.first {
                    $0.name == "road" && $0.geometry == nil &&
                        abs($0.position.x - CGFloat(castle.x)) < 0.001 &&
                        abs($0.position.z - CGFloat(castle.y + 2)) < 0.001
                })
                let approach = try #require(roads.first {
                    abs($0.position.x - CGFloat(castle.x)) < 0.001 &&
                        abs($0.position.z - CGFloat(castle.y + 3)) < 0.001
                })
                let strip = try #require(moatTile.childNodes.first)
                let stripBox = try #require(strip.geometry as? SCNBox)
                #expect(approach.position.y < moatTile.position.y + strip.position.y + stripBox.height / 2 - 0.004)

                let camera = try #require(root.childNode(withName: "mapCamera", recursively: false)?.camera)
                #expect(camera.usesOrthographicProjection)
            }
        }
    }
}

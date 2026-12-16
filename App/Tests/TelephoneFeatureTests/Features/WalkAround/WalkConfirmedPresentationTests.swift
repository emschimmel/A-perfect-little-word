import AppKit
import Foundation
import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkConfirmedPresentationTests {
    @Test
    func pausedOutdoorMovementUpdatesAllFourLimbs() throws {
        let suite = "WalkConfirmedPresentationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = true
        let view = MapSceneView(frame: .zero)
        let walk = WalkModeState(defaults: defaults)
        walk.isActive = true
        walk.setPerspective(.thirdPerson)
        view.update(snapshot: snapshot, style: .lowPoly)
        view.setWalkInputEnabled(true)
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        defer {
            walk.isActive = false
            view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
            view.stopWalkPresentation()
        }

        let scene = try #require(view.scene)
        #expect(scene.isPaused)
        let avatar = try #require(scene.rootNode.childNode(withName: WalkAvatar.nodeName, recursively: true))
        let limbs = try ["walkAvatarLeg:left", "walkAvatarLeg:right",
                         "walkAvatarArm:left", "walkAvatarArm:right"].map {
            try #require(avatar.childNode(withName: $0, recursively: true))
        }
        let initialPosition = avatar.position
        var largestAngles = [CGFloat](repeating: 0, count: limbs.count)
        for _ in 0..<12 {
            walk.move(.forward)
            view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
            for index in limbs.indices {
                largestAngles[index] = max(largestAngles[index], abs(limbs[index].eulerAngles.x))
            }
            Thread.sleep(forTimeInterval: 0.02)
        }
        #expect(avatar.position.x != initialPosition.x || avatar.position.z != initialPosition.z)
        #expect(largestAngles.allSatisfy { $0 > 0.01 })
    }

    @Test
    func houseThirdPersonRetainsAppearanceAndStableCameraOnRefresh() throws {
        let view = WalkBuildingSceneView()
        let snapshot = MockWorldSnapshot.make()
        view.walkPerspective = .thirdPerson
        view.visitorAppearance = .init(skin: .brown, clothes: .blue)
        view.visitorLook = .init(hair: .red, longHair: true)

        func refresh() {
            view.apply(snapshot: snapshot, buildingID: 1, isHouse: true, isSchool: false,
                       floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: 0, command: .forward, jumpVersion: 0)
        }
        refresh()
        let root = try #require(view.scene?.rootNode)
        let camera = try #require(view.pointOfView)
        let avatar = try #require(root.childNode(withName: WalkAvatar.nodeName, recursively: true))
        #expect(!avatar.isHidden)
        let arm = try #require(avatar.childNode(withName: "walkAvatarArm:left", recursively: true))
        let colors = arm.childNodes.compactMap { $0.geometry?.firstMaterial?.diffuse.contents as? NSColor }
        #expect(colors.contains(NSColor.blue))
        #expect(colors.contains(NSColor.brown))
        let figureColors = avatar.childNodes.compactMap {
            $0.geometry?.firstMaterial?.diffuse.contents as? NSColor
        }
        #expect(figureColors.contains(NSColor.red))
        let position = camera.position
        for _ in 0..<20 {
            refresh()
            #expect(view.scene?.rootNode === root)
            #expect(root.childNode(withName: WalkAvatar.nodeName, recursively: true) === avatar)
            #expect(!avatar.isHidden)
            #expect(abs(camera.position.x - position.x) < 0.0001)
            #expect(abs(camera.position.y - position.y) < 0.0001)
            #expect(abs(camera.position.z - position.z) < 0.0001)
        }
    }
}

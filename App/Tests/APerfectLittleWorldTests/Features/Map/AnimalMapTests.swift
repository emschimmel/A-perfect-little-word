import AppKit
import SceneKit
import Testing
import GameCore
@testable import APerfectLittleWorld

struct AnimalMapTests {
    private func point(_ x: Int, _ y: Int) -> GridPoint {
        var point = MockWorldSnapshot.make().roads[0]
        point.x = x
        point.y = y
        return point
    }

    @MainActor @Test func snapshotAnimalsHaveDistinctModelsAndOnlyOutdoorAnimalsAppear() throws {
        let view = MapSceneView(frame: .zero)
        var snapshot = MockWorldSnapshot.make()
        let template = try #require(snapshot.animals.first)
        snapshot.animals = AnimalKind.allCases.enumerated().map { index, kind in
            var animal = template
            animal.id = Int64(700 + index)
            animal.kind = kind
            animal.position = point(index, -index)
            animal.route = []
            return animal
        }
        var hidden = template
        hidden.id = 799
        hidden.position = nil
        snapshot.animals.append(hidden)
        view.update(snapshot: snapshot, style: .lowPoly)
        let root = try #require(view.scene?.rootNode)
        #expect(root.childNodes.filter { $0.name?.hasPrefix("animalID:") == true }.count == AnimalKind.allCases.count)
        for animal in snapshot.animals where animal.position != nil {
            let carrier = try #require(root.childNode(withName: "animalID:\(animal.id)", recursively: false))
            let position = try #require(animal.position)
            #expect(carrier.position.x == CGFloat(position.x))
            #expect(carrier.position.z == CGFloat(position.y))
            #expect(carrier.childNode(withName: "animal:\(animal.kind.rawValue)", recursively: true) != nil)
            if animal.kind == .cat || animal.kind == .mouse {
                #expect(carrier.childNode(withName: "animalTail", recursively: true) != nil)
                #expect(carrier.childNode(withName: "animalEar", recursively: true) != nil)
            } else {
                #expect(carrier.childNode(withName: "birdBeak", recursively: true) != nil)
                #expect((carrier.childNode(withName: "roosterComb", recursively: true) != nil) == (animal.kind == .rooster))
            }
        }
        #expect(root.childNode(withName: "animalID:799", recursively: false) == nil)
    }

    @MainActor @Test func animalFiguresHaveReadableSpeciesFeaturesAndFaces() throws {
        var snapshot = MockWorldSnapshot.make()
        let template = try #require(snapshot.animals.first)
        snapshot.animals = AnimalKind.allCases.enumerated().map { index, kind in
            var animal = template
            animal.id = Int64(700 + index)
            animal.kind = kind
            animal.position = point(index, 0)
            animal.route = []
            return animal
        }
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        var bodyRadii: [AnimalKind: CGFloat] = [:]
        for animal in snapshot.animals {
            let carrier = try #require(root.childNode(withName: "animalID:\(animal.id)", recursively: false))
            let direction = try #require(carrier.childNode(withName: "animalDirection", recursively: false))
            let model = try #require(direction.childNode(withName: "animalVisual", recursively: false))
            let body = try #require(model.childNode(withName: "animal:\(animal.kind.rawValue)", recursively: false))
            let bodyGeometry = try #require(body.geometry as? SCNSphere)
            bodyRadii[animal.kind] = bodyGeometry.radius
            let head = try #require(model.childNode(withName: "animalHead", recursively: false))
            let headGeometry = try #require(head.geometry as? SCNSphere)
            let eyes = model.childNodes.filter { $0.name == "animalEye" }
            #expect(eyes.count == 2)
            for eye in eyes {
                let dx = eye.position.x - head.position.x
                let dy = eye.position.y - head.position.y
                let dz = eye.position.z - head.position.z
                let distance = sqrt(dx * dx + dy * dy + dz * dz)
                #expect(dz > 0)
                #expect(abs(distance - headGeometry.radius) < bodyGeometry.radius * 0.1)
            }
            #expect(eyes.contains { $0.position.x < 0 })
            #expect(eyes.contains { $0.position.x > 0 })
            let mammals = animal.kind == .cat || animal.kind == .mouse
            #expect(model.childNodes.filter { $0.name == "animalEar" }.count == (mammals ? 2 : 0))
            #expect(model.childNodes.filter { $0.name == "animalPaw" }.count == (mammals ? 4 : 0))
            #expect(model.childNodes.filter { $0.name == "birdWing" }.count == (mammals ? 0 : 2))
            #expect(model.childNodes.filter { $0.name == "birdFoot" }.count == (mammals ? 0 : 2))
            #expect((model.childNode(withName: "animalTail", recursively: false)?.geometry is SCNCapsule) == mammals)
            #expect((model.childNode(withName: "birdTail", recursively: false) != nil) == !mammals)
            #expect((model.childNode(withName: "roosterWattle", recursively: false) != nil) == (animal.kind == .rooster))
            if !mammals {
                let beak = try #require(model.childNode(withName: "birdBeak", recursively: false))
                #expect(beak.position.z > head.position.z)
                #expect(abs(beak.eulerAngles.x - .pi / 2) < 0.0001)
            }
        }
        #expect(try #require(bodyRadii[.chick]) < #require(bodyRadii[.hen]))
        #expect(try #require(bodyRadii[.mouse]) < #require(bodyRadii[.cat]))
        let catID = try #require(snapshot.animals.first { $0.kind == .cat }?.id)
        let cat = try #require(root.childNode(withName: "animalID:\(catID)", recursively: false))
        let catEar = try #require(cat.childNode(withName: "animalEar", recursively: true))
        #expect(catEar.geometry is SCNCone)
        let mouseID = try #require(snapshot.animals.first { $0.kind == .mouse }?.id)
        let mouse = try #require(root.childNode(withName: "animalID:\(mouseID)", recursively: false))
        #expect(mouse.childNode(withName: "animalEar", recursively: true)?.geometry is SCNSphere)
        #expect(mouse.childNode(withName: "earInner", recursively: true) != nil)
    }

    @MainActor @Test func animalMotionUsesRouteSpeedPauseAndSnapshotLimit() throws {
        let view = MapSceneView(frame: .zero)
        var snapshot = MockWorldSnapshot.make()
        var animal = try #require(snapshot.animals.first)
        animal.position = point(0, 0)
        animal.route = [point(0, 0), point(2, 0), point(2, 2)]
        animal.routeProgress = 0.75
        animal.routeStepMinutes = [2, 4]
        snapshot.animals = [animal]
        snapshot.isPaused = false
        snapshot.speed = 2
        view.update(snapshot: snapshot, style: .lowPoly)
        let carrier = try #require(view.scene?.rootNode.childNode(withName: "animalID:\(animal.id)", recursively: false))
        let model = try #require(carrier.childNode(withName: "animalDirection", recursively: false))
        #expect(abs(carrier.position.x - 1.5) < 0.0001)
        #expect(abs(model.eulerAngles.y - .pi / 2) < 0.0001)

        view.renderer(view, updateAtTime: 100)
        view.renderer(view, updateAtTime: 100 + Balance.realSecondsPerDay / Double(Balance.minutesPerDay) / 2)
        #expect(abs(carrier.position.x - 2) < 0.0001)
        #expect(abs(carrier.position.z - 0.25) < 0.0001)
        #expect(abs(model.eulerAngles.y) < 0.0001)
        view.renderer(view, updateAtTime: 200)
        #expect(abs(carrier.position.z - 0.25) < 0.0001)

        snapshot.isPaused = true
        snapshot.animals[0].routeProgress = 0.5
        view.update(snapshot: snapshot, style: .lowPoly)
        let paused = try #require(view.scene?.rootNode.childNode(withName: "animalID:\(animal.id)", recursively: false))
        view.renderer(view, updateAtTime: 300)
        view.renderer(view, updateAtTime: 400)
        #expect(abs(paused.position.x - 1) < 0.0001)
        #expect(abs(paused.position.z) < 0.0001)
    }

    @MainActor @Test func animalsAreAddedRemovedAndReplacedFromSnapshots() throws {
        let view = MapSceneView(frame: .zero)
        var snapshot = MockWorldSnapshot.make()
        let first = try #require(snapshot.animals.first)
        var second = first
        second.id = 888
        second.kind = .hen
        second.position = point(8, 9)
        second.route = []
        snapshot.animals = [first]
        view.update(snapshot: snapshot, style: .lowPoly)
        snapshot.animals = [second]
        view.update(snapshot: snapshot, style: .lowPoly)
        let root = try #require(view.scene?.rootNode)
        #expect(root.childNode(withName: "animalID:\(first.id)", recursively: false) == nil)
        #expect(root.childNodes.filter { $0.name == "animalID:888" }.count == 1)
        #expect(root.childNode(withName: "animalID:888", recursively: false)?.position.x == 8)
        snapshot.animals[0].position = nil
        view.update(snapshot: snapshot, style: .lowPoly)
        #expect(view.scene?.rootNode.childNode(withName: "animalID:888", recursively: false) == nil)
    }

    @Test func crossingRouteFacesActualSegmentRatherThanEarlierIntersection() throws {
        let result = try #require(WorkerRouteInterpolator.sample(
            route: [point(-1, 0), point(1, 0), point(0, -1), point(0, 1)],
            progress: 0, stepMinutes: [0.2, 0.2, 1], elapsedRealSeconds: Balance.realSecondsPerDay / Double(Balance.minutesPerDay),
            speed: 1, isPaused: false, isDelayed: false, maximumElapsedMinutes: 1))
        #expect(abs(result.position.x) < 0.0001)
        #expect(abs(result.position.y - 0.2) < 0.0001)
        #expect(result.direction == .init(x: 0, y: 2))
    }

    @Test func missingTimingAndDelayDoNotInventMovement() throws {
        let route = [point(1, 2), point(3, 4)]
        for (steps, speed, delayed) in [([], 1.0, false), ([2.0], 0.0, false), ([2.0], 1.0, true)] {
            let result = try #require(WorkerRouteInterpolator.sample(
                route: route, progress: 0.25, stepMinutes: steps, elapsedRealSeconds: 100,
                speed: speed, isPaused: false, isDelayed: delayed, maximumElapsedMinutes: 1))
            #expect(result.position == .init(x: 1.5, y: 2.5))
        }
    }
}

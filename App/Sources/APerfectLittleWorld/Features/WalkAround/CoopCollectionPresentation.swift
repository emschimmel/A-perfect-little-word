import GameCore
import SceneKit

/// A short, snapshot-clock replay of collection events observed while this view is open.
final class CoopCollectionPresentation {
    private struct Visit {
        let personID: ID
        let minute: Double
        var eggIDs: [ID]
    }

    private let duration = 20.0
    private var state: CoopCollectionReplayState?
    private var lastEventID: ID?
    private var lastMinute: Double?
    private var visits: [Visit] = []

    func update(root: SCNNode, snapshot: WorldSnapshot, events: [GameEventView],
                generation: Int, buildingID: ID, builder: WorkplaceInteriorBuilder) {
        SceneKitPresentationSupport.removeNode(
            root.childNode(withName: "eggCollectionPresentation", recursively: false))
        let now = VisualMovement.minute(snapshot)
        let nextState = CoopCollectionReplayState(generation: generation, buildingID: buildingID)
        if state != nextState || lastMinute.map({ now < $0 }) == true {
            state = nextState
            lastEventID = snapshot.latestEventID
            visits.removeAll()
        }
        lastMinute = now
        guard snapshot.buildings.contains(where: { $0.id == buildingID && $0.type == .chickenCoop }) else {
            lastEventID = snapshot.latestEventID
            visits.removeAll()
            return
        }
        guard let lastEventID else {
            self.lastEventID = snapshot.latestEventID
            return
        }
        let incoming: [GameEventView]
        if snapshot.latestEventID > lastEventID {
            incoming = events.filter {
                $0.id > lastEventID && $0.id <= snapshot.latestEventID &&
                    $0.kind == .coopLifecycle &&
                    $0.facts.contains { $0.key == "action" && $0.text == "collected" } &&
                    $0.facts.contains { $0.key == "building" && $0.entityID == buildingID }
            }.sorted { $0.id < $1.id }
            self.lastEventID = max(lastEventID, min(snapshot.latestEventID, events.first?.id ?? lastEventID))
        } else {
            incoming = []
        }
        for event in incoming {
            guard let personID = event.facts.first(where: { $0.key == "subject" })?.entityID,
                  let eggID = event.facts.first(where: { $0.key == "egg" })?.entityID else { continue }
            let minute = Double(event.day) * 1440 + Double(event.minuteOfDay)
            guard now >= minute, now - minute < duration else { continue }
            if let index = visits.firstIndex(where: { $0.personID == personID && $0.minute == minute }) {
                visits[index].eggIDs.append(eggID)
            } else {
                visits.append(Visit(personID: personID, minute: minute, eggIDs: [eggID]))
            }
        }
        visits.removeAll { now - $0.minute >= duration || now < $0.minute }
        guard !visits.isEmpty else { return }
        let overlay = SCNNode()
        overlay.name = "eggCollectionPresentation"
        root.addChildNode(overlay)
        let occupied = Set(snapshot.coops.first(where: { $0.buildingID == buildingID })?.animals.compactMap {
            ($0.isBroody || $0.isLaying == true) ? $0.nestBox : nil
        } ?? [])
        let freeNests = (0..<4).filter { !occupied.contains($0) }
        for visit in visits {
            guard let person = snapshot.workers.first(where: { $0.id == visit.personID }),
                  let firstEgg = visit.eggIDs.first else { continue }
            let options = freeNests.isEmpty ? Array(0..<4) : freeNests
            let nest = options[Int(firstEgg.magnitude % UInt64(options.count))]
            let x = -4.25 + Float(nest) * 1.65
            let elapsed = now - visit.minute
            let approach = min(1, elapsed / 4)
            let retreat = max(0, min(1, (elapsed - 12) / 8))
            let progress = Float(approach * (1 - retreat))
            let collector = builder.figure(overlay, person: person, index: 0, farmer: false)
            collector.name = "eggCollector:\(person.id)"
            collector.position = SCNVector3(x * progress, 0, 3.4 + (-5.6 * progress))
            collector.eulerAngles.y = retreat > 0 ? 0 : .pi
            if elapsed < 4 || elapsed >= 12 {
                let stride = CGFloat(sin(elapsed * 2.5) * 0.4)
                for (index, leg) in collector.childNodes.filter({ $0.name == "leg" }).enumerated() {
                    leg.eulerAngles.x = index.isMultiple(of: 2) ? stride : -stride
                }
            }
            if elapsed >= 4 && elapsed < 12 {
                collector.eulerAngles.x = -0.3
            }
            let collected = min(visit.eggIDs.count, max(0, Int((elapsed - 4) / 8 * Double(visit.eggIDs.count))))
            for index in visit.eggIDs.indices {
                let egg = SCNNode(geometry: SCNSphere(radius: 0.1))
                egg.name = "collectedEgg:\(visit.eggIDs[index])"
                egg.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff9e9")
                egg.scale = SCNVector3(0.8, 1.1, 0.8)
                if index < collected {
                    egg.position = SCNVector3(Float(index) * 0.14 - 0.2, 0.55, 0.27)
                    collector.addChildNode(egg)
                } else {
                    egg.position = SCNVector3(x + Float(index) * 0.15 - 0.2, 0.45, -2.9)
                    overlay.addChildNode(egg)
                }
            }
        }
    }
}

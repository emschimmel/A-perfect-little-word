import SwiftUI
import GameCore

struct EntityEditor: View {
    @ObservedObject var controller: EngineController
    let id: ID
    let isWorker: Bool
    let currentName: String
    let appearance: BuildingAppearance?
    @State private var draft = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Naam (maximaal 20 tekens)", text: $draft)
                    .onSubmit(saveName)
                Button("Bewaar naam", action: saveName)
            }.disabled(controller.isMock)
            if let appearance {
                HStack(spacing: 12) {
                    ColorPicker(selection: colorBinding(wall: true, appearance: appearance), supportsOpacity: false) {
                        BrickIcon().frame(width: 22, height: 18).accessibilityLabel("Muurkleur")
                    }.help("Muurkleur")
                    if appearance.roofColorHex != nil {
                        ColorPicker(selection: colorBinding(wall: false, appearance: appearance), supportsOpacity: false) {
                            RoofIcon().frame(width: 22, height: 18).accessibilityLabel("Dakkleur")
                        }.help("Dakkleur")
                    }
                }.disabled(controller.isMock)
            }
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            if controller.isMock { Text("Aanpassen is niet beschikbaar voor voorbeelddata.").font(.caption).foregroundStyle(.secondary) }
            if let message = controller.persistenceError { Text(message).font(.caption).foregroundStyle(.red) }
        }.onAppear { draft = currentName }
    }

    private func saveName() {
        error = controller.rename(id: id, name: draft, isWorker: isWorker).message
    }

    private func colorBinding(wall: Bool, appearance: BuildingAppearance) -> Binding<Color> {
        Binding(get: {
            Color(nsColor: Palette.color((wall ? appearance.wallColorHex : appearance.roofColorHex) ?? "#000000"))
        }, set: { color in
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else {
                error = "Deze kleur kan niet worden gebruikt."
                return
            }
            let hex = String(format: "#%02X%02X%02X", Int((rgb.redComponent * 255).rounded()),
                             Int((rgb.greenComponent * 255).rounded()), Int((rgb.blueComponent * 255).rounded()))
            guard let current = controller.appearance(id: id) else {
                error = "Dit gebouw is niet meer beschikbaar."
                return
            }
            error = controller.setAppearance(id: id, wall: wall ? hex : current.wallColorHex,
                                             roof: wall ? current.roofColorHex : hex).message
        })
    }
}

private struct BrickIcon: View {
    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(.brown))
            var lines = Path()
            for y in [size.height / 3, size.height * 2 / 3] { lines.move(to: CGPoint(x: 0, y: y)); lines.addLine(to: CGPoint(x: size.width, y: y)) }
            let joints: [(CGFloat, CGFloat, CGFloat)] = [(0.5, 0, 1.0/3.0), (0.25, 1.0/3.0, 2.0/3.0), (0.75, 1.0/3.0, 2.0/3.0), (0.5, 2.0/3.0, 1)]
            for (x, y1, y2) in joints {
                lines.move(to: CGPoint(x: size.width * x, y: size.height * y1)); lines.addLine(to: CGPoint(x: size.width * x, y: size.height * y2))
            }
            context.stroke(lines, with: .color(.white.opacity(0.7)), lineWidth: 1)
        }
    }
}

private struct RoofIcon: View {
    var body: some View {
        Canvas { context, size in
            var roof = Path(); roof.move(to: CGPoint(x: 0, y: size.height * 0.8))
            roof.addLine(to: CGPoint(x: size.width / 2, y: size.height * 0.1))
            roof.addLine(to: CGPoint(x: size.width, y: size.height * 0.8)); roof.closeSubpath()
            context.fill(roof, with: .color(.brown))
        }
    }
}

struct EntityDetails: View {
    let selection: String
    @ObservedObject var controller: EngineController
    let close: () -> Void
    let follow: (ID) -> Void
    private var snapshot: WorldSnapshot { controller.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text(title).font(.title2.bold()); Spacer(); Button("Sluit", action: close).keyboardShortcut(.cancelAction) }
            if let id, worker != nil || house != nil || building != nil {
                EntityEditor(controller: controller, id: id, isWorker: worker != nil, currentName: title,
                             appearance: house?.appearance ?? building?.appearance)
            }
            if let worker {
                LabeledContent("Activiteit", value: worker.activityText)
                LabeledContent("Thuis", value: worker.homeName ?? "—")
                LabeledContent("Werkplek", value: worker.workplaceName ?? "—")
                LabeledContent("Vaardigheden", value: worker.skills.map { "\($0.skill.rawValue) \($0.level)" }.joined(separator: ", "))
                Button("Volg op kaart") { follow(worker.id) }.disabled(worker.isDead || (worker.position == nil && worker.insideBuildingID == nil))
            } else if let house {
                LabeledContent("Level", value: "\(house.level)")
                LabeledContent("Bewoners", value: house.residentNames.joined(separator: ", "))
            } else if let building {
                LabeledContent("Type", value: building.type.rawValue)
                LabeledContent("Level", value: "\(building.level)")
                LabeledContent("Status", value: building.status.rawValue)
            } else { Text("Dit object is niet meer beschikbaar.") }
        }.padding(20).frame(minWidth: 430)
    }
    private var parts: [String] { selection.split(separator: ":").map(String.init) }
    private var id: ID? { parts.count == 2 ? ID(parts[1]) : nil }
    private var worker: WorkerView? { guard parts.first == "worker", let id else { return nil }; return snapshot.workers.first { $0.id == id } }
    private var house: HouseView? { guard parts.first == "house", let id else { return nil }; return snapshot.houses.first { $0.id == id } }
    private var building: BuildingView? { guard parts.first == "building", let id else { return nil }; return snapshot.buildings.first { $0.id == id } }
    private var title: String { worker?.name ?? house?.name ?? building?.name ?? building?.type.rawValue ?? "Details" }
}

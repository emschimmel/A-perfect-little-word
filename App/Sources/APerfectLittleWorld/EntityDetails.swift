import SwiftUI
import GameCore

struct EntityDetails: View {
    let selection: String
    let snapshot: WorldSnapshot
    let close: () -> Void
    let follow: (ID) -> Void
    @State private var name = ""
    @State private var wall: Color = .brown
    @State private var roof: Color = .red

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text(title).font(.title2.bold()); Spacer(); Button("Sluit", action: close).keyboardShortcut(.cancelAction) }
            if let worker {
                LabeledContent("Activiteit", value: worker.activityText)
                LabeledContent("Thuis", value: worker.homeName ?? "—")
                LabeledContent("Werkplek", value: worker.workplaceName ?? "—")
                LabeledContent("Vaardigheden", value: worker.skills.map { "\($0.skill.rawValue) \($0.level)" }.joined(separator: ", "))
                Button("Volg op kaart") { follow(worker.id) }.disabled(worker.isDead || (worker.position == nil && worker.insideBuildingID == nil))
            } else if let house {
                LabeledContent("Level", value: "\(house.level)")
                LabeledContent("Bewoners", value: house.residentNames.joined(separator: ", "))
                colorControls(roofAvailable: house.appearance.roofColorHex != nil)
            } else if let building {
                LabeledContent("Type", value: building.type.rawValue)
                LabeledContent("Level", value: "\(building.level)")
                LabeledContent("Status", value: building.status.rawValue)
                colorControls(roofAvailable: building.appearance.roofColorHex != nil)
            } else { Text("Dit object is niet meer beschikbaar.") }
            if worker != nil || house != nil || building != nil {
                TextField("Naam (maximaal 20 tekens)", text: $name).disabled(true)
                Text("Naam en kleuren aanpassen is nog niet aangesloten op de engine en wordt niet opgeslagen.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.padding(20).frame(minWidth: 430)
         .onAppear {
             name = title
             if let appearance = house?.appearance ?? building?.appearance {
                 wall = Color(nsColor: Palette.color(appearance.wallColorHex))
                 if let value = appearance.roofColorHex { roof = Color(nsColor: Palette.color(value)) }
             }
         }
    }
    @ViewBuilder private func colorControls(roofAvailable: Bool) -> some View {
        ColorPicker("Muurkleur", selection: $wall).disabled(true)
        if roofAvailable { ColorPicker("Dakkleur", selection: $roof).disabled(true) }
    }
    private var parts: [String] { selection.split(separator: ":").map(String.init) }
    private var id: ID? { parts.count == 2 ? ID(parts[1]) : nil }
    private var worker: WorkerView? { guard parts.first == "worker", let id else { return nil }; return snapshot.workers.first { $0.id == id } }
    private var house: HouseView? { guard parts.first == "house", let id else { return nil }; return snapshot.houses.first { $0.id == id } }
    private var building: BuildingView? { guard parts.first == "building", let id else { return nil }; return snapshot.buildings.first { $0.id == id } }
    private var title: String { worker?.name ?? house?.name ?? building?.name ?? building?.type.rawValue ?? "Details" }
}

import SwiftUI
import GameCore

struct EntityEditor: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    let id: ID
    let isWorker: Bool
    let currentName: String
    let appearance: BuildingAppearance?
    @State private var draft = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField(preferences.text("Naam (maximaal 20 tekens)"), text: $draft)
                    .onSubmit(saveName)
                Button(preferences.text("Bewaar naam"), action: saveName)
            }.disabled(controller.isMock)
            if let appearance {
                HStack(spacing: 12) {
                    ColorPicker(selection: colorBinding(wall: true, appearance: appearance), supportsOpacity: false) {
                        BrickIcon().frame(width: 22, height: 18).accessibilityLabel(preferences.text("Muurkleur"))
                    }.help(preferences.text("Muurkleur"))
                    if appearance.roofColorHex != nil {
                        ColorPicker(selection: colorBinding(wall: false, appearance: appearance), supportsOpacity: false) {
                            RoofIcon().frame(width: 22, height: 18).accessibilityLabel(preferences.text("Dakkleur"))
                        }.help(preferences.text("Dakkleur"))
                    }
                }.disabled(controller.isMock)
            }
            if let error { Text(preferences.text(error)).font(.caption).foregroundStyle(.red) }
            if controller.isMock { Text(preferences.text("Aanpassen is niet beschikbaar voor voorbeelddata.")).font(.caption).foregroundStyle(.secondary) }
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
    @EnvironmentObject private var preferences: Preferences
    let style: VisualStyle
    let close: () -> Void
    let follow: (ID) -> Void
    private var snapshot: WorldSnapshot { controller.snapshot }
    @State private var showInterior = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text(title).font(.title2.bold()); Spacer(); Button(preferences.text("Sluit"), action: close).keyboardShortcut(.cancelAction) }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let id, worker != nil || house != nil || building != nil, worker?.isDead != true {
                        EntityEditor(controller: controller, id: id, isWorker: worker != nil, currentName: title,
                                     appearance: house?.appearance ?? building?.appearance)
                    }
                    if let worker {
                        workerDetails(worker)
                    } else if let house {
                        houseDetails(house)
                    } else if let building {
                        buildingDetails(building)
                    } else { Text(preferences.text("Dit object is niet meer beschikbaar.")) }
                    Text(detailText("Unavailable values", preferences)).font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(20).frame(minWidth: 480, idealWidth: 560, minHeight: 350, idealHeight: 580)
        .sheet(isPresented: $showInterior) {
            if let id {
                if house != nil || building?.type == .school {
                    BuildingInteriorPopup(controller: controller, id: id, isSchool: building?.type == .school, style: style)
                } else if building != nil {
                    WorkplaceInteriorPopup(controller: controller, id: id, style: style)
                }
            }
        }
    }

    @ViewBuilder private func workerDetails(_ worker: WorkerView) -> some View {
        LabeledContent(preferences.text("Geslacht"), value: preferences.text(worker.sex.rawValue))
        LabeledContent(preferences.text("Leeftijd"), value: preferences.text(worker.kind.rawValue))
        LabeledContent(detailText("Age in levels", preferences),
                       value: worker.kind == .child ? DetailPresentation.value(worker.age, preferences: preferences) : detailText("Not available", preferences))
        LabeledContent(preferences.text("Activiteit"), value: preferences.text(worker.activity.rawValue))
        if let skill = worker.studyingSkill {
            LabeledContent(detailText("Study target", preferences), value: preferences.text(skill.rawValue))
        }
        LabeledContent(preferences.text("Thuis"), value: DetailPresentation.home(worker, in: snapshot) ?? detailText("No home", preferences))
        LabeledContent(preferences.text("Werkplek"), value: DetailPresentation.workplace(worker, in: snapshot, preferences: preferences) ?? detailText("No workplace", preferences))
        LabeledContent(detailText("Earned yesterday", preferences), value: DetailPresentation.value(worker.earnedYesterday, preferences: preferences))
        LabeledContent(detailText("Earned today", preferences), value: DetailPresentation.value(worker.earnedToday, preferences: preferences))
        LabeledContent(detailText("Collected today", preferences), value: DetailPresentation.productionText(worker.productionToday, preferences: preferences))
        LabeledContent(preferences.text("Vaardigheden"), value: worker.skills.isEmpty ? detailText("No skills", preferences) : worker.skills.map { "\(preferences.text($0.skill.rawValue)) \($0.level)" }.joined(separator: ", "))
        Button(preferences.text("Volg op kaart")) { follow(worker.id) }.disabled(worker.isDead || (worker.position == nil && worker.insideBuildingID == nil))
    }

    @ViewBuilder private func houseDetails(_ house: HouseView) -> some View {
        Button(preferences.text("Bekijk interieur")) { showInterior = true }
        LabeledContent(preferences.text("Level"), value: "\(house.level)")
        LabeledContent(preferences.text("Plek"), value: "\(house.residentIDs.count) / \(house.capacity)")
        LabeledContent(preferences.text("Bewoners"), value: list(house.residentNames, empty: "No residents"))
        LabeledContent(preferences.text("Budget"), value: "\(house.householdBudget) \(preferences.text("munten"))")
        LabeledContent(preferences.text("Voorraad"), value: house.inventory.isEmpty ? detailText("No stock", preferences) : house.inventory.map { "\(preferences.text($0.resource.rawValue)): \($0.amount)" }.joined(separator: ", "))
        LabeledContent(detailText("Tax per day", preferences), value: "\(house.taxPerDay)")
        LabeledContent(detailText("Starvation warning", preferences), value: yesNo(house.isStarving))
        LabeledContent(preferences.text("Katten"), value: DetailPresentation.value(DetailPresentation.catCount(in: house, snapshot: snapshot), preferences: preferences))
        LabeledContent(detailText("Cat names", preferences), value: DetailPresentation.catNames(in: house, snapshot: snapshot)?.joined(separator: ", ") ?? detailText("Not available", preferences))
        LabeledContent(preferences.text("Duur"), value: DetailPresentation.durationText(DetailPresentation.duration(house), preferences: preferences))
        LabeledContent(detailText("Collected today", preferences), value: DetailPresentation.productionText(house.collectedToday, preferences: preferences))
        LabeledContent(preferences.text("Household risk"), value: "\(house.riskLevel)")
        LabeledContent(preferences.text("Effective risk")) {
            Text(house.effectiveRisk, format: .number.precision(.fractionLength(2)))
        }.help(preferences.text("Risk weights depend on queen strictness."))
    }

    @ViewBuilder private func buildingDetails(_ building: BuildingView) -> some View {
        Button(preferences.text("Bekijk interieur")) { showInterior = true }
        LabeledContent(preferences.text("Type"), value: preferences.text(building.type.rawValue))
        LabeledContent(preferences.text("Level"), value: "\(building.level)")
        LabeledContent(preferences.text("Werkers"), value: "\(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
        LabeledContent(detailText("Assigned workers", preferences), value: names(building.assignedWorkerIDs, empty: "No workers"))
        LabeledContent(preferences.text("Duur"), value: DetailPresentation.durationText(DetailPresentation.duration(building, in: snapshot), preferences: preferences))
            .help(detailText("Duration unavailable", preferences))
        LabeledContent(detailText("Produced today", preferences), value: DetailPresentation.productionText(building.producedToday, preferences: preferences))
        LabeledContent(preferences.text("Status"), value: preferences.text(building.status.rawValue))
        if let progress = building.upgradeProgress {
            LabeledContent(detailText("Upgrade progress", preferences)) { Text(progress, format: .percent.precision(.fractionLength(0))) }
        }
        if let target = building.upgradeTargetLevel { LabeledContent(detailText("Upgrade target", preferences), value: "\(target)") }
        if let school = snapshot.school, school.buildingID == building.id {
            LabeledContent(detailText("School session", preferences), value: yesNo(school.isInSession))
            LabeledContent(detailText("Teachers", preferences), value: names(school.teacherIDs, empty: "No workers"))
            LabeledContent(detailText("Pupils", preferences), value: names(school.pupilIDs, empty: "No residents"))
            LabeledContent(detailText("Playground", preferences), value: names(school.playgroundIDs, empty: "No residents"))
        }
        if let market = snapshot.markets.first(where: { $0.buildingID == building.id }) {
            LabeledContent(detailText("Market open", preferences), value: yesNo(market.isOpen))
            LabeledContent(detailText("Prices", preferences), value: market.prices.isEmpty ? detailText("No prices", preferences) : market.prices.map { "\(preferences.text($0.item)): \($0.price)" }.joined(separator: ", "))
        }
        if let coop = snapshot.coops.first(where: { $0.buildingID == building.id }) {
            LabeledContent(detailText("Uncollected eggs", preferences), value: "\(coop.eggsUncollected)")
            LabeledContent(detailText("Eggs laid today", preferences), value: DetailPresentation.value(coop.eggsLaidToday, preferences: preferences))
            LabeledContent(detailText("Eggs incubating", preferences), value: DetailPresentation.value(coop.eggsIncubating, preferences: preferences))
            LabeledContent(detailText("Broody days left", preferences), value: "\(coop.broodyDaysLeft)")
            Text(detailText("Animals", preferences)).font(.headline)
            if coop.animals.isEmpty { Text(detailText("No animals", preferences)).foregroundStyle(.secondary) }
            ForEach(Array(coop.animals.enumerated()), id: \.offset) { _, animal in
                DisclosureGroup(animal.name) {
                    LabeledContent(preferences.text("Type"), value: detailText(DetailPresentation.animalType(animal), preferences))
                    LabeledContent(detailText("Mother", preferences), value: animal.motherName ?? detailText("No mother", preferences))
                    LabeledContent(detailText("Broody", preferences), value: yesNo(animal.isBroody))
                }
            }
        }
    }

    private func yesNo(_ value: Bool) -> String { detailText(value ? "Yes" : "No", preferences) }
    private func list(_ values: [String], empty: String) -> String { values.isEmpty ? detailText(empty, preferences) : values.joined(separator: ", ") }
    private func names(_ ids: [ID], empty: String) -> String { list(DetailPresentation.workerNames(ids, in: snapshot), empty: empty) }
    private var parts: [String] { selection.split(separator: ":").map(String.init) }
    private var id: ID? { parts.count == 2 ? ID(parts[1]) : nil }
    private var worker: WorkerView? { guard parts.first == "worker", let id else { return nil }; return snapshot.workers.first { $0.id == id } }
    private var house: HouseView? { guard parts.first == "house", let id else { return nil }; return snapshot.houses.first { $0.id == id } }
    private var building: BuildingView? { guard parts.first == "building", let id else { return nil }; return snapshot.buildings.first { $0.id == id } }
    private var title: String { worker?.name ?? house?.name ?? building?.name ?? building.map { preferences.text($0.type.rawValue) } ?? preferences.text("Details") }
}

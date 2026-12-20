import SwiftUI
import GameCore

struct BuildingDetailTables<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            leading().frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
            trailing().frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        }
    }
}

struct DetailTablePanel<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Divider()
            content().font(.callout)
        }
        .padding(12)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct EntityEditor: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    let id: ID
    let isWorker: Bool
    let currentName: String
    let appearance: BuildingAppearance?
    var typeLabel: String? = nil
    let close: () -> Void
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let appearance {
                HStack(alignment: .top, spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 12) {
                            titleControls
                            appearanceControls(appearance)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading, spacing: 8) {
                            titleControls
                            appearanceControls(appearance)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PopupCloseButton(action: close)
                }
            } else {
                HStack(alignment: .top) {
                    titleControls
                    Spacer(minLength: 0)
                    PopupCloseButton(action: close)
                }
            }
            if let error { Text(preferences.text(error)).font(.caption).foregroundStyle(.red) }
            if controller.isMock { Text(preferences.text("Aanpassen is niet beschikbaar voor voorbeelddata.")).font(.caption).foregroundStyle(.secondary) }
            if let message = controller.persistenceError { Text(message).font(.caption).foregroundStyle(.red) }
        }
    }

    private func appearanceControls(_ appearance: BuildingAppearance) -> some View {
        HStack(spacing: 12) {
            colorControls(appearance)
            appearanceMenus(appearance)
        }
        .disabled(!controller.canRenameVillage)
        .fixedSize(horizontal: true, vertical: false)
    }

    private var nameControls: some View {
        EditableTableName(name: currentName, enabled: controller.canRenameVillage, singleLine: true) {
            controller.rename(id: id, name: $0, isWorker: isWorker).message
        }
        .font(.title2.bold())
        .frame(maxWidth: 250, alignment: .leading)
        .fixedSize(horizontal: true, vertical: false)
    }

    private var titleControls: some View {
        HStack(alignment: .top, spacing: 8) {
            nameControls
            if let typeLabel {
                Text(typeLabel).foregroundStyle(.secondary)
                    .font(.title2)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private func colorControls(_ appearance: BuildingAppearance) -> some View {
        HStack(spacing: 12) {
            ColorPicker(selection: colorBinding(wall: true, appearance: appearance), supportsOpacity: false) {
                BrickIcon().frame(width: 22, height: 18).accessibilityLabel(preferences.text("Muurkleur"))
            }.help(preferences.text("Muurkleur"))
            if appearance.roofColorHex != nil {
                ColorPicker(selection: colorBinding(wall: false, appearance: appearance), supportsOpacity: false) {
                    RoofIcon().frame(width: 22, height: 18).accessibilityLabel(preferences.text("Dakkleur"))
                }.help(preferences.text("Dakkleur"))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func appearanceMenus(_ appearance: BuildingAppearance) -> some View {
        HStack(spacing: 12) {
            appearanceMenu(AppLocalization.string("Indeling", language: preferences.language),
                           selection: layoutBinding(appearance), name: layoutName)
            if isHouse {
                appearanceMenu(AppLocalization.string("Huisstijl", language: preferences.language),
                               selection: skinBinding(appearance), name: skinName)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func appearanceMenu(_ label: String, selection: Binding<Int>, name: @escaping (Int) -> String) -> some View {
        HStack(spacing: 6) {
            Text(label).accessibilityHidden(true)
            Picker(label, selection: selection) {
                ForEach(0...5, id: \.self) { index in
                    Text(name(index)).tag(index)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(width: 145)
        }
    }

    private var isHouse: Bool {
        controller.snapshot.houses.contains { $0.id == id }
    }

    private func layoutName(_ index: Int) -> String {
        let type = controller.snapshot.buildings.first { $0.id == id }?.type
        let names: [(String, String)]
        if id == controller.snapshot.castle.id {
            names = [("Standaard", "Standard"), ("Poortvlaggen", "Gate flags"),
                     ("Zijtoren", "Side tower"), ("Daktoren", "Roof tower"),
                     ("Hoektorens", "Corner towers"), ("Balkon", "Balcony")]
        } else if type == .farmPlants {
            names = [("Standaard", "Standard"), ("Graansilo", "Grain silo"),
                     ("Windmolen", "Windmill"), ("Hooiberg", "Haystack"),
                     ("Boerenerf", "Farmyard"), ("Oogstschuur", "Harvest barn")]
        } else if type == .farmAnimals {
            names = [("Standaard", "Standard"), ("Voersilo", "Feed silo"),
                     ("Voermolen", "Feed mill"), ("Hooiberg", "Haystack"),
                     ("Vee-erf", "Livestock yard"), ("Veestal", "Livestock barn")]
        } else if type == .market {
            names = [("Standaard", "Standard"), ("Verspringend", "Staggered"),
                     ("Dwars", "Crosswise"), ("Markthoek", "Market corner"),
                     ("Marktplein", "Market square"), ("Marktdriehoek", "Market triangle")]
        } else {
            names = [("Standaard", "Standard"), ("Entree", "Entrance"),
                     ("Bijgebouw", "Annex"), ("Verhoogd", "Raised"),
                     ("Uitbouw", "Extension"), ("Galerij", "Gallery")]
        }
        let value = names[index]
        return AppLocalization.pair(value.0, englishFallback: value.1, language: preferences.language)
    }

    private func skinName(_ index: Int) -> String {
        let names = [("Standaard", "Standard"), ("Vakwerk", "Half-timbered"),
                     ("Stenen cottage", "Stone cottage"), ("Boshuis", "Woodland house"),
                     ("Bloemenhuis", "Flower house"), ("Landhuis", "Country house")]
        let value = names[index]
        return AppLocalization.pair(value.0, englishFallback: value.1, language: preferences.language)
    }

    private func layoutBinding(_ appearance: BuildingAppearance) -> Binding<Int> {
        Binding(get: { appearance.layoutIndex }, set: { layout in
            guard let current = controller.appearance(id: id) else {
                error = "Dit gebouw is niet meer beschikbaar."
                return
            }
            error = controller.setAppearance(id: id, wall: current.wallColorHex,
                                             roof: current.roofColorHex, layout: layout).message
        })
    }

    private func skinBinding(_ appearance: BuildingAppearance) -> Binding<Int> {
        Binding(get: { appearance.houseSkinIndex ?? appearance.layoutIndex }, set: { skin in
            guard let current = controller.appearance(id: id) else {
                error = "Dit gebouw is niet meer beschikbaar."
                return
            }
            error = controller.setAppearance(id: id, wall: current.wallColorHex, roof: current.roofColorHex,
                                             layout: current.layoutIndex, houseSkin: skin).message
        })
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
                                             roof: wall ? current.roofColorHex : hex,
                                             layout: current.layoutIndex, houseSkin: current.houseSkinIndex).message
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
    var initialWorkerID: ID? = nil
    var initialBarn = false
    let follow: (ID) -> Void
    private var snapshot: WorldSnapshot { controller.snapshot }
    @State private var floor = 0
    @State private var barn = false
    @State private var focusedPersonID: ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let id, worker != nil || house != nil || building != nil, worker?.isDead != true {
                EntityEditor(controller: controller, id: id, isWorker: worker != nil, currentName: title,
                             appearance: house?.appearance ?? building?.appearance,
                             typeLabel: house != nil ? preferences.text("house") : building.map { preferences.text($0.type.rawValue) },
                             close: close)
            } else {
                HStack {
                    Text(title).font(.title2.bold())
                    Spacer(); PopupCloseButton(action: close)
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let building, building.type == .farmPlants || building.type == .farmAnimals {
                        farmHeader(building)
                    }
                    if let worker {
                        workerDetails(worker)
                    } else if let house {
                        interior(isSchool: false, id: house.id)
                        houseDetails(house)
                    } else if let building {
                        if building.type == .school {
                            interior(isSchool: true, id: building.id)
                        } else if building.type == .market {
                            MarketInteriorScene(snapshot: snapshot, id: building.id, style: style)
                                .frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            if building.type == .farmAnimals {
                                Picker(AppLocalization.string("Weergave", language: preferences.language), selection: $barn) {
                                    Text(AppLocalization.string("Weide", language: preferences.language)).tag(false)
                                    Text(AppLocalization.string("ui.d6bc17168198", language: preferences.language)).tag(true)
                                }.pickerStyle(.segmented)
                            }
                            WorkplaceInteriorScene(snapshot: snapshot, id: building.id, barn: barn, style: style) { barn = $0 }
                                .frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        if building.type == .farmPlants || building.type == .farmAnimals {
                            farmDetails(building)
                        } else {
                            buildingDetails(building)
                        }
                    } else { Text(preferences.text("Dit object is niet meer beschikbaar.")) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(20).frame(minWidth: 760, idealWidth: 800, minHeight: 550, idealHeight: 750)
        .onAppear {
            let minute = Int(snapshot.dayProgress * Double(Balance.minutesPerDay))
            barn = initialBarn || (building?.type == .farmAnimals && WorldCalendar.isNight(minute: minute))
            guard let initialWorkerID, let person = snapshot.workers.first(where: { $0.id == initialWorkerID }),
                  let id else { return }
            guard house != nil || building?.type == .school else { return }
            let builder = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: building?.type == .school,
                                                  floor: 0, style: style)
            floor = builder.displayFloor(for: person) ?? 0
            focusedPersonID = person.id
        }
    }

    private func farmHeader(_ building: BuildingView) -> some View {
        HStack(alignment: .top, spacing: 12) {
            FarmTypePicker(controller: controller, building: building)
                .frame(maxWidth: .infinity, alignment: .leading)
            farmHeaderItem(preferences.text("Level"), "\(building.level)")
            farmHeaderItem(detailText("Produced today", preferences),
                           DetailPresentation.productionText(building.producedToday, preferences: preferences))
            farmHeaderItem(AppLocalization.string("Voorraad", language: preferences.language),
                           FarmPresentation.stock(building.farmStock,
                                                  foodInventory: building.farmFoodInventory,
                                                  preferences: preferences))
        }
    }

    private func farmHeaderItem(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption.bold()).foregroundStyle(.secondary)
            Text(value).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func farmDetails(_ building: BuildingView) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            DetailTablePanel(AppLocalization.string("Verzorging en status", language: preferences.language)) {
                Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
                    infoRow(AppLocalization.string("Gebouwstatus", language: preferences.language), preferences.text(building.status.rawValue))
                    infoRow(AppLocalization.string("Werk vandaag", language: preferences.language),
                            building.hasWorkedToday.map(yesNo) ?? detailText("Not available", preferences))
                    infoRow(AppLocalization.string("Volledige dagen zonder werk", language: preferences.language),
                            DetailPresentation.value(building.consecutiveIdleDays, preferences: preferences))
                    infoRow(preferences.text("Werkers"), "\(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
                }
            }
            DetailTablePanel(AppLocalization.string("Boeren en hun activiteit", language: preferences.language)) {
                farmWorkers(building)
            }
        }
    }

    @ViewBuilder private func interior(isSchool: Bool, id: ID) -> some View {
        let floors = isSchool ? 4 : ((house?.capacity ?? 0) > 3 ? 3 : 2)
        Picker(preferences.text("Verdieping"), selection: $floor) {
            Text(preferences.text(isSchool ? "Speeltuin" : "Tuin")).tag(-1)
            ForEach(0..<floors, id: \.self) { index in
                Text(index == 0 ? preferences.text("Begane grond") : "\(preferences.text("Verdieping")) \(index)").tag(index)
            }
        }.pickerStyle(.segmented)
        if !isSchool && floor > 0 {
            Text(AppLocalization.string("Kamerindeling en slaapweergave zijn illustratief.", language: preferences.language))
                .font(.caption).foregroundStyle(.secondary)
        }
        BuildingInteriorScene(snapshot: snapshot, id: id, isSchool: isSchool, floor: max(-1, min(floor, floors - 1)), style: style, focusedPersonID: focusedPersonID) { target in
            if (-1..<floors).contains(target) { floor = target }
        }.frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 12))
        if isSchool {
            let builder = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: true, floor: floor, style: style)
            SchoolPeopleCards(builder: builder) { person, target in
                focusedPersonID = person.id
                floor = target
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

    private func houseDetails(_ house: HouseView) -> some View {
        BuildingDetailTables {
            DetailTablePanel(AppLocalization.string("Huishouden", language: preferences.language)) {
                householdTable(house)
            }
        } trailing: {
            DetailTablePanel(preferences.text("Bewoners")) {
                residentsTable(house)
            }
        }
    }

    @ViewBuilder private func residentsTable(_ house: HouseView) -> some View {
        if house.residentIDs.isEmpty {
            Text(detailText("No residents", preferences)).foregroundStyle(.secondary)
        } else {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text(preferences.text("Naam"))
                    Text(preferences.text("Activiteit"))
                    Text(AppLocalization.string("Locatie", language: preferences.language))
                }.font(.caption.bold()).foregroundStyle(.secondary)
                Divider()
                residentRows(house)
            }
        }
    }

    private func residentRows(_ house: HouseView) -> some View {
        ForEach(house.residentIDs, id: \.self) { residentID in
            if let person = snapshot.workers.first(where: { $0.id == residentID }) {
                GridRow {
                    Button { follow(person.id) } label: {
                        Text(person.name).fixedSize(horizontal: false, vertical: true)
                    }.disabled(person.isDead || (person.position == nil && person.insideBuildingID == nil))
                    Text(preferences.text(person.activity.rawValue))
                    Text(location(person)).foregroundStyle(.secondary)
                }
            } else {
                GridRow {
                    Text("#\(residentID)")
                    Text(detailText("Not available", preferences)).gridCellColumns(2)
                }
            }
        }
    }

    private func householdTable(_ house: HouseView) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
            infoRow(preferences.text("Level"), "\(house.level)")
            infoRow(preferences.text("Plek"), "\(house.residentIDs.count) / \(house.capacity)")
            infoRow(preferences.text("Budget"), "\(house.householdBudget) \(preferences.text("munten"))")
            infoRow(preferences.text("Voorraad"), house.inventory.isEmpty ? detailText("No stock", preferences) : house.inventory.map { "\(preferences.text($0.resource.rawValue)): \($0.amount)" }.joined(separator: ", "))
            infoRow(detailText("Tax per day", preferences), "\(house.taxPerDay)")
            infoRow(detailText("Starvation warning", preferences), yesNo(house.isStarving))
            infoRow(preferences.text("Katten"), DetailPresentation.value(DetailPresentation.catCount(in: house, snapshot: snapshot), preferences: preferences))
            infoRow(detailText("Cat names", preferences), DetailPresentation.catNames(in: house, snapshot: snapshot)?.joined(separator: ", ") ?? detailText("Not available", preferences))
            GridRow {
                Text("")
                AddCatButton(controller: controller, houseID: house.id)
            }
            infoRow(preferences.text("Duur"), DetailPresentation.durationText(DetailPresentation.duration(house), preferences: preferences))
            infoRow(detailText("Collected today", preferences), DetailPresentation.productionText(house.collectedToday, preferences: preferences))
            infoRow(preferences.text("Household risk"), "\(house.riskLevel)")
            GridRow {
                Text(preferences.text("Effective risk")).foregroundStyle(.secondary)
                Text(house.effectiveRisk, format: .number.precision(.fractionLength(2)))
            }.help(preferences.text("Risk weights depend on queen strictness."))
        }
    }

    private func buildingDetails(_ building: BuildingView) -> some View {
        let market = snapshot.markets.first { $0.buildingID == building.id }
        let coop = snapshot.coops.first { $0.buildingID == building.id }
        let stallsTitle = AppLocalization.string("Marktkramen", language: preferences.language)
        let workTitle = coop == nil
            ? (AppLocalization.string("Werk en activiteit", language: preferences.language))
            : detailText("Animals", preferences)
        return BuildingDetailTables {
            if let coop {
                VStack(alignment: .leading, spacing: 12) {
                    DetailTablePanel(AppLocalization.string("Gebouw", language: preferences.language)) {
                        coopBuildingSummary(building)
                    }
                    DetailTablePanel(AppLocalization.string("Eieren", language: preferences.language)) {
                        coopSummary(coop)
                    }
                }
            } else {
                DetailTablePanel(AppLocalization.string("Gebouw", language: preferences.language)) {
                    buildingSummary(building, market: market)
                }
            }
        } trailing: {
            if let market {
                DetailTablePanel(stallsTitle) { marketStalls(market) }
            } else if let coop {
                DetailTablePanel(workTitle) { coopAnimals(coop) }
            } else {
                DetailTablePanel(workTitle) {
                    buildingActivity(building)
                }
            }
        }
    }

    private func coopBuildingSummary(_ building: BuildingView) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
            infoRow(preferences.text("Level"), "\(building.level)")
            if building.status == .upgrading || building.status == .underConstruction {
                infoRow(preferences.text("Status"), preferences.text(building.status.rawValue))
            }
            if let progress = building.upgradeProgress {
                GridRow {
                    Text(detailText("Upgrade progress", preferences)).foregroundStyle(.secondary)
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                }
            }
            if let target = building.upgradeTargetLevel { infoRow(detailText("Upgrade target", preferences), "\(target)") }
        }
    }

    private func coopSummary(_ coop: CoopView) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
            infoRow(detailText("Eggs laid today", preferences), DetailPresentation.value(coop.eggsLaidToday, preferences: preferences))
            infoRow(detailText("Uncollected eggs", preferences), "\(coop.eggsUncollected)")
            infoRow(detailText("Eggs incubating", preferences), DetailPresentation.value(coop.eggsIncubating, preferences: preferences))
            if let collection = DetailPresentation.recentEggCollection(for: coop, in: snapshot, preferences: preferences) {
                infoRow(AppLocalization.pair("Eieren verzamelen", englishFallback: "Egg collection",
                                             language: preferences.language), collection)
            }
            if coop.animals.contains(where: \.isBroody) {
                infoRow(AppLocalization.pair("Tot volgende uitkomst (dagen)", englishFallback: "Days until next hatch",
                                             language: preferences.language), "\(coop.broodyDaysLeft)")
            }
        }
    }

    private func coopAnimals(_ coop: CoopView) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if coop.animals.isEmpty {
                Text(detailText("No animals", preferences)).foregroundStyle(.secondary)
            }
            ForEach(Array(coop.animals.enumerated()), id: \.offset) { _, animal in
                let position = animal.id.flatMap { id in snapshot.animals.first { $0.id == id }?.position }
                let location: String = {
                    guard let id = animal.id, id != 0, snapshot.schemaVersion >= 14 else {
                        return detailText("Not available", preferences)
                    }
                    let value = position == nil ? ("Binnen", "Inside") : ("Buiten", "Outside")
                    return AppLocalization.pair(value.0, englishFallback: value.1,
                                                language: preferences.language)
                }()
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(detailText(DetailPresentation.animalType(animal), preferences)) \(animal.name) · \(location)")
                    ForEach(DetailPresentation.coopAnimalStates(animal, preferences: preferences), id: \.self) { state in
                        Text(state).font(.caption).foregroundStyle(.secondary)
                    }
                    if let mother = animal.motherName {
                        Text("\(detailText("Mother", preferences)): \(mother)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func buildingSummary(_ building: BuildingView, market: MarketView?) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
            infoRow(preferences.text("Level"), "\(building.level)")
            infoRow(preferences.text("Duur"), DetailPresentation.durationText(DetailPresentation.duration(building, in: snapshot), preferences: preferences))
                .help(detailText("Duration unavailable", preferences))
            infoRow(preferences.text("Status"), preferences.text(building.status.rawValue))
            if let progress = building.upgradeProgress {
                GridRow {
                    Text(detailText("Upgrade progress", preferences)).foregroundStyle(.secondary)
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                }
            }
            if let target = building.upgradeTargetLevel { infoRow(detailText("Upgrade target", preferences), "\(target)") }
            if let market {
                workRows(building)
                infoRow(detailText("Market open", preferences), yesNo(market.isOpen))
                infoRow(detailText("Prices", preferences), market.prices.isEmpty ? detailText("No prices", preferences) : market.prices.map { "\(preferences.text($0.item)): \($0.price)" }.joined(separator: ", "))
            }
        }
    }

    @ViewBuilder private func workRows(_ building: BuildingView) -> some View {
        infoRow(preferences.text("Werkers"), "\(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
        infoRow(detailText("Assigned workers", preferences), names(building.assignedWorkerIDs, empty: "No workers"))
        infoRow(detailText("Produced today", preferences), DetailPresentation.productionText(building.producedToday, preferences: preferences))
    }

    private func buildingActivity(_ building: BuildingView) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
                workRows(building)
                if let school = snapshot.school, school.buildingID == building.id {
                    infoRow(detailText("School session", preferences), yesNo(school.isInSession))
                    infoRow(detailText("Teachers", preferences), names(school.teacherIDs, empty: "No workers"))
                    infoRow(detailText("Pupils", preferences), names(school.pupilIDs, empty: "No residents"))
                    infoRow(detailText("Playground", preferences), names(school.playgroundIDs, empty: "No residents"))
                }
            }
        }
    }

    @ViewBuilder private func farmWorkers(_ building: BuildingView) -> some View {
        let workers = snapshot.workers.filter { !$0.isDead && $0.workplaceID == building.id }
        if workers.isEmpty {
            Text(detailText("No workers", preferences)).foregroundStyle(.secondary)
        } else {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text(preferences.text("Naam"))
                    Text(preferences.text("Activiteit"))
                    Text(AppLocalization.string("Locatie", language: preferences.language))
                }.font(.caption.bold()).foregroundStyle(.secondary)
                Divider()
                ForEach(workers) { person in
                    GridRow {
                        Button { follow(person.id) } label: {
                            Text(person.name).fixedSize(horizontal: false, vertical: true)
                        }.disabled(person.position == nil && person.insideBuildingID == nil)
                        Text(preferences.text(person.activity.rawValue))
                        Text(farmLocation(person, building: building)).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func farmLocation(_ person: WorkerView, building: BuildingView) -> String {
        if person.position == building.position && person.route.isEmpty {
            return AppLocalization.string("Bij de boerderij", language: preferences.language)
        }
        return location(person)
    }

    private func marketStalls(_ market: MarketView) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow {
                Text("#")
                Text(AppLocalization.string("Verkoper", language: preferences.language))
                Text(AppLocalization.string("Product", language: preferences.language))
                Text(AppLocalization.string("Prijs", language: preferences.language))
            }.font(.caption.bold()).foregroundStyle(.secondary)
            Divider()
            ForEach(market.stalls, id: \.index) { stall in
                GridRow {
                    Text("\(stall.index + 1)")
                    if let sellerID = stall.sellerID,
                       let seller = snapshot.workers.first(where: { $0.id == sellerID }) {
                        Button { follow(seller.id) } label: {
                            Text(seller.name).fixedSize(horizontal: false, vertical: true)
                        }.disabled(seller.isDead || (seller.position == nil && seller.insideBuildingID == nil))
                    } else {
                        Text(stall.sellerID.map { "#\($0)" } ?? "—")
                    }
                    Text(stall.item.map { preferences.text($0) } ?? "—")
                    Text(stall.price.map(String.init) ?? "—")
                }
            }
        }
    }

    private func yesNo(_ value: Bool) -> String { detailText(value ? "Yes" : "No", preferences) }
    private func infoRow(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(value).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    private func location(_ person: WorkerView) -> String {
        if let position = person.position {
            return "\(AppLocalization.string("Buiten", language: preferences.language)) (\(position.x), \(position.y))"
        }
        if let id = person.insideBuildingID {
            if id == snapshot.castle.id { return snapshot.castle.name }
            if let house = snapshot.houses.first(where: { $0.id == id }) { return house.name }
            if let building = snapshot.buildings.first(where: { $0.id == id }) {
                return building.name ?? preferences.text(building.type.rawValue)
            }
        }
        return detailText("Not available", preferences)
    }
    private func list(_ values: [String], empty: String) -> String { values.isEmpty ? detailText(empty, preferences) : values.joined(separator: ", ") }
    private func names(_ ids: [ID], empty: String) -> String { list(DetailPresentation.workerNames(ids, in: snapshot), empty: empty) }
    private var parts: [String] { selection.split(separator: ":").map(String.init) }
    private var id: ID? { parts.count == 2 ? ID(parts[1]) : nil }
    private var worker: WorkerView? { guard parts.first == "worker", let id else { return nil }; return snapshot.workers.first { $0.id == id } }
    private var house: HouseView? { guard parts.first == "house", let id else { return nil }; return snapshot.houses.first { $0.id == id } }
    private var building: BuildingView? { guard parts.first == "building", let id else { return nil }; return snapshot.buildings.first { $0.id == id } }
    private var title: String { worker?.name ?? house?.name ?? building?.name ?? building.map { preferences.text($0.type.rawValue) } ?? preferences.text("Details") }
}

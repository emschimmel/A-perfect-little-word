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
            names = [("building.layout.standard", "Standard"), ("Poortvlaggen", "Gate flags"),
                     ("Zijtoren", "Side tower"), ("Daktoren", "Roof tower"),
                     ("Hoektorens", "Corner towers"), ("castle.layout.balcony", "Balcony")]
        } else if type == .farmPlants {
            names = [("building.layout.standard", "Standard"), ("Graansilo", "Grain silo"),
                     ("Windmolen", "Windmill"), ("Hooiberg", "Haystack"),
                     ("Boerenerf", "Farmyard"), ("Oogstschuur", "Harvest barn")]
        } else if type == .farmAnimals {
            names = [("building.layout.standard", "Standard"), ("Voersilo", "Feed silo"),
                     ("Voermolen", "Feed mill"), ("Hooiberg", "Haystack"),
                     ("Vee-erf", "Livestock yard"), ("Veestal", "Livestock barn")]
        } else if type == .market {
            names = [("building.layout.standard", "Standard"), ("Verspringend", "Staggered"),
                     ("Dwars", "Crosswise"), ("Markthoek", "Market corner"),
                     ("Marktplein", "Market square"), ("Marktdriehoek", "Market triangle")]
        } else {
            names = [("building.layout.standard", "Standard"), ("Entree", "Entrance"),
                     ("Bijgebouw", "Annex"), ("Verhoogd", "Raised"),
                     ("Uitbouw", "Extension"), ("Galerij", "Gallery")]
        }
        let value = names[index]
        return preferences.text(value.0)
    }

    private func skinName(_ index: Int) -> String {
        let names = [("house.style.standard", "Standard"), ("Vakwerk", "Half-timbered"),
                     ("Stenen cottage", "Stone cottage"), ("Boshuis", "Woodland house"),
                     ("Bloemenhuis", "Flower house"), ("Landhuis", "Country house")]
        let value = names[index]
        return preferences.text(value.0)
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
                             typeLabel: house != nil ? preferences.text("building.type.house") : building.map { preferences.text(AppLocalization.PresentationKeys.buildingType($0.type)) },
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
                    if selection == "__hotel__", snapshot.hotel != nil {
                        HotelOverview(snapshot: snapshot, style: style, language: preferences.language)
                    } else if let worker {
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
                                    Text(AppLocalization.string("farm.detail.barn", language: preferences.language)).tag(true)
                                }.pickerStyle(.segmented)
                            }
                            WorkplaceInteriorScene(snapshot: snapshot, events: controller.events,
                                                   generation: controller.gameGeneration, id: building.id,
                                                   barn: barn, style: style) { barn = $0 }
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
            farmHeaderItem(preferences.text("farm.detail.level"), "\(building.level)")
            farmHeaderItem(detailText("farm.detail.output", preferences),
                           DetailPresentation.productionText(building.producedToday, preferences: preferences))
            farmHeaderItem(AppLocalization.string("farm.detail.stock", language: preferences.language),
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
                    infoRow(AppLocalization.string("Gebouwstatus", language: preferences.language), preferences.text(AppLocalization.PresentationKeys.buildingStatus(building.status)))
                    infoRow(AppLocalization.string("Werk vandaag", language: preferences.language),
                            building.hasWorkedToday.map(yesNo) ?? DetailPresentation.unavailable(preferences))
                    infoRow(AppLocalization.string("farm.detail.idleDays", language: preferences.language),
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
        Picker(preferences.text("detail.floor.label"), selection: $floor) {
            Text(preferences.text(isSchool ? "school.detail.playground" : "house.detail.garden")).tag(-1)
            ForEach(0..<floors, id: \.self) { index in
                Text(index == 0 ? preferences.text("detail.floor.ground") : "\(preferences.text("detail.floor.label")) \(index)").tag(index)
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
        LabeledContent(preferences.text("resident.detail.age"), value: preferences.text(worker.kind.rawValue))
        LabeledContent(detailText("resident.age.skillLevel", preferences),
                       value: worker.kind == .child ? DetailPresentation.value(worker.age, preferences: preferences) : DetailPresentation.unavailable(preferences))
        LabeledContent(preferences.text("resident.detail.activity"), value: preferences.text(AppLocalization.PresentationKeys.activity(worker.activity)))
        if DetailPresentation.isAboardBus(worker, in: snapshot) {
            Label(preferences.text("bus.resident.aboard"), systemImage: "bus.fill")
                .foregroundStyle(.secondary)
        }
        if let skill = worker.studyingSkill {
            LabeledContent(detailText("resident.study.target", preferences), value: preferences.text(AppLocalization.PresentationKeys.skill(skill)))
        }
        LabeledContent(preferences.text("Thuis"), value: DetailPresentation.home(worker, in: snapshot) ?? detailText("resident.home.none", preferences))
        LabeledContent(preferences.text("Werkplek"), value: DetailPresentation.workplace(worker, in: snapshot, preferences: preferences) ?? detailText("resident.work.none", preferences))
        LabeledContent(detailText("resident.pay.yesterday", preferences), value: DetailPresentation.value(worker.earnedYesterday, preferences: preferences))
        LabeledContent(detailText("resident.pay.today", preferences), value: DetailPresentation.value(worker.earnedToday, preferences: preferences))
        LabeledContent(detailText("resident.collected.today", preferences), value: DetailPresentation.productionText(worker.productionToday, preferences: preferences))
        LabeledContent(preferences.text("resident.detail.skills"), value: worker.skills.isEmpty ? detailText("resident.skills.empty", preferences) : worker.skills.map { "\(preferences.text(AppLocalization.PresentationKeys.skill($0.skill))) \($0.level)" }.joined(separator: ", "))
        Button(preferences.text("Volg op kaart")) { follow(worker.id) }.disabled(worker.isDead || (worker.position == nil && worker.insideBuildingID == nil))
    }

    private func houseDetails(_ house: HouseView) -> some View {
        BuildingDetailTables {
            DetailTablePanel(AppLocalization.string("Huishouden", language: preferences.language)) {
                householdTable(house)
            }
        } trailing: {
            DetailTablePanel(preferences.text("house.detail.residents")) {
                residentsTable(house)
            }
        }
    }

    @ViewBuilder private func residentsTable(_ house: HouseView) -> some View {
        if house.residentIDs.isEmpty {
            Text(detailText("house.detail.noResidents", preferences)).foregroundStyle(.secondary)
        } else {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text(preferences.text("house.people.name"))
                    Text(preferences.text("house.people.activity"))
                    Text(AppLocalization.string("house.people.location", language: preferences.language))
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
                    Text(preferences.text(AppLocalization.PresentationKeys.activity(person.activity)))
                    Text(location(person)).foregroundStyle(.secondary)
                }
            } else {
                GridRow {
                    Text("#\(residentID)")
                    Text(DetailPresentation.unavailable(preferences)).gridCellColumns(2)
                }
            }
        }
    }

    private func householdTable(_ house: HouseView) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
            infoRow(preferences.text("house.detail.level"), "\(house.level)")
            infoRow(preferences.text("house.detail.capacity"), "\(house.residentIDs.count) / \(house.capacity)")
            infoRow(preferences.text("house.detail.budget"), AppLocalization.format("house.budget.coins", language: preferences.language, house.householdBudget))
            infoRow(preferences.text("house.detail.stock"), house.inventory.isEmpty ? detailText("inventory.empty", preferences) : house.inventory.map { "\(preferences.text($0.resource.rawValue)): \($0.amount)" }.joined(separator: ", "))
            infoRow(detailText("house.tax.perDay", preferences), "\(house.taxPerDay)")
            infoRow(detailText("Starvation warning", preferences), yesNo(house.isStarving))
            infoRow(preferences.text("house.detail.cats"), DetailPresentation.value(DetailPresentation.catCount(in: house, snapshot: snapshot), preferences: preferences))
            infoRow(detailText("house.cats.names", preferences), DetailPresentation.catNames(in: house, snapshot: snapshot)?.joined(separator: ", ") ?? DetailPresentation.unavailable(preferences))
            GridRow {
                Text("")
                AddCatButton(controller: controller, houseID: house.id)
            }
            infoRow(preferences.text("house.detail.duration"), DetailPresentation.durationText(DetailPresentation.duration(house), preferences: preferences))
            infoRow(detailText("house.collected.today", preferences), DetailPresentation.productionText(house.collectedToday, preferences: preferences))
            infoRow(preferences.text("house.detail.riskSetting"), "\(house.riskLevel)")
            GridRow {
                Text(preferences.text("house.detail.risk")).foregroundStyle(.secondary)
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
                    DetailTablePanel(AppLocalization.string("coop.detail.building", language: preferences.language)) {
                        coopBuildingSummary(building)
                    }
                    DetailTablePanel(AppLocalization.string("Eieren", language: preferences.language)) {
                        coopSummary(coop)
                    }
                }
            } else {
                DetailTablePanel(AppLocalization.string("building.detail.building", language: preferences.language)) {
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
            infoRow(preferences.text("coop.detail.level"), "\(building.level)")
            if building.status == .upgrading || building.status == .underConstruction {
                infoRow(preferences.text("coop.detail.status"), preferences.text(AppLocalization.PresentationKeys.buildingStatus(building.status)))
            }
            if let progress = building.upgradeProgress {
                GridRow {
                    Text(detailText("building.upgrade.progress", preferences)).foregroundStyle(.secondary)
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                }
            }
            if let target = building.upgradeTargetLevel { infoRow(detailText("building.upgrade.target", preferences), "\(target)") }
        }
    }

    private func coopSummary(_ coop: CoopView) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
            infoRow(detailText("coop.eggs.laidToday", preferences), DetailPresentation.value(coop.eggsLaidToday, preferences: preferences))
            infoRow(detailText("coop.eggs.uncollected", preferences), "\(coop.eggsUncollected)")
            infoRow(detailText("coop.eggs.incubating", preferences), DetailPresentation.value(coop.eggsIncubating, preferences: preferences))
            if let collection = DetailPresentation.recentEggCollection(for: coop, in: snapshot, preferences: preferences) {
                infoRow(preferences.text("detail.eggsCollectedBy"), collection)
            }
            if coop.animals.contains(where: \.isBroody) {
                infoRow(preferences.text("detail.daysUntilHatch"), "\(coop.broodyDaysLeft)")
            }
        }
    }

    private func coopAnimals(_ coop: CoopView) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if coop.animals.isEmpty {
                Text(detailText("coop.animals.empty", preferences)).foregroundStyle(.secondary)
            }
            ForEach(Array(coop.animals.enumerated()), id: \.offset) { _, animal in
                let position = animal.id.flatMap { id in snapshot.animals.first { $0.id == id }?.position }
                let location: String = {
                    guard let id = animal.id, id != 0, snapshot.schemaVersion >= 14 else {
                        return DetailPresentation.unavailable(preferences)
                    }
                    return preferences.text(position == nil ? "coop.animal.inside" : "coop.animal.outside")
                }()
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(detailText(DetailPresentation.animalType(animal), preferences)) \(animal.name) · \(location)")
                    ForEach(DetailPresentation.coopAnimalStates(animal, preferences: preferences), id: \.self) { state in
                        Text(state).font(.caption).foregroundStyle(.secondary)
                    }
                    if let mother = animal.motherName {
                        Text("\(detailText("coop.detail.mother", preferences)): \(mother)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func buildingSummary(_ building: BuildingView, market: MarketView?) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
            infoRow(preferences.text("building.detail.level"), "\(building.level)")
            infoRow(preferences.text("workplace.detail.duration"), DetailPresentation.durationText(DetailPresentation.duration(building, in: snapshot), preferences: preferences))
                .help(detailText("building.duration.missing", preferences))
            infoRow(preferences.text("building.detail.status"), preferences.text(AppLocalization.PresentationKeys.buildingStatus(building.status)))
            if let progress = building.upgradeProgress {
                GridRow {
                    Text(detailText("building.upgrade.progress", preferences)).foregroundStyle(.secondary)
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                }
            }
            if let target = building.upgradeTargetLevel { infoRow(detailText("building.upgrade.target", preferences), "\(target)") }
            if let market {
                workRows(building)
                infoRow(detailText("market.status.open", preferences), yesNo(market.isOpen))
                infoRow(detailText("market.prices.title", preferences), market.prices.isEmpty ? detailText("market.prices.empty", preferences) : market.prices.map { "\(preferences.text($0.item)): \($0.price)" }.joined(separator: ", "))
            }
        }
    }

    @ViewBuilder private func workRows(_ building: BuildingView) -> some View {
        infoRow(preferences.text("Werkers"), "\(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
        infoRow(detailText("building.workers.assigned", preferences), names(building.assignedWorkerIDs, empty: "building.workers.empty"))
        infoRow(detailText("building.detail.output", preferences), DetailPresentation.productionText(building.producedToday, preferences: preferences))
    }

    private func buildingActivity(_ building: BuildingView) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 7) {
                workRows(building)
                if let school = snapshot.school, school.buildingID == building.id {
                    infoRow(detailText("School session", preferences), yesNo(school.isInSession))
                    infoRow(detailText("Teachers", preferences), names(school.teacherIDs, empty: "school.teachers.empty"))
                    infoRow(detailText("Pupils", preferences), names(school.pupilIDs, empty: "school.pupils.empty"))
                    infoRow(detailText("Playground", preferences), names(school.playgroundIDs, empty: "school.playground.empty"))
                }
            }
        }
    }

    @ViewBuilder private func farmWorkers(_ building: BuildingView) -> some View {
        let workers = snapshot.workers.filter { !$0.isDead && $0.workplaceID == building.id }
        if workers.isEmpty {
            Text(detailText("workplace.table.noWorkers", preferences)).foregroundStyle(.secondary)
        } else {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text(preferences.text("workplace.people.name"))
                    Text(preferences.text("workplace.people.activity"))
                    Text(AppLocalization.string("workplace.people.location", language: preferences.language))
                }.font(.caption.bold()).foregroundStyle(.secondary)
                Divider()
                ForEach(workers) { person in
                    GridRow {
                        Button { follow(person.id) } label: {
                            Text(person.name).fixedSize(horizontal: false, vertical: true)
                        }.disabled(person.position == nil && person.insideBuildingID == nil)
                        Text(preferences.text(AppLocalization.PresentationKeys.activity(person.activity)))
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
                Text(AppLocalization.string("market.table.seller", language: preferences.language))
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

    private func yesNo(_ value: Bool) -> String { DetailPresentation.yesNo(value, preferences: preferences) }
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
            return "\(AppLocalization.string("resident.location.outside", language: preferences.language)) (\(position.x), \(position.y))"
        }
        if let id = person.insideBuildingID {
            if id == snapshot.castle.id { return snapshot.castle.name }
            if let house = snapshot.houses.first(where: { $0.id == id }) { return house.name }
            if let building = snapshot.buildings.first(where: { $0.id == id }) {
                return building.name ?? preferences.text(AppLocalization.PresentationKeys.buildingType(building.type))
            }
        }
        return DetailPresentation.unavailable(preferences)
    }
    private func list(_ values: [String], empty: String) -> String { values.isEmpty ? detailText(empty, preferences) : values.joined(separator: ", ") }
    private func names(_ ids: [ID], empty: String) -> String { list(DetailPresentation.workerNames(ids, in: snapshot), empty: empty) }
    private var parts: [String] { selection.split(separator: ":").map(String.init) }
    private var id: ID? { parts.count == 2 ? ID(parts[1]) : nil }
    private var worker: WorkerView? { guard parts.first == "worker", let id else { return nil }; return snapshot.workers.first { $0.id == id } }
    private var house: HouseView? { guard parts.first == "house", let id else { return nil }; return snapshot.houses.first { $0.id == id } }
    private var building: BuildingView? { guard parts.first == "building", let id else { return nil }; return snapshot.buildings.first { $0.id == id } }
    private var title: String {
        if selection == "__hotel__" { return preferences.text("hotel.name") }
        return worker?.name ?? house?.name ?? building?.name ?? building.map { preferences.text(AppLocalization.PresentationKeys.buildingType($0.type)) } ?? preferences.text("detail.fallback.title")
    }
}

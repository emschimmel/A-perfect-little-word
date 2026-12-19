import SwiftUI
import GameCore

struct WalkScavengerHuntButton: View {
    let openQuestCount: Int
    let action: () -> Void
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        Button(action: action) {
            Label {
                HStack(spacing: 5) {
                    Text(preferences.text("hunt.title"))
                    Text(AppLocalization.format(
                        "hunt.openCount", language: preferences.language, openQuestCount))
                        .monospacedDigit()
                }
                .lineLimit(1)
            } icon: {
                Image(systemName: "magnifyingglass")
            }
            .frame(maxWidth: .infinity)
        }
        .modifier(WalkSidebarControl())
        .accessibilityLabel(preferences.text("hunt.button.accessibility"))
        .accessibilityValue(AppLocalization.format(
            "hunt.openCount", language: preferences.language, openQuestCount))
    }
}

struct WalkScavengerHuntPanel: View {
    let hunt: ScavengerHuntDayState?
    let isDaylight: Bool
    let workers: [WorkerView]
    let animals: [AnimalView]
    let coops: [CoopView]
    let buildings: [BuildingView]
    let onClose: () -> Void
    @EnvironmentObject private var preferences: Preferences

    private var openQuestCount: Int {
        hunt?.quests.filter { !$0.isCompleted }.count ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text(preferences.text("hunt.panel.title"))
                    .font(.headline)
                Spacer(minLength: 4)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(.red, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(preferences.text("Sluiten"))
            }

            if let hunt, !hunt.quests.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(hunt.quests) { quest in
                            let completed = quest.isCompleted
                            HStack(alignment: .top, spacing: 8) {
                                questIcon(quest)
                                    .frame(width: 22, height: 22)
                                    .accessibilityHidden(true)
                                    .overlay(alignment: .bottomTrailing) {
                                        if completed {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(.green)
                                                .background(.regularMaterial, in: Circle())
                                        }
                                    }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(localizedQuest(quest))
                                        .strikethrough(completed)
                                        .foregroundStyle(completed ? .secondary : .primary)
                                    if completed, quest.rewardGranted, let kind = quest.rewardKind,
                                       let quantity = quest.rewardQuantity {
                                        Text(AppLocalization.format(
                                            "hunt.reward.amount", language: preferences.language,
                                            quantity, WalkCommerceText.item(kind, language: preferences.language)))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .font(.subheadline)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: .infinity, alignment: .top)
            } else if let hunt, !hunt.generationBlockers.isEmpty {
                Text(preferences.text("hunt.generationUnavailable"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxHeight: .infinity, alignment: .top)
            } else {
                Text(preferences.text(isDaylight ? "hunt.nextSunrise" : "hunt.daylightOnly"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityValue(AppLocalization.format(
            "hunt.openCount", language: preferences.language, openQuestCount))
    }

    private func localizedQuest(_ quest: ScavengerHuntQuestState) -> String {
        if quest.kind == .collect, let kind = quest.itemKind {
            return AppLocalization.format("hunt.quest.collect", language: preferences.language,
                                          WalkCommerceText.item(kind, language: preferences.language))
        }
        if quest.kind == .doAction, quest.targetKey == "call", let id = quest.targetID {
            let name = workers.first(where: { $0.id == id })?.name ?? "#\(id)"
            return AppLocalization.format("hunt.quest.call", language: preferences.language, name)
        }
        if quest.kind == .doAction, quest.targetKey == "goHome", let id = quest.targetID {
            let name = workers.first(where: { $0.id == id })?.name ?? "#\(id)"
            return AppLocalization.format("hunt.quest.goHome", language: preferences.language, name)
        }
        if quest.kind == .doAction, let id = quest.targetID, let key = quest.targetKey {
            let parts = key.split(separator: ":", omittingEmptySubsequences: false)
            if parts.count == 3, parts[0] == "farmAnimal", let index = Int(parts[2]),
               FarmType(rawValue: String(parts[1])) != nil {
                let building = buildings.first(where: { $0.id == id })
                let name = building?.name.flatMap { $0.isEmpty ? nil : $0 } ?? "#\(id)"
                return AppLocalization.format("hunt.quest.farmAnimalAt", language: preferences.language,
                                              index + 1, name)
            }
            if parts.count == 4, parts[0] == "work",
               let task = ResidentWorkInstructionTask(rawValue: String(parts[1])) {
                let name = workers.first(where: { $0.id == id })?.name ?? "#\(id)"
                let instruction = AppLocalization.format("hunt.quest.order", language: preferences.language, name)
                let taskName = preferences.text("walk.workTask.\(task.rawValue)")
                var details = [taskName]
                if let workplaceID = ID(parts[2]) {
                    if let building = buildings.first(where: { $0.id == workplaceID }) {
                        let label = building.name.flatMap { $0.isEmpty ? nil : $0 } ?? preferences.text(building.type.rawValue)
                        details.append("\(label) (\(building.position.x), \(building.position.y))")
                    } else {
                        details.append("#\(workplaceID)")
                    }
                }
                if let skill = Skill(rawValue: String(parts[3])) {
                    details.append(preferences.text(skill.rawValue))
                }
                return "\(instruction): \(details.joined(separator: " · "))"
            }
        }
        if quest.kind == .doAction, quest.targetKey == "gift", let id = quest.targetID,
           let kind = quest.itemKind {
            let name = workers.first(where: { $0.id == id })?.name ?? "#\(id)"
            let key = quest.displayKey == "hunt.quest.makeAndGive" ? quest.displayKey : "hunt.quest.give"
            return AppLocalization.format(key, language: preferences.language,
                                          WalkCommerceText.item(kind, language: preferences.language), name)
        }
        if quest.kind == .doAction, quest.targetKey == "animal", let id = quest.targetID {
            let name = animals.first(where: { $0.id == id })?.name ??
                coops.lazy.flatMap(\.animals).first(where: { $0.id == id })?.name ?? "#\(id)"
            return AppLocalization.format("hunt.quest.namedAnimal", language: preferences.language, name)
        }
        let localized = AppLocalization.string(quest.displayKey, language: preferences.language)
        if localized != quest.displayKey { return localized }
        return quest.targetKey ?? quest.displayKey
    }

    @ViewBuilder
    private func questIcon(_ quest: ScavengerHuntQuestState) -> some View {
        switch quest.kind {
        case .find:
            let key = quest.searchItemID.flatMap { id in
                hunt?.searchItems.first(where: { $0.id == id })?.kindKey
            } ?? quest.targetKey
            if let key, let shape = ScavengerSearchPresentationCatalog(rawValue: key) {
                WalkSearchShapeIcon(shape: shape)
            } else {
                Image(systemName: "sparkle.magnifyingglass").foregroundStyle(.tint)
            }
        case .collect:
            Image(systemName: quest.itemKind.map(WalkScavengerItemIcon.symbol) ?? "leaf")
                .foregroundStyle(.tint)
        case .doAction:
            actionIcon(quest)
        }
    }

    @ViewBuilder
    private func actionIcon(_ quest: ScavengerHuntQuestState) -> some View {
        let parts = quest.targetKey?.split(separator: ":", omittingEmptySubsequences: false) ?? []
        switch parts.first {
        case "schoolBell":
            Image(systemName: "bell.fill").foregroundStyle(.tint)
        case "call":
            symbolWithBadge("person.fill", badge: "phone.fill")
        case "goHome":
            symbolWithBadge("person.fill", badge: "house.fill")
        case "gift":
            symbolWithBadge(quest.itemKind.map(WalkScavengerItemIcon.symbol) ?? "gift.fill", badge: "gift.fill")
        case "work":
            if parts.count == 4, let task = ResidentWorkInstructionTask(rawValue: String(parts[1])) {
                symbolWithBadge(workSymbol(task), badge: "person.fill")
            } else {
                symbolWithBadge("hammer.fill", badge: "person.fill")
            }
        case "farmAnimal":
            if parts.count == 3, let type = FarmType(rawValue: String(parts[1])) {
                Text(FarmPresentation.icon(type))
            } else {
                Image(systemName: "pawprint.fill").foregroundStyle(.tint)
            }
        case "animal":
            Text(chickenIcon(id: quest.targetID))
        default:
            Image(systemName: "hand.raised").foregroundStyle(.tint)
        }
    }

    private func symbolWithBadge(_ symbol: String, badge: String) -> some View {
        Image(systemName: symbol)
            .foregroundStyle(.tint)
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: badge)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.primary)
                    .background(.regularMaterial, in: Circle())
                    .offset(x: 4, y: 3)
            }
    }

    private func chickenIcon(id: ID?) -> String {
        guard let id else { return "🐔" }
        if let animal = animals.first(where: { $0.id == id }) {
            switch animal.kind {
            case .rooster: return "🐓"
            case .chick: return "🐥"
            case .hen: return "🐔"
            case .cat: return "🐈"
            case .mouse: return "🐁"
            }
        }
        if let animal = coops.lazy.flatMap(\.animals).first(where: { $0.id == id }) {
            return animal.isChick ? "🐥" : animal.isRooster ? "🐓" : "🐔"
        }
        return "🐔"
    }

    // Match the symbols used by the Walk conversation's work menu.
    private func workSymbol(_ task: ResidentWorkInstructionTask) -> String {
        switch task {
        case .wood, .plants: "leaf.fill"
        case .iron: "gearshape.fill"
        case .stone: "mountain.2.fill"
        case .hunting: "pawprint.fill"
        case .craftWood, .craftIron, .craftStone, .builder: "hammer.fill"
        case .farm: "building.2.fill"
        case .market: "cart.fill"
        case .teacher, .student: "book.fill"
        }
    }
}

/// Shared with the reward presentation; matches the Walk conversation item menu.
enum WalkScavengerItemIcon {
    static func symbol(_ kind: VisitorItemKind) -> String {
        switch kind {
        case .food: "fork.knife"
        case .wood: "leaf.fill"
        case .iron: "gearshape.fill"
        case .stone: "mountain.2.fill"
        case .bricks, .fence: "square.stack.3d.up.fill"
        case .nails, .shovel, .pickaxe: "hammer.fill"
        case .pencil: "pencil"
        case .gun: "target"
        case .grindingStone: "circle.grid.cross.fill"
        case .furniture: "chair.lounge.fill"
        case .woodDecoration: "leaf.fill"
        case .ironDecoration: "gearshape.fill"
        case .stoneDecoration: "mountain.2.fill"
        }
    }
}

/// Miniatures of the SceneKit search geometries and their colours.
private struct WalkSearchShapeIcon: View {
    let shape: ScavengerSearchPresentationCatalog

    var body: some View {
        ZStack {
            switch shape {
            case .redCone:
                WalkSearchCone()
                    .fill(Color(nsColor: Palette.color("#da2946")))
                    .frame(width: 17, height: 19)
            case .blueCube:
                ZStack {
                    WalkSearchCubeFace(face: 0).fill(Color(nsColor: Palette.color("#5596f0")))
                    WalkSearchCubeFace(face: 1).fill(Color(nsColor: Palette.color("#286cdd")))
                    WalkSearchCubeFace(face: 2).fill(Color(nsColor: Palette.color("#174ca7")))
                }
                .frame(width: 18, height: 18)
            case .greenPyramid:
                WalkSearchTriangle()
                    .fill(Color(nsColor: Palette.color("#27a45f")))
                    .frame(width: 19, height: 18)
                    .overlay {
                        WalkSearchPyramidFacet().fill(.black.opacity(0.22))
                            .frame(width: 19, height: 18)
                    }
            case .purpleRing:
                Circle().stroke(Color(nsColor: Palette.color("#a438c4")), lineWidth: 4)
                    .frame(width: 15, height: 15)
            case .goldSphere:
                Circle().fill(Color(nsColor: Palette.color("#edaa12")))
                    .frame(width: 17, height: 17)
                    .overlay(alignment: .topLeading) {
                        Circle().fill(.white.opacity(0.55)).frame(width: 5, height: 5).offset(x: 3, y: 3)
                    }
            case .orangeCapsule:
                Capsule().fill(Color(nsColor: Palette.color("#e56619")))
                    .frame(width: 12, height: 19)
            }
        }
    }
}

private struct WalkSearchCone: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY * 0.82))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY * 0.82),
                              control: CGPoint(x: rect.midX, y: rect.maxY * 1.18))
            path.closeSubpath()
        }
    }
}

private struct WalkSearchTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private struct WalkSearchPyramidFacet: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY * 0.86))
            path.closeSubpath()
        }
    }
}

private struct WalkSearchCubeFace: Shape {
    let face: Int

    func path(in rect: CGRect) -> Path {
        let points: [CGPoint]
        switch face {
        case 0:
            points = [CGPoint(x: 0.5, y: 0), CGPoint(x: 1, y: 0.25),
                      CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0, y: 0.25)]
        case 1:
            points = [CGPoint(x: 0, y: 0.25), CGPoint(x: 0.5, y: 0.5),
                      CGPoint(x: 0.5, y: 1), CGPoint(x: 0, y: 0.75)]
        default:
            points = [CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 0.25),
                      CGPoint(x: 1, y: 0.75), CGPoint(x: 0.5, y: 1)]
        }
        return Path { path in
            path.move(to: CGPoint(x: rect.minX + points[0].x * rect.width,
                                  y: rect.minY + points[0].y * rect.height))
            for point in points.dropFirst() {
                path.addLine(to: CGPoint(x: rect.minX + point.x * rect.width,
                                         y: rect.minY + point.y * rect.height))
            }
            path.closeSubpath()
        }
    }
}

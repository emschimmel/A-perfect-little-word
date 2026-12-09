import SwiftUI
import GameCore
import Persistence

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: EngineController?
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let controller else { return .terminateNow }
        return controller.saveForQuit() ? .terminateNow : .terminateCancel
    }
}

@main
struct APerfectLittleWorldApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var controller: EngineController
    @StateObject private var preferences: Preferences
    init() {
        let prefs = Preferences()
        _preferences = StateObject(wrappedValue: prefs)
        _controller = StateObject(wrappedValue: EngineController(
            useMock: CommandLine.arguments.contains("--mock"), saveRoot: GameStoreRoot.url, preferences: prefs))
    }
    @State private var confirmNewGame = false

    var body: some Scene {
        WindowGroup("A Perfect Little World") {
            ContentView(controller: controller)
                .environmentObject(preferences)
                .onAppear { appDelegate.controller = controller }
                .onChange(of: confirmNewGame) { _, shown in
                    if !shown { controller.endGameConfirmation() }
                }
                .alert(preferences.text("Nieuw spel beginnen?"), isPresented: $confirmNewGame) {
                    Button(preferences.text("Annuleer"), role: .cancel) { }
                    Button(preferences.text("Nieuw spel")) { _ = controller.newGame() }
                } message: { Text(preferences.text("Het huidige spel wordt bewaard als een apart spel.")) }
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(preferences.text("Nieuw spel…")) { controller.beginGameConfirmation(); confirmNewGame = true }
                    .keyboardShortcut("n")
                    .disabled(controller.isMock)
            }
        }
    }
}

private enum GameStoreRoot {
    static var url: URL {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--save-root"), arguments.indices.contains(index + 1) {
            return URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
        }
        return GameStore.defaultRoot()
    }
}

struct ContentView: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    @State private var visualStyle: VisualStyle = .lowPoly
    @State private var selection: String?
    @State private var showCastle = false
    @State private var showQueen = false
    @State private var pendingQueenNavigation = false
    @State private var queenDestination: QueenNavigationDestination?
    @State private var showQueenDestination = false
    @State private var showDetails = false
    @State private var section: VillageTables.Section = .map
    @State private var followWorkerID: ID?
    @State private var followQueen = false
    @State private var showSettings = false
    @State private var showGames = false

    private var snapshot: WorldSnapshot { controller.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("A Perfect Little World").font(.title.bold()).foregroundStyle(.indigo)
                    Text("\(preferences.text("Dag")) \(snapshot.day) · \(preferences.text(controller.isMock ? "voorbeelddata" : "simulatie"))").foregroundStyle(.secondary)
                }
                Spacer()
                Text(String(format: "%02d:%02d", Int(snapshot.dayProgress * 1440) / 60, Int(snapshot.dayProgress * 1440) % 60))
                    .font(.title3.monospacedDigit().bold())
                Text("\(preferences.text(snapshot.season.season.rawValue)) · \(snapshot.season.temperatureCelsius) °C")
                    .font(.caption).foregroundStyle(.secondary)
                Button(preferences.text(snapshot.isPaused ? "Verder" : "Pauze")) { controller.togglePause() }
                Text(preferences.text("Snelheid")).font(.caption)
                Picker(preferences.text("Snelheid"), selection: Binding(get: { snapshot.speed }, set: { controller.setSpeed($0) })) {
                    ForEach([1.0, 2.0, 5.0, 60.0], id: \.self) { Text("\(Int($0))×").tag($0) }
                }.labelsHidden().frame(width: 70)
                Button(preferences.text("Saved games"), systemImage: "externaldrive") {
                    controller.beginGameSelection(); controller.refreshGames(); showGames = true
                }.disabled(controller.isMock)
                Button(preferences.text("Instellingen"), systemImage: "gearshape") { showSettings = true }
            }
            Picker(preferences.text("Weergave"), selection: $section) {
                ForEach(VillageTables.Section.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0) }
            }.pickerStyle(.segmented)
            if section == .map {
                ZStack(alignment: .topTrailing) {
                    MapScene(snapshot: snapshot, style: visualStyle, selection: $selection, followWorkerID: followWorkerID, followQueen: followQueen)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    if let id = followWorkerID {
                        HStack {
                            Text("\(preferences.text("Volgt")) \(snapshot.workers.first(where: { $0.id == id })?.name ?? "—")")
                            Button(preferences.text("Stop")) { followWorkerID = nil }
                        }.padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8)).padding(10)
                    } else if followQueen {
                        HStack {
                            Text("\(preferences.text("Volgt")) \(snapshot.queen.name)")
                            Button(preferences.text("Stop")) { followQueen = false }
                        }.padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8)).padding(10)
                    }
                }
            } else {
                VillageTables(section: section, snapshot: snapshot, controller: controller, events: controller.events, hasMoreEvents: controller.hasMoreEvents, loadMoreEvents: controller.loadMoreEvents) { selection = $0 }
                    .id(controller.gameGeneration)
            }
            if let jester = snapshot.castle.jester {
                HStack {
                    Image(systemName: "person.fill")
                    Text(preferences.text("Hofnar")).bold()
                    Text(preferences.text(CastleRooms.title(jester.room)))
                }.font(.caption).foregroundStyle(.secondary)
            }
            if let error = controller.persistenceError {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            } else if let failure = controller.localizedFailure {
                Text(preferences.language == .nl ? "Simulatie gestopt: \(failure)" : "Simulation stopped: \(failure)")
                    .foregroundStyle(.red)
            } else if snapshot.isGameOver {
                Text(preferences.text("Spel afgelopen")).foregroundStyle(.red)
            }
        }
        .overlay(alignment: .topTrailing) {
            VStack(alignment: .trailing, spacing: 8) {
                ForEach(controller.notifications) { event in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(preferences.text(event.kind.rawValue)) · \(preferences.text(preferences.severity(event).rawValue))").bold()
                            Text(eventSummary(event, preferences: preferences)).font(.caption)
                        }
                        Button("×") { controller.dismissNotification(id: event.id) }
                            .accessibilityLabel(preferences.text("Sluit"))
                    }.padding(12).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .task(id: event.id) {
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        if !Task.isCancelled { controller.dismissNotification(id: event.id) }
                    }
                }
            }.padding(12)
        }
        .padding(20)
        .frame(minWidth: 700, minHeight: 480)
        .task {
            controller.startClock()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard !Task.isCancelled else { break }
                controller.tick()
            }
        }
        .onAppear {
            if !controller.isMock && controller.activeGameID == nil {
                controller.beginGameSelection(); showGames = true; controller.refreshGames()
            }
        }
        .onChange(of: selection) { _, value in
            if value == "__castle__" { showCastle = true; selection = nil }
            else if value == "__queen__" { showQueen = true; selection = nil }
            else if value != nil { showDetails = true }
        }
        .sheet(isPresented: $showDetails, onDismiss: { selection = nil }) {
            if let selection {
                if let id = MarketInteriorPresentation.marketID(for: selection, in: snapshot) {
                    MarketInteriorPopup(controller: controller, id: id, style: visualStyle)
                } else {
                    EntityDetails(selection: selection, controller: controller, style: visualStyle, close: { showDetails = false }) { id in
                        followQueen = false; followWorkerID = id; section = .map; showDetails = false
                    }
                }
            }
        }
        .sheet(isPresented: $showCastle, onDismiss: finishQueenNavigation) {
            CastlePopup(controller: controller, style: visualStyle) { _ in
                pendingQueenNavigation = true
                showCastle = false
            }
        }
        .sheet(isPresented: $showQueen, onDismiss: finishQueenNavigation) {
            QueenPopup(controller: controller) {
                pendingQueenNavigation = true
                showQueen = false
            }
        }
        .sheet(isPresented: $showQueenDestination, onDismiss: {
            queenDestination = nil
            finishQueenNavigation()
        }) {
            switch queenDestination {
            case .house(let id):
                BuildingInteriorPopup(controller: controller, id: id, isSchool: false, style: visualStyle)
            case .school(let id):
                BuildingInteriorPopup(controller: controller, id: id, isSchool: true, style: visualStyle)
            case .market(let id):
                MarketInteriorPopup(controller: controller, id: id, style: visualStyle)
            case .workplace(let id):
                WorkplaceInteriorPopup(controller: controller, id: id, style: visualStyle,
                                       initialBarn: snapshot.buildings.first(where: { $0.id == id })?.type == .farmAnimals)
            case .castle(let room):
                CastlePopup(controller: controller, style: visualStyle, initialRoom: room) { _ in
                    pendingQueenNavigation = true
                    showQueenDestination = false
                }
            case .outdoors, nil:
                EmptyView()
            }
        }
        .sheet(isPresented: $showGames, onDismiss: controller.endGameSelection) {
            GameSelection(controller: controller)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(controller: controller, style: $visualStyle)
        }
    }

    private func finishQueenNavigation() {
        guard pendingQueenNavigation else { return }
        pendingQueenNavigation = false
        guard let destination = QueenNavigationDestination.resolve(in: snapshot) else { return }
        followWorkerID = nil
        if destination == .outdoors {
            followQueen = true
            section = .map
        } else {
            followQueen = false
            queenDestination = destination
            showQueenDestination = true
        }
    }
}

struct SettingsSheet: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    @Binding var style: VisualStyle
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(preferences.text("Instellingen")).font(.title2.bold())
            Picker(preferences.text("Beeldstijl"), selection: $style) {
                ForEach(VisualStyle.allCases, id: \.self) { Text(preferences.text($0.label)).tag($0) }
            }
            Picker(preferences.text("Taal"), selection: $preferences.language) {
                Text("Nederlands").tag(Preferences.Language.nl)
                Text("English").tag(Preferences.Language.en)
            }
            Picker(preferences.text("Strengheid"), selection: Binding(get: { controller.snapshot.queen.strictness }, set: { controller.setQueenStrictness($0) })) {
                ForEach(QueenStrictness.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0) }
            }.disabled(controller.isMock || controller.snapshot.isGameOver)
            Text(preferences.text("Notifications")).font(.headline)
            ScrollView {
                VStack(alignment: .leading) {
                    ForEach(EventKind.allCases, id: \.self) { kind in
                        HStack {
                            Toggle(preferences.text(kind.rawValue), isOn: Binding(get: { preferences.subscribed(kind) }, set: { controller.setSubscribed($0, for: kind) }))
                            Spacer()
                            Picker(preferences.text("Ernst"), selection: Binding(get: { preferences.overrides[kind.rawValue] ?? "" }, set: { preferences.setSeverity(EventSeverity(rawValue: $0), for: kind) })) {
                                Text(preferences.text("Default")).tag("")
                                ForEach(EventSeverity.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0.rawValue) }
                            }.labelsHidden().frame(width: 125)
                        }
                    }
                }
            }.frame(height: 300)
            HStack { Spacer(); Button(preferences.text("Gereed")) { dismiss() }.keyboardShortcut(.defaultAction) }
        }.padding(24).frame(width: 530)
    }
}

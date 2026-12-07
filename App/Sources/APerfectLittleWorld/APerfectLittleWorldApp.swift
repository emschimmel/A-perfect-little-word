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
    @StateObject private var controller = EngineController(
        useMock: CommandLine.arguments.contains("--mock"), saveRoot: GameStoreRoot.url)
    @State private var confirmNewGame = false

    var body: some Scene {
        WindowGroup("A Perfect Little World") {
            ContentView(controller: controller)
                .onAppear { appDelegate.controller = controller }
                .alert("Nieuw spel beginnen?", isPresented: $confirmNewGame) {
                    Button("Annuleer", role: .cancel) { }
                    Button("Nieuw spel") { _ = controller.newGame() }
                } message: { Text("Het huidige spel wordt bewaard als een apart spel.") }
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Nieuw spel…") { confirmNewGame = true }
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
    @State private var visualStyle: VisualStyle = .lowPoly
    @State private var selection: String?
    @State private var showCastle = false
    @State private var showDetails = false
    @State private var section: VillageTables.Section = .map
    @State private var followWorkerID: ID?
    @State private var showSettings = false
    @State private var language = "Nederlands"
    @State private var strictness: QueenStrictness = .friendly

    private var snapshot: WorldSnapshot { controller.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("A Perfect Little World").font(.title.bold()).foregroundStyle(.indigo)
                    Text("Dag \(snapshot.day) · \(controller.isMock ? "voorbeelddata" : "simulatie")").foregroundStyle(.secondary)
                }
                Spacer()
                Text(String(format: "%02d:%02d", Int(snapshot.dayProgress * 1440) / 60, Int(snapshot.dayProgress * 1440) % 60))
                    .font(.title3.monospacedDigit().bold())
                Text("\(snapshot.season.season.rawValue.capitalized) · \(snapshot.season.temperatureCelsius) °C")
                    .font(.caption).foregroundStyle(.secondary)
                Button(snapshot.isPaused ? "Verder" : "Pauze") { controller.togglePause() }
                Text("Snelheid").font(.caption)
                Picker("Snelheid", selection: Binding(get: { snapshot.speed }, set: { controller.setSpeed($0) })) {
                    ForEach([1.0, 2.0, 5.0, 60.0], id: \.self) { Text("\(Int($0))×").tag($0) }
                }.labelsHidden().frame(width: 70)
                Button("Instellingen", systemImage: "gearshape") { showSettings = true }
            }
            Picker("Weergave", selection: $section) {
                ForEach(VillageTables.Section.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            if section == .map {
                ZStack(alignment: .topTrailing) {
                    MapScene(snapshot: snapshot, style: visualStyle, selection: $selection, followWorkerID: followWorkerID)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    if let id = followWorkerID {
                        HStack {
                            Text("Volgt \(snapshot.workers.first(where: { $0.id == id })?.name ?? "—")")
                            Button("Stop") { followWorkerID = nil }
                        }.padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8)).padding(10)
                    }
                }
            } else {
                VillageTables(section: section, snapshot: snapshot, events: controller.events) { selection = $0 }
            }
            if let error = controller.persistenceError {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            } else if let failure = controller.failure {
                Text("Simulatie gestopt: \(failure)").foregroundStyle(.red)
            } else if snapshot.isGameOver {
                Text("Spel afgelopen").foregroundStyle(.red)
            }
        }
        .overlay(alignment: .topTrailing) {
            if let event = controller.notification {
                HStack {
                    VStack(alignment: .leading) {
                        Text(event.kind.rawValue).bold()
                        Text(eventSummary(event)).font(.caption)
                    }
                    Button("×") { controller.dismissNotification() }.buttonStyle(.borderless)
                }.padding(12).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10)).padding(12)
                .task(id: event.id) {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    if !Task.isCancelled { controller.dismissNotification() }
                }
            }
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
        .onChange(of: selection) { _, value in
            if value == "__castle__" { showCastle = true; selection = nil }
            else if value != nil { showDetails = true }
        }
        .sheet(isPresented: $showDetails, onDismiss: { selection = nil }) {
            if let selection {
                EntityDetails(selection: selection, controller: controller, close: { showDetails = false }) { id in
                    followWorkerID = id; section = .map; showDetails = false
                }
            }
        }
        .sheet(isPresented: $showCastle) { CastlePopup(controller: controller, style: visualStyle) }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(style: $visualStyle, language: $language, strictness: $strictness)
        }
    }
}

struct SettingsSheet: View {
    @Binding var style: VisualStyle
    @Binding var language: String
    @Binding var strictness: QueenStrictness
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Instellingen").font(.title2.bold())
            Picker("Beeldstijl", selection: $style) {
                ForEach(VisualStyle.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Taal (voorbeeld)", selection: $language) {
                Text("Nederlands").tag("Nederlands")
                Text("English").tag("English")
            }
            Picker("Strengheid (voorbeeld)", selection: $strictness) {
                ForEach(QueenStrictness.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Text("Taal en strengheid zijn voorbeelden en veranderen de simulatie nog niet.")
                .font(.caption).foregroundStyle(.secondary)
            HStack { Spacer(); Button("Gereed") { dismiss() }.keyboardShortcut(.defaultAction) }
        }.padding(24).frame(width: 450)
    }
}

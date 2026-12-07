import SwiftUI
import GameCore

@main
struct APerfectLittleWorldApp: App {
    var body: some Scene {
        WindowGroup("A Perfect Little World") { ContentView() }
            .defaultSize(width: 1100, height: 720)
    }
}

struct ContentView: View {
    @StateObject private var controller = EngineController(useMock: CommandLine.arguments.contains("--mock"))
    @State private var visualStyle: VisualStyle = .lowPoly
    @State private var selection: String?
    @State private var showCastle = false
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
                Button(snapshot.isPaused ? "Verder" : "Pauze") { controller.togglePause() }
                Text("Snelheid").font(.caption)
                Picker("Snelheid", selection: Binding(get: { snapshot.speed }, set: { controller.setSpeed($0) })) {
                    ForEach([1.0, 2.0, 5.0, 60.0], id: \.self) { Text("\(Int($0))×").tag($0) }
                }.labelsHidden().frame(width: 70)
                Button("Instellingen", systemImage: "gearshape") { showSettings = true }
            }
            HStack {
                Text("Kaart").font(.title2.bold())
                Spacer()
                Text("Sleep om te bewegen · scroll om te zoomen").font(.caption).foregroundStyle(.secondary)
            }
            ZStack(alignment: .topLeading) {
                MapScene(snapshot: snapshot, style: visualStyle, selection: $selection)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                if let selection, selection != "__castle__" {
                    HStack {
                        Text(selection).font(.headline)
                        Button("Sluit") { self.selection = nil }.buttonStyle(.borderless)
                    }
                    .padding(10).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .padding(12)
                }
            }
            if let failure = controller.failure {
                Text("Simulatie gestopt: \(failure)").foregroundStyle(.red)
            } else if snapshot.isGameOver {
                Text("Spel afgelopen").foregroundStyle(.red)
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
        }
        .sheet(isPresented: $showCastle) { CastlePopup(snapshot: snapshot, style: visualStyle) }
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

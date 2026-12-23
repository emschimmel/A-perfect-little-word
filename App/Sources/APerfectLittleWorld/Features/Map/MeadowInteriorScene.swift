import GameCore
import SwiftUI

struct MeadowInteriorScene: View {
    let snapshot: WorldSnapshot
    let meadow: MeadowView
    let style: VisualStyle
    let unavailableHorseIDs: Set<ID>
    @EnvironmentObject private var preferences: Preferences
    @State private var barn = false
    @State private var resetVersion = 0

    var body: some View {
        VStack {
            Picker(preferences.text("Weergave"), selection: $barn) {
                Text(preferences.text("Weide")).tag(false)
                Text(preferences.text("farm.detail.barn")).tag(true)
            }.pickerStyle(.segmented)
            let key = "\(meadow.hashValue):\(barn):\(style.rawValue):\(snapshot.season.hashValue):\(snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24):\(unavailableHorseIDs.sorted())"
            InteriorSceneContainer(key: key, resetVersion: resetVersion, build: {
                WorkplaceInteriorBuilder(snapshot: snapshot, id: meadow.id, barn: barn, style: style)
                    .buildMeadow(meadow, unavailableHorseIDs: unavailableHorseIDs)
            }, onSelect: { value in
                if value == "barn:inside" { barn = true }
                if value == "barn:outside" { barn = false }
            })
            .overlay(alignment: .bottomTrailing) {
                InteriorViewControls(language: preferences.language) { resetVersion += 1 }
            }
        }
        .onAppear {
            barn = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        }
    }
}

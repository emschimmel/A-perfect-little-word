import SwiftUI
import GameCore

struct WalkBusRoute: View {
    let preview: VisitorBusPreview
    let snapshot: WorldSnapshot
    let originID: ID
    let preferences: Preferences
    let choose: (ID) -> Void
    let close: () -> Void
    var walk: WalkModeState? = nil
    var style: VisualStyle = .lowPoly
    @State private var showRideInterior = false

    private var rideAppearance: WalkInteractionAppearance {
        WalkInteractionAppearance(skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    }

    private func name(_ id: ID) -> String {
        if id == 0 { return preferences.text("Busstation") }
        if snapshot.trainStation?.id == id { return preferences.text("station.train.name") }
        return snapshot.houses.first(where: { $0.id == id })?.name ??
            snapshot.buildings.first(where: { $0.id == id })?.name ??
            "\(preferences.text("walk.bus.stop")) \(id)"
    }

    private var contextPoints: [GridPoint] {
        var points = preview.route + preview.stops.map(\.road)
        points.append(contentsOf: snapshot.houses.map(\.position))
        points.append(contentsOf: snapshot.buildings.map(\.position))
        if let station = snapshot.trainStation { points.append(station.position) }
        points.append(snapshot.castle.position)
        if let station = snapshot.busService?.station { points.append(station) }
        return points
    }

    var body: some View {
        Group {
            if showRideInterior, let walk {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(preferences.text("Bus")).font(.title2.bold())
                        Spacer()
                        Button(preferences.text("walk.bus.choose")) { showRideInterior = false }
                            .buttonStyle(.bordered)
                        PopupCloseButton(action: close)
                    }
                    WalkBusRideScene(snapshot: snapshot, style: style, language: preferences.language,
                                      appearance: rideAppearance, walk: walk)
                        .frame(minHeight: 420, maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(preferences.text("walk.bus.choose")).font(.title2.bold())
                    Text("\(name(originID)) · \(max(0, Int(ceil(preview.arrivalMinutes)))) min")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if walk != nil {
                    Button {
                        showRideInterior.toggle()
                    } label: {
                        Label(showRideInterior ? preferences.text("walk.bus.choose") : "Bus", systemImage: "bus.fill")
                    }
                    .buttonStyle(.bordered)
                }
                PopupCloseButton(action: close)
            }

            GeometryReader { geometry in
                let points = contextPoints
                let minX = points.map(\.x).min() ?? 0
                let maxX = points.map(\.x).max() ?? 0
                let minY = points.map(\.y).min() ?? 0
                let maxY = points.map(\.y).max() ?? 0
                let spanX = max(1, maxX - minX)
                let spanY = max(1, maxY - minY)
                let padding: CGFloat = 28
                let scale = min((geometry.size.width - padding * 2) / CGFloat(spanX),
                                (geometry.size.height - padding * 2) / CGFloat(spanY))
                let offsetX = (geometry.size.width - CGFloat(spanX) * scale) / 2
                let offsetY = (geometry.size.height - CGFloat(spanY) * scale) / 2
                let point: (GridPoint) -> CGPoint = {
                    CGPoint(x: offsetX + CGFloat($0.x - minX) * scale,
                            y: offsetY + CGFloat($0.y - minY) * scale)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(red: 0.93, green: 0.96, blue: 0.91))

                    Path { path in
                        if let first = preview.route.first {
                            path.move(to: point(first))
                            for cell in preview.route.dropFirst() { path.addLine(to: point(cell)) }
                        }
                    }
                    .stroke(Color(red: 0.35, green: 0.52, blue: 0.78), style: StrokeStyle(lineWidth: max(3, scale * 0.18), lineCap: .round, lineJoin: .round))

                    ForEach(snapshot.houses) { house in
                        let p = point(house.position)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.86, green: 0.72, blue: 0.58))
                            .frame(width: max(8, scale * 0.55), height: max(8, scale * 0.55))
                            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.brown.opacity(0.35), lineWidth: 1))
                            .position(p)
                    }

                    ForEach(snapshot.buildings.filter { $0.type != .school }) { building in
                        let p = point(building.position)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.74, green: 0.78, blue: 0.82))
                            .frame(width: max(8, scale * 0.55), height: max(8, scale * 0.55))
                            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.gray.opacity(0.4), lineWidth: 1))
                            .position(p)
                    }

                    ForEach(snapshot.buildings.filter { $0.type == .school }) { building in
                        let p = point(building.position)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.95, green: 0.84, blue: 0.45))
                            .frame(width: max(9, scale * 0.6), height: max(9, scale * 0.6))
                            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.orange.opacity(0.5), lineWidth: 1))
                            .position(p)
                    }

                    ForEach(preview.stops) { stop in
                        let p = point(stop.road)
                        let isOrigin = stop.buildingID == originID
                        let isStation = stop.buildingID == 0
                        let label = name(stop.buildingID)
                        VStack(spacing: 2) {
                            Button { choose(stop.buildingID) } label: {
                                ZStack {
                                    Circle()
                                        .fill(isOrigin ? Color.orange : (isStation ? Color(red: 0.35, green: 0.60, blue: 0.40) : Color(red: 0.22, green: 0.47, blue: 0.86)))
                                        .frame(width: max(16, scale * 0.8), height: max(16, scale * 0.8))
                                    Circle()
                                        .stroke(Color.white, lineWidth: 2)
                                        .frame(width: max(16, scale * 0.8), height: max(16, scale * 0.8))
                                    if isOrigin {
                                        Image(systemName: "figure.stand")
                                            .font(.system(size: max(8, scale * 0.35), weight: .bold))
                                            .foregroundStyle(.white)
                                    } else if isStation {
                                        Image(systemName: "bus.fill")
                                            .font(.system(size: max(7, scale * 0.30), weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(isOrigin)
                            .help(isOrigin ? label : label)

                            Text(label)
                                .font(.system(size: max(9, min(11, scale * 0.45)), weight: isOrigin ? .semibold : .regular))
                                .lineLimit(1)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(.white.opacity(0.88), in: Capsule())
                                .foregroundStyle(isOrigin ? .orange : .primary)
                        }
                        .position(x: p.x, y: p.y - 8)
                        .accessibilityLabel(label)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .frame(minHeight: 420, maxHeight: .infinity)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }
}

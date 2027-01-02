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
    @State private var pan = CGSize.zero
    @State private var zoom: CGFloat = 0.25
    @State private var isDragging = false
    @GestureState private var drag = CGSize.zero
    @GestureState private var magnification: CGFloat = 1

    private func name(_ id: ID) -> String {
        if id == 0 { return preferences.text("Busstation") }
        if snapshot.trainStation?.id == id { return preferences.text("station.train.name") }
        return snapshot.houses.first(where: { $0.id == id })?.name ??
            snapshot.buildings.first(where: { $0.id == id })?.name ??
            "\(preferences.text("walk.bus.stop")) \(id)"
    }

    private func buildingMarker(_ marker: WalkBusMapPresentation.Marker) -> some View {
        Image(systemName: marker.symbol)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(Color.black.opacity(0.8))
            .frame(width: WalkBusMapMarkerLayout.iconSize, height: WalkBusMapMarkerLayout.iconSize)
            .background(.white.opacity(0.95), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.gray.opacity(0.6)))
            .overlay(alignment: .top) {
                if let name = marker.name {
                    Text(name)
                        .font(.system(size: 10))
                        .foregroundStyle(Color.gray)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 3)
                        .frame(width: WalkBusMapMarkerLayout.labelWidth, height: WalkBusMapMarkerLayout.labelHeight)
                        .background(.white.opacity(0.88), in: RoundedRectangle(cornerRadius: 3))
                        .offset(y: WalkBusMapMarkerLayout.labelOffset)
                        .allowsHitTesting(false)
                }
            }
            .help(marker.name ?? "")
            .accessibilityLabel(marker.name ?? "")
    }

    private func time(_ arrival: VisitorBusArrival) -> String? {
        guard let day = preview.timetableDay, let minute = preview.timetableMinute,
              day > 0, (0..<Balance.minutesPerDay).contains(minute),
              arrival.minutes.isFinite, arrival.minutes >= 0,
              let elapsed = Int(exactly: ceil(arrival.minutes)) else { return nil }
        let (total, overflow) = minute.addingReportingOverflow(elapsed)
        guard !overflow else { return nil }
        let (arrivalDay, dayOverflow) = day.addingReportingOverflow(total / Balance.minutesPerDay)
        guard !dayOverflow else { return nil }
        let clock = total % Balance.minutesPerDay
        let time = String(format: "%02d:%02d", clock / 60, clock % 60)
        return "\(preferences.text("clock.day.label")) \(arrivalDay) · ~\(time)"
    }

    private var timetable: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(preferences.text("walk.bus.stop"), systemImage: "clock")
                .font(.headline)
            if let arrivals = preview.timetable, !arrivals.isEmpty {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(arrivals.enumerated()), id: \.offset) { index, arrival in
                            HStack(alignment: .top) {
                                Text(name(arrival.buildingID))
                                    .fontWeight(index == 0 ? .semibold : .regular)
                                Spacer(minLength: 8)
                                if let displayTime = time(arrival) {
                                    Text(displayTime).monospacedDigit()
                                } else {
                                    Text(preferences.text("walk.bus.unavailable"))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                if preview.timetableComplete == false {
                    Text(preferences.text("walk.bus.unavailable"))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(preferences.text("walk.bus.unavailable"))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minWidth: 200, idealWidth: 250, maxWidth: 300, maxHeight: .infinity, alignment: .topLeading)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(preferences.text("walk.bus.choose")).font(.title2.bold())
                    Text("\(name(originID)) · \(max(0, Int(ceil(preview.arrivalMinutes)))) min")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                PopupCloseButton(action: close)
            }

            HStack {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: $zoom, in: 0.25...3)
                    .accessibilityLabel(preferences.text("map.mapZoom"))
                Image(systemName: "plus.magnifyingglass")
            }

            HStack(alignment: .top, spacing: 16) {
                GeometryReader { geometry in
                    let markers = WalkBusMapPresentation.markers(snapshot: snapshot, preferences: preferences)
                    let points = WalkBusMapPresentation.points(snapshot: snapshot, route: preview.route,
                                                               stops: preview.stops.map(\.road))
                    let focus = preview.stops.first(where: { $0.buildingID == originID })?.road
                    let viewport = WalkBusMapViewport(points: points, focus: focus, size: geometry.size,
                                                      pan: WalkBusMapViewport.add(pan, drag),
                                                      zoom: min(3, max(0.25, zoom * magnification)))
                    let scale = viewport.scale
                    let point = viewport.point

                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 0.93, green: 0.96, blue: 0.91))

                        Path { path in
                            for road in WalkBusMapPresentation.roads(snapshot: snapshot) {
                                let p = point(road)
                                path.addRect(CGRect(x: p.x - scale / 2, y: p.y - scale / 2,
                                                    width: scale, height: scale))
                            }
                        }
                        .fill(Color.gray.opacity(0.32))
                        .allowsHitTesting(false)

                        Path { path in
                            if let first = preview.route.first {
                                path.move(to: point(first))
                                for cell in preview.route.dropFirst() { path.addLine(to: point(cell)) }
                            }
                        }
                        .stroke(Color(red: 0.35, green: 0.52, blue: 0.78), style: StrokeStyle(lineWidth: max(3, scale * 0.18), lineCap: .round, lineJoin: .round))
                        .allowsHitTesting(false)

                        ForEach(markers) { marker in
                            buildingMarker(marker)
                                .position(point(marker.position))
                        }

                        ForEach(preview.stops) { stop in
                            let p = point(stop.road)
                            let isOrigin = stop.buildingID == originID
                            let isStation = stop.buildingID == 0
                            let label = name(stop.buildingID)
                            Button {
                                    guard !isDragging else { return }
                                    choose(stop.buildingID)
                                } label: {
                                    ZStack {
                                        Circle()
                                            .fill(isOrigin ? Color.orange : (isStation ? Color(red: 0.35, green: 0.60, blue: 0.40) : Color(red: 0.22, green: 0.47, blue: 0.86)))
                                            .frame(width: WalkBusMapMarkerLayout.iconSize, height: WalkBusMapMarkerLayout.iconSize)
                                        Circle()
                                            .stroke(Color.white, lineWidth: 2)
                                            .frame(width: WalkBusMapMarkerLayout.iconSize, height: WalkBusMapMarkerLayout.iconSize)
                                        if isOrigin {
                                            Image(systemName: "figure.stand")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundStyle(.white)
                                        } else if isStation {
                                            Image(systemName: "bus.fill")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(isOrigin)
                                .help(label)
                                .overlay(alignment: .top) {
                                    Text(label)
                                        .font(.system(size: 10, weight: isOrigin ? .semibold : .regular))
                                        .lineLimit(2)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 3)
                                        .frame(width: WalkBusMapMarkerLayout.labelWidth, height: WalkBusMapMarkerLayout.labelHeight)
                                        .background(.white.opacity(0.88), in: Capsule())
                                        .foregroundStyle(isOrigin ? .orange : .primary)
                                        .offset(y: WalkBusMapMarkerLayout.labelOffset)
                                        .allowsHitTesting(false)
                                }
                            .position(p)
                            .accessibilityLabel(label)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 5)
                            .updating($drag) { value, state, _ in state = value.translation }
                            .onChanged { _ in isDragging = true }
                            .onEnded { value in
                                pan = WalkBusMapViewport.add(pan, value.translation)
                                DispatchQueue.main.async { isDragging = false }
                            }
                    )
                    .simultaneousGesture(
                        MagnificationGesture()
                            .updating($magnification) { value, state, _ in state = value }
                            .onEnded { value in zoom = min(3, max(0.25, zoom * value)) }
                    )
                }
                .frame(minHeight: 420, maxHeight: .infinity)
                timetable
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Fixed screen-space bounds keep adjacent grid cells legible without shifting
/// their actual snapshot positions. Long names remain available as help text.
enum WalkBusMapMarkerLayout {
    static let iconSize: CGFloat = 24
    static let labelWidth: CGFloat = 68
    static let labelHeight: CGFloat = 28
    static let labelOffset: CGFloat = 26
    static let minimumCellSize: CGFloat = 72

    static func iconRect(at point: CGPoint) -> CGRect {
        CGRect(x: point.x - iconSize / 2, y: point.y - iconSize / 2,
               width: iconSize, height: iconSize)
    }

    static func labelRect(at point: CGPoint) -> CGRect {
        CGRect(x: point.x - labelWidth / 2, y: point.y - iconSize / 2 + labelOffset,
               width: labelWidth, height: labelHeight)
    }
}

enum WalkBusMapPresentation {
    struct Marker: Identifiable {
        let id: String
        let position: GridPoint
        let name: String?
        let symbol: String
    }

    @MainActor static func markers(snapshot: WorldSnapshot, preferences: Preferences) -> [Marker] {
        var result = snapshot.houses.map {
            Marker(id: "house:\($0.id)", position: $0.position, name: $0.name,
                   symbol: DetailPresentation.buildingIcon(.house))
        }
        result += snapshot.buildings.map {
            Marker(id: "building:\($0.id)", position: $0.position,
                   name: $0.name ?? preferences.text(AppLocalization.PresentationKeys.buildingType($0.type)),
                   symbol: DetailPresentation.buildingIcon($0.type))
        }
        result.append(Marker(id: "castle", position: snapshot.castle.position,
                             name: snapshot.castle.name, symbol: DetailPresentation.buildingIcon(.main)))
        if let station = snapshot.trainStation {
            result.append(Marker(id: "train", position: station.position,
                                 name: preferences.text("station.train.name"), symbol: "tram.fill"))
        }
        if let station = snapshot.busService?.station {
            result.append(Marker(id: "bus", position: station,
                                 name: preferences.text("Busstation"), symbol: "bus.fill"))
        }
        return result
    }

    static func roads(snapshot: WorldSnapshot) -> [GridPoint] { snapshot.roads }

    static func points(snapshot: WorldSnapshot, route: [GridPoint], stops: [GridPoint]) -> [GridPoint] {
        roads(snapshot: snapshot) + route + stops + snapshot.houses.map(\.position) +
            snapshot.buildings.map(\.position) + [snapshot.castle.position] +
            (snapshot.trainStation.map { [$0.position] } ?? []) +
            (snapshot.busService.map { [$0.station] } ?? [])
    }
}

struct WalkBusMapViewport {
    let scale: CGFloat
    let center: CGPoint
    let origin: CGPoint

    init(points: [GridPoint], focus: GridPoint?, size: CGSize, pan: CGSize, zoom: CGFloat = 1) {
        let xs = points.map { CGFloat($0.x) }
        let ys = points.map { CGFloat($0.y) }
        let minX = xs.min() ?? 0, maxX = xs.max() ?? 0
        let minY = ys.min() ?? 0, maxY = ys.max() ?? 0
        let spanX = max(1, maxX - minX), spanY = max(1, maxY - minY)
        let fit = min(max(1, size.width - 32) / spanX, max(1, size.height - 32) / spanY)
        scale = min(96, max(WalkBusMapMarkerLayout.minimumCellSize, fit * 2)) * zoom
        center = focus.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) } ??
            CGPoint(x: (minX + maxX) / 2, y: (minY + maxY) / 2)
        origin = CGPoint(x: size.width / 2 + pan.width, y: size.height / 2 + pan.height)
    }

    func point(_ point: GridPoint) -> CGPoint {
        CGPoint(x: origin.x + (CGFloat(point.x) - center.x) * scale,
                y: origin.y + (CGFloat(point.y) - center.y) * scale)
    }

    static func add(_ a: CGSize, _ b: CGSize) -> CGSize {
        CGSize(width: a.width + b.width, height: a.height + b.height)
    }
}

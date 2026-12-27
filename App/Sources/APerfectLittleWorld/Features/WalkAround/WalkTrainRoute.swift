import SwiftUI
import GameCore

struct WalkTrainRoute: View {
    let connection: LANRailConnection?
    let originParticipantID: String?
    let preferences: Preferences
    let depart: (TrainRoutePlan, LANRailConnection) -> Bool
    let close: () -> Void

    @State private var noticeKey: String?

    private var villages: [LANSessionVillage] {
        Array((connection?.villages ?? []).reversed())
    }

    private var originAvailable: Bool {
        villages.contains { $0.participantID == originParticipantID && $0.isConnected }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(preferences.text("walk.train.choose")).font(.title2.bold())
                Spacer()
                PopupCloseButton(action: close)
            }

            if !originAvailable || villages.filter(\.isConnected).count < 2 {
                Text(preferences.text("walk.train.noDest"))
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal) {
                    ZStack(alignment: .top) {
                        Rectangle()
                            .fill(Color.gray.opacity(0.65))
                            .frame(height: 4)
                            .padding(.horizontal, 55)
                            .padding(.top, 18)
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(villages, id: \.participantID) { village in
                                let isCurrent = village.participantID == originParticipantID
                                VStack(spacing: 8) {
                                    Button {
                                        choose(village.participantID)
                                    } label: {
                                        Image(systemName: isCurrent ? "figure.stand" : "tram.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white)
                                            .frame(width: 40, height: 40)
                                            .background(village.isConnected ? Color.blue : Color.gray, in: Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(isCurrent || !village.isConnected)
                                    .accessibilityLabel(village.name)
                                    Text(village.name)
                                        .multilineTextAlignment(.center)
                                        .lineLimit(2)
                                    if !village.isConnected {
                                        Text(preferences.text("walk.train.offline"))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .frame(width: 120)
                            }
                        }
                    }
                    .padding(24)
                }
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }

            if let noticeKey {
                Text(preferences.text(noticeKey))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: connection) { _, _ in noticeKey = nil }
    }

    private func choose(_ destinationID: String) {
        guard let connection, let originParticipantID, let placements = connection.placements() else {
            noticeKey = "settings.multi.railError"
            return
        }
        let stations = placements.map {
            TrainRouteStation(participantID: $0.participantID, position: $0.station,
                              isConnected: $0.isConnected)
        }
        switch TrainRoute.plan(stations: stations, from: originParticipantID,
                               to: destinationID) {
        case .success(let plan):
            if depart(plan, connection) {
                close()
            } else {
                noticeKey = "walk.train.unavailable"
            }
        case .failure(.stationUnavailable):
            noticeKey = "walk.train.noDest"
        case .failure:
            noticeKey = "settings.multi.railError"
        }
    }
}

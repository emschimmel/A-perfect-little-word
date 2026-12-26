import Foundation
import GameCore

/// Local vs remote village context for walk/map rendering and action routing.
struct VisitedVillageContext: Equatable {
    enum Scope: Equatable {
        case local
        case remote(participantID: String)
    }

    var scope: Scope = .local

    var isLocal: Bool {
        if case .local = scope { return true }
        return false
    }

    var remoteParticipantID: String? {
        if case .remote(let id) = scope { return id }
        return nil
    }
}

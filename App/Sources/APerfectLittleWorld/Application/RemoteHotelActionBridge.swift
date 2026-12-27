import Foundation
import GameCore

@MainActor
final class RemoteHotelActionBridge: ObservableObject {
    struct Pending {
        let requestID: UUID
        let action: LANHotelAction
        let participantID: String
        let generation: Int
    }

    @Published private(set) var pending: Pending?
    @Published private(set) var booking: VisitorHotelBooking?
    @Published private(set) var lastError: String?

    func start(action: LANHotelAction, participantID: String, requestID: UUID, generation: Int) {
        pending = Pending(requestID: requestID, action: action, participantID: participantID,
                          generation: generation)
        lastError = nil
    }

    func apply(_ response: LANHotelActionResponse) {
        guard pending?.requestID == response.requestID, pending?.action == response.action else { return }
        pending = nil
        guard response.succeeded else {
            lastError = response.failure?.rawValue ?? "rejected"
            return
        }
        switch response.action {
        case .book:
            booking = response.booking
        case .move, .sleep, .bookingStatus:
            break
        }
    }

    func fail(_ message: String) {
        pending = nil
        lastError = message
    }

    func clear() {
        pending = nil
        booking = nil
        lastError = nil
    }
}

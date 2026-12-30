import Combine
import Foundation
import GameCore

@MainActor
final class RemoteFairActionBridge: ObservableObject {
    @Published private(set) var admissionReply: RemoteFairActionReply?
    @Published private(set) var rideReply: RemoteFairActionReply?
    @Published private(set) var foodReply: RemoteFairActionReply?
    private var admissionRequestID: UUID?
    private var rideRequestID: UUID?
    private var foodRequestID: UUID?

    var pendingReplies: [RemoteFairActionReply] {
        [admissionReply, rideReply, foodReply].compactMap { $0 }
    }

    func track(_ request: RemoteFairActionRequest) {
        switch request.action {
        case .admission:
            admissionRequestID = request.requestID
            admissionReply = nil
        case .ride:
            rideRequestID = request.requestID
            rideReply = nil
        case .food:
            foodRequestID = request.requestID
            foodReply = nil
        case .rideFinish:
            break
        }
    }

    func receive(_ reply: RemoteFairActionReply) {
        switch reply.request.action {
        case .admission where reply.request.requestID == admissionRequestID:
            admissionReply = reply
        case .ride where reply.request.requestID == rideRequestID:
            rideReply = reply
        case .food where reply.request.requestID == foodRequestID:
            foodReply = reply
        default:
            break
        }
    }

    func clear() {
        admissionRequestID = nil
        rideRequestID = nil
        foodRequestID = nil
        admissionReply = nil
        rideReply = nil
        foodReply = nil
    }
}

import Foundation
import GameCore
import Testing
@testable import APerfectLittleWorld

struct RailTrainRecoveryProbeTests {
    @Test func confirmationsNeverReleaseAndRejectOldPeers() {
        var state = RailTrainHoldLifecycle()
        state.hold()
        let host = RailTrainHoldLifecycle.Member(participantID: "host", connectionID: UUID(),
                                                  isConnected: true, supportsRecovery: true)
        let peer = RailTrainHoldLifecycle.Member(participantID: "peer", connectionID: UUID(),
                                                  isConnected: true, supportsRecovery: true)
        let oldPeer = RailTrainHoldLifecycle.Member(participantID: "peer", connectionID: peer.connectionID,
                                                     isConnected: true, supportsRecovery: false)
        let disconnected = RailTrainHoldLifecycle.Member(participantID: "peer", connectionID: peer.connectionID,
                                                          isConnected: false, supportsRecovery: true)
        let session = UUID()
        let oldAccepted = state.beginRecovery(epoch: UUID(), sessionID: session, hostID: "host",
                                              members: [host, oldPeer])
        let disconnectedAccepted = state.beginRecovery(epoch: UUID(), sessionID: session, hostID: "host",
                                                       members: [host, disconnected])
        #expect(!oldAccepted)
        #expect(!disconnectedAccepted)
        let epoch = UUID()
        let begun = state.beginRecovery(epoch: epoch, sessionID: session, hostID: "host", members: [host, peer])
        let staleAccepted = state.confirmRecovery(epoch: UUID(), sessionID: session,
                                                  participantID: "host", connectionID: host.connectionID)
        let impostorAccepted = state.confirmRecovery(epoch: epoch, sessionID: session,
                                                     participantID: "peer", connectionID: UUID())
        let hostConfirmed = state.confirmRecovery(epoch: epoch, sessionID: session,
                                                  participantID: "host", connectionID: host.connectionID)
        #expect(begun)
        #expect(!staleAccepted)
        #expect(!impostorAccepted)
        #expect(hostConfirmed)
        #expect(!state.hasCompleteRecoveryEvidence(epoch: epoch, sessionID: session,
                                                   hostID: "host", members: [host, peer]))
        let peerConfirmed = state.confirmRecovery(epoch: epoch, sessionID: session,
                                                  participantID: "peer", connectionID: peer.connectionID)
        #expect(peerConfirmed)
        #expect(state.hasCompleteRecoveryEvidence(epoch: epoch, sessionID: session,
                                                  hostID: "host", members: [host, peer]))
        #expect(!state.hasCompleteRecoveryEvidence(epoch: epoch, sessionID: session,
                                                   hostID: "host", members: [host, disconnected]))
        #expect(!state.hasCompleteRecoveryEvidence(epoch: epoch, sessionID: UUID(),
                                                   hostID: "host", members: [host, peer]))
        #expect(state.isHeld)
        state.invalidateRecovery()
        #expect(!state.hasCompleteRecoveryEvidence(epoch: epoch, sessionID: session,
                                                   hostID: "host", members: [host, peer]))
        let replayAccepted = state.beginRecovery(epoch: epoch, sessionID: session,
                                                 hostID: "host", members: [host, peer])
        #expect(!replayAccepted)
        #expect(state.isHeld)
    }

    @Test func activeTrainAndRecoveryPreservePositionAcrossMidnightHold() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.day = 1
        snapshot.dayProgress = 0
        let layout = try #require(LANVillageLayout(snapshot: snapshot))
        let connection = LANRailConnection(localParticipantID: "local", villages: [
            LANSessionVillage(participantID: "local", name: "Local", layout: layout,
                              isConnected: true, reservedStationX: nil, isRecoveryOnly: false),
            LANSessionVillage(participantID: "remote", name: "Remote", layout: layout,
                              isConnected: true, reservedStationX: nil, isRecoveryOnly: false)
        ])
        let placements = try #require(connection.placements())
        let plan = try TrainRoute.plan(stations: placements.map {
            TrainRouteStation(participantID: $0.participantID, position: $0.station,
                              isConnected: $0.isConnected)
        }, from: "local", to: "remote").get()
        var train = try WalkTrainTravel(plan: plan, connection: connection, generation: 1, snapshot: snapshot)
        let step = min(5, plan.travelMinutes / 5)
        snapshot.dayProgress = step / Double(Balance.minutesPerDay)
        let prior = try train.advance(snapshot: snapshot, connectedIDs: ["local", "remote"],
                                      sessionConnected: true)
        var recovery = train
        let recovering = try recovery.advance(snapshot: snapshot, connectedIDs: ["local"],
                                               sessionConnected: true)
        #expect(recovery.recovery != nil)
        #expect(abs(recovering.x - prior.x) < 0.000001)
        var uninterrupted = train
        var uninterruptedRecovery = recovery
        snapshot.dayProgress = (step + 1) / Double(Balance.minutesPerDay)
        try train.observeHold(snapshot: snapshot)
        try recovery.observeHold(snapshot: snapshot)
        snapshot.day = 2
        snapshot.dayProgress = 10 / Double(Balance.minutesPerDay)
        try train.observeHold(snapshot: snapshot)
        try recovery.observeHold(snapshot: snapshot)
        #expect(throws: WalkTrainTravel.HoldError.self) {
            try train.advance(snapshot: snapshot, connectedIDs: [], sessionConnected: false)
        }
        try train.resumeAfterHold(snapshot: snapshot)
        try recovery.resumeAfterHold(snapshot: snapshot)
        let resumed = try train.advance(snapshot: snapshot, connectedIDs: ["local", "remote"],
                                        sessionConnected: true)
        let resumedRecovery = try recovery.advance(snapshot: snapshot, connectedIDs: ["local"],
                                                    sessionConnected: true)
        #expect(abs(resumed.x - prior.x) < 0.000001)
        #expect(abs(resumedRecovery.x - recovering.x) < 0.000001)
        snapshot.dayProgress = 11 / Double(Balance.minutesPerDay)
        let continued = try train.advance(snapshot: snapshot, connectedIDs: ["local", "remote"],
                                          sessionConnected: true)
        let continuedRecovery = try recovery.advance(snapshot: snapshot, connectedIDs: ["local"],
                                                      sessionConnected: true)
        snapshot.day = 1
        snapshot.dayProgress = (step + 1) / Double(Balance.minutesPerDay)
        let control = try uninterrupted.advance(snapshot: snapshot, connectedIDs: ["local", "remote"],
                                                sessionConnected: true)
        let controlRecovery = try uninterruptedRecovery.advance(snapshot: snapshot, connectedIDs: ["local"],
                                                                 sessionConnected: true)
        #expect(abs(continued.x - control.x) < 0.000001)
        #expect(abs(continuedRecovery.x - controlRecovery.x) < 0.000001)
    }

    @Test func backwardsClockPermanentlyBlocksResume() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.day = 1
        snapshot.dayProgress = 0.2
        let layout = try #require(LANVillageLayout(snapshot: snapshot))
        let connection = LANRailConnection(localParticipantID: "local", villages: [
            LANSessionVillage(participantID: "local", name: "Local", layout: layout,
                              isConnected: true, reservedStationX: nil, isRecoveryOnly: false),
            LANSessionVillage(participantID: "remote", name: "Remote", layout: layout,
                              isConnected: true, reservedStationX: nil, isRecoveryOnly: false)
        ])
        let placements = try #require(connection.placements())
        let plan = try TrainRoute.plan(stations: placements.map {
            TrainRouteStation(participantID: $0.participantID, position: $0.station,
                              isConnected: $0.isConnected)
        }, from: "local", to: "remote").get()
        var train = try WalkTrainTravel(plan: plan, connection: connection, generation: 1, snapshot: snapshot)
        try train.observeHold(snapshot: snapshot)
        snapshot.dayProgress = 0.1
        #expect(throws: WalkTrainTravel.HoldError.self) { try train.observeHold(snapshot: snapshot) }
        snapshot.dayProgress = 0.3
        #expect(throws: WalkTrainTravel.HoldError.self) { try train.resumeAfterHold(snapshot: snapshot) }
        #expect(train.hasActiveHold)
    }
}

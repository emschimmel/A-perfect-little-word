import Foundation
import Testing
@testable import APerfectLittleWorld

struct RailCrossingInterlockTests {
    @Test func staleClearReportsCannotGrantAnotherReservation() throws {
        var interlock = RailCrossingInterlock()
        try interlock.setMembers(["a", "b", "c"])
        try interlock.setCrossings(["west", "east"])
        let epoch = interlock.epoch
        let pedestrian = RailCrossingInterlock.Claim(
            id: UUID(), participantID: "a", kind: .pedestrian, crossings: ["west"])
        let train = RailCrossingInterlock.Claim(
            id: UUID(), participantID: "b", kind: .train, crossings: ["west", "east"])
        _ = try interlock.request(pedestrian, epoch: epoch)
        _ = try interlock.request(train, epoch: epoch)
        let first = interlock.clearRound
        try interlock.confirmClear(participantID: "a", epoch: epoch, clearRound: first)
        try interlock.confirmClear(participantID: "b", epoch: epoch, clearRound: first)
        #expect(try interlock.reserveNext(epoch: epoch) == nil)
        try interlock.confirmClear(participantID: "c", epoch: epoch, clearRound: first)
        #expect(try interlock.reserveNext(epoch: epoch) == pedestrian)
        #expect(try interlock.reserveNext(epoch: epoch) == nil)
        #expect(throws: RailCrossingInterlock.InterlockError.staleClearRound) {
            try interlock.confirmClear(participantID: "b", epoch: epoch, clearRound: first)
        }
        let occupied = interlock.clearRound
        try interlock.confirmClear(participantID: "b", epoch: epoch, clearRound: occupied)
        try interlock.release(id: pedestrian.id, participantID: "a", crossing: "west", epoch: epoch)
        #expect(throws: RailCrossingInterlock.InterlockError.staleClearRound) {
            try interlock.confirmClear(participantID: "a", epoch: epoch, clearRound: occupied)
        }
        let next = interlock.clearRound
        for id in ["a", "b", "c"] {
            try interlock.confirmClear(participantID: id, epoch: epoch, clearRound: next)
        }
        #expect(try interlock.reserveNext(epoch: epoch) == train)
        try interlock.release(id: train.id, participantID: "b", crossing: "west", epoch: epoch)
        #expect(interlock.active.count == 1)
        try interlock.setMembers(["b", "c"])
        #expect(interlock.active.count == 1)
        #expect(throws: RailCrossingInterlock.InterlockError.staleEpoch) {
            try interlock.release(id: train.id, participantID: "b", crossing: "east", epoch: epoch)
        }
        try interlock.release(id: train.id, participantID: "b", crossing: "east", epoch: interlock.epoch)
        #expect(interlock.active.isEmpty)
    }
}

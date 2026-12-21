import Foundation

extension World {
    struct Meadow: Codable, Sendable {
        var id: ID
        var name: String
        var position: GridPoint
        var horseIDs: [ID]
        var horseNames: [String]
    }
}

import Foundation
@testable import GameCore

func encodedWorld(_ world: World) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try encoder.encode(world)
}

func roundTrippedWorld(_ world: World) throws -> World {
    try JSONDecoder().decode(World.self, from: encodedWorld(world))
}

import Foundation

public struct WebWorldSaveState: Sendable {
    public var day: Int
    public var minuteOfDay: Int
    public var rngSeed: UInt64
    public var rngState: UInt64
    public var worldJSON: Data
    public var villageName: String
    public var population: Int
    public var season: String
    public var isGameOver: Bool

    public init(day: Int, minuteOfDay: Int, rngSeed: UInt64, rngState: UInt64,
                worldJSON: Data, villageName: String, population: Int, season: String, isGameOver: Bool) {
        self.day = day
        self.minuteOfDay = minuteOfDay
        self.rngSeed = rngSeed
        self.rngState = rngState
        self.worldJSON = worldJSON
        self.villageName = villageName
        self.population = population
        self.season = season
        self.isGameOver = isGameOver
    }
}

public extension World {
    static func decodedForWebHost(from data: Data) throws -> World {
        try JSONDecoder().decode(World.self, from: data)
    }

    func encodedForWebHost() throws -> Data {
        try JSONEncoder().encode(self)
    }

    func webSaveState() throws -> WebWorldSaveState {
        let json = try encodedForWebHost()
        let population = people.filter { !$0.isDead }.count
        return WebWorldSaveState(
            day: day,
            minuteOfDay: minute,
            rngSeed: seed,
            rngState: rng.state,
            worldJSON: json,
            villageName: villageName,
            population: population,
            season: WorldCalendar.season(day: day).rawValue,
            isGameOver: gameOver
        )
    }
}

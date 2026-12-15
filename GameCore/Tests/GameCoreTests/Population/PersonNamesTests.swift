import Foundation
import Testing
@testable import GameCore

@Suite struct PersonNamesTests {
    @Test func startersAndQueenMatchSexAcrossSeedsAndLanguages() {
        for language in NameLanguage.allCases {
            for seed in UInt64(0)..<200 {
                let world = World(seed: seed, language: language)
                #expect(PersonNames.female.contains(world.queenName))
                for person in world.people {
                    #expect(PersonNames.names(for: person.sex).contains(person.name))
                }
                for bird in world.coops.flatMap(\.animals) {
                    let sex: Sex = bird.kind == .rooster ? .male : .female
                    #expect(PersonNames.names(for: sex).contains(bird.name))
                }
                let names = [world.villageName, world.queenName, world.main.name]
                    + world.people.map(\.name) + world.houses.map(\.name) + world.buildings.map(\.name)
                    + world.cats.map(\.name) + world.coops.flatMap { $0.animals.map(\.name) }
                #expect(Set(names.map { $0.lowercased() }).count == names.count)
            }
        }
        #expect(PersonNames.male.contains("Bram"))
        #expect(!PersonNames.female.contains("Bram"))
        #expect(PersonNames.female.contains("Lune"))
        #expect(!PersonNames.male.contains("Lune"))
    }

    @Test func addedAdultChickensUseMatchingNamesAndPreserveSavedNames() throws {
        let engine = GameEngine(seed: 41)
        let coop = engine.world.coops[0].buildingID
        let rooster = try #require(engine.world.coops[0].animals.first { $0.kind == .rooster })
        try engine.removeCoopAnimal(coopID: coop, animalID: rooster.id)
        let replacement = try engine.addCoopAnimal(coopID: coop, animal: .rooster)
        let hen = try engine.addCoopAnimal(coopID: coop, animal: .hen)
        #expect((ChickenNames.roosters + PersonNames.male).contains(try #require(engine.world.coops[0].animals.first { $0.id == replacement }).name))
        #expect((ChickenNames.hens + PersonNames.female).contains(try #require(engine.world.coops[0].animals.first { $0.id == hen }).name))
        try engine.renameCoopAnimal(coopID: coop, animalID: hen, name: "Gijs")
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        #expect(restored.coops[0].animals.first { $0.id == hen }?.name == "Gijs")
    }

    @Test func queenNameValidatesAndSurvivesRestore() throws {
        let engine = GameEngine(seed: 41)
        let original = engine.snapshot.queen.name
        #expect(!engine.renameQueen(name: "  "))
        #expect(!engine.renameQueen(name: String(repeating: "a", count: 21)))
        #expect(engine.snapshot.queen.name == original)
        #expect(engine.renameQueen(name: "Koningin Muis"))
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.queen.name == "Koningin Muis")
    }

    @Test func birthsUseSexAppropriateNamesAndSurviveSaveRestore() throws {
        var observed = Set<Sex>()
        for seed in UInt64(0)..<200 {
            var world = World(seed: seed)
            world.houses[0].level = 3
            // Older or player-renamed people must not be changed on load.
            world.people[0].name = "Lune"
            world.people[1].name = "Bram"
            let restoredWorld = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
            let first = GameEngine(world: world)
            let restored = GameEngine(world: restoredWorld)
            first.checkBirths()
            restored.checkBirths()
            #expect(first.world.people.map(\.name) == restored.world.people.map(\.name))
            #expect(first.world.rng == restored.world.rng)
            #expect(first.world.people[0].name == "Lune")
            #expect(first.world.people[1].name == "Bram")
            guard let child = first.world.people.dropFirst(world.people.count).first else { continue }
            observed.insert(child.sex)
            #expect(PersonNames.names(for: child.sex).contains(child.name))
            #expect(first.snapshot.workers.first { $0.id == child.id }?.name == child.name)
            let previous = [world.villageName, world.queenName, world.main.name]
                + world.people.map(\.name) + world.houses.map(\.name) + world.buildings.map(\.name)
                + world.cats.map(\.name) + world.coops.flatMap { $0.animals.map(\.name) }
            #expect(!previous.map { $0.lowercased() }.contains(child.name.lowercased()))
        }
        #expect(observed == Set([.male, .female]))
    }

    @Test func fallbackIsSexAppropriateUniqueAndReportsExhaustion() throws {
        for sex in [Sex.male, .female] {
            let parts = PersonNames.names(for: sex)
            var used = Set(parts.map { $0.lowercased() })
            var rng = SplitMix64(seed: 42)
            let pair = try #require(PersonNames.pick(sex: sex, used: used, rng: &rng))
            #expect(parts.contains { first in parts.contains { pair == first + $0 } })
            #expect(pair.count <= Balance.nameMaximumLength && !pair.contains(where: \.isNumber))
            for first in parts {
                for second in parts {
                    used.insert((first + second).lowercased())
                }
            }
            let triple = try #require(PersonNames.pick(sex: sex, used: used, rng: &rng))
            #expect(parts.contains { first in parts.contains { second in
                parts.contains { triple == first + second + $0 }
            } })
            #expect(!used.contains(triple.lowercased()))
            #expect(triple.count <= Balance.nameMaximumLength && !triple.contains(where: \.isNumber))
            for first in parts {
                for second in parts {
                    for third in parts {
                        used.insert((first + second + third).lowercased())
                    }
                }
            }
            #expect(PersonNames.pick(sex: sex, used: used, rng: &rng) == nil)
        }
    }

    @Test func animalNamesUseTheirOwnUnrestrictedStream() {
        let engine = GameEngine(seed: 10)
        let before = engine.world.rng
        let first = engine.generateChildName(animalStream: 99)
        let second = engine.generateChildName(animalStream: 99)
        #expect(first == second)
        #expect(engine.world.rng == before)
    }

    @Test func chickenNamesOfferManyUniqueSinglesBeforeFallback() throws {
        for sex in [Sex.male, .female] {
            var used = Set(PersonNames.names(for: sex).map { $0.lowercased() })
            var rng = SplitMix64(seed: 42)
            let pool = Set(ChickenNames.names(for: sex).map { $0.lowercased() }).subtracting(used)
            #expect(pool.count >= 40)
            for _ in pool.indices {
                let name = try #require(ChickenNames.pick(sex: sex, used: used, rng: &rng))
                #expect(pool.contains(name.lowercased()))
                #expect(used.insert(name.lowercased()).inserted)
                #expect(name.count <= Balance.nameMaximumLength && !name.contains(where: \.isNumber))
            }
            let fallback = try #require(ChickenNames.pick(sex: sex, used: used, rng: &rng))
            #expect(!used.contains(fallback.lowercased()))
        }
    }

    @Test func chickenNamesAreDeterministicAndDoNotConsumeWorldRandomness() {
        let engine = GameEngine(seed: 42)
        let rng = engine.world.rng
        #expect(engine.generateChickenName(sex: .male, animalStream: 99)
                == engine.generateChickenName(sex: .male, animalStream: 99))
        #expect(engine.generateChickenName(sex: .female, animalStream: 100)
                == engine.generateChickenName(sex: .female, animalStream: 100))
        #expect(engine.world.rng == rng)
    }

    @Test func chicksUseManyUniqueNamesWithoutConsumingWorldRandomness() throws {
        var used: Set<String> = []
        var rng = SplitMix64(seed: 41)
        let pool = Set((ChickenNames.roosters + ChickenNames.hens).map { $0.lowercased() })
        #expect(pool.count >= 90)
        for _ in pool.indices {
            let name = try #require(ChickenNames.pickChick(used: used, rng: &rng))
            #expect(used.insert(name.lowercased()).inserted)
            #expect(name.count <= Balance.nameMaximumLength && !name.contains(where: \.isNumber))
        }
        #expect(ChickenNames.pickChick(used: used, rng: &rng) == nil)

        let engine = GameEngine(seed: 41)
        let before = engine.world.rng
        let mother = try #require(engine.world.coops[0].animals.first { $0.kind == .hen })
        let id = try engine.addCoopAnimal(coopID: engine.world.coops[0].buildingID, animal: .chick(motherID: mother.id))
        let chick = try #require(engine.world.coops[0].animals.first { $0.id == id })
        #expect(pool.contains(chick.name.lowercased()))
        #expect(engine.world.rng == before)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        #expect(restored.coops[0].animals.first { $0.id == id }?.name == chick.name)
    }
}

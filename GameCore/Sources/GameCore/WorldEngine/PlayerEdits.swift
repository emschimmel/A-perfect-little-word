import Foundation

extension GameEngine {
    func validName(_ name: String) -> Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= Balance.nameMaximumLength
    }

    @discardableResult
    public func renameVillage(name: String) -> Bool {
        guard validName(name) else { return false }
        world.villageName = name
        return true
    }

    @discardableResult
    public func renameQueen(name: String) -> Bool {
        guard validName(name) else { return false }
        world.queenName = name
        return true
    }

    /// Returns false for an unknown ID or invalid name; rejected edits do not mutate the world.
    @discardableResult
    public func renameWorker(id: ID, name: String) -> Bool {
        guard validName(name), let index = world.people.firstIndex(where: { $0.id == id }) else { return false }
        world.people[index].name = name
        return true
    }

    /// Renames a meadow horse (D-720). Cosmetic only.
    @discardableResult
    public func renameMeadowHorse(id: ID, name: String) -> Bool {
        guard validName(name), var meadows = world.meadows else { return false }
        for meadowIndex in meadows.indices {
            guard let horseIndex = meadows[meadowIndex].horseIDs.firstIndex(of: id),
                  meadows[meadowIndex].horseNames.indices.contains(horseIndex) else { continue }
            meadows[meadowIndex].horseNames[horseIndex] = name
            world.meadows = meadows
            return true
        }
        return false
    }

    /// Renames a house, workplace, or the main building (D-58/D-64/D-224).
    @discardableResult
    public func renameBuilding(id: ID, name: String) -> Bool {
        guard validName(name) else { return false }
        if world.main.id == id { world.main.name = name }
        else if let i = world.houses.firstIndex(where: { $0.id == id }) { world.houses[i].name = name }
        else if let i = world.buildings.firstIndex(where: { $0.id == id }) { world.buildings[i].name = name }
        else { return false }
        if world.constructionProject?.building.id == id { world.constructionProject?.building.name = name }
        if world.deferredConstructionProject?.building.id == id { world.deferredConstructionProject?.building.name = name }
        return true
    }

    /// Sets freely chosen RGB colours as #RRGGBB; nil removes the roof colour.
    /// A roofless market rejects a roof colour. The chosen values are part of World.
    @discardableResult
    public func setBuildingAppearance(id: ID, wallColorHex: String, roofColorHex: String?, layoutIndex: Int? = nil,
                                      houseSkinIndex: Int? = nil) -> Bool {
        func valid(_ value: String) -> Bool {
            value.utf8.count == 7 && value.first == "#" && value.utf8.dropFirst().allSatisfy {
                (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
            }
        }
        guard valid(wallColorHex), roofColorHex.map(valid) ?? true,
              layoutIndex.map({ (0...5).contains($0) }) ?? true,
              houseSkinIndex.map({ (0...5).contains($0) }) ?? true else { return false }
        func changed(_ previous: BuildingAppearance?) -> BuildingAppearance {
            BuildingAppearance(wallColorHex: wallColorHex, roofColorHex: roofColorHex,
                               layoutIndex: layoutIndex ?? previous?.layoutIndex ?? 0,
                               houseSkinIndex: previous?.houseSkinIndex)
        }
        if world.main.id == id {
            guard houseSkinIndex == nil else { return false }
            world.main.appearance = changed(world.main.appearance)
            return true
        }
        if let i = world.houses.firstIndex(where: { $0.id == id }) {
            let previous = world.houses[i].appearance
            let fallbackSkin = previous?.houseSkinIndex ?? previous?.layoutIndex ?? 0
            world.houses[i].appearance = BuildingAppearance(
                wallColorHex: wallColorHex, roofColorHex: roofColorHex,
                layoutIndex: layoutIndex ?? previous?.layoutIndex ?? 0,
                houseSkinIndex: houseSkinIndex ?? fallbackSkin
            )
            return true
        }
        if let i = world.buildings.firstIndex(where: { $0.id == id }) {
            guard houseSkinIndex == nil, world.buildings[i].type != .market || roofColorHex == nil else { return false }
            world.buildings[i].appearance = changed(world.buildings[i].appearance)
            return true
        }
        return false
    }
}

extension GameEngine {
    /// Only unresolved find quests can need placement. A collected item with a
    /// pending reward is never moved, even though its quest is not crossed out.
    private func scavengerBoundaryPendingIndices(_ day: ScavengerHuntDayState) -> [Int] {
        day.searchItems.indices.filter { index in
            let item = day.searchItems[index]
            guard !item.isCollected else { return false }
            let quests = day.quests.filter { $0.kind == .find && $0.searchItemID == item.id }
            return quests.count == 1 && !quests[0].isCompleted && !quests[0].rewardGranted &&
                quests[0].rewardKind == nil && quests[0].rewardQuantity == nil
        }.sorted { day.searchItems[$0].id < day.searchItems[$1].id }
    }

    var scavengerBoundaryHasUnavailableItems: Bool {
        guard world.scavengerHuntEnabled == true, !world.gameOver, world.failure == nil,
              !WorldCalendar.isNight(minute: world.minute),
              let day = world.scavengerHuntState, day.day == world.day,
              day.generationBlockers.isEmpty else { return false }
        return scavengerBoundaryPendingIndices(day).contains { day.searchItems[$0].position == nil }
    }

    /// D-663/D-666/D-667. A nil position persists an unavailable item without
    /// adding a save field; installing current geometry can restore it later.
    func reconcileScavengerBoundary() {
        guard world.scavengerHuntEnabled == true, !world.gameOver, world.failure == nil,
              !WorldCalendar.isNight(minute: world.minute),
              var day = world.scavengerHuntState, day.day == world.day,
              day.generationBlockers.isEmpty else { return }
        let findQuests = day.quests.filter { $0.kind == .find }
        guard !findQuests.isEmpty else { return }
        let village = world.roads + world.houses.map(\.position) +
            world.buildings.map(\.position) + [world.main.position] +
            (world.trainStation.map { [$0.position] } ?? [])
        guard let minX = village.map(\.x).min(), let maxX = village.map(\.x).max(),
              let minY = village.map(\.y).min(), let maxY = village.map(\.y).max() else { return }
        func inside(_ point: GridPoint) -> Bool {
            (minX...maxX).contains(point.x) && (minY...maxY).contains(point.y)
        }
        let findItemIDs = Set(findQuests.compactMap(\.searchItemID))
        func outside(_ item: ScavengerSearchItemState) -> Bool {
            guard findItemIDs.contains(item.id), item.buildingID == nil,
                  let position = item.position else { return false }
            return !inside(position)
        }
        let pending = scavengerBoundaryPendingIndices(day)
        let limit = findQuests.count / Balance.scavengerOutsideFindDenominator
        var excess = max(0, day.searchItems.filter(outside).count - limit)
        var changed = false
        // TODO(design): Is the stable highest-ID-first choice preferred when
        // several unresolved outside objects must move? Completed find quests
        // remain in the denominator and their saved locations remain intact.
        for index in pending.reversed() where excess > 0 && outside(day.searchItems[index]) {
            day.searchItems[index].position = nil
            day.searchItems[index].buildingID = nil
            day.searchItems[index].floor = nil
            excess -= 1
            changed = true
        }

        let unavailable = pending.filter { day.searchItems[$0].position == nil }
        if !unavailable.isEmpty, let proof = currentScavengerPlacementProof() {
            let reachable = Set(proof.candidates)
            if let attempted = scavengerBoundaryLastAttempt,
               attempted.worldState == proof.worldState, attempted.day == day {
                if changed { world.scavengerHuntState = day }
                return
            }
            struct Location {
                let position: GridPoint
                let buildingID: ID?
                let floor: Int?
            }
            var rng = world.rng
            for index in unavailable {
                let active = day.searchItems.filter { !$0.isCollected && $0.position != nil }
                let outdoors = active.filter { $0.buildingID == nil }.count
                var candidates: [Location] = []
                // Match the generator's conservative one-outdoor placement:
                // an interior can also show that outdoor object through a window.
                if outdoors == 0 {
                    candidates += proof.candidates.filter(inside).map {
                        Location(position: $0, buildingID: nil, floor: nil)
                    }
                }
                if outdoors <= 1 {
                    for house in world.houses.sorted(by: { $0.id < $1.id }) {
                        guard (-1...1).contains(where: { dy in
                            (-1...1).contains(where: { dx in
                                let (x, ox) = house.position.x.addingReportingOverflow(dx)
                                let (y, oy) = house.position.y.addingReportingOverflow(dy)
                                return !ox && !oy && reachable.contains(GridPoint(x: x, y: y))
                            })
                        }) else { continue }
                        let floorCount = Balance.houseCapacity(level: house.level) > 3 ? 3 : 2
                        for floor in 0..<floorCount {
                            guard !active.contains(where: {
                                $0.buildingID == house.id && ($0.floor == nil || $0.floor == floor)
                            }) else { continue }
                            // Same provisional house-floor candidates as daily generation.
                            for x in -3...3 {
                                candidates.append(Location(position: GridPoint(x: x, y: 2),
                                                           buildingID: house.id, floor: floor))
                            }
                        }
                    }
                }
                guard !candidates.isEmpty else { continue }
                let choice = candidates[Int.random(in: candidates.indices, using: &rng)]
                day.searchItems[index].position = choice.position
                day.searchItems[index].buildingID = choice.buildingID
                day.searchItems[index].floor = choice.floor
                changed = true
            }
            world.rng = rng
            scavengerBoundaryLastAttempt = (proof.worldState, day)
        }
        if changed { world.scavengerHuntState = day }
    }
}

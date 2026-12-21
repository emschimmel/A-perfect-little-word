import AppKit
import GameCore

/// Small presentation-only identities: a change rebuilds or resets that view's nodes.
/// None of these values feed simulation rules; they only avoid redundant SceneKit work.

/// Inputs that require the crafting-hand node to be rebuilt.
struct WalkCraftingHandState: Equatable {
    var product: VisitorCraftingProduct?
    var skin: NSColor?
    var clothes: NSColor?

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.product == rhs.product && lhs.skin == rhs.skin && lhs.clothes == rhs.clothes
    }
}

/// Inputs that require a carriage-ride scene rebuild; pause is applied separately.
struct WalkCarriageSceneState: Equatable {
    var map: Int
    var rider: Int
    var hasScene: Bool
}

/// Inputs that require the window-village exterior to be rebuilt.
struct WalkWindowVillageState: Equatable {
    var fingerprint: Int
    var hasExterior: Bool
}

/// Inputs that reset a replay of coop-collection visits in an open interior.
struct CoopCollectionReplayState: Equatable {
    var generation: Int
    var buildingID: ID
}

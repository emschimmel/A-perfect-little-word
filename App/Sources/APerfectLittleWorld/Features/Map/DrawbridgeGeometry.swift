import Foundation
import GameCore

/// Single source of truth for the castle drawbridge presentation.
/// Distances are in map metres; `d` is the offset along +z from the castle
/// centre (the bridge points straight towards +z). The engine stays
/// authoritative for `DrawbridgeState`; this only shapes the rendered deck,
/// the walk crossing and the visitor's ground height.
enum DrawbridgeGeometry {
    static let deckWidth: CGFloat = 0.5
    static let deckThickness: CGFloat = 0.06
    /// Hinge at the edge of the flat hilltop (cone top radius 0.55).
    static let hingeOffset: CGFloat = 0.55
    /// Top surface of the `castleHillPath` strip on the hilltop.
    static let hilltopSurface: CGFloat = 0.258
    /// The lowered deck reaches beyond the outer edge of the moat and onto
    /// the first road tile.
    static let bankOffset: CGFloat = 1.5
    /// Deck top height where it rests on the bank road.
    static let landingSurface: CGFloat = 0.036

    static let run: CGFloat = bankOffset - hingeOffset
    static let drop: CGFloat = hilltopSurface - landingSurface
    /// Positive x-rotation lowers the deck (local +z tips downwards).
    static let loweredAngle: CGFloat = atan2(drop, run)
    static let raisedAngle: CGFloat = -.pi / 2
    /// Centre-line length; its horizontal extent equals `run` when lowered.
    static let length: CGFloat = hypot(run, drop)
    /// Hinge (deck centre line) height so the deck top meets the hilltop
    /// surface exactly above the hinge when lowered.
    static let hingeHeight: CGFloat = hilltopSurface - (deckThickness / 2) / cos(loweredAngle)

    /// Half-width of the walkable strip (the visitor's body is narrower than
    /// the general collision radius).
    static let crossingHalfWidth: CGFloat = deckWidth / 2 - 0.09
    static let passageStart: CGFloat = 0.125
    static let passageEnd: CGFloat = 1.62

    /// Presentation angle for an engine bridge state: closed/closing show the
    /// raised deck, opening/open the lowered deck (animations run towards it).
    static func angle(for state: DrawbridgeState) -> CGFloat {
        state == .closed || state == .closing ? raisedAngle : loweredAngle
    }

    /// Visitor ground height on the hill path, the lowered deck and the bank.
    /// Pure presentation: it never changes collision or engine state.
    static func walkLift(dx: CGFloat, d: CGFloat, open: Bool) -> CGFloat {
        guard abs(dx) <= crossingHalfWidth + 0.05 else { return 0 }
        if d >= 0.08 && d <= hingeOffset { return hilltopSurface }
        if d > hingeOffset && d < bankOffset {
            guard open else { return 0 }
            return hilltopSurface - (d - hingeOffset) / run * drop
        }
        // Short taper from the deck lip down to the road so the step off the
        // bridge is continuous; walking ground elsewhere is 0.
        if open && d >= bankOffset && d < passageEnd {
            return landingSurface * (passageEnd - d) / (passageEnd - bankOffset)
        }
        return 0
    }
}

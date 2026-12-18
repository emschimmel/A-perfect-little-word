import GameCore

/// Shared visual conventions already used by the outdoor resident figures.
/// These are presentation mappings of snapshot fields, not saved appearance data.
enum WorkerFigureAppearance {
    static let hairHex = "#765343"
    static let interiorAdultScale: Float = 1.35

    static func childScale(for worker: WorkerView) -> Float {
        guard worker.kind == .child else { return 1 }
        return worker.age.map { $0 < 5 } == true ? 0.70 : 0.85
    }

    static func clothingHex(for worker: WorkerView) -> String {
        worker.sex == .female ? "#cb7595" : "#5c88b8"
    }

    static func skinHex(for worker: WorkerView) -> String {
        worker.isTanned ? "#c98e65" : "#f2c9a2"
    }
}

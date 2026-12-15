import GameCore

/// Shared visual conventions already used by the outdoor resident figures.
/// These are presentation mappings of snapshot fields, not saved appearance data.
enum WorkerFigureAppearance {
    static let hairHex = "#765343"

    static func clothingHex(for worker: WorkerView) -> String {
        worker.sex == .female ? "#cb7595" : "#5c88b8"
    }

    static func skinHex(for worker: WorkerView) -> String {
        worker.isTanned ? "#c98e65" : "#f2c9a2"
    }
}

/// SplitMix64: small, deterministic, state is one UInt64 and is saved (AGENTS.md).
public struct SplitMix64: RandomNumberGenerator, Codable, Sendable, Equatable {
    public private(set) var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform Double in 0..<1.
    public mutating func nextUnit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }

    /// Stateless generator for a (seed, a, b) combination, so weather needs no saved state.
    public static func derived(seed: UInt64, _ a: Int, _ b: Int = 0) -> SplitMix64 {
        var g = SplitMix64(seed: seed ^ UInt64(bitPattern: Int64(a)) &* 0xD6E8_FEB8_6659_FD93)
        _ = g.next()
        g = SplitMix64(seed: g.next() ^ UInt64(bitPattern: Int64(b)))
        return g
    }
}

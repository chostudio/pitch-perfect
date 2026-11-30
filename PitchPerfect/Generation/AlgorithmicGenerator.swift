import Foundation

/// Weighted random walk over the scale. Difficulty widens the allowed leaps, shortens notes and
/// lengthens phrases; small steps are more likely than big leaps, and the singer's weak intervals
/// get extra weight. Seeded, so the same seed always produces the same phrases (for tests).
final class AlgorithmicGenerator: TargetGenerator, @unchecked Sendable {
    private let lock = NSLock()
    private var rng: SplitMix64

    init(seed: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        rng = SplitMix64(seed: seed)
    }

    func nextPhrase(_ context: GenerationContext) async -> Phrase {
        lock.withLock { makePhrase(context) }
    }

    private func makePhrase(_ context: GenerationContext) -> Phrase {
        let pool = context.scale.notes(tonic: context.tonic, in: context.range)
        guard !pool.isEmpty else {
            return Phrase(notes: [TargetNote(midi: context.range.lowerBound, duration: context.noteDuration)])
        }

        // Start near where the last phrase ended, or in the comfortable middle of the range.
        let middle = pool[pool.count / 4..<max(pool.count / 4 + 1, pool.count * 3 / 4)]
        var current: Int
        if let last = context.previous?.notes.last?.midi, let nearest = pool.min(by: { abs($0 - last) < abs($1 - last) }) {
            current = nearest
        } else {
            current = middle.randomElement(using: &rng) ?? pool[pool.count / 2]
        }

        var notes = [TargetNote(midi: current, duration: context.noteDuration)]
        while notes.count < context.phraseLength {
            let options = pool.filter { $0 != current && abs($0 - current) <= context.maxLeap }
            guard !options.isEmpty else { break }
            let weights = options.map { option -> Double in
                let interval = abs(option - current)
                var weight = 1 / Double(interval)
                if context.weakIntervals.contains(interval) { weight *= 2.5 }
                return weight
            }
            current = pick(options, weights: weights)
            notes.append(TargetNote(midi: current, duration: context.noteDuration))
        }
        // Avoid repeating the previous phrase exactly.
        if notes.map(\.midi) == context.previous?.notes.map(\.midi), pool.count > 1 {
            let shifted = pool.filter { $0 != notes[0].midi && abs($0 - notes[0].midi) <= context.maxLeap }
            if let replacement = shifted.randomElement(using: &rng) { notes[0].midi = replacement }
        }
        return Phrase(notes: notes, mood: nil)
    }

    private func pick(_ options: [Int], weights: [Double]) -> Int {
        let total = weights.reduce(0, +)
        var roll = Double.random(in: 0..<total, using: &rng)
        for (option, weight) in zip(options, weights) {
            roll -= weight
            if roll < 0 { return option }
        }
        return options[options.count - 1]
    }
}

/// Small, fast, seedable random number generator (Steele, Lea and Flood).
struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

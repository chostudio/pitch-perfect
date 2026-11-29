import Foundation

/// Weighted random walk over the scale. Difficulty widens the allowed leaps, shortens notes and
/// lengthens phrases; weak intervals get extra weight. Seeded, so tests are deterministic.
struct AlgorithmicGenerator: TargetGenerator {
    var seed: UInt64 = 0

    func nextPhrase(_ context: GenerationContext) async -> Phrase {
        // TODO: seeded RNG, interval weights, phrase length from difficulty.
        let start = context.scale.notes(tonic: context.tonic, in: context.range).first ?? context.range.lowerBound
        return Phrase(notes: [TargetNote(midi: start, duration: 1.5)])
    }
}

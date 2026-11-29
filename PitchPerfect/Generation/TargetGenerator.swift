import Foundation

/// One note to sing in Infinite Mode.
struct TargetNote: Sendable, Equatable, Codable {
    var midi: Int
    /// Seconds the note must be held.
    var duration: Double
}

/// A short run of target notes (one note at the easiest level, up to a few-note phrase).
struct Phrase: Sendable, Equatable, Codable {
    var notes: [TargetNote]
}

/// What the generator knows about the singer when it makes the next phrase.
struct GenerationContext: Sendable {
    var range: ClosedRange<Int>
    var scale: Scale
    var tonic: Int
    /// 0...1, raised when the singer is hitting targets and lowered when missing.
    var difficulty: Double
    /// Intervals (in semitones) the singer misses most, to practice more often.
    var weakIntervals: [Int]
}

/// Produces an endless stream of phrases for Infinite Mode. `AlgorithmicGenerator` always works;
/// `FoundationModelGenerator` adds variety on Apple Intelligence devices and falls back to it.
protocol TargetGenerator: Sendable {
    func nextPhrase(_ context: GenerationContext) async -> Phrase
}

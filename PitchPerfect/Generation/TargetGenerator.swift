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
    /// Optional label from the generator ("bright", "calm"), shown in the UI.
    var mood: String?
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
    /// The previous phrase, so the next one can continue from it and avoid repeating it.
    var previous: Phrase?

    /// How difficulty shapes phrases. Shared by both generators and the validator.
    var phraseLength: Int { 1 + Int((difficulty * 4).rounded(.down)) }
    var maxLeap: Int { 2 + Int((difficulty * 7).rounded()) }
    var noteDuration: Double { 1.6 - difficulty * 0.8 }

    /// Scale for a difficulty level: pentatonic (no half steps) first, then the full major scale.
    static func scale(for difficulty: Double) -> Scale {
        difficulty < 0.45 ? .majorPentatonic : .major
    }
}

/// Produces an endless stream of phrases for Infinite Mode. `AlgorithmicGenerator` always works;
/// `FoundationModelGenerator` adds variety on Apple Intelligence devices and falls back to it.
protocol TargetGenerator: Sendable {
    func nextPhrase(_ context: GenerationContext) async -> Phrase
}

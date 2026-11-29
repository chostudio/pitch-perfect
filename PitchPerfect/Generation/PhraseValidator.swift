import Foundation

/// Rejects or repairs generated phrases: every note inside the singer's range and the scale,
/// no leap larger than the difficulty allows, durations within sensible bounds.
struct PhraseValidator: Sendable {
    func validate(_ phrase: Phrase, context: GenerationContext) -> Phrase? {
        // TODO: range, scale membership, max leap, duration clamp.
        phrase.notes.isEmpty ? nil : phrase
    }
}

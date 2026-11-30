import Foundation

/// Rejects generated phrases that break the game's rules: every note inside the singer's range
/// and the scale, no leap larger than the difficulty allows, the right length, sane durations.
struct PhraseValidator: Sendable {
    func validate(_ phrase: Phrase, context: GenerationContext) -> Phrase? {
        guard !phrase.notes.isEmpty, phrase.notes.count <= context.phraseLength + 1 else { return nil }
        let inScale = Set(context.scale.notes(tonic: context.tonic, in: context.range))
        for note in phrase.notes {
            guard inScale.contains(note.midi), (0.3...4).contains(note.duration) else { return nil }
        }
        for (a, b) in zip(phrase.notes, phrase.notes.dropFirst()) where abs(a.midi - b.midi) > context.maxLeap {
            return nil
        }
        return phrase
    }
}

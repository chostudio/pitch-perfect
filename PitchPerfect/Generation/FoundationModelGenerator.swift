import Foundation
import FoundationModels

/// Phrase generation with Apple's on-device Foundation Models. Guided generation fills a
/// `GeneratedPhrase` (scale degrees, beat lengths and a one-word mood), so phrases feel like small
/// melodies rather than random notes. Degrees are mapped onto the singer's scale and range, then
/// checked by `PhraseValidator`; anything invalid, or an unavailable model, falls back to
/// `AlgorithmicGenerator`.
struct FoundationModelGenerator: TargetGenerator {
    var fallback = AlgorithmicGenerator()
    var validator = PhraseValidator()

    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    func nextPhrase(_ context: GenerationContext) async -> Phrase {
        // Single notes need no model.
        guard Self.isAvailable, context.phraseLength >= 3 else { return await fallback.nextPhrase(context) }

        let session = LanguageModelSession(instructions: """
            You write very short melodies for a singing practice game. Use scale degrees, where 1 is \
            the tonic, 2 the next scale note, and so on; 8 is the tonic an octave up and 0 or negative \
            numbers go below the tonic. Melodies should be singable: mostly steps, a few leaps, and a \
            clear ending. Never repeat the previous melody.
            """)
        let maxDegreeLeap = max(1, context.maxLeap / 2)
        // The model tends to write the same tonic-first, "joyful" melody every time, so each
        // request varies the starting degree, the shape and the mood (measured: 3 of 10 phrases
        // were identical without this).
        let startDegree = Int.random(in: 1...5)
        let shape = ["rising", "falling", "arch: up then down", "valley: down then up", "wave: up, down, up"].randomElement()!
        let mood = ["calm", "bright", "sad", "playful", "mysterious", "proud", "gentle", "bold"].randomElement()!
        let avoid = context.previous.map { " Do not reuse these notes in this order: \($0.notes.map(\.midi))." } ?? ""
        let prompt = """
            Write a \(mood) melody of exactly \(context.phraseLength) notes in a \(context.scale.name) scale. \
            Start on scale degree \(startDegree). Shape: \(shape). Largest jump: \(maxDegreeLeap) scale degrees. \
            Beats: 1 is normal, 2 is held long, 0.5 is short.\(avoid)
            """
        do {
            let options = GenerationOptions(samplingMode: .random(probabilityThreshold: 0.9), temperature: 1.0)
            let response = try await session.respond(to: prompt, generating: GeneratedPhrase.self, options: options)
            let phrase = map(response.content, context: context)
            if let valid = validator.validate(phrase, context: context) { return valid }
        } catch {
            // Fall through to the algorithmic generator.
        }
        return await fallback.nextPhrase(context)
    }

    /// Scale degrees to MIDI notes, transposed by octaves until the phrase sits in the range.
    func map(_ generated: GeneratedPhrase, context: GenerationContext) -> Phrase {
        let steps = context.scale.steps
        var notes: [TargetNote] = []
        for (index, degree) in generated.degrees.enumerated() {
            let zeroBased = degree - 1
            let octave = Int((Double(zeroBased) / Double(steps.count)).rounded(.down))
            let step = steps[((zeroBased % steps.count) + steps.count) % steps.count]
            let midi = context.tonic + octave * 12 + step
            let beats = index < generated.beats.count ? generated.beats[index] : 1
            notes.append(TargetNote(midi: midi, duration: min(max(beats, 0.5), 2) * context.noteDuration))
        }
        var phrase = Phrase(notes: notes, mood: generated.mood)
        // Shift by octaves into the singer's range if possible.
        for _ in 0..<3 {
            guard let low = phrase.notes.map(\.midi).min(), let high = phrase.notes.map(\.midi).max() else { break }
            if low < context.range.lowerBound, high + 12 <= context.range.upperBound {
                phrase.notes = phrase.notes.map { TargetNote(midi: $0.midi + 12, duration: $0.duration) }
            } else if high > context.range.upperBound, low - 12 >= context.range.lowerBound {
                phrase.notes = phrase.notes.map { TargetNote(midi: $0.midi - 12, duration: $0.duration) }
            } else {
                break
            }
        }
        return phrase
    }
}

@Generable
struct GeneratedPhrase {
    @Guide(description: "Scale degrees of the melody, one per note; 1 is the tonic")
    var degrees: [Int]
    @Guide(description: "Length of each note in beats (0.5, 1 or 2), one per note")
    var beats: [Double]
    @Guide(description: "One word describing the melody's mood")
    var mood: String
}

import Foundation

/// Phrase generation with Apple's on-device Foundation Models: guided generation into a
/// `@Generable` phrase (scale degrees and beat lengths, plus a short mood label), so phrases feel
/// musical rather than random. Output goes through `PhraseValidator`; anything invalid, or an
/// unavailable model, falls back to `AlgorithmicGenerator`.
struct FoundationModelGenerator: TargetGenerator {
    var fallback = AlgorithmicGenerator()

    func nextPhrase(_ context: GenerationContext) async -> Phrase {
        // TODO: check SystemLanguageModel.default.availability, prompt with range/scale/difficulty.
        await fallback.nextPhrase(context)
    }
}

import XCTest
@testable import PitchPerfect

/// Generated phrases stay in range and scale, respect the leap limit, and are reproducible by seed.
final class AlgorithmicGeneratorTests: XCTestCase {
    private func context(difficulty: Double, previous: Phrase? = nil) -> GenerationContext {
        GenerationContext(range: 48...67, scale: GenerationContext.scale(for: difficulty), tonic: 48,
                          difficulty: difficulty, weakIntervals: [], previous: previous)
    }

    func testRulesHoldAcrossDifficulties() async {
        let generator = AlgorithmicGenerator(seed: 42)
        let validator = PhraseValidator()
        for step in 0...10 {
            let ctx = context(difficulty: Double(step) / 10)
            for _ in 0..<50 {
                let phrase = await generator.nextPhrase(ctx)
                XCTAssertNotNil(validator.validate(phrase, context: ctx), "invalid phrase \(phrase.notes.map(\.midi))")
                XCTAssertEqual(phrase.notes.count, ctx.phraseLength)
            }
        }
    }

    func testSameSeedSamePhrases() async {
        let a = AlgorithmicGenerator(seed: 9), b = AlgorithmicGenerator(seed: 9)
        for _ in 0..<10 {
            let pa = await a.nextPhrase(context(difficulty: 0.7))
            let pb = await b.nextPhrase(context(difficulty: 0.7))
            XCTAssertEqual(pa, pb)
        }
    }

    func testDifficultyShapesPhrases() {
        XCTAssertEqual(context(difficulty: 0).phraseLength, 1)
        XCTAssertEqual(context(difficulty: 1).phraseLength, 5)
        XCTAssertLessThan(context(difficulty: 1).noteDuration, context(difficulty: 0).noteDuration)
        XCTAssertEqual(GenerationContext.scale(for: 0.1), .majorPentatonic)
    }

    func testValidatorRejectsOutOfScaleAndBigLeaps() {
        let ctx = context(difficulty: 0.5)
        XCTAssertNil(PhraseValidator().validate(Phrase(notes: [TargetNote(midi: 49, duration: 1)]), context: ctx))
        let leap = Phrase(notes: [TargetNote(midi: 48, duration: 1), TargetNote(midi: 67, duration: 1)])
        XCTAssertNil(PhraseValidator().validate(leap, context: ctx))
    }

    func testFoundationModelMappingFitsRange() {
        let ctx = GenerationContext(range: 55...72, scale: .major, tonic: 48, difficulty: 0.5, weakIntervals: [], previous: nil)
        let generated = GeneratedPhrase(degrees: [1, 2, 3, 5], beats: [1, 1, 0.5, 2], mood: "bright")
        let phrase = FoundationModelGenerator().map(generated, context: ctx)
        XCTAssertEqual(phrase.notes.map(\.midi), [60, 62, 64, 67]) // shifted up an octave into range
    }
}

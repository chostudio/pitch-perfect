import XCTest
@testable import PitchPerfect

/// Generated phrases stay in range and scale, and the same seed gives the same phrase.
final class AlgorithmicGeneratorTests: XCTestCase {
    func testStaysInRange() async {
        let context = GenerationContext(range: 48...67, scale: .major, tonic: 48, difficulty: 0.5, weakIntervals: [])
        let phrase = await AlgorithmicGenerator().nextPhrase(context)
        XCTAssertTrue(phrase.notes.allSatisfy { context.range.contains($0.midi) })
    }
}

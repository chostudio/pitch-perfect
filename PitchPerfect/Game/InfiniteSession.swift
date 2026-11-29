import Foundation
import Observation

/// Infinite Mode game loop: asks the generator for phrases, plays each target as a reference tone,
/// judges the singing, keeps score and lives, and adapts difficulty to recent accuracy.
@MainActor
@Observable
final class InfiniteSession {
    private(set) var score = 0
    private(set) var lives = 3
    private(set) var currentPhrase: Phrase?
    private(set) var difficulty = 0.2

    let generator: any TargetGenerator

    init(generator: any TargetGenerator = FoundationModelGenerator()) {
        self.generator = generator
    }

    func start() async {
        // TODO: loop: next phrase -> play reference -> judge each note -> update score/lives/difficulty.
    }

    func stop() {}
}

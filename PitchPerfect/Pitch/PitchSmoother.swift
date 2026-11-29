import Foundation

/// Cleans the raw estimate stream: drops low-confidence frames, median filters over a few frames,
/// and rejects sudden octave jumps (a common detector error) unless they persist.
struct PitchSmoother: Sendable {
    var minimumConfidence = 0.5
    var windowSize = 5

    mutating func smooth(_ estimate: PitchEstimate) -> PitchEstimate {
        // TODO: ring buffer median plus octave-jump guard.
        estimate
    }
}

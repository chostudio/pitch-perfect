import Foundation

/// Decides whether the singer is on the current target: within `toleranceCents` for at least
/// `holdFraction` of the note's duration. Reports progress so the UI can fill the note bar.
struct HitJudge: Sendable {
    var toleranceCents: Double = 50
    var holdFraction: Double = 0.6

    enum Result: Sendable, Equatable { case inProgress(Double), hit, miss }

    mutating func feed(_ estimate: PitchEstimate, target: TargetNote, elapsed: Double) -> Result {
        // TODO: accumulate in-tune time; return hit/miss when the note's time is up.
        .inProgress(0)
    }
}

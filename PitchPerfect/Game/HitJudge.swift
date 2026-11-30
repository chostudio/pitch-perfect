import Foundation

/// Decides whether the singer hit one target note: in tune (within `toleranceCents`, octave
/// shifts allowed) for at least `holdFraction` of the note's duration, inside a window that gives
/// a short reaction time. Also collects the cents error for statistics.
struct HitJudge: Sendable {
    var toleranceCents: Double = 50
    var holdFraction: Double = 0.6
    /// Accept the right note in the wrong octave (common for beginners, and not the skill we train).
    var allowOctaveShift = true

    enum Result: Sendable, Equatable {
        /// Fraction (0...1) of the required in-tune time so far.
        case inProgress(Double)
        case hit
        case miss
    }

    private(set) var inTuneTime: Double = 0
    private(set) var centsErrors: [Double] = []
    private var lastTime: TimeInterval?

    init(toleranceCents: Double = 50, holdFraction: Double = 0.6, allowOctaveShift: Bool = true) {
        self.toleranceCents = toleranceCents
        self.holdFraction = holdFraction
        self.allowOctaveShift = allowOctaveShift
    }

    /// Signed cents from the target, folding octaves if allowed.
    func error(midi: Double, target: Int) -> Double {
        var difference = (midi - Double(target)) * 100
        if allowOctaveShift {
            difference = difference.truncatingRemainder(dividingBy: 1200)
            if difference > 600 { difference -= 1200 }
            if difference < -600 { difference += 1200 }
        }
        return difference
    }

    /// Feeds one reading. `elapsed` is the time since the note's window opened; the window lasts
    /// the note's duration plus `reaction` seconds.
    mutating func feed(_ estimate: PitchEstimate, target: TargetNote, elapsed: Double, reaction: Double = 0.5) -> Result {
        let dt = lastTime.map { min(max(estimate.time - $0, 0), 0.1) } ?? 0
        lastTime = estimate.time
        if let midi = estimate.midi {
            let cents = error(midi: midi, target: target.midi)
            if abs(cents) <= toleranceCents { inTuneTime += dt }
            if abs(cents) < 300 { centsErrors.append(abs(cents)) }
        }
        let needed = target.duration * holdFraction
        if inTuneTime >= needed { return .hit }
        if elapsed >= target.duration + reaction { return .miss }
        return .inProgress(min(1, inTuneTime / needed))
    }

    var medianCentsError: Double? {
        guard !centsErrors.isEmpty else { return nil }
        let sorted = centsErrors.sorted()
        return sorted[sorted.count / 2]
    }
}

import Foundation

/// Cleans the raw estimate stream: drops low-confidence frames and rejects sudden octave jumps
/// (a common detector error) unless they persist for a few frames.
///
/// A median window and a dropout hold are available but off by default: measured on 40 sung
/// excerpts with ground-truth pitch (vocadito), a 5-frame median plus 3-frame hold cut accuracy
/// from 89% to 70% for YIN and 91% to 78% for CREPE, because they lag behind vibrato and slides.
struct PitchSmoother: Sendable {
    var minimumConfidence = 0.85
    var windowSize = 1
    var octaveConfirmFrames = 3
    var holdFrames = 0

    private var recent: [Double] = []
    private var pendingJump: [Double] = []
    private var missing = 0

    init(minimumConfidence: Double = 0.85) {
        self.minimumConfidence = minimumConfidence
    }

    mutating func reset() {
        recent.removeAll()
        pendingJump.removeAll()
        missing = 0
    }

    mutating func smooth(_ estimate: PitchEstimate) -> PitchEstimate {
        guard let midi = estimate.midi, estimate.confidence >= minimumConfidence else {
            missing += 1
            if missing > holdFrames { recent.removeAll(); pendingJump.removeAll() }
            let held = missing <= holdFrames ? recent.last.map { Note.hz(fromMidi: $0) } : nil
            return PitchEstimate(hz: held, confidence: estimate.confidence, time: estimate.time)
        }
        missing = 0

        if let reference = median(recent), abs(abs(midi - reference) - 12) < 0.8 {
            // Looks like an octave error: only accept it if it keeps happening.
            pendingJump.append(midi)
            if pendingJump.count < octaveConfirmFrames {
                return PitchEstimate(hz: Note.hz(fromMidi: reference), confidence: estimate.confidence, time: estimate.time)
            }
            recent = pendingJump
            pendingJump.removeAll()
        } else {
            pendingJump.removeAll()
            recent.append(midi)
            if recent.count > windowSize { recent.removeFirst(recent.count - windowSize) }
        }
        let value = median(recent) ?? midi
        return PitchEstimate(hz: Note.hz(fromMidi: value), confidence: estimate.confidence, time: estimate.time)
    }

    private func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 0 ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }
}

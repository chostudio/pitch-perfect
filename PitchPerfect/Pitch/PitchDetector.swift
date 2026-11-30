import Foundation

/// A window of mono mic samples at `sampleRate`.
struct AudioFrame: Sendable {
    var samples: [Float]
    var sampleRate: Double
}

/// One pitch reading. `hz` is nil when there is no voiced pitch (silence, breath, noise).
struct PitchEstimate: Sendable, Equatable {
    var hz: Double?
    /// 0...1, how voiced and stable the frame is.
    var confidence: Double
    var time: TimeInterval

    /// Fractional MIDI note, for drawing and judging.
    var midi: Double? { hz.map(Note.midi(fromHz:)) }
}

/// Turns one audio frame into a pitch estimate. Implementations: `YINPitchDetector` (classic DSP,
/// no model) and `MLPitchDetector` (Core ML CREPE-tiny, when the converted model is bundled).
protocol PitchDetector: Sendable {
    /// Seconds of the newest audio each detection needs.
    var windowSeconds: Double { get }
    /// Readings below this confidence are treated as unvoiced. Tuned on the vocadito dataset
    /// (see README: Accuracy), where it balances pitch accuracy against false alarms in silence.
    var minimumConfidence: Double { get }
    func detect(_ frame: AudioFrame, time: TimeInterval) -> PitchEstimate
}

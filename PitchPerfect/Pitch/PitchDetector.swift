import Foundation

/// One pitch reading. `hz` is nil when there is no voiced pitch (silence, breath, noise).
struct PitchEstimate: Sendable, Equatable {
    var hz: Double?
    /// 0...1, how voiced and stable the frame is.
    var confidence: Double
    var hostTime: UInt64
}

/// Turns one audio frame into a pitch estimate. Implementations: `YINPitchDetector` (classic DSP,
/// no model) and `MLPitchDetector` (Core ML CREPE-tiny or SwiftF0).
protocol PitchDetector: Sendable {
    func detect(_ frame: AudioFrame) -> PitchEstimate
}

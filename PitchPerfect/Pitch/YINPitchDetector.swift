import Accelerate

/// The YIN algorithm (de Cheveigne and Kawahara, 2002) with vDSP: difference function,
/// cumulative mean normalization, absolute threshold, parabolic interpolation.
/// Baseline detector and the oracle the ML detector is tested against.
struct YINPitchDetector: PitchDetector {
    var threshold: Float = 0.12
    /// Search range covering low male hums to high soprano.
    var minHz: Double = 65
    var maxHz: Double = 1100

    func detect(_ frame: AudioFrame) -> PitchEstimate {
        // TODO: implement YIN.
        PitchEstimate(hz: nil, confidence: 0, hostTime: frame.hostTime)
    }
}

import CoreML

/// Pitch from a Core ML f0 model (CREPE-tiny or SwiftF0, converted with Tools/convert_pitch_model.py).
/// Handles breathy and hummed voices better than YIN. The model outputs a 360-bin pitch salience
/// (CREPE) that is decoded with a local weighted average around the peak.
struct MLPitchDetector: PitchDetector {
    func detect(_ frame: AudioFrame) -> PitchEstimate {
        // TODO: load PitchModel.mlmodelc, run on 1024 normalized samples, decode bins to Hz.
        PitchEstimate(hz: nil, confidence: 0, hostTime: frame.hostTime)
    }
}

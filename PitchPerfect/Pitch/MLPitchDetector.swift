import CoreML
import Accelerate

/// Pitch from the CREPE-tiny model converted to Core ML (see Tools/convert_pitch_model.py).
/// Handles breathy and hummed voices better than YIN.
///
/// CREPE takes 1024 samples at 16 kHz (normalized to zero mean, unit variance) and outputs a
/// 360-bin pitch salience in 20-cent steps; the pitch is a weighted average around the peak.
/// The initializer fails when the model is not in the bundle, and the app uses YIN instead.
final class MLPitchDetector: PitchDetector, @unchecked Sendable {
    private let model: MLModel
    private let inputName: String
    private let outputName: String
    private let lock = NSLock()
    /// CREPE looks at 1024 samples at 16 kHz.
    var windowSeconds: Double { 1024.0 / 16_000 }
    /// Voicing threshold tuned on vocadito (89.6% accuracy, 12.8% false alarms in silence).
    var minimumConfidence: Double { 0.65 }

    convenience init?(bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: "PitchModel", withExtension: "mlmodelc") else { return nil }
        self.init(compiledModelURL: url)
    }

    init?(compiledModelURL url: URL) {
        guard let model = try? MLModel(contentsOf: url),
              let input = model.modelDescription.inputDescriptionsByName.keys.first,
              let output = model.modelDescription.outputDescriptionsByName.keys.first else { return nil }
        self.model = model
        self.inputName = input
        self.outputName = output
    }

    func detect(_ frame: AudioFrame, time: TimeInterval) -> PitchEstimate {
        var samples = Self.resample(frame.samples, from: frame.sampleRate, to: 16_000, count: 1024)
        var mean: Float = 0, std: Float = 0
        vDSP_normalize(samples, 1, &samples, 1, &mean, &std, vDSP_Length(samples.count))
        guard std > 1e-4,
              let array = try? MLMultiArray(shape: [1, 1024], dataType: .float32) else {
            return PitchEstimate(hz: nil, confidence: 0, time: time)
        }
        for (i, value) in samples.enumerated() { array[i] = NSNumber(value: value) }

        let output: MLMultiArray? = lock.withLock {
            let provider = try? MLDictionaryFeatureProvider(dictionary: [inputName: array])
            return provider.flatMap { try? model.prediction(from: $0) }?.featureValue(for: outputName)?.multiArrayValue
        }
        guard let output, output.count >= 360 else { return PitchEstimate(hz: nil, confidence: 0, time: time) }

        var peak = 0
        var peakValue: Float = 0
        for i in 0..<360 where output[i].floatValue > peakValue {
            peakValue = output[i].floatValue
            peak = i
        }
        let lo = max(0, peak - 4), hi = min(359, peak + 4)
        var weighted: Float = 0, total: Float = 0
        for i in lo...hi {
            let w = output[i].floatValue
            weighted += w * (1997.3794 + 20 * Float(i))
            total += w
        }
        guard total > 0 else { return PitchEstimate(hz: nil, confidence: 0, time: time) }
        let cents = Double(weighted / total)
        let hz = 10 * pow(2, cents / 1200)
        return PitchEstimate(hz: hz, confidence: Double(peakValue), time: time)
    }

    /// Linear-interpolation resample of the newest audio to `count` samples at `target` Hz.
    static func resample(_ samples: [Float], from source: Double, to target: Double, count: Int) -> [Float] {
        let ratio = source / target
        let needed = Int(Double(count) * ratio)
        let start = max(0, samples.count - needed)
        var out = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let position = Double(start) + Double(i) * ratio
            let index = Int(position)
            let fraction = Float(position - Double(index))
            let a = samples[min(index, samples.count - 1)]
            let b = samples[min(index + 1, samples.count - 1)]
            out[i] = a + (b - a) * fraction
        }
        return out
    }
}

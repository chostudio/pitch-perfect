import Accelerate

/// The YIN algorithm (de Cheveigne and Kawahara, 2002) with vDSP: difference function,
/// cumulative mean normalized difference, absolute threshold, parabolic interpolation.
/// Baseline detector and the oracle the ML detector is tested against.
struct YINPitchDetector: PitchDetector {
    var threshold: Float = 0.12
    /// Search range covering low male hums to high soprano.
    var minHz: Double = 65
    var maxHz: Double = 1100
    /// Frames quieter than this RMS are treated as silence.
    var silenceRMS: Float = 0.004
    /// Two periods of the lowest pitch (65 Hz).
    var windowSeconds: Double { 0.046 }
    var minimumConfidence: Double { 0.85 }

    func detect(_ frame: AudioFrame, time: TimeInterval) -> PitchEstimate {
        let x = frame.samples
        let sr = frame.sampleRate
        let window = x.count / 2
        let tauMin = max(2, Int(sr / maxHz))
        let tauMax = min(Int(sr / minHz), window - 1)
        guard tauMax > tauMin + 2 else { return PitchEstimate(hz: nil, confidence: 0, time: time) }

        var rms: Float = 0
        vDSP_rmsqv(x, 1, &rms, vDSP_Length(x.count))
        guard rms >= silenceRMS else { return PitchEstimate(hz: nil, confidence: 0, time: time) }

        // Difference function d(tau) = sum (x[j] - x[j + tau])^2 over the window.
        var d = [Float](repeating: 0, count: tauMax + 1)
        x.withUnsafeBufferPointer { buffer in
            let base = buffer.baseAddress!
            for tau in 1...tauMax {
                vDSP_distancesq(base, 1, base + tau, 1, &d[tau], vDSP_Length(window))
            }
        }

        // Cumulative mean normalized difference.
        var cmnd = [Float](repeating: 1, count: tauMax + 1)
        var running: Float = 0
        for tau in 1...tauMax {
            running += d[tau]
            cmnd[tau] = running > 0 ? d[tau] * Float(tau) / running : 1
        }

        // First dip under the threshold, walked down to its local minimum.
        var best = -1
        var tau = tauMin
        while tau <= tauMax {
            if cmnd[tau] < threshold {
                while tau + 1 <= tauMax, cmnd[tau + 1] < cmnd[tau] { tau += 1 }
                best = tau
                break
            }
            tau += 1
        }
        if best < 0 {
            // No clear period: take the global minimum but report low confidence.
            var minValue: Float = 0
            var minIndex: vDSP_Length = 0
            cmnd.withUnsafeBufferPointer { buffer in
                vDSP_minvi(buffer.baseAddress! + tauMin, 1, &minValue, &minIndex, vDSP_Length(tauMax - tauMin + 1))
            }
            best = tauMin + Int(minIndex)
        }

        // Parabolic interpolation for sub-sample accuracy.
        var refined = Double(best)
        if best > 1, best < tauMax {
            let a = cmnd[best - 1], b = cmnd[best], c = cmnd[best + 1]
            let denominator = a + c - 2 * b
            if abs(denominator) > 1e-9 { refined += Double((a - c) / (2 * denominator)) }
        }

        let confidence = Double(max(0, min(1, 1 - cmnd[best])))
        let hz = sr / refined
        guard hz >= minHz * 0.95, hz <= maxHz * 1.05 else { return PitchEstimate(hz: nil, confidence: 0, time: time) }
        return PitchEstimate(hz: hz, confidence: confidence, time: time)
    }
}

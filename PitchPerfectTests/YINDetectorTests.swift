import XCTest
@testable import PitchPerfect

/// YIN against synthetic tones across the vocal range.
final class YINDetectorTests: XCTestCase {
    private let detector = YINPitchDetector()
    private let sampleRate = 48_000.0

    private func tone(_ hz: Double, harmonics: Bool = false, count: Int = 2208) -> AudioFrame {
        let samples = (0..<count).map { i -> Float in
            let t = Double(i) / sampleRate
            var s = sin(2 * .pi * hz * t)
            if harmonics { s += 0.6 * sin(4 * .pi * hz * t) + 0.3 * sin(6 * .pi * hz * t) }
            return Float(0.3 * s)
        }
        return AudioFrame(samples: samples, sampleRate: sampleRate)
    }

    func testSinesWithinFiveCents() {
        for hz in [82.4, 110, 220, 261.6, 440, 880] {
            let estimate = detector.detect(tone(hz), time: 0)
            let found = try! XCTUnwrap(estimate.hz, "no pitch for \(hz)")
            XCTAssertEqual(1200 * log2(found / hz), 0, accuracy: 5, "at \(hz) Hz")
            XCTAssertGreaterThan(estimate.confidence, 0.8)
        }
    }

    func testHarmonicVoiceLikeTone() {
        let estimate = detector.detect(tone(196, harmonics: true), time: 0)
        let found = try! XCTUnwrap(estimate.hz)
        XCTAssertEqual(1200 * log2(found / 196), 0, accuracy: 5)
    }

    func testSilenceIsUnvoiced() {
        let silence = AudioFrame(samples: [Float](repeating: 0, count: 2208), sampleRate: sampleRate)
        XCTAssertNil(detector.detect(silence, time: 0).hz)
    }

    func testNoiseIsLowConfidence() {
        var rng = SplitMix64(seed: 7)
        let noise = (0..<2208).map { _ in Float.random(in: -0.3...0.3, using: &rng) }
        let estimate = detector.detect(AudioFrame(samples: noise, sampleRate: sampleRate), time: 0)
        XCTAssertLessThan(estimate.confidence, 0.6)
    }

    func testResampleKeepsPitch() {
        let frame = tone(220, count: 4000)
        let resampled = MLPitchDetector.resample(frame.samples, from: sampleRate, to: 16_000, count: 1024)
        let estimate = detector.detect(AudioFrame(samples: resampled, sampleRate: 16_000), time: 0)
        let found = try! XCTUnwrap(estimate.hz)
        XCTAssertEqual(1200 * log2(found / 220), 0, accuracy: 10)
    }
}

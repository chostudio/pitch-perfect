import XCTest
@testable import PitchPerfect

/// Hit judging and smoothing.
final class GameLogicTests: XCTestCase {
    private func reading(_ midi: Double?, at time: TimeInterval, confidence: Double = 0.9) -> PitchEstimate {
        PitchEstimate(hz: midi.map { Note.hz(fromMidi: $0) }, confidence: confidence, time: time)
    }

    func testHoldingTheNoteHits() {
        var judge = HitJudge()
        let target = TargetNote(midi: 60, duration: 1.0)
        var result = HitJudge.Result.inProgress(0)
        var t = 0.0
        while t < 2, case .inProgress = result {
            result = judge.feed(reading(60.2, at: t), target: target, elapsed: t)
            t += 0.016
        }
        XCTAssertEqual(result, .hit)
        XCTAssertEqual(t, 0.6, accuracy: 0.05)
    }

    func testWrongNoteMisses() {
        var judge = HitJudge()
        let target = TargetNote(midi: 60, duration: 1.0)
        var result = HitJudge.Result.inProgress(0)
        var t = 0.0
        while t < 3, case .inProgress = result {
            result = judge.feed(reading(62, at: t), target: target, elapsed: t)
            t += 0.016
        }
        XCTAssertEqual(result, .miss)
    }

    func testOctaveShiftAllowedOnlyWhenEnabled() {
        XCTAssertEqual(HitJudge(allowOctaveShift: true).error(midi: 48.1, target: 60), 10, accuracy: 1e-6)
        XCTAssertEqual(HitJudge(allowOctaveShift: false).error(midi: 48, target: 60), -1200, accuracy: 1e-6)
    }

    func testSmootherRejectsOneFrameOctaveJump() {
        var smoother = PitchSmoother()
        for i in 0..<5 { _ = smoother.smooth(reading(57, at: Double(i) * 0.016)) }
        let glitch = smoother.smooth(reading(69, at: 0.1))
        XCTAssertEqual(glitch.midi!, 57, accuracy: 0.01)
        // A real octave change that persists is accepted.
        _ = smoother.smooth(reading(69, at: 0.12))
        let accepted = smoother.smooth(reading(69, at: 0.14))
        XCTAssertEqual(accepted.midi!, 69, accuracy: 0.01)
    }

    func testSmootherDropsLowConfidenceAfterHold() {
        var smoother = PitchSmoother()
        smoother.holdFrames = 3
        _ = smoother.smooth(reading(60, at: 0))
        XCTAssertNotNil(smoother.smooth(reading(nil, at: 0.016)).hz) // brief dropout keeps the pitch
        for i in 2..<6 { _ = smoother.smooth(reading(nil, at: Double(i) * 0.016)) }
        XCTAssertNil(smoother.smooth(reading(nil, at: 0.1)).hz)
    }

    func testRangeFinderPercentiles() {
        var samples = (0..<100).map { 50 + Double($0) / 20 } // 50...54.95
        samples.append(80) // one squeak
        XCTAssertEqual(RangeFinderView.range(from: samples), 50...55)
    }
}

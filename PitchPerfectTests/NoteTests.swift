import XCTest
@testable import PitchPerfect

/// Pitch math round trips and naming.
final class NoteTests: XCTestCase {
    func testA4() {
        XCTAssertEqual(Note.midi(fromHz: 440), 69, accuracy: 1e-9)
        XCTAssertEqual(Note.name(midi: 69), "A4")
        XCTAssertEqual(Note.name(midi: 60), "C4")
        XCTAssertEqual(Note.name(midi: 47), "B2")
        XCTAssertEqual(Note.solfege(midi: 67), "Sol")
    }

    func testCentsOff() {
        XCTAssertEqual(Note.centsOff(hz: Note.hz(fromMidi: 69.25)), 25, accuracy: 1e-6)
        XCTAssertEqual(Note.centsOff(hz: Note.hz(fromMidi: 68.8)), -20, accuracy: 1e-6)
    }

    func testScaleNotes() {
        XCTAssertEqual(Scale.major.notes(tonic: 60, in: 60...72), [60, 62, 64, 65, 67, 69, 71, 72])
        XCTAssertEqual(Scale.majorPentatonic.notes(tonic: 48, in: 48...60), [48, 50, 52, 55, 57, 60])
    }
}

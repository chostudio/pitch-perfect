import XCTest
@testable import PitchPerfect

/// Pitch math round trips and naming.
final class NoteTests: XCTestCase {
    func testA4() {
        XCTAssertEqual(Note.midi(fromHz: 440), 69, accuracy: 1e-9)
        XCTAssertEqual(Note.name(midi: 69), "A4")
        XCTAssertEqual(Note.name(midi: 60), "C4")
    }

    func testCentsOff() {
        XCTAssertEqual(Note.centsOff(hz: Note.hz(fromMidi: 69.25)), 25, accuracy: 1e-6)
    }
}

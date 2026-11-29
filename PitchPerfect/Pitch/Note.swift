import Foundation

/// Pitch math: frequency, MIDI note number and cents, with note names. A4 = 440 Hz = MIDI 69.
enum Note {
    static let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

    /// Fractional MIDI number for a frequency (69.5 is a quarter tone above A4).
    static func midi(fromHz hz: Double) -> Double {
        69 + 12 * log2(hz / 440)
    }

    static func hz(fromMidi midi: Double) -> Double {
        440 * pow(2, (midi - 69) / 12)
    }

    /// Cents from the nearest equal-tempered note, in -50..<50.
    static func centsOff(hz: Double) -> Double {
        let m = midi(fromHz: hz)
        return (m - m.rounded()) * 100
    }

    /// Name with octave, for example 57 -> "A3".
    static func name(midi: Int) -> String {
        let index = ((midi % 12) + 12) % 12
        return "\(names[index])\(midi / 12 - 1)"
    }
}

import Foundation

/// A musical scale as semitone steps from its tonic.
struct Scale: Sendable, Equatable {
    var name: String
    var steps: [Int]

    static let major = Scale(name: "Major", steps: [0, 2, 4, 5, 7, 9, 11])
    static let minorPentatonic = Scale(name: "Minor Pentatonic", steps: [0, 3, 5, 7, 10])
    static let majorPentatonic = Scale(name: "Major Pentatonic", steps: [0, 2, 4, 7, 9])

    /// Every MIDI note of this scale (rooted at `tonic`) within `range`.
    func notes(tonic: Int, in range: ClosedRange<Int>) -> [Int] {
        range.filter { steps.contains((($0 - tonic) % 12 + 12) % 12) }
    }
}

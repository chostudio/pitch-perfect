import Foundation
import SwiftData

/// The singer's comfortable range, found with Range Finder.
@Model
final class VoiceRange {
    var lowestMidi: Int
    var highestMidi: Int
    var measuredAt: Date

    init(lowestMidi: Int, highestMidi: Int, measuredAt: Date = .now) {
        self.lowestMidi = lowestMidi
        self.highestMidi = highestMidi
        self.measuredAt = measuredAt
    }
}

/// One Infinite Mode run.
@Model
final class SessionRecord {
    var date: Date
    var score: Int
    var medianCentsError: Double

    init(date: Date = .now, score: Int, medianCentsError: Double) {
        self.date = date
        self.score = score
        self.medianCentsError = medianCentsError
    }
}

/// Hit rate per interval size, used to weight practice toward weak intervals.
@Model
final class IntervalStats {
    var semitones: Int
    var attempts: Int = 0
    var hits: Int = 0

    init(semitones: Int) {
        self.semitones = semitones
    }
}

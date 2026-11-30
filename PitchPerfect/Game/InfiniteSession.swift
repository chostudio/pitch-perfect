import Foundation
import Observation

/// Infinite Mode game loop:
/// 1. ask the generator for a phrase (the next one is prefetched while you sing);
/// 2. play it as reference tones (the mic is muted so the speaker isn't scored);
/// 3. judge each note as you sing it back;
/// 4. update score, lives and difficulty, and repeat until the lives run out.
@MainActor
@Observable
final class InfiniteSession {
    enum Phase: Equatable {
        case ready
        case listening
        case singing(noteIndex: Int)
        case result(hit: Bool)
        case gameOver
    }

    private(set) var phase: Phase = .ready
    private(set) var score = 0
    private(set) var streak = 0
    private(set) var lives = 3
    private(set) var difficulty = 0.1
    private(set) var currentPhrase: Phrase?
    /// Progress (0...1) toward holding the current note long enough.
    private(set) var noteProgress = 0.0
    /// Hit or miss for each note of the current phrase so far.
    private(set) var noteResults: [Bool] = []
    private(set) var medianCentsError: Double?
    private(set) var usesFoundationModel = FoundationModelGenerator.isAvailable

    @ObservationIgnored private let monitor: PitchMonitor
    @ObservationIgnored private let generator: any TargetGenerator
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var allErrors: [Double] = []
    /// Per interval size: (attempts, hits), saved to `IntervalStats` at the end.
    @ObservationIgnored private(set) var intervalResults: [Int: (attempts: Int, hits: Int)] = [:]
    @ObservationIgnored var range: ClosedRange<Int> = 48...67
    @ObservationIgnored var weakIntervals: [Int] = []
    /// Called once when the run ends, to persist it.
    @ObservationIgnored var onGameOver: ((InfiniteSession) -> Void)?

    init(monitor: PitchMonitor, generator: any TargetGenerator = FoundationModelGenerator()) {
        self.monitor = monitor
        self.generator = generator
    }

    func start() {
        loop?.cancel()
        score = 0; streak = 0; lives = 3; difficulty = 0.1
        allErrors.removeAll(); intervalResults.removeAll()
        currentPhrase = nil
        loop = Task { await run() }
    }

    func stop() {
        loop?.cancel()
        loop = nil
        monitor.audio.cue.stop()
        monitor.isMuted = false
    }

    private func context(previous: Phrase?) -> GenerationContext {
        // Tonic: the lowest scale root in the bottom part of the range.
        let tonic = range.lowerBound + 2
        return GenerationContext(range: range, scale: GenerationContext.scale(for: difficulty), tonic: tonic,
                                 difficulty: difficulty, weakIntervals: weakIntervals, previous: previous)
    }

    private func run() async {
        var next: Task<Phrase, Never>? = nil
        while !Task.isCancelled, lives > 0 {
            let phrase: Phrase
            if let next {
                phrase = await next.value
            } else {
                phrase = await generator.nextPhrase(context(previous: currentPhrase))
            }
            guard !Task.isCancelled else { return }
            currentPhrase = phrase
            noteResults = []

            // 1. Listen.
            phase = .listening
            monitor.isMuted = true
            await monitor.audio.cue.play(phrase.notes.map { ($0.midi, min($0.duration, 1.0)) })
            try? await Task.sleep(for: .milliseconds(250))
            monitor.isMuted = false
            guard !Task.isCancelled else { return }

            // Prefetch the next phrase while the singer works on this one.
            let generator = generator
            let upcoming = context(previous: phrase)
            next = Task { await generator.nextPhrase(upcoming) }

            // 2. Sing it back, note by note.
            var allHit = true
            for (index, note) in phrase.notes.enumerated() {
                phase = .singing(noteIndex: index)
                let hit = await judge(note)
                guard !Task.isCancelled else { return }
                noteResults.append(hit)
                if index > 0 {
                    let interval = abs(note.midi - phrase.notes[index - 1].midi)
                    var entry = intervalResults[interval] ?? (0, 0)
                    entry.attempts += 1
                    if hit { entry.hits += 1 }
                    intervalResults[interval] = entry
                }
                if !hit { allHit = false; break }
            }

            // 3. Score.
            if allHit {
                streak += 1
                score += phrase.notes.count * 10 * (1 + Int(difficulty * 4)) + streak * 5
                difficulty = min(1, difficulty + 0.08)
            } else {
                streak = 0
                lives -= 1
                difficulty = max(0, difficulty - 0.1)
            }
            medianCentsError = Self.median(allErrors)
            phase = .result(hit: allHit)
            try? await Task.sleep(for: .milliseconds(900))
        }
        next?.cancel()
        guard !Task.isCancelled else { return }
        phase = .gameOver
        onGameOver?(self)
    }

    /// Watches the live pitch for one note's window and returns whether it was hit.
    private func judge(_ note: TargetNote) async -> Bool {
        var judge = HitJudge(allowOctaveShift: difficulty < 0.6)
        let opened = Date()
        noteProgress = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(16))
            guard let reading = monitor.current else { continue }
            switch judge.feed(reading, target: note, elapsed: Date().timeIntervalSince(opened)) {
            case .inProgress(let progress):
                noteProgress = progress
            case .hit:
                noteProgress = 1
                allErrors.append(contentsOf: judge.centsErrors)
                return true
            case .miss:
                allErrors.append(contentsOf: judge.centsErrors)
                return false
            }
        }
        return false
    }

    private static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        return sorted[sorted.count / 2]
    }
}

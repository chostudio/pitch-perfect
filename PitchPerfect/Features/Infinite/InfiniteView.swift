import SwiftUI
import SwiftData

/// Infinite Mode: listen to a short phrase, then sing it back. The trail shows your pitch against
/// the target lane; each note fills up as you hold it in tune.
struct InfiniteView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \VoiceRange.measuredAt, order: .reverse) private var ranges: [VoiceRange]
    @Query private var intervalStats: [IntervalStats]
    @State private var session: InfiniteSession?

    var body: some View {
        VStack(spacing: 16) {
            if let session {
                header(session)
                targetStrip(session)
                PitchTrailView(history: appState.monitor.history,
                               baseRange: range,
                               target: currentTarget(session))
                    .frame(maxHeight: .infinity)
                footer(session)
            } else {
                ProgressView()
            }
        }
        .padding()
        .navigationTitle("Infinite")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: session?.noteResults.filter { $0 }.count ?? 0)
        .sensoryFeedback(.error, trigger: session?.lives ?? 3)
        .task {
            await appState.monitor.start()
            if session == nil {
                let new = InfiniteSession(monitor: appState.monitor)
                new.range = range
                new.weakIntervals = weakIntervals
                new.onGameOver = { save($0) }
                session = new
            }
        }
        .onDisappear {
            session?.stop()
            appState.monitor.stop()
        }
    }

    private var range: ClosedRange<Int> {
        ranges.first.map { $0.lowestMidi...$0.highestMidi } ?? 48...67
    }

    /// Intervals hit less than 60% of the time, with enough attempts to judge.
    private var weakIntervals: [Int] {
        intervalStats.filter { $0.attempts >= 4 && Double($0.hits) / Double($0.attempts) < 0.6 }.map(\.semitones)
    }

    private func currentTarget(_ session: InfiniteSession) -> Int? {
        guard case .singing(let index) = session.phase, let phrase = session.currentPhrase,
              phrase.notes.indices.contains(index) else { return nil }
        return phrase.notes[index].midi
    }

    private func header(_ session: InfiniteSession) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text("\(session.score)").font(.system(size: 40, weight: .heavy, design: .rounded)).contentTransition(.numericText())
                Text(session.streak > 1 ? "\(session.streak) in a row" : "score").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < session.lives ? "heart.fill" : "heart")
                        .foregroundStyle(.red)
                }
            }
            .font(.title2)
            .accessibilityLabel("\(session.lives) lives left")
        }
    }

    /// The phrase's notes as rounded chips: done ones colored, the current one filling up.
    private func targetStrip(_ session: InfiniteSession) -> some View {
        HStack(spacing: 8) {
            ForEach(Array((session.currentPhrase?.notes ?? []).enumerated()), id: \.offset) { index, note in
                let isCurrent = session.phase == .singing(noteIndex: index)
                let result = session.noteResults.indices.contains(index) ? session.noteResults[index] : nil
                Text(appState.showSolfege ? Note.solfege(midi: note.midi) : Note.name(midi: note.midi))
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 14).fill(.quaternary)
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(result == false ? Color.red.opacity(0.6) : Color.green.opacity(0.6))
                                    .frame(width: geo.size.width * (result != nil ? 1 : isCurrent ? session.noteProgress : 0))
                            }
                        }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(isCurrent ? Color.accentColor : .clear, lineWidth: 3))
            }
        }
        .frame(minHeight: 52)
    }

    @ViewBuilder
    private func footer(_ session: InfiniteSession) -> some View {
        switch session.phase {
        case .ready:
            VStack(spacing: 8) {
                Button { session.start() } label: {
                    Label("Start", systemImage: "play.fill").font(.title2.bold()).frame(maxWidth: .infinity, minHeight: 60)
                }
                .buttonStyle(.borderedProminent)
                Text(ranges.isEmpty ? "Tip: run Range Finder first so notes fit your voice." :
                        "Notes stay between \(Note.name(midi: range.lowerBound)) and \(Note.name(midi: range.upperBound)).")
                    .font(.footnote).foregroundStyle(.secondary)
                Text(session.usesFoundationModel ? "Melodies by Apple Intelligence, on device" : "Melodies generated on device")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        case .listening:
            Label("Listen…", systemImage: "ear").font(.title.bold())
        case .singing:
            Label("Sing!", systemImage: "music.mic").font(.title.bold()).foregroundStyle(Color.accentColor)
        case .result(let hit):
            Text(hit ? "Nice!" : "Missed").font(.title.bold()).foregroundStyle(hit ? .green : .red)
        case .gameOver:
            VStack(spacing: 8) {
                Text("Game over: \(session.score)").font(.title.bold())
                if let error = session.medianCentsError {
                    Text(String(format: "Typical error: %.0f cents", error)).foregroundStyle(.secondary)
                }
                Button { session.start() } label: {
                    Label("Play again", systemImage: "arrow.clockwise").font(.title2.bold()).frame(maxWidth: .infinity, minHeight: 60)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func save(_ session: InfiniteSession) {
        modelContext.insert(SessionRecord(score: session.score, medianCentsError: session.medianCentsError ?? 0))
        for (semitones, result) in session.intervalResults {
            let stats = intervalStats.first { $0.semitones == semitones } ?? {
                let created = IntervalStats(semitones: semitones)
                modelContext.insert(created)
                return created
            }()
            stats.attempts += result.attempts
            stats.hits += result.hits
        }
        try? modelContext.save()
    }
}

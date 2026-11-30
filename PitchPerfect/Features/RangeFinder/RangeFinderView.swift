import SwiftUI
import SwiftData

/// Finds the singer's comfortable range: press record, slide (or step) from your lowest note to
/// your highest, press stop. Outliers are trimmed (5th to 95th percentile of steady readings),
/// so one squeak doesn't stretch the range. Saved as a `VoiceRange`.
struct RangeFinderView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \VoiceRange.measuredAt, order: .reverse) private var ranges: [VoiceRange]
    @State private var recording = false
    @State private var samples: [Double] = []

    var body: some View {
        VStack(spacing: 24) {
            if let range = ranges.first {
                VStack(spacing: 4) {
                    Text("Your range").font(.headline).foregroundStyle(.secondary)
                    Text("\(Note.name(midi: range.lowestMidi)) to \(Note.name(midi: range.highestMidi))")
                        .font(.system(size: 44, weight: .heavy, design: .rounded))
                    Text("\(range.highestMidi - range.lowestMidi) semitones")
                        .foregroundStyle(.secondary)
                }
            }

            NoteReadout(estimate: appState.monitor.current)

            Text(recording
                 ? "Slide from your lowest comfortable note up to your highest. Tap stop when done."
                 : "Tap start, then hum from your lowest comfortable note to your highest.")
                .multilineTextAlignment(.center)
                .font(.title3)

            if recording, let preview = Self.range(from: samples) {
                Text("So far: \(Note.name(midi: preview.lowerBound)) to \(Note.name(midi: preview.upperBound))")
                    .font(.headline)
            }

            Button {
                recording ? finish() : begin()
            } label: {
                Label(recording ? "Stop" : "Start", systemImage: recording ? "stop.fill" : "mic.fill")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, minHeight: 64)
            }
            .buttonStyle(.borderedProminent)
            .tint(recording ? .red : .teal)
        }
        .padding()
        .navigationTitle("Range Finder")
        .onChange(of: appState.monitor.current) { _, reading in
            guard recording, let midi = reading?.midi, (reading?.confidence ?? 0) > 0.75 else { return }
            samples.append(midi)
        }
        .task { await appState.monitor.start() }
        .onDisappear { appState.monitor.stop() }
    }

    private func begin() {
        samples.removeAll()
        recording = true
    }

    private func finish() {
        recording = false
        guard let range = Self.range(from: samples), range.count >= 4 else { return }
        ranges.forEach(modelContext.delete)
        modelContext.insert(VoiceRange(lowestMidi: range.lowerBound, highestMidi: range.upperBound))
        try? modelContext.save()
    }

    /// 5th to 95th percentile of the readings, rounded to notes. Needs about a second of singing.
    static func range(from samples: [Double]) -> ClosedRange<Int>? {
        guard samples.count >= 60 else { return nil }
        let sorted = samples.sorted()
        let low = Int(sorted[Int(Double(sorted.count) * 0.05)].rounded())
        let high = Int(sorted[Int(Double(sorted.count) * 0.95)].rounded())
        return low < high ? low...high : nil
    }
}

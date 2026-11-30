import SwiftUI
import SwiftData

/// The core mode: big note name, a cents needle and a scrolling pitch trail, updated live.
/// A haptic tick marks the moment you lock onto a note (within 10 cents for half a second).
struct LivePitchView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \VoiceRange.measuredAt, order: .reverse) private var ranges: [VoiceRange]
    @State private var droneOn = false
    @State private var lockedNote: Int?
    @State private var inTuneSince: TimeInterval?

    private var monitor: PitchMonitor { appState.monitor }

    var body: some View {
        VStack(spacing: 16) {
            if let error = monitor.errorMessage {
                ContentUnavailableView("Microphone off", systemImage: "mic.slash", description: Text(error))
            } else {
                NoteReadout(estimate: monitor.current, solfege: appState.showSolfege)
                CentsNeedle(cents: monitor.current?.hz.map(Note.centsOff(hz:)))
                    .frame(height: 70)
                PitchTrailView(history: monitor.history,
                               baseRange: ranges.first.map { $0.lowestMidi...$0.highestMidi } ?? 48...72,
                               target: droneOn ? droneMidi : nil)
                    .frame(maxHeight: .infinity)
                Toggle(isOn: $droneOn) {
                    Label("Reference drone (\(Note.name(midi: droneMidi)))", systemImage: "tuningfork")
                }
                .font(.headline)
                Text("Hum or sing anything. Best with headphones when the drone is on.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .navigationTitle("Live Pitch")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: lockedNote) { _, new in new != nil }
        .onChange(of: monitor.current) { _, reading in updateLock(reading) }
        .onChange(of: droneOn) { _, on in
            if on { monitor.audio.drone.startDrone(midi: droneMidi) } else { monitor.audio.drone.stop() }
        }
        .task { await monitor.start() }
        .onDisappear {
            monitor.audio.drone.stop()
            monitor.stop()
        }
    }

    /// The drone sits at the tonic nearest the middle of the singer's range.
    private var droneMidi: Int {
        guard let range = ranges.first else { return 57 }
        return (range.lowestMidi + range.highestMidi) / 2
    }

    private func updateLock(_ reading: PitchEstimate?) {
        guard let reading, let midi = reading.midi, abs(Note.centsOff(hz: reading.hz!)) < 10 else {
            inTuneSince = nil
            lockedNote = nil
            return
        }
        let note = Int(midi.rounded())
        if inTuneSince == nil { inTuneSince = reading.time }
        if let since = inTuneSince, reading.time - since > 0.5, lockedNote != note { lockedNote = note }
    }
}

/// Large note name ("A3") or a dash when nothing is voiced.
struct NoteReadout: View {
    var estimate: PitchEstimate?
    var solfege = false

    var body: some View {
        VStack(spacing: 0) {
            Text(label)
                .font(.system(size: 110, weight: .heavy, design: .rounded))
                .foregroundStyle(estimate?.hz == nil ? Color.secondary.opacity(0.35) : Color.primary)
                .contentTransition(.numericText())
                .animation(.snappy(duration: 0.12), value: label)
            Text(estimate?.hz.map { String(format: "%.1f Hz", $0) } ?? " ")
                .font(.title3.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(estimate?.hz == nil ? "No pitch" : "Singing \(label)")
    }

    private var label: String {
        guard let midi = estimate?.midi else { return "Sing" }
        let note = Int(midi.rounded())
        return solfege ? Note.solfege(midi: note) : Note.name(midi: note)
    }
}

/// Flat / in tune / sharp needle over -50...+50 cents, with a green in-tune band.
struct CentsNeedle: View {
    var cents: Double?

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let x = width / 2 + CGFloat((cents ?? 0) / 50) * (width / 2 - 8)
            ZStack(alignment: .topLeading) {
                Capsule().fill(.quaternary).frame(height: 14).offset(y: 18)
                Capsule().fill(.green.opacity(0.5))
                    .frame(width: width * 0.2, height: 14)
                    .offset(x: width * 0.4, y: 18)
                RoundedRectangle(cornerRadius: 3)
                    .fill(needleColor)
                    .frame(width: 6, height: 50)
                    .offset(x: x - 3)
                    .opacity(cents == nil ? 0.15 : 1)
                    .animation(.interactiveSpring(response: 0.12), value: cents)
                HStack {
                    Text("♭ flat"); Spacer(); Text("sharp ♯")
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .offset(y: 52)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private var needleColor: Color {
        guard let cents else { return .secondary }
        return abs(cents) < 10 ? .green : abs(cents) < 25 ? .yellow : .orange
    }

    private var accessibilityText: String {
        guard let cents else { return "No pitch" }
        if abs(cents) < 10 { return "In tune" }
        return String(format: "%.0f cents %@", abs(cents), cents < 0 ? "flat" : "sharp")
    }
}

/// Scrolling piano-roll trail: one lane per semitone, newest reading at the right edge.
/// The visible range follows the singer; an optional target lane is highlighted.
struct PitchTrailView: View {
    var history: [PitchEstimate]
    var baseRange: ClosedRange<Int>
    var target: Int?
    var seconds: TimeInterval = 5

    var body: some View {
        Canvas { context, size in
            let range = visibleRange
            let lanes = CGFloat(range.count)
            let laneHeight = size.height / lanes
            func y(_ midi: Double) -> CGFloat {
                size.height - (CGFloat(midi - Double(range.lowerBound)) + 0.5) * laneHeight
            }

            // Lanes: white keys lighter, C labelled.
            for note in range {
                let rect = CGRect(x: 0, y: y(Double(note)) - laneHeight / 2, width: size.width, height: laneHeight)
                let isBlack = [1, 3, 6, 8, 10].contains(((note % 12) + 12) % 12)
                context.fill(Path(rect), with: .color(isBlack ? .primary.opacity(0.06) : .clear))
                if note % 12 == 0 {
                    context.draw(Text(Note.name(midi: note)).font(.caption2).foregroundStyle(.secondary),
                                 at: CGPoint(x: 18, y: rect.midY))
                }
            }
            if let target {
                let rect = CGRect(x: 0, y: y(Double(target)) - laneHeight / 2, width: size.width, height: laneHeight)
                context.fill(Path(rect), with: .color(.green.opacity(0.25)))
            }

            // Trail, broken where there was no voiced pitch.
            guard let now = history.last?.time else { return }
            var path = Path()
            var penDown = false
            for reading in history {
                let x = size.width * CGFloat(1 - (now - reading.time) / seconds)
                guard let midi = reading.midi, range.contains(Int(midi.rounded())) else { penDown = false; continue }
                let point = CGPoint(x: x, y: y(midi))
                if penDown { path.addLine(to: point) } else { path.move(to: point); penDown = true }
            }
            context.stroke(path, with: .color(.accentColor), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            if let midi = history.last?.midi, range.contains(Int(midi.rounded())) {
                let dot = CGRect(x: size.width - 9, y: y(midi) - 9, width: 18, height: 18)
                context.fill(Path(ellipseIn: dot), with: .color(.accentColor))
            }
        }
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 20))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityHidden(true)
    }

    /// The singer's range, widened to include the current pitch and target.
    private var visibleRange: ClosedRange<Int> {
        var low = baseRange.lowerBound - 2
        var high = baseRange.upperBound + 2
        let points = history.suffix(30).compactMap(\.midi).map { Int($0.rounded()) } + (target.map { [$0] } ?? [])
        if let minPoint = points.min() { low = min(low, minPoint - 2) }
        if let maxPoint = points.max() { high = max(high, maxPoint + 2) }
        if high - low < 12 { high = low + 12 }
        return low...high
    }
}

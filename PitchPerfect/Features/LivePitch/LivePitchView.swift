import SwiftUI

/// The core mode: big note name, a cents needle and a scrolling pitch trail, updated live.
struct LivePitchView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 24) {
            NoteReadout(estimate: appState.monitor.current)
            CentsNeedle(cents: appState.monitor.current?.hz.map(Note.centsOff(hz:)))
            PitchTrailView(history: appState.monitor.history)
                .frame(maxHeight: .infinity)
        }
        .padding()
        .navigationTitle("Live Pitch")
        .task { await appState.monitor.start() }
        .onDisappear { appState.monitor.stop() }
    }
}

/// Large note name ("A3") or a dash when nothing is voiced.
struct NoteReadout: View {
    var estimate: PitchEstimate?

    var body: some View {
        Text(label)
            .font(.system(size: 96, weight: .bold, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText())
    }

    private var label: String {
        guard let hz = estimate?.hz else { return "–" }
        return Note.name(midi: Int(Note.midi(fromHz: hz).rounded()))
    }
}

/// Flat / in tune / sharp needle over -50...+50 cents.
struct CentsNeedle: View {
    var cents: Double?

    var body: some View {
        // TODO: draw a gauge with a green center band.
        Text(cents.map { String(format: "%+.0f cents", $0) } ?? " ")
            .font(.title3.monospacedDigit())
    }
}

/// Scrolling piano-roll trail of recent pitch readings.
struct PitchTrailView: View {
    var history: [PitchEstimate]

    var body: some View {
        // TODO: Canvas drawing note lanes and the trail, auto-centered on the singer's range.
        RoundedRectangle(cornerRadius: 20).fill(.quaternary)
    }
}

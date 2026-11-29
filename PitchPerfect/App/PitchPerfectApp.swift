import SwiftUI
import SwiftData

/// App entry point: SwiftData container plus the shared pitch monitor used by every mode.
@main
struct PitchPerfectApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(appState)
        }
        .modelContainer(for: [VoiceRange.self, SessionRecord.self, IntervalStats.self])
    }
}

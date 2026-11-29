import Observation

/// App-wide state: the one live pitch monitor (shared so the mic is opened once) and settings.
@MainActor
@Observable
final class AppState {
    let monitor = PitchMonitor()
    /// Show note names as letters ("A3") or solfege ("La").
    var showSolfege = false
}

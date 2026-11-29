import Foundation
import Observation

/// The live pitch shared by every mode: runs engine -> detector -> smoother and publishes the
/// latest reading plus a short history for the scrolling trail.
@MainActor
@Observable
final class PitchMonitor {
    private(set) var current: PitchEstimate?
    /// Recent smoothed readings, newest last (a few seconds' worth for the trail).
    private(set) var history: [PitchEstimate] = []
    private(set) var isRunning = false

    func start() async {
        // TODO: configure the session, start AudioEngine, run detection off the main actor, publish.
        isRunning = true
    }

    func stop() {
        isRunning = false
    }
}

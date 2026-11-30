import Foundation
import Observation

/// The live pitch shared by every mode: reads the newest mic window about 60 times a second,
/// runs the detector and smoother off the main actor, and publishes the latest reading plus a
/// few seconds of history for the scrolling trail.
@MainActor
@Observable
final class PitchMonitor {
    private(set) var current: PitchEstimate?
    /// Recent smoothed readings, newest last.
    private(set) var history: [PitchEstimate] = []
    private(set) var isRunning = false
    private(set) var errorMessage: String?
    /// Which detector is in use, for the about screen.
    private(set) var detectorName = "YIN"
    /// While true, readings are ignored (the app's own reference tone is playing through the speaker).
    var isMuted = false

    @ObservationIgnored let audio = AudioEngine()
    @ObservationIgnored private let session = AudioSessionManager()
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var users = 0
    /// Seconds of history kept for the trail.
    @ObservationIgnored var historySeconds: TimeInterval = 5

    /// Starts the mic (reference counted, so several screens can share it).
    func start() async {
        users += 1
        guard !isRunning else { return }
        guard await session.requestMicrophonePermission() else {
            errorMessage = "PitchPerfect needs the microphone to hear you. Turn it on in Settings."
            return
        }
        do {
            try session.configure()
            try audio.start()
        } catch {
            errorMessage = "Could not start the microphone."
            return
        }
        errorMessage = nil
        isRunning = true

        let ml = MLPitchDetector()
        let detector: any PitchDetector = ml ?? YINPitchDetector()
        detectorName = ml == nil ? "YIN" : "CREPE (Core ML)"
        let ring = audio.ring
        let sampleRate = audio.sampleRate
        let windowSize = Int(sampleRate * detector.windowSeconds)
        let minimumConfidence = detector.minimumConfidence

        loop = Task.detached(priority: .userInitiated) { [weak self] in
            var smoother = PitchSmoother(minimumConfidence: minimumConfidence)
            var lastWritten: UInt64 = 0
            let start = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                let written = ring.written
                guard written != lastWritten, let samples = ring.latest(windowSize) else { continue }
                lastWritten = written
                let time = Date().timeIntervalSince(start)
                let raw = detector.detect(AudioFrame(samples: samples, sampleRate: sampleRate), time: time)
                let smooth = smoother.smooth(raw)
                await self?.publish(smooth)
            }
        }
    }

    /// Releases one user of the mic; stops when nobody is using it.
    func stop() {
        users = max(0, users - 1)
        guard users == 0 else { return }
        loop?.cancel()
        loop = nil
        audio.stop()
        session.deactivate()
        isRunning = false
        current = nil
        history.removeAll()
    }

    private func publish(_ estimate: PitchEstimate) {
        let reading = isMuted ? PitchEstimate(hz: nil, confidence: 0, time: estimate.time) : estimate
        current = reading
        history.append(reading)
        let cutoff = reading.time - historySeconds
        if let firstKeep = history.firstIndex(where: { $0.time >= cutoff }), firstKeep > 0 {
            history.removeFirst(firstKeep)
        }
    }
}

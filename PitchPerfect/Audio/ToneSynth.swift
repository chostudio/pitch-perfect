import AVFoundation

/// Generates reference tones and drones with an `AVAudioSourceNode` (soft sine with a few
/// harmonics and an envelope, so it sounds like a gentle keyboard rather than a beep).
@MainActor
final class ToneSynth {
    func play(midi: Int, duration: Double) {
        // TODO: schedule a note on the source node.
    }

    func startDrone(midi: Int) {
        // TODO: sustain until stopDrone().
    }

    func stopDrone() {}
}

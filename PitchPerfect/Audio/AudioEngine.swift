import AVFoundation

/// One block of mono mic samples at `sampleRate`.
struct AudioFrame: Sendable {
    var samples: [Float]
    var sampleRate: Double
    var hostTime: UInt64
}

/// Owns the AVAudioEngine: taps the mic, resamples to 16 kHz mono, and publishes frames.
/// Also hosts `ToneSynth` for reference tones and drones.
@MainActor
final class AudioEngine {
    let engine = AVAudioEngine()
    /// Frame size handed to the pitch detector (1024 samples at 16 kHz is 64 ms; hop is 256).
    let frameSize = 1024

    func start() throws -> AsyncStream<AudioFrame> {
        // TODO: install a tap on inputNode, convert with AVAudioConverter, yield overlapping frames.
        AsyncStream { $0.finish() }
    }

    func stop() {
        // TODO: remove the tap and stop the engine.
    }
}

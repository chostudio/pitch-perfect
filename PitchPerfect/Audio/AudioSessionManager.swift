import AVFoundation

/// Configures AVAudioSession for low-latency pitch tracking: `.playAndRecord` in `.measurement`
/// mode (no automatic gain or voice processing, which would distort pitch) with a small IO buffer.
@MainActor
final class AudioSessionManager {
    func configure() throws {
        // TODO: setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetoothA2DP]);
        //   setPreferredIOBufferDuration(0.005); setActive(true).
    }
}

@preconcurrency import AVFoundation

/// Owns the AVAudioEngine. Mic audio is captured with an `AVAudioSinkNode`, which runs at the
/// hardware IO buffer size (about 5 ms) instead of a tap's much larger blocks, and lands in a
/// `SampleRing` the detection loop reads from. Also hosts the two `ToneSynth` voices.
@MainActor
final class AudioEngine {
    let engine = AVAudioEngine()
    /// Reference notes (Infinite Mode cues).
    let cue: ToneSynth
    /// A sustained drone to sing against (Live Pitch).
    let drone: ToneSynth
    /// About two seconds of the newest mic audio.
    let ring = SampleRing(capacity: 96_000)
    private(set) var sampleRate: Double = 48_000
    private(set) var isRunning = false
    private var isConfigured = false

    init() {
        cue = ToneSynth(amplitude: 0.35)
        drone = ToneSynth(amplitude: 0.12)
    }

    func start() throws {
        guard !isRunning else { return }
        if !isConfigured {
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            sampleRate = format.sampleRate
            let ring = ring
            let sink = AVAudioSinkNode { _, frameCount, audioBufferList in
                let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: audioBufferList))
                if let first = buffers.first, let data = first.mData {
                    ring.write(data.assumingMemoryBound(to: Float.self), count: Int(frameCount))
                }
                return noErr
            }
            engine.attach(sink)
            // Mono float at the hardware rate.
            let mono = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 1)!
            engine.connect(input, to: sink, format: mono)
            cue.attach(to: engine)
            drone.attach(to: engine)
            isConfigured = true
        }
        engine.prepare()
        try engine.start()
        isRunning = true
    }

    func stop() {
        drone.stop()
        cue.stop()
        engine.stop()
        isRunning = false
    }
}

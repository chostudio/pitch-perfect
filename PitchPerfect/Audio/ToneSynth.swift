@preconcurrency import AVFoundation

/// One synthesized voice on an `AVAudioSourceNode`: a soft tone (fundamental plus two quiet
/// harmonics) with a short attack and release, so it sounds like a gentle keyboard, not a beep.
///
/// Parameters are set from the main actor and read on the render thread through `VoiceState`.
@MainActor
final class ToneSynth {
    private let state: VoiceState
    private var node: AVAudioSourceNode?
    private var noteOff: Task<Void, Never>?

    init(amplitude: Float) {
        state = VoiceState(amplitude: amplitude)
    }

    func attach(to engine: AVAudioEngine) {
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
        let node = AVAudioSourceNode(format: format, renderBlock: Self.renderBlock(for: state))
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        self.node = node
    }

    /// Runs on the real-time audio thread, so it is built outside the main actor.
    nonisolated private static func renderBlock(for state: VoiceState) -> AVAudioSourceNodeRenderBlock {
        { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let data = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            state.render(into: data, frames: Int(frameCount), sampleRate: 48_000)
            return noErr
        }
    }

    /// Plays one note for `duration` seconds.
    func play(midi: Int, duration: Double) {
        noteOff?.cancel()
        state.set(frequency: Note.hz(fromMidi: Double(midi)), gate: true)
        noteOff = Task {
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            state.set(gate: false)
        }
    }

    /// Plays a sequence of notes and returns when the last one has finished.
    func play(_ notes: [(midi: Int, duration: Double)], gap: Double = 0.08) async {
        for note in notes {
            guard !Task.isCancelled else { break }
            play(midi: note.midi, duration: note.duration)
            try? await Task.sleep(for: .seconds(note.duration + gap))
        }
    }

    func startDrone(midi: Int) {
        noteOff?.cancel()
        state.set(frequency: Note.hz(fromMidi: Double(midi)), gate: true)
    }

    func stop() {
        noteOff?.cancel()
        state.set(gate: false)
    }
}

/// Render-thread state for one voice.
final class VoiceState: @unchecked Sendable {
    private let lock = NSLock()
    private var frequency: Double = 440
    private var gate = false
    private let amplitude: Float
    private var level: Float = 0
    private var phase: Double = 0

    init(amplitude: Float) {
        self.amplitude = amplitude
    }

    func set(frequency: Double? = nil, gate: Bool) {
        lock.withLock {
            if let frequency { self.frequency = frequency }
            self.gate = gate
        }
    }

    func render(into out: UnsafeMutablePointer<Float>, frames: Int, sampleRate: Double) {
        let (frequency, gate) = lock.withLock { (self.frequency, self.gate) }
        let target: Float = gate ? amplitude : 0
        let attack = Float(1 / (0.012 * sampleRate))
        let release = Float(1 / (0.09 * sampleRate))
        let step = 2 * Double.pi * frequency / sampleRate
        for i in 0..<frames {
            if level < target { level = min(target, level + attack) } else if level > target { level = max(target, level - release) }
            let s = sin(phase) + 0.3 * sin(2 * phase) + 0.12 * sin(3 * phase)
            out[i] = Float(s / 1.42) * level
            phase += step
            if phase > 2 * Double.pi { phase -= 2 * Double.pi }
        }
    }
}

// Mac test harness: runs PitchPerfect's real detectors and smoother over an audio file exactly as
// the app does (46 ms window every 16 ms) and writes time,hz,confidence CSV for scoring.
//
//   harness <audio> [yin|ml] [model.mlpackage] > track.csv
@preconcurrency import AVFoundation
import CoreML
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
let file = try AVAudioFile(forReading: URL(fileURLWithPath: args[0]))
let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
let source = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
try file.read(into: source)
let converter = AVAudioConverter(from: file.processingFormat, to: format)!
let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(file.length) * 48_000 / file.processingFormat.sampleRate) + 1024)!
var fed = false
_ = converter.convert(to: output, error: nil) { _, status in
    if fed { status.pointee = .endOfStream; return nil }
    fed = true; status.pointee = .haveData; return source
}
let samples = Array(UnsafeBufferPointer(start: output.floatChannelData![0], count: Int(output.frameLength)))

let detector: any PitchDetector
if args.count > 1, args[1] == "ml" {
    let compiled = try MLModel.compileModel(at: URL(fileURLWithPath: args[2]))
    guard let ml = MLPitchDetector(compiledModelURL: compiled) else { fatalError("model failed to load") }
    detector = ml
} else {
    detector = YINPitchDetector()
}
let raw = ProcessInfo.processInfo.environment["RAW"] == "1"

let window = Int(48_000 * detector.windowSeconds)
let hop = Int(48_000 * 0.016)
var smoother = PitchSmoother(minimumConfidence: detector.minimumConfidence)
print("time,hz,confidence")
var start = 0
let clock = Date()
var frames = 0
while start + window <= samples.count {
    // The app reads the newest window, so the reading at time t covers (t - window, t].
    let time = Double(start + window) / 48_000
    let estimate = detector.detect(AudioFrame(samples: Array(samples[start..<start + window]), sampleRate: 48_000), time: time)
    let result = raw ? estimate : smoother.smooth(estimate)
    print(String(format: "%.4f,%.3f,%.3f", time, result.hz ?? 0, result.confidence))
    start += hop
    frames += 1
}
FileHandle.standardError.write(String(format: "%d frames, %.2f ms per frame\n", frames, Date().timeIntervalSince(clock) * 1000 / Double(frames)).data(using: .utf8)!)

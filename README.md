# PitchPerfect

**See your pitch instantly, then practice without end.** Hum or sing and PitchPerfect shows the note you're on, live, along with how sharp or flat you are. Infinite Mode turns that into an endless, adaptive pitch-matching game, with phrases generated on-device.

Built for the Swift Student Challenge 2027. Fully **on-device and offline**.

> Status: **architecture scaffold.** The types and protocols are in place and the project compiles. Most bodies are `// TODO`.

---

## The problem

About 1 in 6 adults believe they're "tone deaf", but true congenital amusia affects only about 1.5% of people. Most of the rest hear pitch differences fine. What they lack is feedback: they can't tell where their own voice is sitting, so they can't correct it. Seeing your pitch **live**, while you sing, closes that loop, and with practice the mapping between ear and voice improves.

PitchPerfect keeps the scope small on purpose: **no fixed curriculum that ends.** There's a live view to explore your voice, and an infinite, adaptive game to practice with.

## Features

The home screen is a grid of large rounded-rectangle feature cards. Tapping one opens that mode.

| Card | What it does |
|---|---|
| **Live Pitch** (core) | Hum or sing and instantly see the note name ("A3"), a cents needle (flat / in tune / sharp), and a scrolling pitch trail over piano-roll lanes. Optional reference drone to sing against. Target is under 50 ms from voice to screen. |
| **Infinite** | An endless run of target notes and short phrases. Hold each note in tune to score; three misses ends the run. Difficulty (leap size, tempo, phrase length) adapts to how you're doing, and every target stays inside your vocal range. |
| **Range Finder** | Slide from your lowest to your highest comfortable note. The saved range shapes Live Pitch lanes and Infinite targets. |

---

## Architecture

```mermaid
flowchart LR
    Mic[Mic] --> Engine["AudioEngine<br/>tap, resample to 16 kHz, 1024-sample frames"]
    Engine --> Detector["PitchDetector<br/>MLPitchDetector (Core ML) | YINPitchDetector"]
    Detector --> Smoother["PitchSmoother<br/>confidence gate, median, octave guard"]
    Smoother --> Monitor["@Observable PitchMonitor"]
    Monitor --> Live["Live Pitch<br/>NoteReadout, CentsNeedle, PitchTrailView"]
    Monitor --> Judge[HitJudge]

    subgraph Infinite["Infinite Mode"]
        Gen["TargetGenerator<br/>FoundationModelGenerator, falls back to AlgorithmicGenerator"] --> Val[PhraseValidator]
        Val --> Session[InfiniteSession]
        Judge --> Session
        Session -- accuracy --> Gen
    end

    Session --> Synth["ToneSynth<br/>reference tones"]
    Session --> Store[(SwiftData)]
```

### Modules

| Folder | Responsibility |
|---|---|
| `App/` | Entry point, `AppState` holding the single shared `PitchMonitor` |
| `Audio/` | `AudioSessionManager` (`.measurement` mode: no AGC or voice processing to distort pitch), `AudioEngine`, `ToneSynth` |
| `Pitch/` | `PitchDetector` protocol, `YINPitchDetector`, `MLPitchDetector`, `PitchSmoother`, `PitchMonitor`, `Note` math |
| `Generation/` | `TargetGenerator` protocol, algorithmic and Foundation Models generators, `Scale`, `PhraseValidator` |
| `Game/` | `InfiniteSession` (score, lives, adaptive difficulty), `HitJudge` |
| `Persistence/` | SwiftData `VoiceRange`, `SessionRecord`, `IntervalStats` |
| `Features/` | `Home` (feature cards), `LivePitch`, `Infinite`, `RangeFinder` |
| `Tools/` | `convert_pitch_model.py` (coremltools conversion of the pitch model) |

## Key design decisions

### Pitch detection: ML with a DSP fallback
- **`MLPitchDetector`** runs a small Core ML f0 model, either **CREPE-tiny** or **SwiftF0** (a few MB). Both are monophonic pitch trackers built for voice, and handle breathy hums better than classic DSP. CREPE outputs a 360-bin pitch salience in 20-cent bins, decoded with a weighted average around the peak.
- **`YINPitchDetector`** is the classic YIN algorithm written with Accelerate/vDSP. It needs no model, it's the fallback, and it's the oracle the ML detector is tested against.
- Spotify's **Basic Pitch** (voice-to-MIDI) is a possible later "export my singing as MIDI" feature. It's polyphonic and too heavy for live feedback.

### Generating Infinite Mode
Both generators sit behind the `TargetGenerator` protocol:
- **`AlgorithmicGenerator`:** a seeded, weighted random walk over a scale. Higher difficulty widens leaps, shortens notes and lengthens phrases. Intervals the singer misses (from `IntervalStats`) get extra weight. It's always available and deterministic for tests.
- **`FoundationModelGenerator`:** Apple's on-device **Foundation Models**, using guided generation into a `@Generable` phrase (scale degrees, beat lengths and a mood label), so phrases sound like little melodies rather than random notes.
  - `PhraseValidator` enforces range, scale, maximum leap and duration limits.
  - If the model is unavailable or its output fails validation, the algorithmic generator steps in.

### Latency
- `.measurement` audio mode and a 5 ms IO buffer.
- 1024-sample frames with a 256-sample hop at 16 kHz, so a new reading arrives every 16 ms.
- Detection runs off the main actor; the UI only reads the smoothed value.

## Roadmap
1. `AudioEngine` + `YINPitchDetector` + `PitchSmoother` → working **Live Pitch**: readout, needle, trail
2. `ToneSynth` + drone
3. Range Finder + SwiftData
4. `AlgorithmicGenerator`, `HitJudge`, `InfiniteSession` → playable **Infinite Mode**
5. Core ML pitch model conversion + `MLPitchDetector`, A/B against YIN
6. `FoundationModelGenerator`

## Build

Requires Xcode 27 and iOS 26+. The project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
brew install xcodegen
xcodegen generate
open PitchPerfect.xcodeproj
```

## License

MIT

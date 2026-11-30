# PitchPerfect

**See your pitch instantly, then practice without end.** Hum or sing and PitchPerfect shows the note you're on, live, along with how sharp or flat you are. Infinite Mode turns that into an endless, adaptive pitch-matching game, with phrases generated on-device.

Built for the Swift Student Challenge 2027. Fully **on-device and offline**.

> Status: **first full implementation, not yet tested on a device.** Live Pitch, Infinite Mode and Range Finder are written and compile (Swift 6, iOS 26). The pitch detector, smoother, generators and hit judging are covered by 19 passing unit tests. The audio still needs a real iPhone: see [Device test checklist](#device-test-checklist).

---

## The problem

About 1 in 6 adults believe they're "tone deaf", but true congenital amusia affects only about 1.5% of people. Most of the rest hear pitch differences fine. What they lack is feedback: they can't tell where their own voice is sitting, so they can't correct it. Seeing your pitch **live**, while you sing, closes that loop, and with practice the mapping between ear and voice improves.

PitchPerfect keeps the scope small on purpose: **no fixed curriculum that ends.** There's a live view to explore your voice, and an infinite, adaptive game to practice with.

## Features

The home screen is a grid of large rounded-rectangle feature cards. Tapping one opens that mode.

| Card | What it does |
|---|---|
| **Live Pitch** (core) | Hum or sing and instantly see the note name ("A3"), a cents needle (flat / in tune / sharp), and a scrolling pitch trail over piano-roll lanes. Optional reference drone to sing against. The detector locks onto a new note about 40 ms after you change it (measured on a step tone), so screen updates feel instant. |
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
- **`MLPitchDetector`** runs **CREPE-tiny** converted to Core ML (under 1 MB, bundled as `PitchModel.mlpackage`). CREPE is a monophonic pitch tracker that handles breathy hums better than classic DSP. It outputs a 360-bin pitch salience in 20-cent bins, decoded with a weighted average around the peak. To add it, see `Tools/convert_pitch_model.py`.
- **`YINPitchDetector`** is the classic YIN algorithm written with Accelerate/vDSP. It needs no model; it takes over if the model fails to load, and it's the oracle the ML detector is tested against. Unit tests hold it within 5 cents from 82 Hz to 880 Hz.
- Spotify's **Basic Pitch** (voice-to-MIDI) is a possible later "export my singing as MIDI" feature. It's polyphonic and too heavy for live feedback.

### Generating Infinite Mode
Both generators sit behind the `TargetGenerator` protocol:
- **`AlgorithmicGenerator`:** a seeded, weighted random walk over a scale. Higher difficulty widens leaps, shortens notes and lengthens phrases. Intervals the singer misses (from `IntervalStats`) get extra weight. It's always available and deterministic for tests.
- **`FoundationModelGenerator`:** Apple's on-device **Foundation Models**, using guided generation into a `@Generable` phrase (scale degrees, beat lengths and a mood label), so phrases sound like little melodies rather than random notes.
  - `PhraseValidator` enforces range, scale, maximum leap and duration limits.
  - If the model is unavailable or its output fails validation, the algorithmic generator steps in.

### Latency
- `.measurement` audio mode and a 5 ms IO buffer.
- The mic is captured with an `AVAudioSinkNode` at the hardware buffer size (not a tap, which delivers ~100 ms blocks) into a ring buffer.
- A detection loop reads the newest 46 ms window every 16 ms, off the main actor; the UI only reads the smoothed value.

### Not scoring the speaker
In Infinite Mode, the phrase is played first and the mic is muted while it plays, so the app never scores its own reference tone. The Live Pitch drone plays continuously, so it's best used with headphones.

## Accuracy (measured)

Measured on [vocadito](https://zenodo.org/records/5578807) (40 solo sung excerpts with pitch annotated by trained musicians, CC BY 4.0). Each detector ran through the app's own pipeline (`Scripts/pitch-harness.sh`) with the same window and hop the app uses, then was scored mir_eval style:

| Detector (app settings) | Pitch accuracy (within 50 cents) | False alarms in silence | Median error | Cost per reading (M-series Mac) |
|---|---|---|---|---|
| **CREPE-tiny, Core ML** (default) | **89.6%** | 12.8% | 8.2 cents | 0.25 ms |
| YIN, vDSP (fallback) | 86.3% | 10.4% | 8.5 cents | 0.03 ms |
| First version (5-frame median, 3-frame hold) | 70.1% | 37.3% | 14.6 cents | |

Reaction time, measured with a tone that jumps from A3 to E4: CREPE reports the new note **40 ms** after the jump and YIN after 54 ms. Audio I/O and screen refresh add roughly 30 ms on top.

What this testing changed:
- **The median smoother was removed.** It lagged behind vibrato and slides and cost about 20 points of accuracy. The octave-jump guard stays.
- **Confidence gates were tuned per detector** (YIN 0.85, CREPE 0.65).
- **CREPE now gets its full 64 ms window** (it had been given 46 ms).
- **Core ML conversion bug worked around.** Core ML miscomputes CREPE's first layer (a 512×1 conv, stride 4, along height); `Tools/convert_pitch_model.py` rebuilds the network with that axis on width, and the output matches PyTorch to within 0.001.

## Roadmap
- [x] `AudioEngine` (sink node) + `YINPitchDetector` + `PitchSmoother` → **Live Pitch**: readout, cents needle, trail, lock-on haptic
- [x] `ToneSynth` + reference drone
- [x] **Range Finder** + SwiftData
- [x] `AlgorithmicGenerator`, `PhraseValidator`, `HitJudge`, `InfiniteSession` → **Infinite Mode** (lives, streaks, adaptive difficulty, weak-interval practice)
- [x] `MLPitchDetector` (loads CREPE when bundled) + conversion script
- [x] `FoundationModelGenerator` with fallback
- [x] Convert and bundle CREPE-tiny (under 1 MB), A/B it against YIN on real voices (see Accuracy)
- [ ] Device testing and tuning (below)
- [ ] Progress chart of median cents error over time (`SessionRecord` already stores it)

### Device test checklist
1. **Live Pitch:** hum a steady note. The note name should hold steady, and the needle should sit in the green band when you're in tune (check against a tuner app).
2. **Latency:** slide your voice up and down. The trail should follow with no visible lag.
3. **Range Finder:** slide from low to high and stop. The saved range should match what you sang.
4. **Infinite:** while a phrase plays, the trail should stay empty (mic muted). Singing each note back should fill its chip. Three misses ends the game.
5. **Apple Intelligence device:** the Infinite footer says "Melodies by Apple Intelligence", and phrases of three or more notes vary.

## Tests

```sh
./Scripts/logic-tests.sh   # runs on the Mac, no simulator needed
```

## Build

Requires Xcode 27 and iOS 26+. The project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
brew install xcodegen
xcodegen generate
open PitchPerfect.xcodeproj
```

## License

MIT

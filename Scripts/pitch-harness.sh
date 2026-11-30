#!/bin/zsh
# Builds and runs Tools/PitchHarness with PitchPerfect's real pitch code on the Mac.
# Usage: Scripts/pitch-harness.sh <audio> [yin|ml <model.mlpackage>] > track.csv
set -euo pipefail
ROOT="${0:A:h:h}"
WORK="${TMPDIR:-/tmp}/pitchperfect-harness"
mkdir -p "$WORK/Sources/Harness"
find "$WORK/Sources/Harness" -name "*.swift" -delete
cp "$ROOT"/PitchPerfect/Pitch/{Note,PitchDetector,YINPitchDetector,MLPitchDetector,PitchSmoother}.swift \
   "$ROOT"/Tools/PitchHarness/main.swift "$WORK/Sources/Harness/"
cat > "$WORK/Package.swift" <<'PKG'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "Harness", platforms: [.macOS("26.0")], targets: [.executableTarget(name: "Harness")])
PKG
(cd "$WORK" && swift build -c release 2>&1 | grep -E "error" >&2 || true)
exec "$WORK/.build/release/Harness" "$@"

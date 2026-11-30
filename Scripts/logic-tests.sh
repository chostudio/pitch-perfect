#!/bin/zsh
# Runs the pure-logic unit tests (pitch math, YIN, smoothing, generators, judging) on the Mac with
# SwiftPM, without an iOS simulator. Copies the relevant sources into a temporary package.
set -euo pipefail
ROOT="${0:A:h:h}"
WORK="${TMPDIR:-/tmp}/pitchperfect-logic-tests"
rm -rf "$WORK"
mkdir -p "$WORK/Sources/PitchPerfect" "$WORK/Tests/PitchPerfectTests"

cp "$ROOT"/PitchPerfect/Pitch/{Note,PitchDetector,YINPitchDetector,MLPitchDetector,PitchSmoother}.swift \
   "$ROOT"/PitchPerfect/Generation/*.swift "$ROOT"/PitchPerfect/Game/HitJudge.swift \
   "$WORK/Sources/PitchPerfect/"
# RangeFinderView.range(from:) is pure; expose just that helper.
cat > "$WORK/Sources/PitchPerfect/RangeFinderShim.swift" <<'SHIM'
enum RangeFinderView {
SHIM
sed -n '/static func range(from samples/,/^    }/p' "$ROOT/PitchPerfect/Features/RangeFinder/RangeFinderView.swift" >> "$WORK/Sources/PitchPerfect/RangeFinderShim.swift"
echo "}" >> "$WORK/Sources/PitchPerfect/RangeFinderShim.swift"
cp "$ROOT"/PitchPerfectTests/*.swift "$WORK/Tests/PitchPerfectTests/"

cat > "$WORK/Package.swift" <<'PKG'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "PitchPerfectLogic",
    platforms: [.macOS("26.0")],
    targets: [
        .target(name: "PitchPerfect"),
        .testTarget(name: "PitchPerfectTests", dependencies: ["PitchPerfect"]),
    ]
)
PKG
cd "$WORK" && swift test "$@"

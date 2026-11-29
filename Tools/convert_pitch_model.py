"""Convert a pretrained monophonic pitch model to Core ML for PitchPerfect.

Planned source: CREPE "tiny" (MIT licensed Keras weights) or SwiftF0. Output goes to
PitchPerfect/Resources/PitchModel.mlpackage. Input: 1024 float32 samples at 16 kHz, normalized
to zero mean and unit variance. Output: 360-bin pitch salience (20 cent bins from C1).

Usage (not run yet):
    pip install coremltools tensorflow crepe
    python Tools/convert_pitch_model.py --model tiny --out PitchPerfect/Resources/PitchModel.mlpackage
"""

import argparse


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="tiny", choices=["tiny", "small", "full"])
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    raise SystemExit(f"TODO: build crepe '{args.model}', convert with coremltools, save to {args.out}")


if __name__ == "__main__":
    main()

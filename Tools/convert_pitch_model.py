"""Convert CREPE "tiny" to Core ML for PitchPerfect's MLPitchDetector.

CREPE (Kim et al., 2018; MIT licensed) is a monophonic pitch tracker. Input: 1024 float32 samples
at 16 kHz, normalized to zero mean and unit variance. Output: 360-bin pitch salience, 20 cents per
bin starting at 1997.38 cents (about 32.7 Hz). The app decodes it with a weighted average around
the peak (see MLPitchDetector.swift).

Usage:
    python3 -m venv .venv && source .venv/bin/activate
    pip install crepe tensorflow coremltools
    python Tools/convert_pitch_model.py --model tiny --out PitchPerfect/Resources/PitchModel.mlpackage
    xcodegen generate   # Xcode compiles the .mlpackage to PitchModel.mlmodelc in the app bundle

Without the model the app uses YINPitchDetector, so this step is optional.
"""

import argparse


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--model", default="tiny", choices=["tiny", "small", "medium", "large", "full"])
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    import coremltools as ct
    from crepe.core import build_and_load_model

    keras_model = build_and_load_model(args.model)
    mlmodel = ct.convert(
        keras_model,
        inputs=[ct.TensorType(name="audio", shape=(1, 1024))],
        minimum_deployment_target=ct.target.iOS17,
        compute_precision=ct.precision.FLOAT16,
    )
    mlmodel.short_description = f"CREPE {args.model}: 16 kHz, 1024-sample frames to 360-bin pitch salience"
    mlmodel.save(args.out)
    print(f"Saved {args.out}")


if __name__ == "__main__":
    main()

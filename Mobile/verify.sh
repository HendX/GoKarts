#!/bin/bash
# SDK and packaging gate only. Run simulator and hardware journeys separately.
set -eu
cd "$(dirname "$0")/.."
bash Mobile/generate.sh
python3 Tools/Validation/apple_resources.py
for sdk in iphoneos iphonesimulator appletvos appletvsimulator; do
    bash Mobile/cross-check.sh "$sdk"
    bash Mobile/stage.sh "$sdk"
    bash Mobile/stage.sh "$sdk" --indoor-preview
done

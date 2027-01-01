#!/bin/bash
# Test the play loop on a Mac with scripted inputs and a recording sink.
set -eu
cd "$(dirname "$0")/../../.."
src=Tools/Validation/TrialAdapter
out=.build/trial-adapter
mkdir -p "$out"
python3 Tools/Windows/shared.py "$out"
clang -O2 -DTRIAL_ADAPTER -Wall -c "$src/script.c" -o "$out/script.o"
swiftc -I "$src" -module-cache-path .build/cache -DPORTABLE_VECTORS -DTRIAL_ADAPTER \
  -DBAKED_SCENE -module-name RacingCore -package-name Apex -whole-module-optimization -parse-as-library \
  Sources/RacingCore/*.swift Sources/Apex/{IndexedMesh,ControllerInput}.swift \
  Tools/Windows/{Routes,Journeys,Spatial,Weekend,Overlay,VenueProof,Xbox,Playable,Smoke}.swift "$out/SharedEngine.swift" "$out/script.o" -o "$out/review"
"$out/review" --play "${1:-.build/Windows-Check/Scene}"
if [[ -n ${EMU_GAZE_CHECK:-} && -n ${EMU_GAME_CAPTURE:-} && -n ${EMU_EGL:-} ]]; then
    python3 "$src/gaze.py" "$EMU_GAME_CAPTURE"
fi

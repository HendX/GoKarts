#!/bin/bash
# macOS host parity check. No Windows SDK or GPU assumed.
set -eu
cd "$(dirname "$0")/../.."
d=.build/vector-parity
mkdir -p "$d"
python3 Tools/Windows/shared.py "$d"
for mode in native portable; do
    flags=()
    if [[ $mode == portable ]]; then flags=(-DPORTABLE_VECTORS); fi
    swiftc -module-cache-path .build/cache ${flags[@]+"${flags[@]}"} -DBAKED_SCENE -module-name RacingCore -package-name Apex -O -whole-module-optimization -parse-as-library Sources/RacingCore/*.swift Sources/Apex/IndexedMesh.swift Sources/Apex/ControllerInput.swift Tools/Windows/{Routes,Journeys,Spatial,Weekend,Overlay,Xbox}.swift "$d/SharedEngine.swift" Tools/Windows/VenueProof.swift Tools/Windows/Playable.swift Tools/Windows/Smoke.swift -o "$d/$mode"
    reference=()
    if [[ $mode == portable ]]; then reference=("$d/native.txt"); fi
    if ! "$d/$mode" "${EMU_ASSET_ROOT:-Sources/Apex}" ${reference[@]+"${reference[@]}"} >"$d/$mode.txt" 2>"$d/$mode.log"; then
        cat "$d/$mode.log" >&2
        exit 1
    fi
    cat "$d/$mode.log" >&2
done
python3 Tools/Validation/compare_journeys.py "$d/native.log" "$d/portable.log"
"$d/native" --save-events "$d/events.json"
"$d/portable" --resume-events "$d/events.json"
"$d/portable" --save-events "$d/return.json"
"$d/native" --resume-events "$d/return.json"

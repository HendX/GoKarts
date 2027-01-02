#!/bin/bash
# macOS host parity check. No Windows SDK or GPU assumed.
set -eu
cd "$(dirname "$0")/../.."
d=.build/vector-parity
mkdir -p "$d"
source Tools/Windows/shared.sh
for mode in native portable; do
    flags=()
    if [[ $mode == portable ]]; then flags=(-DPORTABLE_VECTORS); fi
    swiftc -module-cache-path .build/cache ${flags[@]+"${flags[@]}"} -DBAKED_SCENE -module-name RacingCore -package-name Apex -O -whole-module-optimization -parse-as-library "${check_sources[@]}" -o "$d/$mode"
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

# Keep parity coverage aligned with every independently compiled scene.
sites=()
while IFS= read -r document; do sites+=("Tracks/Venues/$document"); done < <(
    python3 -c 'import csv
with open("Validation/TrackStudio/migration.csv") as f:
    print("\n".join(sorted({r["document"] for r in csv.DictReader(f) if r["profile"].startswith("scene.")})))'
)
"$d/native" --infrastructure "${sites[@]}" >"$d/infrastructure.txt"
EMU_TRACK_REFERENCE="$d/infrastructure.txt" "$d/portable" --infrastructure "${sites[@]}" >"$d/portable-infrastructure.txt"

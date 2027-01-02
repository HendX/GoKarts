#!/bin/bash
# Convert only after verifying the PNG inputs. A black difference tile means zero error.
set -eu
cd "$(dirname "$0")/../.."
out="${1:?Pass the MigrateTracks comparison directory relative to the repository}"
mkdir -p "$out/pairs"
views=(p1-hindmarsh-Driver gravity-max-stratford-super-track-Chase)
if [[ "${2:-}" != "--focus" ]]; then views+=(nuriootpa-robinson-park-Chase); fi
views+=(monarto-a-track-reverse-Circuit port-elliot-pits-Driver)
rows=()
for view in "${views[@]}"; do
    before="$out/$view-legacy.png"
    after="$out/$view-candidate.png"
    magick "$before" "$after" -compose difference -composite "$out/pairs/$view-difference.png"
    magick "$before" "$after" "$out/pairs/$view-difference.png" +append "$out/pairs/$view.png"
    cmp "$before" "$after"
    rows+=("$out/pairs/$view.png")
done
magick "${rows[@]}" -append -resize 1440x -quality 91 "$out/pairs/comparison.jpg"

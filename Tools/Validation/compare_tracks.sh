#!/bin/bash
# Convert only after verifying the PNG inputs. A black difference tile means zero error.
set -eu
cd "$(dirname "$0")/../.."
out="${1:?Pass the MigrateTracks comparison directory relative to the repository}"
mkdir -p "$out/pairs"
for view in p1-hindmarsh-Driver gravity-max-stratford-super-track-Chase nuriootpa-robinson-park-Chase monarto-a-track-reverse-Circuit port-elliot-pits-Driver; do
    before="$out/$view-legacy.png"
    after="$out/$view-candidate.png"
    magick "$before" "$after" -compose difference -composite "$out/pairs/$view-difference.png"
    magick "$before" "$after" "$out/pairs/$view-difference.png" +append "$out/pairs/$view.png"
    cmp "$before" "$after"
done
magick "$out"/pairs/{p1-hindmarsh-Driver,gravity-max-stratford-super-track-Chase,nuriootpa-robinson-park-Chase,monarto-a-track-reverse-Circuit,port-elliot-pits-Driver}.png -append -resize 1440x -quality 91 "$out/pairs/comparison.jpg"

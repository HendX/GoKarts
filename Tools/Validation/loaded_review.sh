#!/bin/bash
# Usage: bash Tools/Validation/loaded_review.sh old-sequence new-sequence output.mp4
# Each directory comes from Traffic --sequence with the corresponding rig.
set -eu
cmp "$1/loads.csv" "$2/loads.csv"
title="ROBINSON PARK    •    WET    /    CLUB"
frames=24
if [ "${4:-}" = "--kerb" ]; then
    title="RIPPLE STRIP    •    1/5 SPEED"
    frames=12
fi
top=$(mktemp "${TMPDIR:-/tmp}/wet.XXXXXXXX")
trap 'rm -f "$top"' EXIT
rsvg-convert -o "$top" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="60">
<rect width="1536" height="60" fill="#10181f"/>
<g fill="#fafafc" font-family="Helvetica Neue,Helvetica,sans-serif" font-size="23" font-weight="bold">
<text x="22" y="38">BEFORE   /   0.39.8</text>
<text x="790" y="38" fill="#d4f32f">REVISED   /   0.39.9</text>
<text x="1518" y="38" text-anchor="end" font-weight="normal" font-size="18">$title</text>
</g></svg>
SVG
ffmpeg -y -v error -framerate "$frames" -i "$1/side-%03d.png" -framerate "$frames" -i "$2/side-%03d.png" \
  -framerate "$frames" -i "$1/eye-%03d.png" -framerate "$frames" -i "$2/eye-%03d.png" -i "$top" \
  -filter_complex '[0:v][1:v]hstack[a];[2:v][3:v]hstack[b];[a][b]vstack,pad=1536:924:0:60[p];[p][4:v]overlay,format=yuv420p' \
  -c:v libx264 -crf 16 -movflags faststart -an "$3"

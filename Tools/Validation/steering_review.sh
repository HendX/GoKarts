#!/bin/bash
# Usage from project root after the Before and After PoseReview captures.
set -eu
cd "${1:-dist/Fit Review}"
band=$(mktemp -d "${TMPDIR:-/tmp}/steering.XXXXXXXX")
trap 'rm -f "$band/title.png"; rmdir "$band"' EXIT
rsvg-convert -o "$band/title.png" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="64">
<rect width="1920" height="64" fill="#10181f"/>
<g fill="#ffffff" font-family="Helvetica Neue,Helvetica,sans-serif" font-size="25" font-weight="bold">
<text x="32" y="41">BEFORE   /   0.39.8</text>
<text x="992" y="41" fill="#d4f32f">REVISED   /   0.39.9</text>
<text x="1888" y="41" text-anchor="end" font-weight="normal" font-size="21">ROBINSON PARK    •    STEERING SWEEP</text>
</g></svg>
SVG
ffmpeg -y -v error -framerate 8 -i 'Before/club-quarter-%02d.png' -framerate 8 -i 'After/club-quarter-%02d.png' \
    -framerate 8 -i 'Before/club-eye-%02d.png' -framerate 8 -i 'After/club-eye-%02d.png' -i "$band/title.png" \
    -filter_complex '[0:v][1:v]hstack[q];[2:v][3:v]hstack[e];[q][e]vstack,pad=1920:1144:0:64[scene];[scene][4:v]overlay,split[f][r];[r]reverse,trim=start_frame=1:end_frame=24,setpts=PTS-STARTPTS[b];[f][b]concat=n=2:v=1:a=0,loop=loop=1:size=48:start=0,setpts=N/(8*TB),fps=24,format=yuv420p' \
    -c:v libx264 -crf 17 -movflags faststart -an Steering.mp4

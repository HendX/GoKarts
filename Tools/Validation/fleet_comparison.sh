#!/bin/bash
# Compare matching FleetReview runs. Usage is documented in Validation/Audit.
set -eu
before=$1
after=$2
film=$3
cmp "$before.csv" "$after.csv"
for images in "$before" "$after"; do
    test "$(find "$images" -name '???.png' -type f | wc -l)" -eq 150
done
work=$(mktemp -d)
trap 'rm -f "$work/header.png"; rmdir "$work"' EXIT
magick -size 1920x68 xc:'#11151b' -font '/System/Library/Fonts/Supplemental/Arial Bold Italic.ttf' \
    -pointsize 29 -fill '#f5f7fc' -annotate +24+45 'P1 HINDMARSH    /    BEFORE' \
    -fill '#e4fa36' -annotate +984+45 'P1 HINDMARSH    /    AFTER' \
    -font '/System/Library/Fonts/Supplemental/Arial Bold.ttf' -pointsize 18 -fill '#bec6d1' \
    -annotate +1682+43 'SOFTWARE PREVIEW' "$work/header.png"
ffmpeg -nostdin -v error -y -framerate 15 -i "$before/%03d.png" -framerate 15 -i "$after/%03d.png" \
    -loop 1 -framerate 15 -i "$work/header.png" \
    -filter_complex '[0:v][1:v]hstack=shortest=1[pair];[2:v][pair]vstack=shortest=1,format=yuv420p' \
    -an -frames:v 150 -c:v libx264 -crf 15 -movflags +faststart "$film"
ffprobe -v error -show_entries stream=width,height,duration,nb_frames,avg_frame_rate "$film"

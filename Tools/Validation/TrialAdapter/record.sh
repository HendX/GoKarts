#!/bin/bash
# Offline simulation recording, one frame per three 60 Hz input samples.
set -euo pipefail
cd "$(dirname "$0")/../../.."
: "${EMU_EGL:?Set EMU_EGL to a local ANGLE libEGL.dylib}"
mkdir -p .build
out=$(mktemp -d "$PWD/.build/weekend.XXXXXX")
export EMU_GAME_CAPTURE="$out" EMU_GAME_MOVIE=1 EMU_PCM_CAPTURE="$out"
bash Tools/Validation/TrialAdapter/run.sh
for frame in "$out"/frame-??.rgba "$out"/frame-???.rgba; do
    magick -size 960x540 -depth 8 "rgba:$frame" -flip -alpha off -quality 93 "${frame%.rgba}.jpg"
done
cat "$out"/frame-1???.rgba | ffmpeg -v error -f rawvideo -pixel_format rgba -video_size 960x540 -framerate 20 -i - \
    -f s16le -ar 48000 -ac 2 -i "$out/race.pcm" -vf vflip -pix_fmt yuv420p -c:v libx264 -crf 19 \
    -c:a aac -b:a 192k -movflags +faststart "$out/quick-race.mp4"
echo "$out"

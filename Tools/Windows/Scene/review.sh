#!/bin/bash
# Mac offscreen render test. Supply an authorised local ANGLE EGL library
# with SwiftShader support. No graphics runtime is copied into the kit.
set -euo pipefail
cd "$(dirname "$0")/../../.."
: "${EMU_EGL:?Set EMU_EGL to the absolute path of libEGL.dylib}"
out="$PWD/.build/scene-review"
kit="$PWD/.build/Windows-Check"
mkdir -p "$out"
bash Tools/Validation/TrialAdapter/run.sh "$kit/Scene"
EMU_TRIAL_CAPTURE="$out" .build/vector-parity/portable Sources/Apex .build/vector-parity/native.txt
clang -Wall -O2 Tools/Windows/Scene/Probe.c -o "$out/probe"
for f in track.ek3 track.vert track.frag; do ln -sf "$kit/Scene/$f" "$out/$f"; done
cd "$out"
if [[ ${1:-} == --movie ]]; then
    ./probe "$EMU_EGL" 3 | ffmpeg -v error -y -f rawvideo -pixel_format rgba -video_size 960x540 \
        -framerate 20 -i - -vf vflip -pix_fmt yuv420p -c:v libx264 -crf 22 -movflags +faststart lap.mp4
else
    ./probe "$EMU_EGL"
fi
for cam in driver chase; do
    magick -size 960x540 -depth 8 "rgba:$cam.rgba" -flip -alpha off "$cam.png"
    # MAE is a smoke alarm for broken camera or material submission.
    error=$(magick compare -metric MAE "$kit/Scene/mac-$cam.png" "$cam.png" null: 2>&1 || test $? -eq 1)
    echo "$cam MAE $error"
    python3 -c 'import sys; assert float(sys.argv[1].split("(")[1].split(")")[0]) < 0.05' "$error"
done

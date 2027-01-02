#!/bin/bash
# Run from a Mac checkout. Copy only the portable inputs, never the app or Git database.
set -eu
cd "$(dirname "$0")/../.."
out=.build/Windows-Check
mkdir -p "$out"
rsync -aR Sources/Apex/Baked/{HireKart.mesh,Surfaces.rgba} Sources/Apex/Paddock/*.mesh Tools/Windows/{Smoke.ps1,XInput/EmuXInput.h,XInput/TrialWindow.h,XInput/module.modulemap,Scene/SceneGL.h} "$out/"
bash Tools/Windows/Scene/bake.sh "$out/Scene"
# Exercise the exact package inputs, including the newly authored catalogue.
EMU_ASSET_ROOT="$out/Sources/Apex" bash Tools/Windows/compare.sh
source Tools/Windows/shared.sh
stage_check_sources "$out/Tools/Windows/Shared"
cp .build/vector-parity/native.txt "$out/"
cp Tools/Windows/Readme.txt Tools/Windows/Play.cmd Tools/Windows/Check.cmd "$out/"
echo "Copy $out to the Windows desktop and open Play.cmd to drive or Check.cmd to validate"

#!/bin/bash
# Run from a Mac checkout. Copy only the portable inputs, never the app or Git database.
set -eu
cd "$(dirname "$0")/../.."
out=.build/Windows-Check
mkdir -p "$out"
rsync -aR Sources/RacingCore/*.swift Sources/Apex/{ControllerInput.swift,IndexedMesh.swift,HireKart.mesh,Surfaces.rgba} Sources/Apex/Paddock/*.mesh Tools/Windows/{Routes.swift,Journeys.swift,Spatial.swift,Weekend.swift,Overlay.swift,Smoke.swift,Smoke.ps1,Xbox.swift,VenueProof.swift,Playable.swift,XInput/EmuXInput.h,XInput/TrialWindow.h,XInput/module.modulemap,Scene/SceneGL.h} "$out/"
bash Tools/Windows/Scene/bake.sh "$out/Scene"
# Exercise the exact package inputs, including the newly authored catalogue.
EMU_ASSET_ROOT="$out/Sources/Apex" bash Tools/Windows/compare.sh
cp .build/vector-parity/SharedEngine.swift "$out/Tools/Windows/"
cp .build/vector-parity/native.txt "$out/"
cp Tools/Windows/Readme.txt Tools/Windows/Play.cmd Tools/Windows/Check.cmd "$out/"
echo "Copy $out to the Windows desktop and open Play.cmd to drive or Check.cmd to validate"

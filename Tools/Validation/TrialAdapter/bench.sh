#!/bin/bash
set -eu
cd "$(dirname "$0")/../../.."
cache="$PWD/.build/cache"
src="$PWD/Tools/Validation/TrialAdapter"
cd .build/Windows-Check
swiftc -O -module-cache-path "$cache" -DPORTABLE_VECTORS -module-name RacingCore -package-name Apex \
  -whole-module-optimization -parse-as-library Sources/RacingCore/*.swift Sources/Apex/{IndexedMesh,ControllerInput}.swift \
  Tools/Windows/{SharedEngine,Routes,Spatial,Weekend,Overlay,Journeys,Playable}.swift "$src/Bench.swift" -o ../weekend-bench
../weekend-bench

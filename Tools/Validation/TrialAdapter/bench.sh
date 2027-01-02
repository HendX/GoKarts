#!/bin/bash
# Benchmark current code against a baked interface, even if the last VM
# staging directory contains an older simulation or HUD.
set -eu
cd "$(dirname "$0")/../../.."
scene=${1:-.build/Windows-Check/Scene}
[[ -s "$scene/interface.bin" ]] || { echo "Pass a baked Scene directory containing interface.bin" >&2; exit 1; }
out=.build/weekend-benchmark
mkdir -p "$out" .build/cache
source Tools/Windows/shared.sh
swiftc -O -module-cache-path .build/cache -DPORTABLE_VECTORS -DBAKED_SCENE -module-name RacingCore -package-name Apex \
  -whole-module-optimization -parse-as-library "${runtime_sources[@]}" Tools/Validation/TrialAdapter/Bench.swift -o "$out/run"
"$out/run" "$scene"

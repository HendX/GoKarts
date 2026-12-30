#!/bin/bash
# macOS host parity check. No Windows SDK or GPU assumed.
set -eu
cd "$(dirname "$0")/../.."
d=.build/vector-parity
mkdir -p "$d"
for mode in native portable; do
    flags=()
    if [[ $mode == portable ]]; then flags=(-DPORTABLE_VECTORS); fi
    swiftc -module-cache-path .build/cache ${flags[@]+"${flags[@]}"} -module-name RacingCore -package-name Apex -O -whole-module-optimization -parse-as-library Sources/RacingCore/*.swift Tools/Windows/Smoke.swift -o "$d/$mode"
    "$d/$mode" >"$d/$mode.txt"
done
python3 - <<'PY'
from pathlib import Path
def rows(mode):
    return [line.split() for line in Path(f'.build/vector-parity/{mode}.txt').read_text().splitlines()]
a,b=rows('native'),rows('portable')
assert len(a)==len(b)==16 and all(x[:2]==y[:2] for x,y in zip(a,b))
gap=max(abs(float(i)-float(j)) for x,y in zip(a,b) for i,j in zip(x[2:],y[2:]))
print('Max numeric difference across 16 runs',gap)
assert gap<0.001
PY

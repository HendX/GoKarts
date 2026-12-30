#!/bin/bash
# Run after release tests. Alternate RacingCore objects go only into this
# temporary diagnostic executable. Never link them into the application.
set -eu
d=$(mktemp -d .build/act-factors.XXXXXX)
trap 'rm -rf "$d"' EXIT
cp Sources/RacingCore/*.swift "$d/"
python3 - "$d" <<'PY'
from pathlib import Path
import sys
root = Path(sys.argv[1])
def replace(file,old,new):
    p = root/file
    s = p.read_text()
    if s.count(old)!=1: raise ValueError('Recheck assumptions for '+file)
    p.write_text(s.replace(old,new))
replace('Circuit.swift','public var surface: KartSurface { worldCircuit == .powerKart ? .concrete : venue.surface }',
'''static let testFloor = ProcessInfo.processInfo.environment["FLOOR"] == "concrete"
    public var surface: KartSurface { worldCircuit == .powerKart && Self.testFloor ? .concrete : venue.surface }''')
replace('Lap.swift','vehicle.clearance*0.75 : vehicle.clearance',
        'Float(ProcessInfo.processInfo.environment["EXTRA"]!)! : vehicle.clearance')
replace('Lap.swift','Int(ceil(0.5*vehicle.wheelbase/track.step))',
        'Int(ProcessInfo.processInfo.environment["HALF_SPAN"]!)!')
PY
swiftc -frontend -sdk "$(xcrun --show-sdk-path)" -target "$(uname -m)-apple-macosx14.0" -c -O \
    -whole-module-optimization -disable-sandbox -module-cache-path .build/cache -package-name Racing \
    -module-name RacingCore -enable-testing "$d"/*.swift -o "$d/core.o"
grep -v '/RacingCore.build/' .build/release/Apex.product/Objects.LinkFileList > "$d/link"
cat > "$d/probe.swift" <<'SWIFT'
import Foundation
@testable import RacingCore
@testable import Apex
@main struct Trial {
    static func main() {
        let pilot = P1Benchmark(Lap(Circuit(world:.powerKart),.electric))
        let runs = pilot.drivenLaps(count:4)
        precondition(runs.count == 4)
        let valid = runs.allSatisfy { $0.clean && $0.stayedOnRoad && $0.apexTimes.count == 15 }
        print(runs.dropFirst().map { String($0.time) }.joined(separator:",") + (valid ? ",True" : ",False"))
    }
}
SWIFT
swiftc -O -Xfrontend -disable-sandbox -Xcc -fmodule-map-file=.build/release/Optics.build/module.modulemap \
    -lc++ -I .build/release/Modules -module-cache-path .build/cache -parse-as-library \
    "$d/probe.swift" "$d/core.o" @"$d/link" -o "$d/probe"
echo floor,extra_clearance_m,peak_half_span_samples,lap2_s,lap3_s,lap4_s,clean_all
for floor in sealed concrete; do
    for extra in 0.82 0.615 0.41 0; do
        for span in 2 1; do
            printf '%s,%s,%s,' "$floor" "$extra" "$span"
            FLOOR=$floor EXTRA=$extra HALF_SPAN=$span "$d/probe"
        done
    done
done

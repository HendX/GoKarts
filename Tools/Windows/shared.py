"""Assemble Foundation-only engine declarations into the single-module Windows kit."""
from pathlib import Path
import re
import sys

out = Path(sys.argv[1])
out.mkdir(parents=True,exist_ok=True)
parts = ['import Foundation\n#if canImport(simd) && !PORTABLE_VECTORS\nimport simd\n#endif\n']
def include(name,start=None,end=None,folder='Sources/Apex'):
    source = Path(folder,name+'.swift').read_text()
    if start:
        source=source[source.index(start):]
    if end:
        source=source[:source.index(end)]
    parts.append('// '+name+'.swift\n'+re.sub(r'^import .*$', '', source, flags=re.M))
for name in ['EventTiming','RivalDriver','RivalTraffic','RivalRecovery','SprintExhaust','Effects','TrafficSound','AcousticScreen']:
    include(name)
include('SideWarnings','struct SideTraffic','struct SideWarnings')
include('Wardrobe','struct PaintCatalogue:', 'extension PaintCatalogue',folder='Tools/Windows/Scene')
include('GameFlow','enum EventMenuAction:', 'extension WorldCircuit {')
include('GameFlow','extension Circuit {\n    static let melbourneRevision', 'typealias MobileMeetingSave')
include('Driver','struct DriverAttention')
include('HallAcoustics','struct DiffuseReturn')
include('Sound','struct SoundState','protocol GameAudioOutput')
include('RaceHeader','extension SprintRace','private struct TimingTower')
include('RaceDisplay','enum SettingsCategory:', 'struct QuickRaceSummary')
include('RaceDisplay','struct RaceOrder','struct RaceResultsTable')
include("Hindmarsh","enum Hindmarsh","    static let concrete")
parts.append("}")
# Retain the production start, fixed ticks, run-in, classification and sound mix.
# Exclude SwiftUI, Metal scene, persistence and Course's geometry caches.
include("SoloRun","final class SoloRun","    var scene: Scene")
include("SoloRun","    var sound: SoundState","/// Touch starts")
solo = parts.pop(-2) + parts.pop()
for line in ["    let timing: TimeTrial", "        timing = TimeTrial(car,pace:.solo,storage:storage,race:racing)",
             "        timing.update(drive,finished:drive.laps != before,field:field)",
             "        let before = drive.laps", "    var camera = Camera.chase",
             "        state.ventilation = course.ventilation(at:p)",
             "        if let hall = course.acoustics { state.reflections = hall.returns(at:p) }"]:
    assert line in solo, line
    solo = solo.replace(line,'')
parts.append(solo.replace("course.acoustics?.screen","nil").replace("digital:false","digital:digital")
             .replace("input: Controls) {","input: Controls, digital: Bool = false) {"))
(out/'SharedEngine.swift').write_text('\n'.join(parts))

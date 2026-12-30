#!/bin/bash
# Run in the project root after a release test build. Write a new measurement
# set rather than modifying the archived baseline.
set -eu
out=$(mktemp -d .build/review.XXXXXXXX)
echo "Results in $out"
.build/release/PhysicsLab --suite "$out"
.build/release/PhysicsLab --handling "$out/handling.csv"
.build/release/PhysicsLab --recovery "$out/recovery.csv"
.build/release/PhysicsLab --crawl "$out/crawl.csv"
.build/release/PhysicsLab --brake-sweep "$out/brake-sweep.csv"
.build/release/PhysicsLab --forces "$out/forces.csv"
python3 Tools/Validation/force_check.py "$out/forces.csv" >"$out/force-summary.csv"
bash Tools/Validation/run.sh Rim >"$out/rim.csv"
bash Tools/Validation/run.sh RigControl >"$out/controls.csv"
cmp Validation/Rig/controls-0392.csv "$out/controls.csv"
python3 Tools/Validation/brake_check.py "$out"
.build/release/Apex --p1-benchmark > "$out/production.txt"
.build/release/Apex --p1-benchmark --four-contact > "$out/original-pilot.txt"
.build/release/Apex --p1-benchmark --four-contact --preview-pilot > "$out/preview.txt"
bash Tools/Validation/run.sh Cadence > "$out/after.csv"
bash Tools/Validation/run.sh FramePacing > "$out/camera-after.csv"
bash Tools/Validation/run.sh IndoorGeometry > "$out/indoor-geometry.csv"
bash Tools/Validation/run.sh Transfer > "$out/transfer.csv"
bash Tools/Validation/run.sh Contacts > "$out/contacts.csv"
bash Tools/Validation/run.sh Rentals > "$out/rentals.csv"
bash Tools/Validation/run.sh Audio "$out/rooms.raw" > "$out/acoustics.txt"
bash Tools/Validation/run.sh PassBy "$out/pass.raw" > "$out/pass.csv"
.build/check-PassBy "$out/pass-repeat.raw" > /dev/null
cmp "$out/pass.raw" "$out/pass-repeat.raw"
bash Tools/Validation/run.sh CornerExit > "$out/exit.csv"
bash Tools/Validation/run.sh LoadTrace > "$out/load.csv"
bash Tools/Validation/run.sh SprintAudit > "$out/observation.csv"
.build/check-SprintAudit --meter-throttle > "$out/metered.csv"
.build/check-SprintAudit --wet > "$out/wet.csv"
.build/check-SprintAudit --wet --meter-throttle > "$out/wet-metered.csv"
bash Tools/Validation/run.sh Sprint > "$out/sprint.csv"
.build/check-Transfer --sweep > "$out/sweep.csv"
bash Tools/Validation/run.sh Traffic > "$out/traffic.csv"
.build/check-Traffic --holdout --long > "$out/indoor-field.csv"
.build/check-Traffic --indoor-stress > "$out/indoor-starts.csv"
.build/check-Traffic --indoor-stress --impacts > "$out/indoor-contacts.csv"
python3 Tools/Validation/indoor_check.py "$out"
.build/check-Traffic --holdout > "$out/holdout.csv"
.build/check-Traffic --long > "$out/grid.csv"
.build/check-Traffic --holdout --outdoor > "$out/sprints.csv"
.build/check-Traffic --holdout --outdoor --long > "$out/field.csv"
.build/check-Traffic --starts --long > "$out/starts.csv"
.build/check-Traffic --starts --long --impacts > "$out/incidents.csv"
.build/check-Traffic --reserve --long > "$out/reserve.csv"
.build/check-Traffic --reserve --long --impacts > "$out/reserve-incidents.csv"
.build/check-Traffic --merge > "$out/merge.csv"
.build/check-Traffic --approach > "$out/approach.csv"
.build/check-Traffic --challenge > "$out/unseen.csv"
.build/check-Traffic --challenge --impacts > "$out/unseen-incidents.csv"
python3 Tools/Validation/traffic_check.py "$out"
python3 - "$out" <<'PY'
import csv, math, sys
from pathlib import Path
folder = Path(sys.argv[1])
def read(name):
    with (folder/name).open() as f:
        return list(csv.DictReader(f))
def require(ok, message):
    if not ok:
        raise SystemExit(message)
cars = read('cadence.csv')
merge = read('merge.csv')
require([int(r['tick']) for r in merge] == list(range(900,1441))
        and all(int(float(r['impacts'])) == 0 for r in merge)
        and int(float(merge[-1]['playerImpacts'])) <= 2,
        'Secondary impact during Nuriootpa slide recovery')
geometry = read('indoor-geometry.csv')
require(len(geometry) == len({(r['station'],r['camera']) for r in geometry}) == 12 and
        all(0 < int(r['vertexBytes']) < 30000000 and 0 < int(r['instances']) and
            0 < int(r['submittedTriangles']) < 300000 for r in geometry), 'P1 geometry cost or missing stacks')
require(len(cars) == 28 and all(float(row['positionDeltaM']) == float(row['yawDeltaRadSec']) == 0 for row in cars), 'Vehicle cadence mismatch')
rim = read('rim.csv')
require(len({tuple(row[k] for k in ('kart','scenario','hz','lock','sign')) for row in rim}) == len(rim) == 72 and
        all(int(r['opposed']) == 0 and int(r['guarded']) == 0 and float(r['peak']) > 0 and
            0 <= float(r['msToBuild']) <= 1000/int(r['hz'])+0.01 for r in rim), 'Column reversal regression')
frames = read('camera-after.csv')
require(len(frames) == 7 and all(row['frozenEye'] == row['frozenKart'] == '0' for row in frames)
        and len({(row['finalX'], row['finalY']) for row in frames}) == 1, 'Camera stalled or scoring diverged')
races = read('after.csv')
for number in '123':
    entries = [row for row in races if row['driver'] == number]
    require(len({row['fps'] for row in entries}) == 7 and len({tuple(row[k] for k in ('station','speed','x','y')) for row in entries}) == 1 and all(float(row['time']) == 15 for row in entries), 'Race cadence mismatch for rival '+number)
for event,count,limit in [('traffic.csv',108,120),('holdout.csv',108,120),('grid.csv',144,360),
                          ('sprints.csv',216,120),('field.csv',288,360),('starts.csv',288,360),('reserve.csv',288,360)]:
    rows = read(event)
    require(len(rows) == count and all(0 < float(row['finish']) < limit for row in rows), 'Incomplete race in '+event)
    if event in ('grid.csv','field.csv','starts.csv','reserve.csv'):
        require(max(float(r['slowSeconds']) for r in rows) < 8, 'Prolonged stop in '+event)
        # Preserve the previous build's per-driver counts as regression ceilings.
        limit_impacts,limit_player = {'grid.csv':(176,74),'field.csv':(234,106),
                                      'starts.csv':(374,170),'reserve.csv':(388,177)}[event]
        require(sum(int(r['impacts']) for r in rows if r['number']=='0') <= limit_player,
                'Player contact regression in '+event)
        require(sum(int(r['impacts']) for r in rows) <= limit_impacts, 'Contact regression in '+event)
    print(event, 'finishers', len(rows), 'per-kart impacts', sum(int(r['impacts']) for r in rows))
exit_rows = read('exit.csv')
require(len(exit_rows) == 336 and all(math.isfinite(float(x)) for r in exit_rows for x in r.values()),
        'Missing or invalid corner exit samples')
full = [r for r in exit_rows if float(r['cap']) == 1]
require([int(float(r['tick'])) for r in full] == list(range(1049,1325,5)) and
        max(abs(float(r['beta'])) for r in full) < 0.15 and float(full[-1]['station']) > 115,
        'Frozen countersteer regression')
trace = read('load.csv')
for name, end in [('wetPreview',374),('wetOriginal',374),('wetMetered',374),('dryMonarto',324)]:
    sector = [r for r in trace if r['test'] == name]
    require(sector and float(sector[-1]['s']) > end and
            all(float(r['loadL']) >= 0 and float(r['loadR']) >= 0 and
                abs(float(r['beta'])) < 0.15 for r in sector), 'Exit trace regression '+name)
circle = read('recovery.csv')
require(len(circle) == len({(r['vehicle'],r['model'],r['phase']) for r in circle}) == 40,
        'Incomplete circle comparison')
sprint = {r['phase']:r for r in circle if r['vehicle'] == '2-stroke' and r['model'] == 'contacts'}
require(float(sprint['approach']['rmsRadiusM']) < 0.12 and
        float(sprint['over']['peakErrorM']) < 6 and float(sprint['over']['peakBetaRad']) < 0.1 and
        float(sprint['ease']['settleS']) < 7.5 and int(sprint['ease']['skidTicks']) == 0 and
        float(sprint['ease']['peakBetaRad']) < 0.1, 'Increasing or decreasing skidpad regression')
# Retain the hard brake case as an explicit open problem.
print('Emergency return, peak sideslip rad / settle s',sprint['return']['peakBetaRad'],sprint['return']['settleS'])
crawl = read('crawl.csv')
require(len(crawl) == len({(r['model'],r['startMps'],r['steer'],r['gas']) for r in crawl}) == 84
        and all(float(r['finalMps']) == 0 for r in crawl), 'Missing crawl test or residual motion')
for start in (0,1.7):
    for steering in (0,-0.8,0.8):
        group = [r for r in crawl if r['model'] == 'contacts' and float(r['startMps']) == start
                 and float(r['steer']) == steering]
        speeds = [float(r['speed6s']) for r in group]
        require(len(group) == 7 and speeds[0] == 0 and all(b > a for a,b in zip(speeds,speeds[1:]))
                and float(group[4]['gas']) == 0.17 and float(group[4]['speed3s']) > 0.75,
                'Pedal progression regression')
for experiment in ('observation.csv','metered.csv','wet.csv','wet-metered.csv'):
    group = read(experiment)
    keys = ('circuit','reversed','patches','driver','target')
    require(len(group) == len({tuple(r[k] for k in keys) for r in group}) == 128, 'Missing sprint cases')
    for model in ('false','true'):
        cases = [r for r in group if r['patches'] == model]
        passed = [r for r in cases if r['laps'] == r['noContact'] == r['onRoad'] == '3' and float(r['peakBetaRad']) < 0.25]
        print(experiment, 'four contacts', model, 'three steady on-road laps', len(passed), 'of', len(cases))
        require(len(cases) == len(passed) == 64, 'Sprint regression '+experiment+' contacts='+model)
passes = read('pass.csv')
duo = [r for r in passes if r['voices'] == '2']
require(len(duo) == 4 and all(min(float(r['leftRMS']),float(r['rightRMS'])) > 0.01 for r in duo),
        'Passing source lost from the mix')
require(len(passes) == 12 and all(0 < float(r['peak']) < 0.9 for r in passes), 'Pass-by audio headroom')
rentals = read('rentals.csv')
require(len(rentals) == 88 and all(r['completed'] == r['clean'] == '3' and float(r['peakBetaRad']) < 0.25
                                    for r in rentals), 'Rental transfer regression')
electric = [row for row in read('contacts.csv') if row['vehicle'] == 'Electric']
require(len({(r['venue'],r['preview']) for r in electric}) == 16 and all(
    r['completed'] == r['clean'] == '3' and float(r['peakBetaRad']) < 0.25 and
    float(r['maxShaftErrorMps']) < 1e-5 for r in electric), 'Indoor transfer, sideslip or axle regression')
for row in read('transfer.csv'):
    if row['contactsModel'] == 'true':
        require(row['clean'] == '3', 'Nominal four-contact regression '+str(row))
    if row['clean'] != '3':
        print('Review', row)
PY

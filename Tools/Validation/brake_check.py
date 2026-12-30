"""Verify all brake-response branches and write the one-second comparison table."""
import csv
from itertools import groupby
from math import isfinite
from pathlib import Path
import sys


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def check(folder):
    with (folder / 'brake-sweep.csv').open() as f:
        rows = list(csv.DictReader(f))
    caps = [0, 1e-5, .25, .50, .60, .70, .75, .80, .85, .90, .95, 1]
    require(len(rows) == 3 * 2 * len(caps) * 120, 'Incomplete brake sweep')
    groups = {}
    for k, batch in groupby(rows, lambda r: (int(r['approachS']), r['direct'], float(r['cap']))):
        series = [{name: float(val) for name, val in r.items() if name != 'direct'} for r in batch]
        require([r['tick'] for r in series] == list(range(1, 121)), f'Tick order in {k}')
        require(all(isfinite(x) for r in series for x in r.values()), f'Non-finite value in {k}')
        require(all(min(r['rearN'], r['frontN'], r['tread']) >= 0 and
                    0 <= r['frontUsage'] <= 1 and 0 <= r['rearUsage'] <= 1 for r in series),
                f'Contact state outside range in {k}')
        groups[k] = series
    results = []
    for approach in [8, 10, 12]:
        for direct in ['false', 'true']:
            for cap in caps:
                k = (approach, direct, cap)
                require(k in groups, f'Missing branch {k}')
                series = groups[k]
                lock = [r['tick'] for r in series if r['tread'] == 0]
                peak = max(abs(r['beta']) for r in series)
                first = series[0]['brake']
                if direct == 'true':
                    require(first == cap, f'Direct pedal delay in {k}')
                elif cap > 0:
                    require(0 < first < cap, f'Filtered pedal response in {k}')
                if cap <= .75:
                    require(not lock and peak < .05, f'Moderate brake instability in {k}')
                require(peak < .85, f'Brake recovery deteriorated in {k}')
                results.append([*k, round(lock[0]*1000/120, 3) if lock else '', len(lock),
                                peak, min(r['rearN'] for r in series), series[-1]['speed']])
    with (folder / 'pressure.csv').open('w', newline='') as f:
        writer = csv.writer(f, lineterminator='\n')
        writer.writerow(['approachS', 'direct', 'cap', 'firstLockMs', 'lockedTicks', 'peakAbsBetaRad',
                         'minRearN', 'endMps'])
        writer.writerows(results)
    print('Verified', len(results), 'brake branches and', len(rows), 'samples')


if __name__ == '__main__':
    check(Path(sys.argv[1]))

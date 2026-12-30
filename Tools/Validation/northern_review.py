"""Audit the Northern Adelaide replays, including the Classic pit-mouth regression."""
from collections import defaultdict
import csv
from pathlib import Path
import sys

root = Path(sys.argv[1])
courses = {"Holden": 10, "Championship": 15, "Classic": 9, "Adult": 10, "Junior": 8}

def read(name):
    with (root/name).open() as f:
        return list(csv.DictReader(f))

def check(condition, failure):
    if not condition:
        raise ValueError(failure)

solo = read('play/runs.csv')
expected = {(name,reverse,n) for name in courses for reverse in ('false','true') for n in range(1,4)}
for row in solo:
    site = row['venue']
    expected.remove((site,row['reverse'],int(row['lap'])))
    check(row['clean']=='true' and int(row['apexes'])==courses[site] and not int(row['run_impact_count']),row)
check(not expected,expected)

sites = ('OZ EKARTS','Southern Go Kart Club','X Karts')
gates = [r for r in read('finalgates/access.csv') if r['site'].startswith(sites)]
check(len(gates)==10, 'Missing pit comparisons')
for row in gates:
    check(row['pit_intervals']=='1' and row['swept_hits']=='0',row)

total=0
for file,seeds in [('final-north',[1,78]), ('final-extra',[107,113,128,139,151,163]), ('holdout',[19,32,57,100])]:
    points=defaultdict(list)
    expected={(site+direction,weather,level,str(seed)) for site in courses
              for direction in ('','-reverse') for weather in (['dry'] if site=='Holden' else ['dry','wet'])
              for level in ('club','sport','pro') for seed in seeds}
    for r in read(file):
        k=tuple(r[t] for t in ('venue','conditions','difficulty','seed'))
        points[k].append(int(r['number']))
        check(0 < float(r['finish']) <= 360,r)
    check(set(points)==expected,expected.symmetric_difference(points))
    for race,field in points.items():
        check(sorted(field)==[0,1,2,3],race)
    total+=len(points)
print(f"{len(solo)} clean solo laps, {len(gates)} clear service paths, {total} races and {4*total} finishers")

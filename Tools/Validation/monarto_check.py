"""Validate the default one-lap Monarto field and reconcile each entrant's impacts.

python3 Tools/Validation/monarto_check.py traffic-after.csv incidents-after.csv
"""
from collections import Counter
import csv
from itertools import product
from pathlib import Path
from statistics import mean
import sys

def read(path):
    with Path(path).open() as file:
        return list(csv.DictReader(file))

def identity(row):
    return tuple(row[key] for key in ('venue', 'conditions', 'difficulty', 'seed', 'number'))

def validate(races, incidents, holdout=False):
    lengths = dict(zip('ABCD', (1020,840,780,580)))
    routes = {f'monarto{k}-{d}': size for k,size in lengths.items() for d in ('cw','ccw')}
    seeds = ('3','5','11','17','49','82') if holdout else ('1','78')
    expected = set(product(routes, ('dry','wet'), ('club','sport','pro'), seeds, ('1','2','3')))
    records = {identity(r): r for r in races}
    if len(records) != len(races) or set(records) != expected:
        raise ValueError('Missing, unknown or duplicate entrant')
    strikes = Counter(identity(r) for r in incidents)
    for r in incidents:
        key = identity(r)
        if (key not in expected or r['kind'] not in ('wall','kart')
                or not 0 <= float(r['time']) <= float(records[key]['finish'])
                or not 0 <= float(r['impactSpeed']) < 8):
            raise ValueError(f'Invalid or severe incident {r}')
    for k,r in records.items():
        if (not 0 < float(r['finish']) < 120 or not 0 <= float(r['slowSeconds']) < 8
                or not abs(float(r['distance'])-routes[k[0]]) < 0.01
                or strikes[k] != int(r['impacts'])):
            raise ValueError(f'Unfinished, stalled, wrong length or unaccounted impact {r}')
    for route in routes:
        runs = [r for r in races if r['venue']==route]
        count = sum(int(r['impacts']) for r in runs)
        duration = mean(float(r['finish']) for r in runs)
        print(f'{route}   {len(runs)} finishes   {count} driver impacts   {duration:.3f} s mean')

if __name__ == '__main__':
    validate(read(sys.argv[1]), read(sys.argv[2]), '--holdout' in sys.argv[3:])

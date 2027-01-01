"""Compare simulated crossing times, ignoring host wall time and compiler speed."""
from math import isfinite
from pathlib import Path
import sys


def crossings(path):
    runs = {}
    for line in Path(path).read_text().splitlines():
        if line.startswith("Journey "):
            _, key, page, _, laps, _, _, _, seconds = line.split()
            if key in runs or not isfinite(float(seconds)):
                raise ValueError(f"Invalid crossing for journey {key} in {path}")
            runs[key] = (page, int(laps), float(seconds))
    return runs


native, portable = map(crossings, sys.argv[1:])
if not native or native.keys() != portable.keys():
    raise SystemExit("Missing journey results")
errors = {}
for key, (page, laps, time) in native.items():
    other, count, flag = portable[key]
    if (page, laps) != (other, count):
        raise SystemExit(f"Journey {key} ended on a different screen or lap")
    errors[key] = abs(time - flag)
worst = max(errors, key=errors.get)
print(f"{len(errors)} journeys, largest flag difference {errors[worst]*1000:.3f} ms in journey {worst}")
if errors[worst] > 1 / 120:
    raise SystemExit("Flag difference exceeded one 120 Hz simulation step")

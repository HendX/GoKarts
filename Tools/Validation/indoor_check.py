"""Check complete indoor fields, including the moving driver on holdout seeds."""
from collections import Counter
from pathlib import Path
from itertools import product
import csv
import math
import sys


def check(path, seeds, laps):
    expected = set(product(("P1", "Dock"), ("club", "sport", "pro"), seeds, range(4)))
    totals = {venue: [0, 0] for venue in ("P1", "Dock")}
    slowest = 0.0
    expected_hits = Counter()
    with path.open() as stream:
        for row in csv.DictReader(stream):
            venue = row["venue"]
            number = int(row["number"])
            key = (venue, row["difficulty"], int(row["seed"]), number)
            if key not in expected or row["conditions"] != "dry":
                raise ValueError(f"Unexpected or duplicate start {key}")
            expected.remove(key)
            finish, distance, slow = (float(row[k]) for k in ("finish", "distance", "slowSeconds"))
            hits = int(row["impacts"])
            if not (0 < finish < 120*laps and math.isfinite(distance) and distance >= 299*laps
                    and 0 <= slow < 8 and hits >= 0):
                raise ValueError(f"Incomplete race or prolonged stop in {path.name} {row}")
            expected_hits[key] = hits
            totals[venue][0] += hits
            if number == 0:
                totals[venue][1] += hits
            slowest = max(slowest, slow)
    if expected:
        raise ValueError(f"Missing {len(expected)} starters in {path.name}")
    print(path.name, "driver impacts [all, player]", totals, "maximum seconds below 1 m/s", slowest)

    return totals, +expected_hits


def check_contacts(path, totals, expected):
    observed = Counter()
    severe = Counter()
    with path.open() as stream:
        for row in csv.DictReader(stream):
            venue, kart = row["venue"], int(row["number"])
            speed = float(row["impactSpeed"])
            if not (row["conditions"] == "dry" and row["kind"] in ("wall","kart")
                    and 0 <= speed < math.inf and 0 < float(row["time"]) < 120):
                raise ValueError(f"Invalid contact {row}")
            observed[venue, row["difficulty"], int(row["seed"]), kart] += 1
            if speed > 4:
                severe[venue] += 1
    if expected != observed:
        raise ValueError("Impact log does not match the race field")
    # Keep the two sites separate so better Dock starts cannot hide a
    # P1 regression. Compare driver counts, including both sides of a hit.
    reference = Path(__file__).resolve().parents[2] / "Validation/Fieldwork/starts.csv"
    with reference.open() as stream:
        rows = list(csv.DictReader(stream))
    for venue, counts in totals.items():
        baseline = [r for r in rows if r["venue"] == venue and r["build"] == "78"]
        limits = [sum(int(r[k]) for r in baseline) for k in ("all_hits","player_hits")]
        above = sum(int(r["above4_player"])+int(r["above4_rival"]) for r in baseline)
        if any(n > limit for n,limit in zip(counts,limits)) or severe[venue] > above:
            raise ValueError(f"{venue} contact regression vs build 78. Review {counts} vs {limits}, "
                             f"{severe[venue]} above 4 m/s vs {above}.")
        print(venue, severe[venue], "driver impacts above 4 m/s")


if __name__ == "__main__":
    out = Path(sys.argv[1])
    check(out / "indoor-field.csv", (3, 5, 11, 17, 49, 82), 3)
    totals, expected = check(out / "indoor-starts.csv", range(200, 320), 1)
    check_contacts(out / "indoor-contacts.csv", totals, expected)

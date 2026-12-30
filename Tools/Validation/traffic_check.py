"""Reconcile per-driver contact totals with the incident trace from the same grid."""
import csv
import math
import sys
from collections import Counter
from pathlib import Path


def check(folder, suffix="", reserve=False, challenge=False):
    def read(stem):
        if reserve:
            stem = "reserve" if stem == "starts" else "reserve-incidents"
        elif challenge:
            stem = "unseen" if stem == "starts" else "unseen-incidents"
        with (folder / (stem + suffix + ".csv")).open() as f:
            return list(csv.DictReader(f))

    def identity(row):
        return tuple(row[k] for k in ("venue", "conditions", "difficulty", "seed", "number"))

    results = read("starts")
    expected = {identity(r): int(r["impacts"]) for r in results}
    if len(results) != (432 if challenge else 288) or len(expected) != len(results) or min(expected.values()) < 0:
        raise ValueError("Incomplete or duplicated race field")
    finish = {identity(r): float(r["finish"]) for r in results}
    if not all(0 < finish[identity(r)] < 360 and 0 <= float(r["slowSeconds"]) < 8 for r in results):
        raise ValueError("Unfinished race or prolonged stop")
    grouped = Counter()
    observed = Counter()
    for r in read("incidents"):
        key = identity(r)
        if key not in expected or r["kind"] not in ("wall", "kart"):
            raise ValueError(f"Unknown driver or contact source in {r}")
        if not (0 <= float(r["time"]) <= finish[key] and 0 <= float(r["impactSpeed"]) < math.inf):
            raise ValueError(f"Invalid contact time or closing speed in {r}")
        observed[key] += 1
        grouped[r["venue"], r["number"] == "0", r["kind"]] += 1
    for key, total in expected.items():
        if observed[key] != total:
            raise ValueError(f"{key} has {observed[key]} contact records, expected {total}")
    return grouped


if __name__ == "__main__":
    reference = Path(__file__).resolve().parents[2] / "Validation/Rig/Traffic"
    original = check(reference)
    current = check(Path(sys.argv[1]))
    if current["Dock", True, "wall"] > 5:
        raise ValueError("Repeated player wall strikes at Dock")
    outdoor_walls = sum(current[venue, False, "wall"] for venue in ("Monarto", "Nuriootpa"))
    if outdoor_walls > 4:
        raise ValueError("Sprint rivals losing control on corner entry")
    def compare(previous, updated):
        for venue in sorted({k[0] for k in previous} | {k[0] for k in updated}):
            for player in (True, False):
                results = []
                for kind in ("kart", "wall"):
                    key = venue, player, kind
                    results.append(f"{kind} {previous[key]} to {updated[key]}")
                print(venue, "player" if player else "rivals", ", ".join(results))

    compare(original, current)
    print("Reserve seeds")
    baseline = reference.parents[1] / "Connection/Traffic"
    before = check(baseline, "-before", reserve=True)
    reserve = check(Path(sys.argv[1]), reserve=True)
    if reserve["Dock", False, "wall"] > before["Dock", False, "wall"]:
        raise ValueError("Linked rival wall strikes in reserve Dock races")
    compare(before, reserve)
    folder = Path(sys.argv[1])
    if (folder / "unseen.csv").exists() or (folder / "approach.csv").exists():
        print("Challenge seeds")
        prior = check(baseline.parents[1] / "Rejoin", "-before", challenge=True)
        after = check(folder, challenge=True)
        compare(prior, after)
        with (folder / "approach.csv").open() as f:
            trace = list(csv.DictReader(f))
        # Compare at fixed race times before the two original strikes. The
        # nominal road envelope includes body clearance, not the actual wall.
        for venue, end in (("Dock", 34.28), ("Nuriootpa", 17.96)):
            samples = [r for r in trace if r["venue"] == venue and end-1.8 < float(r["time"]) < end]
            if len({r["time"] for r in samples}) != 36:
                raise ValueError("Missing approach samples for " + venue)
            outside = [abs(float(r["lane"])) - float(r["limit"]) for r in samples]
            if not all(value < 0.5 for value in outside):
                raise ValueError("Wide rejoin at " + venue)
            print(venue, "peak cross-track speed",
                  round(max(abs(float(r["crossSpeed"])) for r in samples), 3), "m/s")
        for file in ("incidents", "reserve-incidents", "unseen-incidents"):
            with (folder / (file + ".csv")).open() as f:
                rows = list(csv.DictReader(f))
            peak = max(float(r["impactSpeed"]) for r in rows)
            print(file, "peak closing speed", round(peak, 3), "m/s")
            if any(r["venue"] == "Monarto" and r["conditions"] == "dry" and r["difficulty"] == "pro"
                   and r["seed"] == "151" and r["number"] == "0" and r["kind"] == "wall"
                   and float(r["impactSpeed"]) > 5 for r in rows):
                raise ValueError("Player wall strike after Monarto slide in Pro 151")
            if peak > 8:
                raise ValueError("High-speed contact in " + file)
            if any(r["difficulty"] == "pro" and r["seed"] == "100" and r["number"] == "1"
                   and r["kind"] == "wall" and (r["venue"], r["conditions"]) in
                   {("Dock", "dry"), ("Nuriootpa", "wet")} for r in rows):
                raise ValueError("Rejoin wall impact in Pro 100")

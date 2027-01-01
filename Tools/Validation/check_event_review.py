"""Compare MenuReview event traces and alternating Profile host samples."""
from pathlib import Path
from statistics import median
import csv
import re
import sys

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "Validation/Portable/events"


def trace(name):
    # Swift prints dictionaries in process-specific order. Preserve ordered arrays.
    def ordered(match):
        return "[" + ",".join(sorted(match[1].split(", "))) + "]"

    return [re.sub(r"\[([^\]]+:[^\]]*)\]", ordered, line)
            for line in (root / name).read_text().splitlines()
            if line.startswith("[") and not line.startswith("[Race]")]


before, after = trace("before.txt"), trace("after.txt")
assert len(after) == 72 and before == after, "Custom event trace changed"
assert len(trace("gp.txt")) == 36
assert len(trace("timed.txt")) == 4
crossings = re.findall(r"crossing ([0-9.]+) · flag (true|false)", (root / "timed.txt").read_text())
assert sum(flag == "true" for _, flag in crossings) == 4
assert all((float(seconds) >= 60) == (flag == "true") for seconds, flag in crossings)
print("72 identical custom rounds, 36 GP rounds, 4 timed rounds with correct flags")

samples = {}
for build in (148, 149):
    samples[build] = []
    for run in range(1, 4):
        with (root / f"profile-{build}-{run}.csv").open() as f:
            samples[build].append(list(csv.DictReader(f)))
        assert len(samples[build][-1]) == 4

for i in range(4):
    fields = ("venue", "opponents", "dynamic_vertices", "static_mesh_bytes", "vertex_sample")
    signatures = {tuple(run[i][key] for key in fields) for runs in samples.values() for run in runs}
    assert len(signatures) == 1, "Profile scenario or sampled geometry changed"
    print(*next(iter(signatures))[:2])
    for build, runs in samples.items():
        print(build, *(key + "=" + str(median(float(run[i][key]) for run in runs))
                       for key in ("frame_p50_ms", "frame_p95_ms", "mesh_p50_ms")))

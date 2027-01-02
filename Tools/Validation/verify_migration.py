"""Check pinned same-host batch and image signatures without updating them."""
import csv
import hashlib
from pathlib import Path
import sys


def verify(root):
    fixtures = Path(__file__).resolve().parents[2] / "Validation" / "TrackStudio"
    expected = {}
    for line in (fixtures / "reference.sha256").read_text().splitlines():
        digest, name = line.split("  ", 1)
        expected[name] = digest
    actual = {f.name for f in root.glob("*.csv") if f.name != "report.csv"}
    actual.update(f.name for f in root.glob("*-legacy.png"))
    errors = [f"Unexpected or missing reference {name}" for name in sorted(actual ^ expected.keys())]
    for name in actual & expected.keys():
        for variant in {name, name.replace("-legacy.png", "-candidate.png")}:
            item = root / variant
            if not item.is_file() or hashlib.sha256(item.read_bytes()).hexdigest() != expected[name]:
                errors.append(f"Inspect {item}")
    with (fixtures / "migration.csv").open() as f:
        matrix = {r["route"]: r for r in csv.DictReader(f)}
    with (root / "report.csv").open() as f:
        results = list(csv.DictReader(f))
    if {r["route"] for r in results} != matrix.keys() or len(results) != len(matrix):
        errors.append("Route inventory changed")
    for result in results:
        key = result["route"]
        for field in ("site", "environment", "samples", "emitters", "impacts", "ai_finished", "pairs"):
            if result[field] != matrix.get(key, {}).get(field):
                errors.append(f"Review {key} {field}")
    if errors:
        raise SystemExit("\n".join(errors))
    print(f"Matched {len(results)} directions and {len(expected)-len(results)} image pairs")


if __name__ == "__main__":
    verify(Path(sys.argv[1]))

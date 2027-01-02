"""Check pinned same-host batch and image signatures without updating them."""
import argparse
import csv
import hashlib
from pathlib import Path


def verify(root, focused=False):
    fixtures = Path(__file__).resolve().parents[2] / "Validation" / "TrackStudio"
    expected = {}
    for line in (fixtures / "reference.sha256").read_text().splitlines():
        digest, name = line.split("  ", 1)
        expected[name] = digest
    with (fixtures / "migration.csv").open() as f:
        matrix = {r["route"]: r for r in csv.DictReader(f)}
    if focused:
        matrix = {k: r for k, r in matrix.items() if r["profile"] in ("infrastructure.v3", "venue.v4", "scene.v5", "scene.v6", "scene.v7", "scene.v8")}
        if not matrix:
            raise SystemExit("No physical routes in migration matrix")
        # Only these batch manifests are pinned. The focused cameras use
        # higher resolution than the catalogue pass on most routes.
        expected = {k: v for k, v in expected.items() if k.endswith(".csv") and k[:-4] in matrix}
    if {k[:-4] for k in expected if k.endswith(".csv")} != matrix.keys():
        raise SystemExit("Missing or stale pinned batch manifest")
    actual = {f.name for f in root.glob("*.csv") if f.name != "report.csv"}
    if not focused:
        actual.update(f.name for f in root.glob("*-legacy.png"))
    errors = [f"Unexpected or missing reference {name}" for name in sorted(actual ^ expected.keys())]
    # Independent material groups and ordered print quads from the prior hosts.
    materials = {k + ".csv" for k, row in matrix.items() if row["profile"] in ("scene.v5", "scene.v6", "scene.v7", "scene.v8")}
    materials.add("atlas.csv")
    folder = root / "materials"
    pinned = {}
    for line in (fixtures / "materials.sha256").read_text().splitlines():
        digest, name = line.split("  ", 1)
        pinned[name] = digest
    if materials != pinned.keys() or materials != {p.name for p in folder.glob("*.csv")}:
        errors.append("Missing or unexpected material manifest")
    for name, digest in pinned.items():
        item = folder / name
        if not item.is_file() or hashlib.sha256(item.read_bytes()).hexdigest() != digest:
            errors.append(f"Inspect {item}")
    for name in actual & expected.keys():
        for variant in {name, name.replace("-legacy.png", "-candidate.png")}:
            item = root / variant
            if not item.is_file() or hashlib.sha256(item.read_bytes()).hexdigest() != expected[name]:
                errors.append(f"Inspect {item}")
    if focused:
        for key in matrix:
            for camera in ("Driver", "Chase", "Circuit"):
                before = root / f"{key}-{camera}-legacy.png"
                after = root / f"{key}-{camera}-candidate.png"
                if not before.is_file() or not after.is_file() or not before.stat().st_size or before.read_bytes() != after.read_bytes():
                    errors.append(f"Inspect {key} {camera}")
    with (root / "report.csv").open() as f:
        results = list(csv.DictReader(f))
    if {r["route"] for r in results} != matrix.keys() or len(results) != len(matrix):
        errors.append("Route inventory changed")
    required = {"ai_finished": "7", "pairs": "3"} if focused else {}
    for result in results:
        key = result["route"]
        for field in ("site", "environment", "samples", "emitters", "impacts", "ai_finished", "pairs"):
            if result[field] != required.get(field, matrix.get(key, {}).get(field)):
                errors.append(f"Review {key} {field}")
    if errors:
        raise SystemExit("\n".join(errors))
    count = sum(int(row["pairs"]) for row in results)
    print(f"Matched {len(results)} directions and {count} image pairs")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--focus", action="store_true", help="Check physical routes and three live camera pairs per direction")
    args = parser.parse_args()
    verify(args.root, args.focus)

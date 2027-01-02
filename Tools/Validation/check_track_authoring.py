"""Exercise the actual Studio CLI after building it from release test objects."""
import json
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
STUDIO = ROOT / ".build/check-TrackStudio"


def check(path, *options, valid=True):
    result = subprocess.run([STUDIO, "--check", path, *options], capture_output=True, text=True)
    if result.returncode != (0 if valid else 1):
        raise RuntimeError(result.stdout + result.stderr)
    data = json.loads(result.stdout)
    if data["ok"] is not valid:
        raise ValueError(data)
    return data


def exercise(output):
    tracks = ROOT / "Tracks"
    for path in [tracks / "dock-12.json", *sorted((tracks / "Examples").glob("*.json"))]:
        source = path.read_bytes()
        draft = json.loads(source)
        folder = output / path.stem
        result = check(path, "--trials", "--preview", folder)
        if [r["layout"] for r in result["layouts"]] != [layout["id"] for layout in draft["layouts"]]:
            raise ValueError(f"Layout order changed in {path}")
        for row in result["layouts"]:
            if (not row["clean"] or len(row["soloSeconds"]) != 2 or row["driveMetres"] <= 0
                    or len(row["aiFinishSeconds"]) != 7 or not (folder / row["preview"]).read_bytes().startswith(b"\x89PNG")):
                raise ValueError(row)
            print(path.stem, row["layout"], round(row["lengthMetres"], 3), "m", row["aiImpacts"], "AI impacts")
        package = output / (path.stem + ".emutrack")
        recovered = output / (path.stem + ".json")
        subprocess.run([STUDIO, "--package", path, package], check=True, capture_output=True)
        imported = check(package, "--trials", "--tour", output / ("tour-" + path.stem))
        if len(imported["layouts"]) != len(result["layouts"]):
            raise ValueError("Package layout count changed")
        for old, new in zip(result["layouts"], imported["layouts"]):
            views = new.pop("views")
            if new != old or len(views) != 4:
                raise ValueError("Trial or camera drift in " + path.name)
            preview = (output / ("tour-" + path.stem) / views[0]).read_bytes()
            if preview != (folder / old["preview"]).read_bytes():
                raise ValueError("Package driver view changed")
        subprocess.run([STUDIO, "--extract", package, recovered], check=True, capture_output=True)
        if json.loads(recovered.read_bytes()) != draft:
            raise ValueError("Package round trip changed " + path.name)
        envelope = json.loads(package.read_bytes())
        envelope["manifest"]["venue"] = "wrong"
        altered = output / "bad.emutrack"
        altered.write_text(json.dumps(envelope, separators=(",", ":"), ensure_ascii=False))
        check(altered, valid=False)
        if path.read_bytes() != source:
            raise ValueError(f"Source changed during check of {path}")

    invalid = output / "invalid.json"
    draft = json.loads((tracks / "Examples/lantern.json").read_bytes())
    draft["layouts"][0]["turns"][0]["radius"] = "14"
    invalid.write_text(json.dumps(draft))
    problem = check(invalid, valid=False)
    if problem.get("location") != "/layouts/0/turns/0/radius" or not problem.get("hint"):
        raise ValueError(problem)
    # Never overwrite another run's previews, even on a valid circuit.
    check(tracks / "dock-12.json", "--preview", output / "dock-12", valid=False)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=ROOT / ".build") as folder:
        exercise(Path(folder))

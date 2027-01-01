"""Read-only check of same-profile tour captures (Python 3 + Pillow).
Pass a directory of profile-key.png or .jpg files. Use --stages for StageReview or --browser for BrowserReview.
"""
import argparse
import json
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

tour = Path(__file__).resolve().parents[2] / "Validation/ScreenTour"
rows = json.loads((tour / "screens.js").read_text().split("=", 1)[1])
keys = {f"{profile}-{key}" for _, key, _, profiles in rows for profile in profiles}
stages = {"title", "loading", "emptyload", "failure", "longerror", "classifying"}


def compare(reference, candidate):
    # Compare at a common scale, keeping aspect errors separate. The local
    # check also flags a missing action that occupies very little of a TV.
    with Image.open(reference) as a, Image.open(candidate) as b:
        if abs((a.width * b.height) / (a.height * b.width) - 1) > 0.003:
            return "aspect changed"
        def sample(im):
            return im.convert("RGB").resize((384, 216), Image.Resampling.LANCZOS)
        diff = ImageChops.difference(sample(a), sample(b)).convert("L")
        mean = ImageStat.Stat(diff).mean[0]
        peak = max(diff.resize((24, 12), Image.Resampling.BOX).getdata())
        if mean > 3 or peak > 32:
            return f"mean {mean:.2f}, peak region {peak}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    subset = parser.add_mutually_exclusive_group()
    subset.add_argument("--stages", action="store_true")
    subset.add_argument("--browser", action="store_true")
    parser.add_argument("--repeat", type=Path, help="compare two full review runs, including stress viewports")
    args = parser.parse_args()
    failures = []
    count = 0
    if args.repeat:
        for profile in "compact phone large tablet handheld small mac tele uhd wide".split():
            states = sorted(stages)
            if args.browser:
                states = ["tracks", "layout"]
                if profile not in ("mac", "small", "wide"):
                    states.extend(["filterfocus", "filtered", "returned"])
            for stage in states:
                name = f"{profile}-{stage}.png"
                if not all((root / name).is_file() for root in (args.directory, args.repeat)):
                    failures.append(f"{name}: missing")
                    continue
                issue = compare(args.directory / name, args.repeat / name)
                count += 1
                if issue:
                    failures.append(f"{name}: {issue}")
            if args.browser:
                continue
            # Ignore the right preview region. The venue, activity indicator
            # and primary action on the left must not move as the map arrives.
            with Image.open(args.directory / f"{profile}-emptyload.png") as a, Image.open(args.directory / f"{profile}-loading.png") as b:
                change = ImageChops.difference(a.convert("RGB"), b.convert("RGB"))
                if change.crop((0, 0, a.width//2, a.height)).getbbox():
                    failures.append(f"{profile}: loading controls shifted")
                if profile != "compact" and not change.getbbox():
                    failures.append(f"{profile}: missing circuit")
    for key in sorted([] if args.repeat else keys):
        if args.stages and key.split("-", 1)[1] not in stages:
            continue
        if args.browser:
            profile, state = key.split("-", 1)
            if profile == "port" or state not in ("tracks", "layout", "filterfocus", "filtered", "returned"):
                continue
        file = args.directory / (key + ".png")
        if not file.is_file():
            file = file.with_suffix(".jpg")
        problem = compare(tour / "shots" / (key + ".jpg"), file) if file.is_file() else "missing"
        count += 1
        if problem:
            failures.append(f"{key}: {problem}")
    if not count or failures:
        raise SystemExit(f"{len(failures)} flagged in {count} comparisons\n" + "\n".join(failures))
    print(f"Within tolerance for {count} same-profile views")


if __name__ == "__main__":
    main()

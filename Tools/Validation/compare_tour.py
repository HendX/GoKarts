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


def capture(path):
    if path.suffix == ".rgba":
        # TrialAdapter emits bottom-up pixels before the window compositor.
        return Image.frombytes("RGBA", (960, 540), path.read_bytes()).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    return Image.open(path)


def compare(reference, candidate):
    # Compare at a common scale, keeping aspect errors separate. The local
    # check also flags a missing action that occupies very little of a TV.
    with capture(reference) as a, capture(candidate) as b:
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
    subset.add_argument("--pits", action="store_true", help="check PitReview merges, cockpit markers, rear view and light spill")
    subset.add_argument("--stages", action="store_true")
    subset.add_argument("--browser", action="store_true")
    subset.add_argument("--mac-setup", action="store_true", help="check MenuReview --setup-tour --shipping small hd")
    subset.add_argument("--portable-setup", action="store_true", help="check TrialAdapter setup, circuit cancellation and rules")
    subset.add_argument("--portable-garage", action="store_true", help="check portable colours, styles and Done")
    subset.add_argument("--compact-garage", action="store_true", help="check StudioReview --overview focus windows")
    subset.add_argument("--portable-browser", action="store_true", help="check TrialAdapter RGBA frames against the tour")
    parser.add_argument("--repeat", type=Path, help="compare two full review runs, including stress viewports")
    args = parser.parse_args()
    failures = []
    count = 0
    portable = args.portable_browser or args.portable_setup or args.portable_garage
    if args.pits:
        for group,key,_,_ in rows:
            if key != "pitcount" and group not in ("Pit lanes","Cockpit and chase","Pack traffic"):
                continue
            file = args.directory / (key.removeprefix("radar")+".png")
            issue = compare(tour / "shots" / f"small-{key}.jpg",file) if file.is_file() else "missing"
            count += 1
            if issue:
                failures.append(f"{key}: {issue}")
    elif args.compact_garage:
        for state in ("first","last","graphics","done","returned"):
            file = args.directory / f"{state}-568.png"
            issue = compare(tour / "shots" / f"phone-tiny{state}.jpg",file) if file.is_file() else "missing"
            count += 1
            if issue:
                failures.append(f"{state}: {issue}")
    elif args.mac_setup:
        if args.repeat:
            parser.error("--mac-setup checks the gallery directly")
        for profile, size in (("mac","hd"),("small","small")):
            for state in ("race","timed","trial","event","custom","rules"):
                file = args.directory / f"{state}-{size}.png"
                issue = compare(tour / "shots" / f"{profile}-{state}.jpg", file) if file.is_file() else "missing"
                count += 1
                if issue:
                    failures.append(f"{profile}/{state}: {issue}")
    elif portable:
        if args.repeat:
            parser.error("portable checks use the gallery directly")
        frames = (("tracks",90),("layout",608),("filterfocus",610),("filtered",611),("returned",612))
        if args.portable_setup:
            frames = (("trial",601),("race",602),("timed",39),("event",615),("rules",616),("rulesreturn",617),
                      ("customsetup",250),("customrules",251),("qualclock",252),("releasehold",622),("pitdeparture",623),("inlap",620),("pitapproach",621),("qualflag",263),("pitcount",265),("pause",605),
                      ("editpreview",613),("editcancel",614),("returnsetup",46))
        if args.portable_garage:
            frames = (("kart",810),("secondary",811),("accent",812),("helmetpaint",813),
                      ("stripe",814),("suitpaint",815),("trim",816),("gloves",817),
                      ("editordone",818),("editorreturned",819),("wrap",830),("helmet",831),("suit",832),
                      ("visor",848),("binding",849),("plate",850))
        for state, index in frames:
            file = args.directory / f"frame-{index}.rgba"
            issue = compare(tour / "shots" / f"port-{state}.jpg", file) if file.is_file() else "missing"
            count += 1
            if issue:
                failures.append(f"{state}: {issue}")
    elif args.repeat:
        for profile in "compact phone large tablet handheld small mac tele uhd wide".split():
            states = sorted(stages)
            if profile in ("small","phone"):
                states.extend(["pass", "settling"])
            if profile in ("compact","phone","tablet","tele","uhd"):
                states.append("pitcount")
            if args.browser:
                states = ["tracks", "layout", "elevation"]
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
                # The same 16:9 remote view should keep its visual proportions
                # across display densities, even if both runs regress together.
                if profile == "uhd":
                    for stage in states:
                        hd = args.directory / f"tele-{stage}.png"
                        uhd = args.directory / f"uhd-{stage}.png"
                        if hd.exists() and uhd.exists():
                            issue = compare(hd, uhd)
                            if issue:
                                failures.append(f"HD vs UHD {stage}: {issue}")
                continue
            # Ignore the right preview region. The venue, activity indicator
            # and primary action on the left must not move as the map arrives.
            with Image.open(args.directory / f"{profile}-emptyload.png") as a, Image.open(args.directory / f"{profile}-loading.png") as b:
                change = ImageChops.difference(a.convert("RGB"), b.convert("RGB"))
                if change.crop((0, 0, a.width//2, a.height)).getbbox():
                    failures.append(f"{profile}: loading controls shifted")
                if profile != "compact" and not change.getbbox():
                    failures.append(f"{profile}: missing circuit")
    for key in sorted([] if args.pits or args.repeat or portable or args.mac_setup or args.compact_garage else keys):
        if args.stages and key in ("port-pitcount", "small-pitcount"):
            continue
        if args.stages and key.split("-", 1)[1] not in stages | {"pass", "settling", "pitcount", "tinygrid"}:
            continue
        if args.browser:
            profile, state = key.split("-", 1)
            if profile == "port" or state not in ("tracks", "layout", "elevation", "filterfocus", "filtered", "returned"):
                continue
        file = args.directory / ("compact-pitcount.png" if args.stages and key == "phone-tinygrid" else key + ".png")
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

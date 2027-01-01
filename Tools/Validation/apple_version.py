"""Read the native Xcode version settings for standalone Apple packaging."""
import argparse
import json
from pathlib import Path
import re
import subprocess

project = Path(__file__).resolve().parents[2] / "KartMobile.xcodeproj"
apps = ("KartMac", "KartMobile", "KartTV")


def read_project(path=project):
    # Xcode's canonical JSON allows trailing commas.
    text = subprocess.check_output(["xcrun", "xcprojformatter", path], text=True)
    return json.loads(re.sub(r',(\s*[}\]])', r'\1', text))


def versions(data):
    version = data["build-settings"]["MARKETING_VERSION"]
    if not re.fullmatch(r"[0-9]+\.[0-9]+(?:\.[0-9]+)?", version):
        raise ValueError("Expected a numeric marketing version such as 1.0")
    targets = {t["name"]: t["build-settings"] for t in data["targets"]}
    builds = {}
    for name in apps:
        settings = targets[name]
        if any(k.startswith(("MARKETING_VERSION", "CURRENT_PROJECT_VERSION[")) for k in settings):
            raise ValueError(f"Remove the version override in {name} and use the shared marketing version and one target build number")
        builds[name] = settings["CURRENT_PROJECT_VERSION"]
        if not re.fullmatch(r"[1-9][0-9]*", builds[name]):
            raise ValueError(f"Expected a positive integer build for {name}")
    return version, builds


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bump", choices=apps, help="Increment just this target before a new upload")
    parser.add_argument("--build", choices=apps, help="Print just this target's build")
    args = parser.parse_args()
    version, builds = versions(read_project())
    if args.bump:
        number = str(int(builds[args.bump]) + 1)
        subprocess.run(["xcrun", "xcodeproj", "setting", "set", "-P", project,
                        "CURRENT_PROJECT_VERSION", number, "--target", args.bump], check=True)
        builds[args.bump] = number
        if versions(read_project()) != (version, builds):
            raise SystemExit("Unexpected build settings after increment")
    print(builds[args.build] if args.build else version)

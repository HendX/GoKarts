"""Check native Xcode scheme, source, library and resource membership."""
import plistlib
from pathlib import Path
from apple_version import read_project, versions
import sys
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[2]
project = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "KartMobile.xcodeproj"
if project.is_file():
    project = project.parent
data = read_project(project)
versions(data)
targets = {t["name"]: t for t in data["targets"]}
phases = {}


def visit(entries, base=Path()):
    for entry in entries:
        path = base / entry.get("path", "")
        visit(entry.get("children", []), path)
        for membership in entry.get("target-membership", []):
            key = membership if isinstance(membership, str) else membership["build-phase"]
            phases.setdefault(key, set()).add(path)


visit(data["files"])
errors = []
for name in ("KartMac", "RacingCoreMac"):
    if targets[name]["build-settings"].get("ARCHS") not in ("arm64", ["arm64"]):
        errors.append(f"{name} must target Apple silicon only")
mobile = {Path("Mobile") / p.name for p in (root / "Mobile").glob("*.swift")}
mobile.update(Path("Sources/Apex") / (n + ".swift") for n in (root / "Mobile/shared.txt").read_text().split())
mac = {p.relative_to(root) for p in (root / "Sources/Apex").glob("*.swift")} | {Path("Mobile/Bundle.swift")}
core = {p.relative_to(root) for p in (root / "Sources/RacingCore").glob("*.swift")}
for app, lib in [("KartMac", "RacingCoreMac"), ("KartMobile", "RacingCore"), ("KartTV", "RacingCoreTV")]:
    info = plistlib.loads((root / targets[app]["build-settings"]["INFOPLIST_FILE"]).read_bytes())
    if (info["CFBundleShortVersionString"], info["CFBundleVersion"]) != ("$(MARKETING_VERSION)", "$(CURRENT_PROJECT_VERSION)"):
        errors.append(f"{app} plist must use Xcode version settings")
    if info.get("ITSAppUsesNonExemptEncryption") is not False:
        errors.append(f"{app} export compliance declaration missing or changed. Review encryption use and dependencies.")
    scheme = ET.parse(project / "xcshareddata/xcschemes" / (app + ".xcscheme"))
    refs = scheme.findall(".//BuildableReference")
    if not refs or any(ref.get("BlueprintIdentifier") != targets[app]["id"] for ref in refs):
        errors.append(f"{app} scheme does not reference its application")
    if lib not in targets[app].get("dependencies", []) or Path(f"<PRODUCTS>/lib{lib}.a") not in phases[app + "/frameworks"]:
        errors.append(f"{app} missing library {lib}")
    sources = (mac if app == "KartMac" else mobile) | {Path("Sources/Apex/Scene.metal"), Path("Sources/Optics/Optics.cpp")}
    for name, expected in [(app, sources), (lib, core)]:
        actual = phases[name + "/compile-sources"]
        for diff in sorted(expected ^ actual):
            errors.append(f"{name} source membership mismatch for {diff}")
    resources = phases[app + "/resources"]
    for asset in ("Brand", "Surfaces.rgba", "HireKart.mesh", "Terrain", "Paddock"):
        path = Path("Sources/Apex") / asset
        if path not in resources:
            errors.append(f"{app} missing renderer resource {asset}")
    for path in resources | {Path("Sources/Apex/Brand/Murals.png")}:
        item = root / path
        if not item.exists() or (item.is_file() and not item.stat().st_size):
            errors.append(f"{app} missing or empty {path}")
if errors:
    sys.exit("\n".join(errors))
print("Apple schemes, simulation libraries, sources and renderer resources verified")

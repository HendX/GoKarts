"""Check native Xcode scheme, source, library and resource membership."""
import plistlib
from pathlib import Path
from apple_sources import memberships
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
phases, shared = memberships(data, root)
errors = []
def check_layout(entries, base=Path()):
    for entry in entries:
        path = entry.get("path", "")
        if path.startswith("<PRODUCTS>/") or entry.get("name") == "Products":
            continue
        if len(Path(path).parts) != 1:
            errors.append(f"Mirror the actual parent folders for {base / path}")
        if entry.get("kind") == "group":
            if not (root / base / path).is_dir():
                errors.append(f"Missing physical group {base / path}")
            check_layout(entry["children"], base / path)
        elif path.endswith(".swift"):
            errors.append(f"Swift input outside a synchronized folder: {base / path}")


check_layout(data["files"])
for name in ("KartMac", "RacingCoreMac"):
    if targets[name]["build-settings"].get("ARCHS") not in ("arm64", ["arm64"]):
        errors.append(f"{name} must target Apple silicon only")
mobile = {p.relative_to(root) for p in (root / "Mobile/Sources").glob("*.swift")}
mobile.update(shared)
mac = {p.relative_to(root) for p in (root / "Sources/Apex").glob("*.swift")} | {Path("Mobile/Sources/Bundle.swift")}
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
    sources = (mac if app == "KartMac" else mobile) | {Path("Sources/Apex/Shaders/Scene.metal"), Path("Sources/Optics/Optics.cpp")}
    for name, expected in [(app, sources), (lib, core)]:
        actual = phases[name + "/compile-sources"]
        for diff in sorted(expected ^ actual):
            errors.append(f"{name} source membership mismatch for {diff}")
    resources = phases[app + "/resources"]
    catalogs = {p for p in resources if p.suffix == ".xcassets"}
    expected_catalogs = set()
    if app != "KartMac":
        expected_catalogs.add(Path("Mobile/Resources/Assets.xcassets"))
    if app == "KartTV":
        expected_catalogs.add(Path("Mobile/Resources/TVAssets.xcassets"))
    if catalogs != expected_catalogs:
        errors.append(f"{app} asset catalog mismatch. Run bash Mobile/generate.sh and check membership")
    if any(p.suffix in (".sh", ".md", ".plist") for p in resources):
        errors.append(f"{app} would ship scripts, documentation or raw property lists")
    for asset in ("Brand", "Baked/Surfaces.rgba", "Baked/HireKart.mesh", "Terrain", "Paddock"):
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

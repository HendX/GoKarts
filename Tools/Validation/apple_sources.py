"""Resolve native Xcode source membership for SDK checks and project audits."""
import argparse
from pathlib import Path
from apple_version import read_project


def memberships(data, root):
    phases = {}
    shared = set()
    seen = set()

    def synchronized(item, path):
        # Mirror the project’s auto-membership for Swift, Metal, C++ and
        # packaged assets. Never walk links or flatten opaque asset folders.
        directory = root / path
        if not directory.is_dir() or directory.resolve() != root.resolve() / path:
            raise ValueError(f"Missing or indirect folder: {path}")
        defaults = set(item.get("target-membership", []))
        overrides = {entry["target"]: entry for entry in item.get("membership-exceptions", [])}
        opaque = set(item.get("opaque-folders", []))

        def walk(folder):
            for file in sorted(folder.iterdir()):
                if file.name.startswith("."):
                    continue
                name = file.relative_to(directory).as_posix()
                if file.is_symlink():
                    raise ValueError(f"Indirect project path: {file}")
                if file.is_dir() and name not in opaque and file.suffix != ".xcassets":
                    yield from walk(file)
                    continue
                if file.suffix in (".h", ".modulemap"):
                    continue
                phase = "compile-sources" if file.suffix in (".swift", ".metal", ".cpp") else "resources"
                members = set(defaults)
                for target, change in overrides.items():
                    if name in change.get("exclusions", []):
                        members.discard(target)
                    if name in change.get("inclusions", []):
                        members.add(target)
                yield {"path": name, "target-membership": [f"{t}/{phase}" for t in members]}
        return walk(directory)

    def visit(entries, base=Path(), group=None):
        for item in entries:
            path = base / item.get("path", "")
            if path.is_absolute() or ".." in path.parts:
                raise ValueError(f"Project reference outside checkout: {path}")
            if item.get("kind") == "folder":
                visit(synchronized(item, path), path)
                continue
            if "children" in item:
                visit(item["children"], path, group or item.get("name"))
                continue
            if path.suffix == ".swift":
                file = root / path
                if not file.is_file() or file.resolve() != root.resolve() / path:
                    raise ValueError(f"Missing or indirect Swift reference: {path}")
                if path in seen:
                    raise ValueError(f"Duplicate Swift reference: {path}")
                seen.add(path)
                if group in ("Game", "Rendering") or (
                    Path("Sources/Apex") in path.parents and
                    "KartMobile/compile-sources" in item.get("target-membership", [])
                ):
                    shared.add(path)
            for membership in item.get("target-membership", []):
                key = membership if isinstance(membership, str) else membership["build-phase"]
                files = phases.setdefault(key, set())
                if path in files:
                    raise ValueError(f"Duplicate {key} membership: {path}")
                files.add(path)

    visit(data["files"])
    return phases, shared


def swift_inputs(phases, target):
    paths = sorted(p for p in phases[target + "/compile-sources"] if p.suffix == ".swift")
    if not paths:
        raise ValueError(f"No Swift inputs for {target}")
    return paths


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=["KartMobile", "KartTV", "KartMac"])
    args = parser.parse_args()
    phases, _ = memberships(read_project(), Path(__file__).resolve().parents[2])
    for path in swift_inputs(phases, args.target):
        print(path)

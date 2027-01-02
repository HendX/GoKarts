"""Validate project membership independently of Xcode and local build outputs."""
from pathlib import Path
import tempfile
import unittest

from apple_sources import memberships, swift_inputs


class AppleSourcesTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.source = self.root / "Game Files" / "Input.swift"
        self.source.parent.mkdir()
        self.source.touch()
        self.item = {"path": self.source.name, "target-membership": [
            "Mac/compile-sources", {"build-phase": "TV/compile-sources"}]}
        self.group = {"path": "Game Files", "children": [self.item]}
        self.project = {"files": [{"name": "Game", "children": [self.group]}]}

    def test_virtual_and_physical_groups(self):
        phases, shared = memberships(self.project, self.root)
        relative = self.source.relative_to(self.root)
        self.assertEqual(shared, {relative})
        for target in ("Mac", "TV"):
            self.assertEqual(swift_inputs(phases, target), [relative])

    def test_invalid_paths(self):
        for path in ("Missing.swift", str(self.source), "../Game Files/Input.swift"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                self.item["path"] = path
                memberships(self.project, self.root)

    def test_indirect_group(self):
        (self.root / "Alias").symlink_to(self.source.parent)
        self.group["path"] = "Alias"
        with self.assertRaisesRegex(ValueError, "indirect"):
            memberships(self.project, self.root)

    def test_duplicate_membership(self):
        self.item["target-membership"].append("TV/compile-sources")
        with self.assertRaisesRegex(ValueError, "Duplicate TV"):
            memberships(self.project, self.root)

    def test_duplicate_reference(self):
        self.group["children"].append(self.item)
        with self.assertRaisesRegex(ValueError, "Duplicate Swift"):
            memberships(self.project, self.root)

    def test_target_without_swift(self):
        with self.assertRaisesRegex(ValueError, "No Swift"):
            swift_inputs({"TV/compile-sources": {Path("Scene.metal")}}, "TV")

    def test_synchronized_membership_and_opaque_assets(self):
        folder = self.source.parent
        (folder / "Mac.swift").touch()
        (folder / "Brand").mkdir()
        (folder / "Brand/logo.png").touch()
        item = {"kind": "folder", "path": folder.name, "target-membership": ["TV"],
                "opaque-folders": ["Brand"], "membership-exceptions": [
                    {"target": "TV", "exclusions": ["Mac.swift"]},
                    {"target": "Mac", "inclusions": ["Mac.swift"]}]}
        project = {"files": [item]}
        phases, _ = memberships(project, self.root)
        base = Path(folder.name)
        self.assertEqual(swift_inputs(phases, "TV"), [base / "Input.swift"])
        self.assertEqual(swift_inputs(phases, "Mac"), [base / "Mac.swift"])
        self.assertEqual(phases["TV/resources"], {base / "Brand"})
        (folder / "Alias.swift").symlink_to(self.source)
        with self.assertRaisesRegex(ValueError, "Indirect"):
            memberships(project, self.root)

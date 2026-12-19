"""Freshness protects Simulator QA from quietly launching an older payload."""
import importlib.util
from pathlib import Path
import plistlib
import sys
import tempfile
import unittest
from unittest.mock import patch

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"
sys.path.insert(0, str(SCRIPTS))
spec = importlib.util.spec_from_file_location("city_build", SCRIPTS / "build.py")
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)


class BuildFreshnessTests(unittest.TestCase):
    def test_ios_foreground_observer_installed_once(self):
        with tempfile.TemporaryDirectory() as temporary:
            source = Path(temporary)
            for name in ("dummy.cpp", "dummy.swift"):
                (source / name).write_text("// generated\n")
            build.install_ios_lifecycle(source)
            build.install_ios_lifecycle(source)
            swift = (source / "dummy.swift").read_text()
            self.assertTrue(swift.startswith("// generated"))
            self.assertEqual(swift.count("UIApplication.willEnterForegroundNotification"), 1)
            self.assertEqual((source / "dummy.cpp").read_text().count("static void city_lifecycle()"), 1)

    def test_game_changes_invalidate_but_reports_and_fixtures_do_not(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "project.godot").write_text('config/version="test"')
            for name in ["scripts", "docs", "tests", "build", ".godot", "scenes"]:
                (root / name).mkdir()
            (root / "scripts/city_game.gd").write_text("extends Node")
            (root / "scenes/main.tscn").write_text("[gd_scene]")
            with patch.object(build, "ROOT", root):
                before = build.source_fingerprint()
                for name in ["docs/status.md", "tests/check.gd", "build/cache.gd", ".godot/cache.tres",
                             "scripts/city_review.gd", "scripts/city_review.gd.uid", "scenes/city_review.tscn"]:
                    (root / name).write_text("developer-only")
                self.assertEqual(build.source_fingerprint(), before)
                (root / "scripts/city_game.gd").write_text("extends Node3D")
                self.assertNotEqual(build.source_fingerprint(), before)

    def test_resource_and_preset_changes_invalidate(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "content").mkdir()
            (root / "content/campaign.tres").write_text("first reward")
            (root / "export_presets.cfg").write_text('application/version="14"')
            with patch.object(build, "ROOT", root):
                original = build.source_fingerprint()
                (root / "content/campaign.tres").write_text("new reward")
                changed = build.source_fingerprint()
                self.assertNotEqual(changed, original)
                (root / "export_presets.cfg").write_text('application/version="15"')
                self.assertNotEqual(build.source_fingerprint(), changed)

    def test_json_gameplay_data_invalidates_export(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "data").mkdir()
            content = root / "data/campaign.json"
            content.write_text('{"starting_cash": 10000}')
            with patch.object(build, "ROOT", root):
                original = build.source_fingerprint()
                content.write_text('{"starting_cash": 12000}')
                self.assertNotEqual(build.source_fingerprint(), original)

    def test_same_version_is_not_enough_to_reuse_compiled_app(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            app = root / "CityBuilder.app"
            app.mkdir()
            payload = root / "export.pck"
            payload.write_bytes(b"current payload")
            info = {"CFBundleShortVersionString": "0.4.10", "CFBundleVersion": "14",
                    "CFBundleSupportedPlatforms": ["iPhoneSimulator"]}
            (app / "Info.plist").write_bytes(plistlib.dumps(info))
            (app / "CityBuilder.pck").write_bytes(b"old payload")
            self.assertFalse(build.simulator_app_current(app, payload, "0.4.10", "14"))
            (app / "CityBuilder.pck").write_bytes(payload.read_bytes())
            self.assertTrue(build.simulator_app_current(app, payload, "0.4.10", "14"))
            self.assertFalse(build.simulator_app_current(app, payload, "0.4.10", "15"))
            info["CFBundleSupportedPlatforms"] = ["iPhoneOS"]
            (app / "Info.plist").write_bytes(plistlib.dumps(info))
            self.assertFalse(build.simulator_app_current(app, payload, "0.4.10", "14"))


if __name__ == "__main__":
    unittest.main()

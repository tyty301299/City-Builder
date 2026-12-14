import importlib.util
from pathlib import Path
import tempfile
import unittest
import zipfile

SPEC = importlib.util.spec_from_file_location("android_packaging", Path(__file__).resolve().parents[1] / "scripts/android_packaging.py")
packaging = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(packaging)

THEMED = packaging.THEMED_ICON
ACTIVE = "res/mipmap-anydpi-v26/icon.xml"
DUMP = "\n".join(f"resource 0x7f0a000{i} mipmap/{name}" for i, name in enumerate(
    ["icon", "icon_background", "icon_foreground", "icon_monochrome", "themed_icon"]))
DUMP += f"\n  (anydpi-v26) (file) {ACTIVE} type=XML\n  (anydpi-v26) (file) {THEMED} type=XML\n"
XML = b"\x03\x00\x08\x00compiled-template-data"


class AndroidPackagingChecks(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.unsigned = self.root / "unsigned.apk"
        self.template = self.root / "template.apk"
        self.output = self.root / "repaired.apk"
        for path, themed in [(self.unsigned, False), (self.template, True)]:
            with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as apk:
                apk.comment = b"fixture"
                apk.writestr(ACTIVE, b"existing-active-icon")
                apk.writestr("resources.arsc", b"unchanged-resource-table")
                apk.writestr("assets/game.pck", b"unchanged-game")
                if themed:
                    apk.writestr(THEMED, XML)

    def test_detects_the_actual_orphan_file_pattern(self):
        self.assertEqual(packaging.missing_files(self.unsigned, DUMP), {THEMED})
        self.assertEqual(packaging.missing_files(self.template, DUMP), set())

    def test_restore_preserves_all_existing_content_and_inputs(self):
        before = self.unsigned.read_bytes()
        original = self.template.read_bytes()
        self.assertTrue(packaging.restore_themed_icon(self.unsigned, self.template, self.output, DUMP, DUMP))
        self.assertEqual(packaging.missing_files(self.output, DUMP), set())
        self.assertEqual(self.unsigned.read_bytes(), before)
        self.assertEqual(self.template.read_bytes(), original)
        with zipfile.ZipFile(self.unsigned) as source, zipfile.ZipFile(self.output) as result:
            self.assertEqual(result.read(THEMED), XML)
            self.assertEqual(result.comment, source.comment)
            for entry in source.infolist():
                self.assertEqual(result.read(entry.filename), source.read(entry))
                self.assertEqual(result.getinfo(entry.filename).compress_type, entry.compress_type)

    def test_refuses_incompatible_compiled_ids(self):
        with self.assertRaisesRegex(RuntimeError, "Resource ID"):
            packaging.restore_themed_icon(self.unsigned, self.template, self.output, DUMP,
                                         DUMP.replace("0x7f0a0003", "0x7f0a0009"))
        self.assertFalse(self.output.exists())

    def test_refuses_unrelated_missing_resources(self):
        with self.assertRaisesRegex(RuntimeError, "ngoài lỗi"):
            packaging.restore_themed_icon(self.unsigned, self.template, self.output,
                                         DUMP + "\n(file) res/drawable/missing.webp\n", DUMP)
        self.assertFalse(self.output.exists())

    def test_refuses_overwriting_source_or_template(self):
        for path in [self.unsigned, self.template]:
            with self.assertRaisesRegex(RuntimeError, "không ghi đè"):
                packaging.restore_themed_icon(self.unsigned, self.template, path, DUMP, DUMP)

    def test_valid_package_copies_without_repair(self):
        self.assertFalse(packaging.restore_themed_icon(self.template, self.template, self.output, DUMP, DUMP))
        self.assertEqual(self.output.read_bytes(), self.template.read_bytes())

    def test_refuses_empty_or_unrecognized_dump(self):
        with self.assertRaisesRegex(RuntimeError, "Không đọc được"):
            packaging.missing_files(self.unsigned, "tool changed format")

    def test_refuses_noncompiled_template_xml(self):
        with zipfile.ZipFile(self.template, "w") as apk:
            apk.writestr(THEMED, b"<adaptive-icon/>")
        with self.assertRaisesRegex(RuntimeError, "binary XML"):
            packaging.restore_themed_icon(self.unsigned, self.template, self.output, DUMP, DUMP)
        self.assertFalse(self.output.exists())


if __name__ == "__main__":
    unittest.main()

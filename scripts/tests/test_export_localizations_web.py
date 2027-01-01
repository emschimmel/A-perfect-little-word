import importlib.util
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().parents[1] / "export-localizations-web.py"
spec = importlib.util.spec_from_file_location("export_localizations_web", SCRIPT)
exporter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(exporter)


class LocalizationExportTests(unittest.TestCase):
    def test_preserves_unicode_and_decodes_escaped_strings(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "Localizable.strings"
            source.write_text(
                '"nav.buildings" = "Gebäude";\n'
                '"nav.map" = "マップ";\n'
                r'"example.quote" = "Say \"hello\"\nnext";' + "\n",
                encoding="utf-8",
            )
            self.assertEqual(exporter.parse_strings(source), {
                "nav.buildings": "Gebäude",
                "nav.map": "マップ",
                "example.quote": 'Say "hello"\nnext',
            })

    def test_coop_web_keys_exist_in_every_app_locale(self):
        keys = {
            "web.coop.actions", "web.coop.motherId", "web.coop.addAnimal",
            "web.coop.confirmCoop", "web.coop.confirmAnimal",
            "web.coop.updated", "web.coop.failed",
        }
        for path in exporter.SOURCE.glob("*.lproj/Localizable.strings"):
            catalog = exporter.parse_strings(path)
            for key in keys:
                with self.subTest(locale=path.parent.name, key=key):
                    self.assertLessEqual(len(key), 25)
                    self.assertTrue(catalog.get(key))


if __name__ == "__main__":
    unittest.main()

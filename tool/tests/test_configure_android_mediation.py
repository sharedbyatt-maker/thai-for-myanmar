import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location(
    "configure_android", ROOT / "tool/configure_android.py"
)
mod = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(mod)


class ConfigureAndroidMediationTests(unittest.TestCase):
    def test_adds_dependencies_block_when_missing(self):
        with tempfile.TemporaryDirectory() as folder:
            gradle = Path(folder) / "build.gradle.kts"
            gradle.write_text("android {\n    compileSdk = 36\n}\n", encoding="utf-8")

            mod.configure_admob_mediation(gradle)
            text = gradle.read_text(encoding="utf-8")

            self.assertEqual(text.count("dependencies {"), 1)
            self.assertIn(
                'implementation("com.google.ads.mediation:facebook:6.21.0.1")',
                text,
            )
            self.assertIn(
                'implementation("com.google.ads.mediation:applovin:13.5.1.0")',
                text,
            )

    def test_inserts_into_existing_dependencies_block(self):
        with tempfile.TemporaryDirectory() as folder:
            gradle = Path(folder) / "build.gradle.kts"
            gradle.write_text(
                "android {}\n\ndependencies {\n"
                '    implementation("com.google.firebase:firebase-messaging:25.0.1")\n'
                "}\n",
                encoding="utf-8",
            )

            mod.configure_admob_mediation(gradle)
            text = gradle.read_text(encoding="utf-8")

            self.assertEqual(text.count("dependencies {"), 1)
            self.assertIn(
                'implementation("com.google.firebase:firebase-messaging:25.0.1")',
                text,
            )
            self.assertIn(
                'implementation("com.google.ads.mediation:facebook:6.21.0.1")',
                text,
            )
            self.assertIn(
                'implementation("com.google.ads.mediation:applovin:13.5.1.0")',
                text,
            )

    def test_is_idempotent(self):
        with tempfile.TemporaryDirectory() as folder:
            gradle = Path(folder) / "build.gradle.kts"
            gradle.write_text("android {}\n", encoding="utf-8")

            mod.configure_admob_mediation(gradle)
            first = gradle.read_text(encoding="utf-8")
            mod.configure_admob_mediation(gradle)
            second = gradle.read_text(encoding="utf-8")

            self.assertEqual(first, second)
            for coord in mod.MEDIATION_ADAPTERS:
                self.assertEqual(second.count(coord), 1)


if __name__ == "__main__":
    unittest.main()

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

    def test_default_release_keep_rules_exclude_mediation(self):
        with tempfile.TemporaryDirectory() as folder:
            app_dir = Path(folder)
            mod.configure_release_keep_rules(app_dir)
            proguard = app_dir / "proguard-rules.pro"
            lines = proguard.read_text(encoding="utf-8").splitlines()

            self.assertEqual(
                lines,
                [
                    "-keep class androidx.work.impl.WorkDatabase { *; }",
                    "-keep class androidx.work.impl.WorkDatabase_Impl { *; }",
                ],
            )
            joined = "\n".join(lines).lower()
            self.assertNotIn("applovin", joined)
            self.assertNotIn("facebook", joined)

    def test_configure_release_keep_rules_includes_mediation_and_is_idempotent(self):
        with tempfile.TemporaryDirectory() as folder:
            app_dir = Path(folder)
            mod.configure_release_keep_rules(app_dir, include_mediation=True)
            proguard = app_dir / "proguard-rules.pro"
            first = proguard.read_text(encoding="utf-8")
            mod.configure_release_keep_rules(app_dir, include_mediation=True)
            second = proguard.read_text(encoding="utf-8")

            self.assertEqual(first, second)
            lines = second.splitlines()
            self.assertEqual(len(lines), len(set(lines)))
            for expected in (
                "-keep class androidx.work.impl.WorkDatabase { *; }",
                "-keep class com.google.ads.mediation.** { *; }",
                "-keep class com.facebook.ads.** { *; }",
                "-keep class com.applovin.** { *; }",
                "-dontwarn com.google.ads.mediation.**",
                "-dontwarn com.facebook.ads.**",
                "-dontwarn com.applovin.**",
            ):
                self.assertIn(expected, lines)


if __name__ == "__main__":
    unittest.main()

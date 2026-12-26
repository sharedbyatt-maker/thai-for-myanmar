import importlib.util
import json
import os
from pathlib import Path
import sys
import tempfile
import types
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location("generator", Path(__file__).parents[1] / "generate_thai_audio.py")
g = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(g)


class AudioGenerationTests(unittest.TestCase):
    def setUp(self):
        self.rows = g.make_plan([
            {"id": "hello", "thai": "สวัสดี", "thaiMale": "สวัสดีครับ", "thaiFemale": "สวัสดีค่ะ"},
            {"id": "neutral", "thai": "ไม่เป็นไร"},
        ])
        self.voices = {"male": g.MALE, "female": g.FEMALE, "shared": g.FEMALE}

    @staticmethod
    def verify(path):
        if path.read_bytes() != b"test-audio":
            raise ValueError("bad audio")

    def test_exact_forms_and_neutral_mapping(self):
        self.assertEqual([r["form"] for r in self.rows], ["male", "female", "shared"])
        self.assertEqual(self.rows[1]["thai"], "สวัสดีค่ะ")

    def test_rejects_traversal_and_duplicate_ids(self):
        for rows in [[{"id": "../bad", "thai": "ก"}], [{"id": "x", "thai": "ก"}] * 2]:
            with self.assertRaises(ValueError):
                g.make_plan(rows)

    def test_partial_failure_is_saved_and_retry_reuses_only_verified_files(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            calls = []

            def failing(row):
                calls.append(row)
                if len(calls) == 2:
                    raise ValueError("simulated quota error")
                return b"test-audio"

            with self.assertRaises(ValueError):
                g.build_bundle(self.rows, self.voices, root / "cache", root / "first", failing, self.verify)
            report = json.loads((root / "first/generation-report.json").read_text())
            self.assertEqual((report["status"], report["readyForms"], len(report["missing"])), ("incomplete", 1, 2))
            calls.clear()

            def good(row):
                calls.append(row)
                return b"test-audio"

            report = g.build_bundle(self.rows, self.voices, root / "cache", root / "second", good, self.verify)
            self.assertEqual((report["generated"], report["reused"]), (2, 1))
            self.assertEqual(len(calls), 2)
            self.assertEqual(len(list((root / "second/assets/audio/thai").glob("*.mp3"))), 3)

    def test_corrupt_cache_text_and_voice_changes_trigger_regeneration(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            synth = lambda row: b"test-audio"
            g.build_bundle(self.rows, self.voices, root / "cache", root / "first", synth, self.verify)
            digest = g.fingerprint(self.rows[0], self.voices)
            (root / "cache" / f"{digest}.mp3").write_bytes(b"corrupted")
            rows = [dict(r) for r in self.rows]
            rows[1]["thai"] += "!"
            report = g.build_bundle(rows, self.voices, root / "cache", root / "second", synth, self.verify)
            self.assertEqual((report["generated"], report["reused"]), (2, 1))
            voices = {**self.voices, "shared": g.MALE}
            report = g.build_bundle(rows, voices, root / "cache", root / "third", synth, self.verify)
            self.assertEqual((report["generated"], report["reused"]), (1, 2))

    def test_character_limit_blocks_all_paid_calls(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            def forbidden(row):
                self.fail("No synthesis allowed over character limit")
            with self.assertRaises(ValueError):
                g.build_bundle(self.rows, self.voices, root / "cache", root / "out", forbidden, self.verify, max_characters=1)

    def test_invalid_audio_is_never_added_to_manifest(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            with self.assertRaises(ValueError):
                g.build_bundle(self.rows, self.voices, root / "cache", root / "out", lambda row: b"bad", self.verify)
            manifest = json.loads((root / "out/assets/data/thai_audio_manifest.json").read_text())
            self.assertEqual(manifest["entries"], [])

    def test_course_and_alphabet_tones_plans_have_exact_counts(self):
        course = g.make_course_plan()
        self.assertEqual(len(course), 426)
        self.assertEqual(sum(len(r["targets"]) for r in course), 482)

        alpha_tones = g.make_alphabet_tones_plan()
        self.assertEqual(len(alpha_tones), 109)
        ids = [r["phraseId"] for r in alpha_tones]
        self.assertEqual(len(ids), len(set(ids)))
        for expected in (
            "alpha_c_01",
            "alpha_c_44",
            "alpha_v_01",
            "alpha_v_32",
            "alpha_n_01",
            "alpha_n_10",
            "tone_w_01",
            "tone_w_23",
        ):
            self.assertIn(expected, ids)

    def test_multi_pack_bundle_deduplicates_and_writes_all_manifests(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            calls = []

            def synth(row):
                calls.append(row)
                return b"test-audio"

            packs = {
                "everyday": [
                    {"phraseId": "p1", "form": "shared", "thai": "มา"},
                ],
                "course": [
                    {
                        "phraseId": "c1",
                        "form": "shared",
                        "thai": "มา",
                        "targets": [
                            {"phraseId": "c1", "form": "shared"},
                            {"phraseId": "c2", "form": "shared"},
                        ],
                    }
                ],
                "alphabet_tones": [
                    {"phraseId": "tone_w_01", "form": "shared", "thai": "มา"},
                ],
            }
            report = g.build_multi_pack_bundle(
                packs, self.voices, root / "cache", root / "out", synth, self.verify
            )
            self.assertEqual(report["status"], "complete")
            self.assertEqual(report["requestedForms"], 1)
            self.assertEqual(report["readyForms"], 1)
            self.assertEqual(len(calls), 1)
            self.assertEqual(
                report["packBindings"],
                {"everyday": 1, "course": 2, "alphabet_tones": 1},
            )
            self.assertTrue((root / "out/preview-alphabet-tones.html").is_file())
            for name in (
                "thai_audio_manifest.json",
                "course_audio_manifest.json",
                "alphabet_tones_audio_manifest.json",
            ):
                data = json.loads((root / "out/assets/data" / name).read_text())
                self.assertEqual(data["schemaVersion"], 1)
                self.assertTrue(data["entries"])

            with self.assertRaises(ValueError):
                g.build_multi_pack_bundle(
                    packs,
                    self.voices,
                    root / "cache2",
                    root / "out2",
                    synth,
                    self.verify,
                    max_characters=1,
                )

    def _fake_google_modules(self, default_fn=None, from_info_fn=None):
        google_pkg = types.ModuleType("google")
        google_auth = types.ModuleType("google.auth")
        google_auth.default = default_fn or (lambda scopes=None: (object(), "default-proj"))
        google_oauth2 = types.ModuleType("google.oauth2")
        service_account = types.ModuleType("google.oauth2.service_account")

        class FakeCredentials:
            from_service_account_info = staticmethod(
                from_info_fn or (lambda info, scopes=None: ("sa-creds", info, scopes))
            )

        service_account.Credentials = FakeCredentials
        google_pkg.auth = google_auth
        google_pkg.oauth2 = google_oauth2
        google_oauth2.service_account = service_account
        return {
            "google": google_pkg,
            "google.auth": google_auth,
            "google.oauth2": google_oauth2,
            "google.oauth2.service_account": service_account,
        }

    def test_resolve_cloud_credentials_uses_json_secret_when_set(self):
        fake_creds = object()
        seen = {}

        def from_info(info, scopes=None):
            seen["info"] = info
            seen["scopes"] = scopes
            return fake_creds

        payload = json.dumps({"project_id": "secret-proj", "type": "service_account"})
        with mock.patch.dict(sys.modules, self._fake_google_modules(from_info_fn=from_info)):
            with mock.patch.dict(os.environ, {"GOOGLE_TTS_CREDENTIALS_JSON": payload}, clear=True):
                creds, project = g.resolve_cloud_credentials()
        self.assertIs(creds, fake_creds)
        self.assertEqual(project, "secret-proj")
        self.assertEqual(seen["scopes"], ["https://www.googleapis.com/auth/cloud-platform"])

    def test_resolve_cloud_credentials_adc_project_precedence(self):
        fake_creds = types.SimpleNamespace(quota_project_id="quota-proj")
        default_fn = lambda scopes=None: (fake_creds, "default-proj")
        modules = self._fake_google_modules(default_fn=default_fn)

        with mock.patch.dict(sys.modules, modules):
            with mock.patch.dict(
                os.environ,
                {"GOOGLE_CLOUD_PROJECT": "env-proj", "DEVSHELL_PROJECT_ID": "shell-proj"},
                clear=True,
            ):
                creds, project = g.resolve_cloud_credentials()
                self.assertIs(creds, fake_creds)
                self.assertEqual(project, "env-proj")

            with mock.patch.dict(os.environ, {"DEVSHELL_PROJECT_ID": "shell-proj"}, clear=True):
                _, project = g.resolve_cloud_credentials()
                self.assertEqual(project, "shell-proj")

            with mock.patch.dict(os.environ, {}, clear=True):
                _, project = g.resolve_cloud_credentials()
                self.assertEqual(project, "quota-proj")

        no_quota_creds = object()
        modules_default = self._fake_google_modules(
            default_fn=lambda scopes=None: (no_quota_creds, "default-proj")
        )
        with mock.patch.dict(sys.modules, modules_default):
            with mock.patch.dict(os.environ, {}, clear=True):
                _, project = g.resolve_cloud_credentials()
                self.assertEqual(project, "default-proj")

    def test_resolve_cloud_credentials_errors_on_adc_failure_or_missing_project(self):
        def failing_default(scopes=None):
            raise RuntimeError("no creds")

        with mock.patch.dict(sys.modules, self._fake_google_modules(default_fn=failing_default)):
            with mock.patch.dict(os.environ, {}, clear=True):
                with self.assertRaises(ValueError) as ctx:
                    g.resolve_cloud_credentials()
                self.assertIn("Cloud Shell", str(ctx.exception))

        modules_no_project = self._fake_google_modules(
            default_fn=lambda scopes=None: (object(), None)
        )
        with mock.patch.dict(sys.modules, modules_no_project):
            with mock.patch.dict(os.environ, {}, clear=True):
                with mock.patch.object(g.shutil, "which", return_value=None):
                    with self.assertRaises(ValueError) as ctx:
                        g.resolve_cloud_credentials()
                    self.assertIn("GOOGLE_CLOUD_PROJECT", str(ctx.exception))


if __name__ == "__main__":
    unittest.main()

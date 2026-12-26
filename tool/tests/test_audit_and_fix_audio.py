import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location(
    "audit_and_fix_audio", ROOT / "tool/audit_and_fix_audio.py"
)
a = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(a)


class AuditAndFixAudioTests(unittest.TestCase):
    def test_load_inventory_counts_and_known_bad_items_in_phase1(self):
        inventory = a.load_inventory(ROOT)
        self.assertEqual(len(inventory), 1524)
        phase1 = [item for item in inventory if item["isPhase1Neural2"]]
        self.assertEqual(len(phase1), 322)

        by_pid = {pid: item for item in inventory for pid in item["phraseIds"]}
        for expected_pid in (
            "c2_w_34080cd54fa5",  # ฉัน
            "alpha_v_28",         # สระเอา เอา
            "tone_w_20",          # ซวย
            "tone_w_15",          # เสื่อ
            "alpha_c_14",         # ฎอ ชฎา
        ):
            self.assertIn(expected_pid, by_pid, f"Missing {expected_pid}")
            self.assertTrue(
                by_pid[expected_pid]["isPhase1Neural2"],
                f"{expected_pid} must be in Phase 1 Neural2-C",
            )

    def test_evaluate_transcript_catches_hallucinations_and_passes_clean(self):
        bad_chan = a.evaluate_transcript("ฉัน", "ชามาน", 0.68)
        self.assertFalse(bad_chan["passed"])

        bad_loop = a.evaluate_transcript("สระเอา เอา", "ซน" * 12, 4.72)
        self.assertFalse(bad_loop["passed"])
        self.assertTrue(bad_loop["acousticAnomaly"])

        bad_tone = a.evaluate_transcript("ซวย", "สูอาถึง", 1.21)
        self.assertFalse(bad_tone["passed"])

        good_sentence = a.evaluate_transcript("ฉันชื่อมาลีค่ะ", "ฉันชื่อมาลีค่ะ", 1.35)
        self.assertTrue(good_sentence["passed"])
        self.assertFalse(good_sentence["acousticAnomaly"])
        self.assertEqual(good_sentence["ratio"], 1.0)

    def test_run_audit_and_fix_end_to_end(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "repo"
            out = Path(folder) / "out"
            audio_dir = root / "assets/audio/thai"
            audio_dir.mkdir(parents=True)

            inventory = [
                {
                    "phraseId": "c2_w_chan",
                    "form": "shared",
                    "thai": "ฉัน",
                    "asset": "audio/thai/chan.mp3",
                    "packs": ["course"],
                    "phraseIds": ["c2_w_chan"],
                    "isPhase1Neural2": True,
                },
                {
                    "phraseId": "p_ok",
                    "form": "female",
                    "thai": "สวัสดีค่ะยินดีที่ได้รู้จัก",
                    "asset": "audio/thai/p_ok.mp3",
                    "packs": ["everyday"],
                    "phraseIds": ["p_ok"],
                    "isPhase1Neural2": False,
                },
                {
                    "phraseId": "p_female_fix",
                    "form": "female",
                    "thai": "ขอบคุณมากค่ะวันนี้",
                    "asset": "audio/thai/p_female_fix.mp3",
                    "packs": ["everyday"],
                    "phraseIds": ["p_female_fix"],
                    "isPhase1Neural2": False,
                },
                {
                    "phraseId": "p_male_fix",
                    "form": "male",
                    "thai": "สวัสดีครับผมชื่อเอก",
                    "asset": "audio/thai/p_male_fix.mp3",
                    "packs": ["everyday"],
                    "phraseIds": ["p_male_fix"],
                    "isPhase1Neural2": False,
                },
            ]
            for item in inventory:
                (root / "assets" / item["asset"]).write_bytes(b"ORIG:" + item["phraseId"].encode())

            synth_calls = []

            def fake_synth(text, voice):
                synth_calls.append((text, voice))
                if text == "ฉัน":
                    return b"GOOD_N2_CHAN"
                if text == "ขอบคุณมากค่ะวันนี้" and voice == a.CHIRP_FEMALE:
                    return b"BAD_CHIRP_RETRY"
                if text == "ขอบคุณมากค่ะวันนี้" and voice == a.NEURAL2_FEMALE:
                    return b"GOOD_N2_FEMALE"
                if text == "สวัสดีครับผมชื่อเอก" and voice == a.CHIRP_MALE:
                    return b"GOOD_CHIRP_MALE_RETRY"
                raise AssertionError(f"Unexpected synth call: {text} / {voice}")

            def fake_transcribe(path):
                data = path.read_bytes()
                if data == b"GOOD_N2_CHAN":
                    return "ฉัน"
                if data == b"ORIG:p_ok":
                    return "สวัสดีค่ะยินดีที่ได้รู้จัก"
                if data == b"ORIG:p_female_fix" or data == b"BAD_CHIRP_RETRY":
                    return "ซนซนซน"
                if data == b"GOOD_N2_FEMALE":
                    return "ขอบคุณมากค่ะวันนี้"
                if data == b"ORIG:p_male_fix":
                    return "อาอาอา"
                if data == b"GOOD_CHIRP_MALE_RETRY":
                    return "สวัสดีครับผมชื่อเอก"
                return ""

            report = a.run_audit_and_fix(
                inventory,
                root,
                out,
                fake_synth,
                fake_transcribe,
                measure_speech=lambda p: (1.0, 0.7),
                verify=lambda p: None,
                workers=2,
            )

            self.assertEqual(report["totalFiles"], 4)
            self.assertEqual(report["phase1Neural2Count"], 1)
            self.assertEqual(report["phase1PassedCount"], 1)
            self.assertEqual(report["chirpAuditedCount"], 3)
            self.assertEqual(report["chirpPassedFirstTry"], 1)
            self.assertEqual(report["chirpAutoFixedCount"], 1)
            self.assertEqual(report["neural2FallbackCount"], 1)
            self.assertEqual(report["modifiedAssetsCount"], 3)
            self.assertEqual(report["needsHumanReviewCount"], 0)

            out_audio = out / "assets/audio/thai"
            self.assertEqual((out_audio / "chan.mp3").read_bytes(), b"GOOD_N2_CHAN")
            self.assertFalse((out_audio / "p_ok.mp3").exists())
            self.assertEqual((out_audio / "p_female_fix.mp3").read_bytes(), b"GOOD_N2_FEMALE")
            self.assertEqual((out_audio / "p_male_fix.mp3").read_bytes(), b"GOOD_CHIRP_MALE_RETRY")
            self.assertTrue((out / "audit-report.json").is_file())
            saved = json.loads((out / "audit-report.json").read_text(encoding="utf-8"))
            self.assertEqual(saved["modifiedAssetsCount"], 3)
            self.assertIn(("ฉัน", a.NEURAL2_FEMALE), synth_calls)
            self.assertIn(("ขอบคุณมากค่ะวันนี้", a.NEURAL2_FEMALE), synth_calls)
            self.assertIn(("สวัสดีครับผมชื่อเอก", a.CHIRP_MALE), synth_calls)

    def test_load_missing_male_neutrals_filters_correctly(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            manifest_path = root / "assets/data/thai_audio_manifest.json"
            manifest_path.parent.mkdir(parents=True)
            manifest = {
                "schemaVersion": 1,
                "entries": [
                    {
                        "phraseId": "greet_no_problem",
                        "form": "shared",
                        "thai": "ไม่เป็นไร",
                        "asset": "audio/thai/greet_no_problem_shared.mp3",
                    },
                    {
                        "phraseId": "numbers_0",
                        "form": "shared",
                        "thai": "ศูนย์",
                        "asset": "audio/thai/numbers_0_shared.mp3",
                    },
                    {
                        "phraseId": "numbers_0",
                        "form": "male",
                        "thai": "ศูนย์",
                        "asset": "audio/thai/numbers_0_male.mp3",
                    },
                    {
                        "phraseId": "greet_hello",
                        "form": "female",
                        "thai": "สวัสดีค่ะ",
                        "asset": "audio/thai/greet_hello_female.mp3",
                    },
                ],
            }
            manifest_path.write_text(
                json.dumps(manifest, ensure_ascii=False), encoding="utf-8"
            )

            targets = a.load_missing_male_neutrals(root)
            self.assertEqual(len(targets), 1)
            item = targets[0]
            self.assertEqual(item["phraseId"], "greet_no_problem")
            self.assertEqual(item["form"], "male")
            self.assertEqual(item["thai"], "ไม่เป็นไร")
            self.assertRegex(
                item["asset"], r"^audio/thai/greet_no_problem_male_[0-9a-f]{16}\.mp3$"
            )

    def test_run_generate_male_neutrals_retries_and_accepts_number_digits(self):
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder) / "out"
            targets = [
                {
                    "phraseId": "greet_no_problem",
                    "form": "male",
                    "thai": "ไม่เป็นไร",
                    "asset": "audio/thai/greet_no_problem_male_0123456789abcdef.mp3",
                },
                {
                    "phraseId": "numbers_one",
                    "form": "male",
                    "thai": "หนึ่ง",
                    "asset": "audio/thai/numbers_one_male_fedcba9876543210.mp3",
                },
            ]
            counts = {"ไม่เป็นไร": 0, "หนึ่ง": 0}

            def fake_synth(text, voice):
                self.assertEqual(voice, a.CHIRP_MALE)
                counts[text] += 1
                if text == "ไม่เป็นไร":
                    return (
                        b"BAD_NP_1" if counts[text] == 1 else b"GOOD_NP_2"
                    )
                if text == "หนึ่ง":
                    return b"GOOD_ONE_DIGIT"
                raise AssertionError(f"Unexpected text: {text}")

            def fake_transcribe(path):
                data = path.read_bytes()
                if data == b"BAD_NP_1":
                    return "ชามาน"
                if data == b"GOOD_NP_2":
                    return "ไม่เป็นไร"
                if data == b"GOOD_ONE_DIGIT":
                    return "1"
                return ""

            report = a.run_generate_male_neutrals(
                targets,
                out,
                fake_synth,
                fake_transcribe,
                measure_speech=lambda p: (0.8, 0.55),
                verify=lambda p: None,
                max_attempts=3,
            )

            self.assertEqual(report["totalTargets"], 2)
            self.assertEqual(report["passedCount"], 2)
            self.assertEqual(report["needsHumanReviewCount"], 0)
            self.assertEqual(counts["ไม่เป็นไร"], 2)
            self.assertEqual(counts["หนึ่ง"], 1)

            out_audio = out / "assets/audio/thai"
            self.assertEqual(
                (out_audio / "greet_no_problem_male_0123456789abcdef.mp3").read_bytes(),
                b"GOOD_NP_2",
            )
            self.assertEqual(
                (out_audio / "numbers_one_male_fedcba9876543210.mp3").read_bytes(),
                b"GOOD_ONE_DIGIT",
            )

            entries_saved = json.loads(
                (out / "male-neutrals-entries.json").read_text(encoding="utf-8")
            )
            self.assertEqual(entries_saved["schemaVersion"], 1)
            self.assertEqual(len(entries_saved["entries"]), 2)

            report_saved = json.loads(
                (out / "male-neutrals-report.json").read_text(encoding="utf-8")
            )
            self.assertEqual(report_saved["passedCount"], 2)
            self.assertEqual(report_saved["needsHumanReviewCount"], 0)
            self.assertEqual(report_saved["items"][0]["attempts"], 2)
            self.assertEqual(report_saved["items"][1]["attempts"], 1)
            self.assertEqual(report_saved["items"][1]["eval"]["ratio"], 1.0)

    def test_load_pure_vowel_targets_finds_all_29_compound_vowels(self):
        targets = a.load_pure_vowel_targets(ROOT)
        self.assertEqual(len(targets), 29)
        by_pid = {t["phraseId"]: t for t in targets}

        for t in targets:
            self.assertFalse(
                any(ch.isspace() for ch in t["thai"]),
                f"Expected pure vowel without spaces for {t['phraseId']}: {t['thai']!r}",
            )
            self.assertRegex(
                t["asset"], r"^audio/thai/alpha_v_\d{2}_shared_[0-9a-f]{16}\.mp3$"
            )

        self.assertEqual(by_pid["alpha_v_01"]["oldThai"], "สระอะ กะปิ")
        self.assertEqual(by_pid["alpha_v_01"]["thai"], "สระอะ")
        self.assertEqual(by_pid["alpha_v_02"]["thai"], "สระอา")
        self.assertEqual(by_pid["alpha_v_29"]["thai"], "รึ")
        self.assertEqual(by_pid["alpha_v_30"]["thai"], "รือ")

        for excluded in ("alpha_v_21", "alpha_v_31", "alpha_v_32"):
            self.assertNotIn(excluded, by_pid)

    def test_run_generate_pure_vowels_writes_mp3s_and_reports(self):
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder) / "out"
            targets = [
                {
                    "phraseId": "alpha_v_01",
                    "form": "shared",
                    "thai": "สระอะ",
                    "oldThai": "สระอะ กะปิ",
                    "oldAsset": "audio/thai/alpha_v_01_shared_old.mp3",
                    "asset": "audio/thai/alpha_v_01_shared_0123456789abcdef.mp3",
                },
                {
                    "phraseId": "alpha_v_29",
                    "form": "shared",
                    "thai": "รึ",
                    "oldThai": "รึ ฤดู",
                    "oldAsset": "audio/thai/alpha_v_29_shared_old.mp3",
                    "asset": "audio/thai/alpha_v_29_shared_fedcba9876543210.mp3",
                },
            ]

            def fake_synth(text, voice):
                self.assertEqual(voice, a.NEURAL2_FEMALE)
                return ("MP3:" + text).encode("utf-8")

            def fake_transcribe(path):
                return path.read_bytes().decode("utf-8").removeprefix("MP3:")

            report = a.run_generate_pure_vowels(
                targets,
                out,
                fake_synth,
                fake_transcribe,
                measure_speech=lambda p: (0.7, 0.5),
                verify=lambda p: None,
            )

            self.assertEqual(report["totalTargets"], 2)
            self.assertEqual(report["passedCount"], 2)
            self.assertEqual(report["needsHumanReviewCount"], 0)

            out_audio = out / "assets/audio/thai"
            self.assertTrue(
                (out_audio / "alpha_v_01_shared_0123456789abcdef.mp3").is_file()
            )
            self.assertTrue(
                (out_audio / "alpha_v_29_shared_fedcba9876543210.mp3").is_file()
            )

            entries_saved = json.loads(
                (out / "pure-vowels-entries.json").read_text(encoding="utf-8")
            )
            self.assertEqual(entries_saved["schemaVersion"], 1)
            self.assertEqual(len(entries_saved["entries"]), 2)

            report_saved = json.loads(
                (out / "pure-vowels-report.json").read_text(encoding="utf-8")
            )
            self.assertEqual(report_saved["passedCount"], 2)
            self.assertEqual(report_saved["needsHumanReviewCount"], 0)


if __name__ == "__main__":
    unittest.main()

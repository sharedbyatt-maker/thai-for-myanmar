#!/usr/bin/env python3
"""Gold-Standard 2-in-1 Thai audio fix & audit pipeline.

Phase 1: Regenerate isolated short words, Alphabet, and 5-Tone Lab clips with
         deterministic Google Cloud Neural2-C (zero hallucination).
Phase 2: Audit all 1,510 MP3s with Google Cloud Speech-to-Text (th-TH) plus
         acoustic duration/silence anomaly checks.
Phase 3: Automatically regenerate and re-verify any failing Chirp 3: HD
         sentences (up to 2 Chirp retries, then Neural2-C fallback for
         female/shared clips).

Without --apply, prints a free dry-run summary without any cloud requests.
"""

import argparse
import base64
from concurrent.futures import ThreadPoolExecutor, as_completed
from difflib import SequenceMatcher
import importlib.util
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
NEURAL2_FEMALE = "th-TH-Neural2-C"
CHIRP_MALE = "th-TH-Chirp3-HD-Charon"
CHIRP_FEMALE = "th-TH-Chirp3-HD-Kore"

_THAI_DIGITS = str.maketrans("๐๑๒๓๔๕๖๗๘๙", "0123456789")
_STRIP_RE = re.compile(r"[\s\u200b-\u200f\ufeff.,?!\-—–/()\[\]{}\"'«»:;…·•]+")
_RETRY_STATUSES = {429, 500, 502, 503, 504}
_THAI_NUMBER_WORDS = {
    "ศูนย์": "0",
    "หนึ่ง": "1",
    "สอง": "2",
    "สาม": "3",
    "สี่": "4",
    "ห้า": "5",
    "หก": "6",
    "เจ็ด": "7",
    "แปด": "8",
    "เก้า": "9",
}


def _load_generator_module():
    path = Path(__file__).resolve().parent / "generate_thai_audio.py"
    spec = importlib.util.spec_from_file_location("generate_thai_audio", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Unable to load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def normalize_thai_for_compare(text: str) -> str:
    """Normalize Thai text/digits and strip spaces/punctuation for STT matching."""
    return _STRIP_RE.sub("", text.translate(_THAI_DIGITS))


def load_inventory(root: Path = ROOT) -> list[dict]:
    """Load and deduplicate all bundled audio entries across the 3 manifests."""
    manifest_map = (
        ("everyday", root / "assets/data/thai_audio_manifest.json"),
        ("course", root / "assets/data/course_audio_manifest.json"),
        ("alphabet_tones", root / "assets/data/alphabet_tones_audio_manifest.json"),
    )
    by_asset: dict[str, dict] = {}
    for pack, path in manifest_map:
        if not path.is_file():
            continue
        data = json.loads(path.read_text(encoding="utf-8"))
        for entry in data.get("entries", []):
            asset = entry["asset"]
            record = by_asset.get(asset)
            if record is None:
                record = {
                    "phraseId": entry["phraseId"],
                    "form": entry["form"],
                    "thai": entry["thai"],
                    "asset": asset,
                    "packs": set(),
                    "phraseIds": [],
                }
                by_asset[asset] = record
            record["packs"].add(pack)
            if entry["phraseId"] not in record["phraseIds"]:
                record["phraseIds"].append(entry["phraseId"])

    items: list[dict] = []
    for asset in sorted(by_asset):
        record = by_asset[asset]
        packs = sorted(record["packs"])
        phrase_ids = record["phraseIds"]
        clean_len = len(normalize_thai_for_compare(record["thai"]))
        is_phase1 = (
            "alphabet_tones" in packs
            or any(pid.startswith("c2_w_") for pid in phrase_ids)
            or (record["form"] == "shared" and clean_len <= 6)
        )
        items.append(
            {
                "phraseId": record["phraseId"],
                "form": record["form"],
                "thai": record["thai"],
                "asset": asset,
                "packs": packs,
                "phraseIds": phrase_ids,
                "isPhase1Neural2": is_phase1,
            }
        )
    return items


def load_missing_male_neutrals(root: Path = ROOT) -> list[dict]:
    """Return male Chirp 3: HD targets for neutral shared Everyday phrases lacking a male entry."""
    manifest_path = root / "assets/data/thai_audio_manifest.json"
    data = json.loads(manifest_path.read_text(encoding="utf-8"))
    entries = data.get("entries", [])
    existing_male_ids = {
        entry["phraseId"] for entry in entries if entry.get("form") == "male"
    }
    gen = _load_generator_module()
    targets: list[dict] = []
    for entry in entries:
        phrase_id = entry["phraseId"]
        if entry.get("form") != "shared" or phrase_id in existing_male_ids:
            continue
        row = {"phraseId": phrase_id, "form": "male", "thai": entry["thai"]}
        digest = gen.fingerprint(row, {"male": CHIRP_MALE})[:16]
        targets.append({**row, "asset": f"audio/thai/{phrase_id}_male_{digest}.mp3"})
    return targets


def load_pure_vowel_targets(root: Path = ROOT) -> list[dict]:
    """Return Neural2-C regeneration targets for compound vowel clips (vowel name + example word)."""
    manifest_path = root / "assets/data/alphabet_tones_audio_manifest.json"
    data = json.loads(manifest_path.read_text(encoding="utf-8"))
    gen = _load_generator_module()
    targets: list[dict] = []
    for entry in data.get("entries", []):
        pid = entry.get("phraseId", "")
        old_thai = entry.get("thai", "")
        parts = old_thai.split()
        if not pid.startswith("alpha_v_") or len(parts) <= 1:
            continue
        pure_thai = parts[0]
        row = {"phraseId": pid, "form": "shared", "thai": pure_thai}
        digest = gen.fingerprint(row, {"shared": NEURAL2_FEMALE})[:16]
        targets.append(
            {
                **row,
                "oldThai": old_thai,
                "oldAsset": entry["asset"],
                "asset": f"audio/thai/{pid}_shared_{digest}.mp3",
            }
        )
    return targets


def measure_active_speech(mp3_path: Path) -> tuple[float, float]:
    """Return (total_duration_sec, active_speech_sec) using ffprobe + ffmpeg."""
    dur_raw = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=nk=1:nw=1",
            str(mp3_path),
        ],
        text=True,
        timeout=60,
    ).strip()
    total = float(dur_raw) if dur_raw else 0.0
    proc = subprocess.run(
        [
            "ffmpeg",
            "-v",
            "info",
            "-i",
            str(mp3_path),
            "-af",
            "silencedetect=noise=-42dB:d=0.06",
            "-f",
            "null",
            "-",
        ],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    sil = proc.stderr or ""
    starts = [float(x) for x in re.findall(r"silence_start:\s*([0-9.]+)", sil)]
    ends = [float(x) for x in re.findall(r"silence_end:\s*([0-9.]+)", sil)]
    sil_durs = [float(x) for x in re.findall(r"silence_duration:\s*([0-9.]+)", sil)]
    if len(starts) > len(ends):
        sil_durs.append(max(0.0, total - starts[-1]))
    active = max(0.0, total - sum(sil_durs))
    return (total, active)


def is_acoustic_anomaly(thai: str, active_sec: float) -> bool:
    """Detect silent, looped, or severely bloated speech clips."""
    clean_len = len(normalize_thai_for_compare(thai))
    if active_sec < 0.08:
        return True
    if clean_len > 0 and active_sec >= 1.5 and (active_sec / clean_len) >= 0.25:
        return True
    if clean_len <= 4 and active_sec >= 1.35:
        return True
    return False


def evaluate_transcript(expected_thai: str, transcript: str, active_sec: float) -> dict:
    """Compare STT transcript + active speech duration against expected Thai text."""
    exp = normalize_thai_for_compare(expected_thai)
    got = normalize_thai_for_compare(transcript)
    ratio = SequenceMatcher(None, exp, got).ratio() if (exp and got) else 0.0
    acoustic_bad = is_acoustic_anomaly(expected_thai, active_sec)
    extra_text = (
        bool(got)
        and len(got) > len(exp) + max(4, int(len(exp) * 0.35))
        and ratio < 0.85
    )
    min_ratio = 0.60 if len(exp) <= 6 else 0.72
    passed = (not acoustic_bad) and bool(got) and (ratio >= min_ratio) and (not extra_text)
    return {
        "passed": passed,
        "ratio": round(ratio, 3),
        "expected": exp,
        "transcript": got,
        "activeSec": round(active_sec, 3),
        "acousticAnomaly": acoustic_bad,
        "extraText": extra_text,
    }


def mp3_to_flac_b64(mp3_path: Path) -> str:
    """Transcode MP3 to 16kHz mono FLAC bytes and return base64 text for STT."""
    proc = subprocess.run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-i",
            str(mp3_path),
            "-ac",
            "1",
            "-ar",
            "16000",
            "-f",
            "flac",
            "pipe:1",
        ],
        capture_output=True,
        timeout=60,
        check=True,
    )
    if not proc.stdout:
        raise ValueError(f"Empty FLAC output for {mp3_path}")
    return base64.b64encode(proc.stdout).decode("ascii")


def _retry_delay(response, attempt: int) -> int:
    retry_after = response.headers.get("Retry-After") if hasattr(response, "headers") else None
    if retry_after is not None:
        try:
            return max(1, min(60, int(str(retry_after).strip())))
        except ValueError:
            pass
    return min(30, 2 ** (attempt + 1))


def make_cloud_clients():
    """Build thread-safe Google Cloud TTS and Speech-to-Text callables."""
    from google.auth.transport.requests import AuthorizedSession

    gen = _load_generator_module()
    credentials, project = gen.resolve_cloud_credentials()
    headers = {"x-goog-user-project": project}
    local = threading.local()

    def get_session():
        sess = getattr(local, "session", None)
        if sess is None:
            sess = AuthorizedSession(credentials)
            local.session = sess
        return sess

    # Preflight required Thai voices before running batch calls.
    preflight = get_session().get(
        "https://texttospeech.googleapis.com/v1/voices?languageCode=th-TH",
        headers=headers,
        timeout=60,
    )
    if preflight.status_code != 200:
        raise ValueError(
            f"TTS voice preflight failed (HTTP {preflight.status_code}); check API, billing and IAM"
        )
    available = {
        v["name"]
        for v in preflight.json().get("voices", [])
        if "th-TH" in v.get("languageCodes", [])
    }
    required = {NEURAL2_FEMALE, CHIRP_MALE, CHIRP_FEMALE}
    if not required <= available:
        missing = sorted(required - available)
        raise ValueError(f"Missing required Thai voices: {', '.join(missing)}")

    def synthesize_tts(text: str, voice_name: str) -> bytes:
        payload = {
            "input": {"text": text},
            "voice": {"languageCode": "th-TH", "name": voice_name},
            "audioConfig": {"audioEncoding": "MP3"},
        }
        sess = get_session()
        for attempt in range(6):
            resp = sess.post(
                "https://texttospeech.googleapis.com/v1/text:synthesize",
                json=payload,
                headers=headers,
                timeout=90,
            )
            if resp.status_code == 200:
                audio = base64.b64decode(resp.json()["audioContent"], validate=True)
                if not audio:
                    raise ValueError("Google TTS returned empty audioContent")
                return audio
            if resp.status_code not in _RETRY_STATUSES or attempt == 5:
                raise ValueError(f"TTS failed (HTTP {resp.status_code})")
            time.sleep(_retry_delay(resp, attempt))
        raise AssertionError("unreachable")

    def transcribe_stt(mp3_path: Path) -> str:
        payload = {
            "config": {
                "encoding": "FLAC",
                "sampleRateHertz": 16000,
                "languageCode": "th-TH",
            },
            "audio": {"content": mp3_to_flac_b64(mp3_path)},
        }
        sess = get_session()
        for attempt in range(6):
            resp = sess.post(
                "https://speech.googleapis.com/v1/speech:recognize",
                json=payload,
                headers=headers,
                timeout=90,
            )
            if resp.status_code == 200:
                results = resp.json().get("results") or []
                parts = []
                for item in results:
                    alts = item.get("alternatives") or []
                    if alts and alts[0].get("transcript"):
                        parts.append(alts[0]["transcript"])
                return "".join(parts)
            if resp.status_code not in _RETRY_STATUSES or attempt == 5:
                raise ValueError(f"STT failed (HTTP {resp.status_code})")
            time.sleep(_retry_delay(resp, attempt))
        raise AssertionError("unreachable")

    return synthesize_tts, transcribe_stt


def _score_tuple(eval_result: dict) -> tuple[int, int, float]:
    return (
        1 if eval_result["passed"] else 0,
        0 if eval_result["acousticAnomaly"] else 1,
        eval_result["ratio"],
    )


def _write_verified_bytes(target: Path, audio_bytes: bytes, verify) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=target.parent, suffix=".tmp.mp3", delete=False) as tmp:
        tmp.write(audio_bytes)
        tmp_path = Path(tmp.name)
    try:
        verify(tmp_path)
        tmp_path.replace(target)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise


def _eval_audio_bytes(
    audio_bytes: bytes,
    thai: str,
    verify,
    measure_speech,
    transcribe_stt,
) -> dict:
    with tempfile.NamedTemporaryFile(suffix=".mp3", delete=False) as tmp:
        tmp.write(audio_bytes)
        tmp_path = Path(tmp.name)
    try:
        verify(tmp_path)
        _, active_sec = measure_speech(tmp_path)
        transcript = transcribe_stt(tmp_path)
        return evaluate_transcript(thai, transcript, active_sec)
    finally:
        tmp_path.unlink(missing_ok=True)


def run_audit_and_fix(
    inventory: list[dict],
    root: Path,
    output: Path,
    synthesize_tts,
    transcribe_stt,
    measure_speech=measure_active_speech,
    verify=None,
    workers: int = 6,
) -> dict:
    """Execute Phase 1 (Neural2-C), Phase 2 (STT audit), and Phase 3 (auto-fix)."""
    if verify is None:
        verify = _load_generator_module().verify_mp3

    out_audio = output / "assets/audio/thai"
    out_audio.mkdir(parents=True, exist_ok=True)

    phase1_items = [item for item in inventory if item["isPhase1Neural2"]]
    phase2_items = [item for item in inventory if not item["isPhase1Neural2"]]

    phase1_passed = 0
    phase1_flagged: list[dict] = []
    modified_assets: set[str] = set()
    print_lock = threading.Lock()

    def do_phase1(item: dict) -> tuple[dict, dict]:
        audio = synthesize_tts(item["thai"], NEURAL2_FEMALE)
        target = out_audio / Path(item["asset"]).name
        _write_verified_bytes(target, audio, verify)
        _, active_sec = measure_speech(target)
        transcript = transcribe_stt(target)
        ev = evaluate_transcript(item["thai"], transcript, active_sec)
        return item, ev

    print(f"Phase 1: Upgrading {len(phase1_items)} short/alphabet/tone clips to {NEURAL2_FEMALE}...", flush=True)
    with ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
        futures = [pool.submit(do_phase1, item) for item in phase1_items]
        done = 0
        for fut in as_completed(futures):
            item, ev = fut.result()
            modified_assets.add(item["asset"])
            if ev["passed"]:
                phase1_passed += 1
            else:
                phase1_flagged.append(
                    {
                        "phraseId": item["phraseId"],
                        "form": item["form"],
                        "thai": item["thai"],
                        "asset": item["asset"],
                        "voice": NEURAL2_FEMALE,
                        **ev,
                    }
                )
            done += 1
            if done % 20 == 0 or done == len(phase1_items):
                with print_lock:
                    print(f"  Phase 1 progress: {done}/{len(phase1_items)}", flush=True)

    chirp_passed_first = 0
    phase2_failed: list[tuple[dict, dict]] = []

    def do_phase2(item: dict) -> tuple[dict, dict]:
        path = root / "assets" / item["asset"]
        _, active_sec = measure_speech(path)
        transcript = transcribe_stt(path)
        ev = evaluate_transcript(item["thai"], transcript, active_sec)
        return item, ev

    print(f"Phase 2: Auditing {len(phase2_items)} Chirp 3: HD clips via Speech-to-Text...", flush=True)
    with ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
        futures = [pool.submit(do_phase2, item) for item in phase2_items]
        done = 0
        for fut in as_completed(futures):
            item, ev = fut.result()
            if ev["passed"]:
                chirp_passed_first += 1
            else:
                phase2_failed.append((item, ev))
            done += 1
            if done % 50 == 0 or done == len(phase2_items):
                with print_lock:
                    print(
                        f"  Phase 2 progress: {done}/{len(phase2_items)} "
                        f"(flagged={len(phase2_failed)})",
                        flush=True,
                    )

    chirp_auto_fixed = 0
    neural2_fallback = 0
    fixed_items: list[dict] = []
    needs_human_review: list[dict] = []

    print(f"Phase 3: Auto-fixing {len(phase2_failed)} flagged Chirp 3: HD clips...", flush=True)
    for idx, (item, orig_ev) in enumerate(phase2_failed, start=1):
        chirp_voice = CHIRP_MALE if item["form"] == "male" else CHIRP_FEMALE
        orig_score = _score_tuple(orig_ev)
        best_score = orig_score
        best_bytes: bytes | None = None
        best_voice = chirp_voice
        best_ev = orig_ev

        for _ in range(2):
            cand_bytes = synthesize_tts(item["thai"], chirp_voice)
            cand_ev = _eval_audio_bytes(cand_bytes, item["thai"], verify, measure_speech, transcribe_stt)
            cand_score = _score_tuple(cand_ev)
            if cand_score > best_score:
                best_score = cand_score
                best_bytes = cand_bytes
                best_voice = chirp_voice
                best_ev = cand_ev
            if cand_ev["passed"]:
                break

        if not best_ev["passed"] and item["form"] != "male":
            fb_bytes = synthesize_tts(item["thai"], NEURAL2_FEMALE)
            fb_ev = _eval_audio_bytes(fb_bytes, item["thai"], verify, measure_speech, transcribe_stt)
            fb_score = _score_tuple(fb_ev)
            if fb_score > best_score:
                best_score = fb_score
                best_bytes = fb_bytes
                best_voice = NEURAL2_FEMALE
                best_ev = fb_ev

        if best_bytes is not None:
            target = out_audio / Path(item["asset"]).name
            _write_verified_bytes(target, best_bytes, verify)
            modified_assets.add(item["asset"])
            if best_voice == NEURAL2_FEMALE:
                neural2_fallback += 1
            else:
                chirp_auto_fixed += 1
            fixed_items.append(
                {
                    "phraseId": item["phraseId"],
                    "form": item["form"],
                    "thai": item["thai"],
                    "asset": item["asset"],
                    "voiceUsed": best_voice,
                    "original": orig_ev,
                    "fixed": best_ev,
                }
            )

        if not best_ev["passed"]:
            needs_human_review.append(
                {
                    "phraseId": item["phraseId"],
                    "form": item["form"],
                    "thai": item["thai"],
                    "asset": item["asset"],
                    "bestVoice": best_voice,
                    "original": orig_ev,
                    "best": best_ev,
                }
            )
        if idx % 10 == 0 or idx == len(phase2_failed):
            print(f"  Phase 3 progress: {idx}/{len(phase2_failed)}", flush=True)

    report = {
        "totalFiles": len(inventory),
        "phase1Neural2Count": len(phase1_items),
        "phase1PassedCount": phase1_passed,
        "chirpAuditedCount": len(phase2_items),
        "chirpPassedFirstTry": chirp_passed_first,
        "chirpAutoFixedCount": chirp_auto_fixed,
        "neural2FallbackCount": neural2_fallback,
        "modifiedAssetsCount": len(modified_assets),
        "needsHumanReviewCount": len(needs_human_review),
        "fixedItems": fixed_items,
        "phase1Flagged": phase1_flagged,
        "needsHumanReview": needs_human_review,
    }
    output.mkdir(parents=True, exist_ok=True)
    report_path = output / "audit-report.json"
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return report


def run_generate_male_neutrals(
    targets: list[dict],
    output: Path,
    synthesize_tts,
    transcribe_stt,
    measure_speech=measure_active_speech,
    verify=None,
    max_attempts: int = 3,
) -> dict:
    """Synthesize and STT-verify missing male Chirp 3: HD clips for shared neutral phrases."""
    if verify is None:
        verify = _load_generator_module().verify_mp3

    out_audio = output / "assets/audio/thai"
    out_audio.mkdir(parents=True, exist_ok=True)

    generated_entries: list[dict] = []
    report_items: list[dict] = []
    total_attempts = max(1, max_attempts)

    for idx, item in enumerate(targets, start=1):
        best_score: tuple[int, int, float] | None = None
        best_bytes: bytes | None = None
        best_ev: dict | None = None
        attempts = 0

        for attempt in range(1, total_attempts + 1):
            attempts = attempt
            cand_bytes = synthesize_tts(item["thai"], CHIRP_MALE)
            cand_ev = _eval_audio_bytes(
                cand_bytes, item["thai"], verify, measure_speech, transcribe_stt
            )
            if (
                cand_ev["expected"] in _THAI_NUMBER_WORDS
                and cand_ev["transcript"] == _THAI_NUMBER_WORDS[cand_ev["expected"]]
                and not cand_ev["acousticAnomaly"]
            ):
                cand_ev["passed"] = True
                cand_ev["ratio"] = 1.0
            cand_score = _score_tuple(cand_ev)
            if best_score is None or cand_score > best_score:
                best_score = cand_score
                best_bytes = cand_bytes
                best_ev = cand_ev
            if cand_ev["passed"]:
                break

        assert best_bytes is not None and best_ev is not None
        target_path = out_audio / Path(item["asset"]).name
        _write_verified_bytes(target_path, best_bytes, verify)

        entry = {
            "phraseId": item["phraseId"],
            "form": item["form"],
            "thai": item["thai"],
            "asset": item["asset"],
        }
        generated_entries.append(entry)
        report_items.append(
            {
                **entry,
                "attempts": attempts,
                "voiceUsed": CHIRP_MALE,
                "eval": best_ev,
            }
        )
        print(
            f"  [{idx}/{len(targets)}] {item['phraseId']} ({item['thai']}): "
            f"passed={best_ev['passed']} ratio={best_ev['ratio']} "
            f"attempts={attempts} got={best_ev['transcript']!r}",
            flush=True,
        )

    passed_count = sum(1 for item in report_items if item["eval"]["passed"])
    needs_review_count = len(report_items) - passed_count
    report = {
        "totalTargets": len(targets),
        "passedCount": passed_count,
        "needsHumanReviewCount": needs_review_count,
        "items": report_items,
    }
    output.mkdir(parents=True, exist_ok=True)
    (output / "male-neutrals-entries.json").write_text(
        json.dumps(
            {"schemaVersion": 1, "entries": generated_entries},
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    (output / "male-neutrals-report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return report


def run_generate_pure_vowels(
    targets: list[dict],
    output: Path,
    synthesize_tts,
    transcribe_stt,
    measure_speech=measure_active_speech,
    verify=None,
) -> dict:
    """Synthesize and STT-verify pure vowel clips with deterministic Neural2-C."""
    if verify is None:
        verify = _load_generator_module().verify_mp3

    out_audio = output / "assets/audio/thai"
    out_audio.mkdir(parents=True, exist_ok=True)

    generated_entries: list[dict] = []
    report_items: list[dict] = []

    for idx, item in enumerate(targets, start=1):
        audio_bytes = synthesize_tts(item["thai"], NEURAL2_FEMALE)
        ev = _eval_audio_bytes(
            audio_bytes, item["thai"], verify, measure_speech, transcribe_stt
        )
        target_path = out_audio / Path(item["asset"]).name
        _write_verified_bytes(target_path, audio_bytes, verify)

        entry = {
            "phraseId": item["phraseId"],
            "form": item["form"],
            "thai": item["thai"],
            "asset": item["asset"],
            "oldAsset": item["oldAsset"],
        }
        generated_entries.append(entry)
        report_items.append(
            {
                **entry,
                "oldThai": item["oldThai"],
                "voiceUsed": NEURAL2_FEMALE,
                "eval": ev,
            }
        )
        print(
            f"  [{idx}/{len(targets)}] {item['phraseId']} ({item['oldThai']} -> {item['thai']}): "
            f"passed={ev['passed']} ratio={ev['ratio']} got={ev['transcript']!r}",
            flush=True,
        )

    passed_count = sum(1 for item in report_items if item["eval"]["passed"])
    needs_review_count = len(report_items) - passed_count
    report = {
        "totalTargets": len(targets),
        "passedCount": passed_count,
        "needsHumanReviewCount": needs_review_count,
        "items": report_items,
    }
    output.mkdir(parents=True, exist_ok=True)
    (output / "pure-vowels-entries.json").write_text(
        json.dumps(
            {"schemaVersion": 1, "entries": generated_entries},
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    (output / "pure-vowels-report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Call Google Cloud TTS and Speech-to-Text APIs (incurs minor usage)",
    )
    parser.add_argument(
        "--male-neutrals",
        action="store_true",
        help="Generate missing male Chirp 3: HD clips for neutral shared Everyday phrases",
    )
    parser.add_argument(
        "--pure-vowels",
        action="store_true",
        help="Regenerate compound Thai vowel clips as pure vowel names with Neural2-C",
    )
    parser.add_argument("--output", type=Path, default=None)
    parser.add_argument("--workers", type=int, default=6)
    args = parser.parse_args()

    output_dir = (
        args.output
        if args.output is not None
        else (
            ROOT / "build/pure-vowels"
            if args.pure_vowels
            else ROOT / "build/male-neutrals"
            if args.male_neutrals
            else ROOT / "build/audio-audit-fix"
        )
    )

    if args.pure_vowels:
        targets = load_pure_vowel_targets(ROOT)
        print(f"Pure vowel clips to regenerate: {len(targets)} ({NEURAL2_FEMALE})")
        if not args.apply:
            for item in targets[:5]:
                print(f"  {item['phraseId']}: {item['oldThai']} -> {item['thai']}")
            print("Dry run only. Pass --apply to synthesize and audit via Google Cloud.")
            return 0
        if len(targets) == 0:
            print("Nothing to generate.")
            return 0
        for tool_name in ("ffmpeg", "ffprobe"):
            if not shutil.which(tool_name):
                raise ValueError(f"Install {tool_name} before running with --apply")
        synthesize_tts, transcribe_stt = make_cloud_clients()
        report = run_generate_pure_vowels(
            targets,
            output_dir,
            synthesize_tts,
            transcribe_stt,
        )
        print(
            f"DONE: generated={report['totalTargets']} | "
            f"passed={report['passedCount']}/{report['totalTargets']} | "
            f"needsReview={report['needsHumanReviewCount']}"
        )
        return 0

    if args.male_neutrals:
        targets = load_missing_male_neutrals(ROOT)
        print(f"Missing male neutral clips: {len(targets)} ({CHIRP_MALE})")
        if not args.apply:
            print("Dry run only. Pass --apply to synthesize and audit via Google Cloud.")
            return 0
        if len(targets) == 0:
            print("Nothing to generate.")
            return 0
        for tool_name in ("ffmpeg", "ffprobe"):
            if not shutil.which(tool_name):
                raise ValueError(f"Install {tool_name} before running with --apply")
        synthesize_tts, transcribe_stt = make_cloud_clients()
        report = run_generate_male_neutrals(
            targets,
            output_dir,
            synthesize_tts,
            transcribe_stt,
        )
        print(
            f"DONE: generated={report['totalTargets']} | "
            f"passed={report['passedCount']}/{report['totalTargets']} | "
            f"needsReview={report['needsHumanReviewCount']}"
        )
        return 0

    inventory = load_inventory(ROOT)
    phase1_count = sum(1 for item in inventory if item["isPhase1Neural2"])
    phase2_count = len(inventory) - phase1_count
    print(
        f"Inventory: {len(inventory)} unique MP3s | "
        f"Phase 1 ({NEURAL2_FEMALE}): {phase1_count} | "
        f"Phase 2 (Chirp 3: HD STT audit): {phase2_count}"
    )

    if not args.apply:
        print("Dry run only. Pass --apply to synthesize and audit via Google Cloud.")
        return 0

    for tool_name in ("ffmpeg", "ffprobe"):
        if not shutil.which(tool_name):
            raise ValueError(f"Install {tool_name} before running with --apply")

    synthesize_tts, transcribe_stt = make_cloud_clients()
    report = run_audit_and_fix(
        inventory,
        ROOT,
        output_dir,
        synthesize_tts,
        transcribe_stt,
        workers=args.workers,
    )
    print(
        "DONE: "
        f"phase1={report['phase1PassedCount']}/{report['phase1Neural2Count']} passed | "
        f"chirpFirstTry={report['chirpPassedFirstTry']}/{report['chirpAuditedCount']} | "
        f"chirpAutoFixed={report['chirpAutoFixedCount']} | "
        f"neural2Fallback={report['neural2FallbackCount']} | "
        f"modified={report['modifiedAssetsCount']} | "
        f"needsReview={report['needsHumanReviewCount']}"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        message = str(exc) if isinstance(exc, ValueError) else f"Audit failed: {type(exc).__name__}"
        print(f"ERROR: {message}", file=sys.stderr)
        raise SystemExit(1)

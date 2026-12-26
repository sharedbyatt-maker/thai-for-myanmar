#!/usr/bin/env python3
"""Prepare review-only Thai MP3 bundles. No paid requests without --generate."""

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
MALE = "th-TH-Chirp3-HD-Charon"
FEMALE = "th-TH-Chirp3-HD-Kore"


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(path.suffix + ".tmp")
    temp.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)


def make_plan(phrases, scope="all"):
    if not isinstance(phrases, list) or not phrases:
        raise ValueError("Expected a non-empty phrase list")
    result, seen = [], set()
    for phrase in phrases:
        phrase_id = phrase["id"]
        if not isinstance(phrase_id, str) or not re.fullmatch(r"[a-z0-9_\-]+", phrase_id):
            raise ValueError("Unsafe phrase ID")
        if phrase_id in seen:
            raise ValueError("Duplicate phrase ID")
        seen.add(phrase_id)
        male = phrase.get("thaiMale") or phrase["thai"]
        female = phrase.get("thaiFemale") or phrase["thai"]
        forms = [("shared", male)] if male == female else [("male", male), ("female", female)]
        for form, text in forms:
            if not isinstance(text, str) or not text.strip() or len(text.encode("utf-8")) > 4500:
                raise ValueError("Invalid or oversized Thai text")
            result.append({"phraseId": phrase_id, "form": form, "thai": text})
    if scope == "sample":
        # Include neutral and polite forms using the same stable five-phrase sample.
        ids = {p["id"] for p in phrases[:5]}
        result = [row for row in result if row["phraseId"] in ids]
    return result


def fingerprint(row, voices):
    source = {**row, "voice": voices[row["form"]], "encoding": "MP3", "pipelineVersion": 1}
    return hashlib.sha256(json.dumps(source, ensure_ascii=False, sort_keys=True).encode()).hexdigest()


def verify_mp3(path):
    """Decode the whole file; never promote empty, truncated or non-audio responses."""
    if not path.is_file() or path.stat().st_size == 0:
        raise ValueError("Missing or empty MP3")
    check = subprocess.run(
        ["ffmpeg", "-v", "error", "-xerror", "-i", str(path), "-f", "null", "-"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60, check=False,
    )
    if check.returncode:
        raise ValueError("MP3 decode failed")


def resolve_cloud_credentials():
    """Return (credentials, project_id) using JSON secret or Application Default Credentials."""
    scopes = ["https://www.googleapis.com/auth/cloud-platform"]
    raw = os.environ.get("GOOGLE_TTS_CREDENTIALS_JSON", "").strip()
    if raw:
        from google.oauth2 import service_account

        try:
            info = json.loads(raw)
            if not isinstance(info, dict):
                raise ValueError("JSON credential must be an object")
            credentials = service_account.Credentials.from_service_account_info(
                info, scopes=scopes
            )
        except Exception:
            raise ValueError("Invalid Google service-account JSON secret") from None
        project = (info.get("project_id") or "").strip()
        if not project:
            raise ValueError("Service-account JSON has no project_id")
        return credentials, project

    import google.auth

    try:
        credentials, default_project = google.auth.default(scopes=scopes)
    except Exception:
        raise ValueError(
            "No Google Cloud credentials found. Run inside Google Cloud Shell, "
            "use `gcloud auth application-default login`, or set GOOGLE_TTS_CREDENTIALS_JSON."
        ) from None

    project = (
        os.environ.get("GOOGLE_CLOUD_PROJECT", "").strip()
        or os.environ.get("DEVSHELL_PROJECT_ID", "").strip()
        or (getattr(credentials, "quota_project_id", None) or "").strip()
        or (default_project or "").strip()
    )
    if not project and shutil.which("gcloud"):
        probe = subprocess.run(
            ["gcloud", "config", "get-value", "project"],
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        candidate = (probe.stdout or "").strip()
        if probe.returncode == 0 and candidate and candidate != "(unset)":
            project = candidate
    if not project:
        raise ValueError("Set GOOGLE_CLOUD_PROJECT to your Google Cloud project ID")
    return credentials, project


def cloud_synthesizer(voices):
    # Credentials are read only here: planning and unit tests need no cloud packages.
    from google.auth.transport.requests import AuthorizedSession

    credentials, project = resolve_cloud_credentials()
    session = AuthorizedSession(credentials)
    headers = {"x-goog-user-project": project}
    # Validate both selected voices before the first billable synthesis call.
    response = session.get(
        "https://texttospeech.googleapis.com/v1/voices?languageCode=th-TH",
        headers=headers, timeout=60,
    )
    if response.status_code != 200:
        raise ValueError(f"Voice preflight failed (HTTP {response.status_code}); check API, billing and IAM")
    available = {v["name"] for v in response.json().get("voices", []) if "th-TH" in v.get("languageCodes", [])}
    if not set(voices.values()) <= available:
        raise ValueError("A configured Thai voice is unavailable; no synthesis started")

    def synthesize(row):
        payload = {
            "input": {"text": row["thai"]},
            "voice": {"languageCode": "th-TH", "name": voices[row["form"]]},
            "audioConfig": {"audioEncoding": "MP3"},
        }
        for attempt in range(6):
            response = session.post(
                "https://texttospeech.googleapis.com/v1/text:synthesize",
                json=payload, headers=headers, timeout=90,
            )
            if response.status_code == 200:
                try:
                    audio = base64.b64decode(response.json()["audioContent"], validate=True)
                    if not audio:
                        raise ValueError()
                    return audio
                except Exception:
                    raise ValueError("Google returned invalid audioContent") from None
            if response.status_code not in {429, 500, 502, 503, 504} or attempt == 5:
                # Never print response bodies, request headers or credentials.
                raise ValueError(f"Synthesis failed (HTTP {response.status_code}); partial bundle preserved")
            retry_after = response.headers.get("Retry-After") if hasattr(response, "headers") else None
            delay = None
            if retry_after is not None:
                try:
                    delay = max(1, min(60, int(str(retry_after).strip())))
                except ValueError:
                    delay = None
            if delay is None:
                delay = min(30, 2 ** (attempt + 1))
            time.sleep(delay)
        raise AssertionError("unreachable")

    return synthesize


def build_bundle(plan, voices, cache, output, synthesize, verify=verify_mp3, max_characters=100000):
    """Checkpoint each success; export only exact-text, exact-voice verified files."""
    if output.exists():
        raise ValueError("Output already exists; choose a fresh output directory")
    cache.mkdir(parents=True, exist_ok=True)
    audio_dir = output / "assets/audio/thai"
    audio_dir.mkdir(parents=True)
    manifest_path = output / "assets/data/thai_audio_manifest.json"
    entries, missing, generated, reused = [], [], 0, 0
    requested_characters = sum(len(r["thai"]) for r in plan)
    if requested_characters > max_characters:
        raise ValueError("Character safety limit exceeded before synthesis")
    error = None
    try:
        for index, row in enumerate(plan):
            digest = fingerprint(row, voices)
            filename = f'{row["phraseId"]}_{row["form"]}_{digest[:16]}.mp3'
            cached = cache / f"{digest}.mp3"
            receipt = cache / f"{digest}.json"
            valid = False
            if cached.is_file() and receipt.is_file():
                try:
                    saved = json.loads(receipt.read_text(encoding="utf-8"))
                    valid = saved.get("sha256") == hashlib.sha256(cached.read_bytes()).hexdigest()
                    if valid:
                        verify(cached)
                except (ValueError, OSError, subprocess.SubprocessError):
                    valid = False
            if valid:
                reused += 1
            else:
                audio = synthesize(row)
                temp = cache / f"{digest}.tmp.mp3"
                temp.write_bytes(audio)
                verify(temp)
                temp.replace(cached)
                write_json(receipt, {
                    "fingerprint": digest, "voice": voices[row["form"]],
                    "sha256": hashlib.sha256(audio).hexdigest(),
                })
                generated += 1
            shutil.copyfile(cached, audio_dir / filename)
            entries.append({**row, "asset": f"audio/thai/{filename}"})
            write_json(manifest_path, {"schemaVersion": 1, "entries": entries})
            print(f"Audio {index + 1}/{len(plan)} ready", flush=True)
    except Exception as exc:
        # Preserve successes and stop instead of making hundreds of failing calls.
        error = str(exc) if isinstance(exc, ValueError) else "Request or audio verification failed; inspect cloud setup and retry"
        missing = plan[len(entries):]
    report = {
        "status": "incomplete" if error else "complete",
        "humanReview": "pending", "requestedForms": len(plan),
        "readyForms": len(entries), "generated": generated, "reused": reused,
        "sourceCharacters": requested_characters, "voices": voices,
        "missing": missing, "error": error,
    }
    write_json(manifest_path, {"schemaVersion": 1, "entries": entries})
    write_json(output / "generation-report.json", report)
    (output / "REVIEW_BEFORE_IMPORT.txt").write_text(
        "Generated Thai audio; human listening review is pending.\n"
        "Check generation-report.json status and all phrases before importing.\n"
        "Copy assets/ into the repository root only after review; then validate, build and test.\n",
        encoding="utf-8",
    )
    if error:
        raise ValueError(error)
    return report


def make_course_plan(root=ROOT):
    """Compute unique missing course audio recordings relative to phrases.json."""
    root = Path(root)
    course = json.loads((root / "assets/data/course_v2.json").read_text(encoding="utf-8"))
    phrases = json.loads((root / "assets/data/phrases.json").read_text(encoding="utf-8"))
    base_available = set()
    for p in phrases:
        male = p.get("thaiMale") or p["thai"]
        female = p.get("thaiFemale") or p["thai"]
        if male == female:
            base_available.add((p["id"], "shared", male))
        else:
            base_available.add((p["id"], "male", male))
            base_available.add((p["id"], "female", female))
    pending = {}
    for lid, line in course["lines"].items():
        forms = (
            [("shared", line["male"])]
            if line["male"] == line["female"]
            else [(s, line[s]) for s in ("male", "female")]
        )
        for form, thai in forms:
            styles = ("male", "female") if form == "shared" else (form,)
            if all(
                any((line["sources"].get(s) or lid, fm, thai) in base_available for fm in (s, "shared"))
                for s in styles
            ):
                continue
            key = (form, thai)
            row = pending.setdefault(
                key, {"phraseId": lid, "form": form, "thai": thai, "targets": []}
            )
            row["targets"].append({"phraseId": lid, "form": form})
    return sorted(pending.values(), key=lambda r: (r["phraseId"], r["form"]))


def _pick_dart_field(block, field, default=""):
    match = re.search(rf"{field}:\s*'([^']*)'", block)
    return match.group(1) if match else default


def make_alphabet_tones_plan(root=ROOT):
    """Canonical ASCII-safe IDs matching lib/data/alphabet_tones_audio.dart 1-to-1."""
    root = Path(root)
    alpha_src = (root / "lib/data/thai_alphabet.dart").read_text(encoding="utf-8")
    consonants, vowels, numerals = [], [], []
    for block in re.findall(r"\n  ThaiLetter\((.*?)\n  \),", alpha_src, re.S):
        if "glyph:" not in block or "this.glyph" in block:
            continue
        cls_m = re.search(r"letterClass:\s*ThaiLetterClass\.(\w+)", block)
        if not cls_m:
            continue
        cls = cls_m.group(1)
        name_thai = _pick_dart_field(block, "nameThai")
        spoken = _pick_dart_field(block, "spokenThai") or name_thai
        row = {"form": "shared", "thai": spoken, "label": _pick_dart_field(block, "glyph")}
        if cls in ("mid", "high", "low"):
            consonants.append(row)
        elif cls in ("vowelShort", "vowelLong", "vowelSpecial"):
            vowels.append(row)
        elif cls == "numeral":
            numerals.append(row)

    plan = []
    for prefix, rows in (("alpha_c", consonants), ("alpha_v", vowels), ("alpha_n", numerals)):
        for i, row in enumerate(rows, 1):
            plan.append(
                {
                    "phraseId": f"{prefix}_{i:02d}",
                    "form": "shared",
                    "thai": row["thai"],
                    "label": row["label"],
                }
            )

    tones_src = (root / "lib/data/thai_tones.dart").read_text(encoding="utf-8")
    seen_words = set()
    tone_idx = 1
    for block in re.findall(r"ThaiMinimalPairSet\((.*?)\n  \),", tones_src, re.S):
        if "id: '" not in block:
            continue
        for wb in re.findall(r"ThaiMinimalWord\((.*?)\),", block, re.S):
            thai = _pick_dart_field(wb, "thai")
            if not thai or thai in seen_words:
                continue
            seen_words.add(thai)
            plan.append(
                {
                    "phraseId": f"tone_w_{tone_idx:02d}",
                    "form": "shared",
                    "thai": thai,
                    "label": thai,
                }
            )
            tone_idx += 1
    return plan


def _write_alphabet_preview_html(output, entries, voices):
    """Self-contained HTML listening sheet for Alphabet & Tones review inside the ZIP."""
    import html as _html

    cards = []
    for e in entries:
        pid = _html.escape(e["phraseId"])
        thai = _html.escape(e["thai"])
        asset = _html.escape(e["asset"])
        cards.append(
            f'<div class="card"><div class="id">{pid}</div>'
            f'<div class="th">{thai}</div>'
            f'<audio controls preload="none" src="{asset}"></audio></div>'
        )
    doc = (
        "<!DOCTYPE html><html lang='my'><head><meta charset='utf-8'>"
        "<meta name='viewport' content='width=device-width,initial-scale=1'>"
        "<title>Chang Thai — Chirp 3 HD Alphabet &amp; Tones Review</title>"
        "<style>body{margin:0;padding:20px;background:#141320;color:#f3f2fa;font-family:sans-serif}"
        ".grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:10px}"
        ".card{background:#232134;border:1px solid #35324e;border-radius:12px;padding:12px}"
        ".id{font-size:11px;color:#5eead4}.th{font-size:20px;margin:4px 0 8px}"
        "audio{width:100%;height:34px}</style></head><body>"
        f"<h2>Chang Thai — Alphabet &amp; Tones ({len(entries)} files, voice={_html.escape(voices['shared'])})</h2>"
        f"<div class='grid'>{''.join(cards)}</div></body></html>\n"
    )
    (output / "preview-alphabet-tones.html").write_text(doc, encoding="utf-8")


def build_multi_pack_bundle(
    packs,
    voices,
    cache,
    output,
    synthesize,
    verify=verify_mp3,
    max_characters=100000,
):
    """Synthesize and cache unique audio across packs, emitting exact app manifests."""
    if output.exists():
        raise ValueError("Output already exists; choose a fresh output directory")
    cache.mkdir(parents=True, exist_ok=True)
    audio_dir = output / "assets/audio/thai"
    audio_dir.mkdir(parents=True)
    data_dir = output / "assets/data"
    data_dir.mkdir(parents=True, exist_ok=True)

    unique_rows = []
    seen_cache = {}
    for pack_name, rows in packs.items():
        for row in rows:
            cache_key = (voices[row["form"]], row["thai"])
            if cache_key not in seen_cache:
                req = {"phraseId": row["phraseId"], "form": row["form"], "thai": row["thai"]}
                seen_cache[cache_key] = req
                unique_rows.append(req)

    requested_characters = sum(len(r["thai"]) for r in unique_rows)
    if requested_characters > max_characters:
        raise ValueError("Character safety limit exceeded before synthesis")

    resolved_files = {}
    generated, reused = 0, 0
    error = None
    missing = []
    try:
        for index, req in enumerate(unique_rows):
            digest = fingerprint(req, voices)
            filename = f'{req["phraseId"]}_{req["form"]}_{digest[:16]}.mp3'
            cached = cache / f"{digest}.mp3"
            receipt = cache / f"{digest}.json"
            valid = False
            if cached.is_file() and receipt.is_file():
                try:
                    saved = json.loads(receipt.read_text(encoding="utf-8"))
                    valid = saved.get("sha256") == hashlib.sha256(cached.read_bytes()).hexdigest()
                    if valid:
                        verify(cached)
                except (ValueError, OSError, subprocess.SubprocessError):
                    valid = False
            if valid:
                reused += 1
            else:
                audio = synthesize(req)
                temp = cache / f"{digest}.tmp.mp3"
                temp.write_bytes(audio)
                verify(temp)
                temp.replace(cached)
                write_json(
                    receipt,
                    {
                        "fingerprint": digest,
                        "voice": voices[req["form"]],
                        "sha256": hashlib.sha256(audio).hexdigest(),
                    },
                )
                generated += 1
            shutil.copyfile(cached, audio_dir / filename)
            resolved_files[(voices[req["form"]], req["thai"])] = f"audio/thai/{filename}"
            print(f"Audio {index + 1}/{len(unique_rows)} ready", flush=True)
    except Exception as exc:
        error = (
            str(exc)
            if isinstance(exc, ValueError)
            else "Request or audio verification failed; inspect cloud setup and retry"
        )
        missing = unique_rows[len(resolved_files):]

    manifest_names = {
        "everyday": "thai_audio_manifest.json",
        "course": "course_audio_manifest.json",
        "alphabet_tones": "alphabet_tones_audio_manifest.json",
    }
    pack_counts = {}
    alpha_entries = []
    for pack_name, rows in packs.items():
        entries = []
        for row in rows:
            asset = resolved_files.get((voices[row["form"]], row["thai"]))
            if not asset:
                continue
            targets = row.get("targets") or [{"phraseId": row["phraseId"], "form": row["form"]}]
            for target in targets:
                entries.append(
                    {
                        "phraseId": target["phraseId"],
                        "form": target["form"],
                        "thai": row["thai"],
                        "asset": asset,
                    }
                )
        write_json(data_dir / manifest_names[pack_name], {"schemaVersion": 1, "entries": entries})
        pack_counts[pack_name] = len(entries)
        if pack_name == "alphabet_tones":
            alpha_entries = entries

    if alpha_entries:
        _write_alphabet_preview_html(output, alpha_entries, voices)

    report = {
        "status": "incomplete" if error else "complete",
        "humanReview": "pending",
        "requestedForms": len(unique_rows),
        "readyForms": len(resolved_files),
        "generated": generated,
        "reused": reused,
        "sourceCharacters": requested_characters,
        "voices": voices,
        "packBindings": pack_counts,
        "missing": missing,
        "error": error,
    }
    write_json(output / "generation-report.json", report)
    (output / "REVIEW_BEFORE_IMPORT.txt").write_text(
        "Generated Thai audio; human listening review is pending.\n"
        "Check generation-report.json status and listen to tones/alphabet via preview-alphabet-tones.html.\n"
        "Copy assets/ into the repository root only after review; then validate, build and test.\n",
        encoding="utf-8",
    )
    if error:
        raise ValueError(error)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--scope",
        choices=["sample", "all", "alphabet_tones", "full_app"],
        default="all",
    )
    parser.add_argument("--generate", action="store_true", help="Allow billable Google Cloud requests")
    parser.add_argument("--output", type=Path, default=ROOT / "build/thai-audio")
    parser.add_argument("--cache", type=Path, default=ROOT / "build/thai-audio-cache")
    parser.add_argument("--max-characters", type=int, default=100000)
    args = parser.parse_args()
    voices = {"male": MALE, "female": FEMALE, "shared": FEMALE}

    if args.scope in ("sample", "all"):
        phrases = json.loads((ROOT / "assets/data/phrases.json").read_text(encoding="utf-8"))
        plan = make_plan(phrases, args.scope)
        characters = sum(len(r["thai"]) for r in plan)
        print(f"Plan: {len(plan)} files; {characters} source characters; scope={args.scope}")
        if characters > args.max_characters:
            raise ValueError("Character safety limit exceeded")
        if not args.generate:
            args.output.mkdir(parents=True, exist_ok=True)
            write_json(args.output / "generation-plan.json", {"voices": voices, "sourceCharacters": characters, "entries": plan})
            print("Plan only. No credentials used and no paid synthesis requested.")
            return
        if not shutil.which("ffmpeg"):
            raise ValueError("Install ffmpeg before generating audio")
        if args.output.exists():
            raise ValueError("Output already exists; choose a fresh output directory")
        synthesize = cloud_synthesizer(voices)
        report = build_bundle(plan, voices, args.cache, args.output, synthesize, max_characters=args.max_characters)
        print(f'Complete: {report["readyForms"]} files; generated={report["generated"]}; reused={report["reused"]}')
        return

    packs = {}
    if args.scope == "full_app":
        phrases = json.loads((ROOT / "assets/data/phrases.json").read_text(encoding="utf-8"))
        packs["everyday"] = make_plan(phrases, "all")
        packs["course"] = make_course_plan(ROOT)
    packs["alphabet_tones"] = [
        {"phraseId": r["phraseId"], "form": r["form"], "thai": r["thai"]}
        for r in make_alphabet_tones_plan(ROOT)
    ]

    unique_keys = {}
    for rows in packs.values():
        for r in rows:
            unique_keys.setdefault((voices[r["form"]], r["thai"]), r)
    characters = sum(len(r["thai"]) for r in unique_keys.values())
    print(
        f"Plan: {len(unique_keys)} unique files across {list(packs.keys())}; "
        f"{characters} source characters; scope={args.scope}"
    )
    if characters > args.max_characters:
        raise ValueError("Character safety limit exceeded")
    if not args.generate:
        args.output.mkdir(parents=True, exist_ok=True)
        write_json(
            args.output / "generation-plan.json",
            {
                "scope": args.scope,
                "voices": voices,
                "uniqueFiles": len(unique_keys),
                "sourceCharacters": characters,
                "packs": {k: len(v) for k, v in packs.items()},
                "entries": [
                    {"phraseId": r["phraseId"], "form": r["form"], "thai": r["thai"]}
                    for r in unique_keys.values()
                ],
            },
        )
        print("Plan only. No credentials used and no paid synthesis requested.")
        return
    if not shutil.which("ffmpeg"):
        raise ValueError("Install ffmpeg before generating audio")
    if args.output.exists():
        raise ValueError("Output already exists; choose a fresh output directory")
    synthesize = cloud_synthesizer(voices)
    report = build_multi_pack_bundle(
        packs, voices, args.cache, args.output, synthesize, max_characters=args.max_characters
    )
    print(
        f'Complete: {report["readyForms"]} unique files; '
        f'generated={report["generated"]}; reused={report["reused"]}; '
        f'packs={report["packBindings"]}'
    )


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        message = str(error) if isinstance(error, ValueError) else "Generation failed; check setup (credential details suppressed)"
        print(f"ERROR: {message}", file=sys.stderr)
        raise SystemExit(1)

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Create word-level forced-alignment timestamps for Shavix Music Universe.

Input:
  - assets/music/catalog.json (the exact lyric transcript used by the app)
  - musics.zip (the 37 full source recordings supplied with the project)

Output:
  - Updates each lyric line with `words: [{text,start,end,confidence}, ...]`
  - Sets lyrics_timing to `forced` only when >=97% of source words align.
  - Writes assets/music/alignment_report.json.

This tool deliberately leaves unmatched words untimed. It never fabricates
word positions from line duration or average word count.
"""
from __future__ import annotations

import argparse
import difflib
import json
import re
import sys
import tempfile
import unicodedata
import zipfile
from pathlib import Path
from typing import Any


TOKEN_RE = re.compile(r"\S+")


def normalize_token(value: str) -> str:
    value = unicodedata.normalize("NFKC", value)
    value = value.replace("ي", "ی").replace("ك", "ک").replace("\u0640", "")
    value = re.sub(r"[\u064B-\u065F\u0670]", "", value)
    value = re.sub(r"[^0-9A-Za-z\u0600-\u06FF']+", "", value)
    return value.casefold()


def load_whisperx():
    try:
        import whisperx  # type: ignore
        return whisperx
    except Exception as exc:
        raise RuntimeError(
            "WhisperX is not installed. Install tools/music_alignment/requirements.txt "
            "in a Python 3.10/3.11 environment, then retry."
        ) from exc


def get_words_from_alignment(result: dict[str, Any]) -> list[dict[str, Any]]:
    direct = result.get("word_segments")
    if isinstance(direct, list) and direct:
        return [w for w in direct if isinstance(w, dict)]
    words: list[dict[str, Any]] = []
    for segment in result.get("segments", []):
        if isinstance(segment, dict):
            for word in segment.get("words", []) or []:
                if isinstance(word, dict):
                    words.append(word)
    return words


def save_json(path: Path, value: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(path.suffix + ".tmp")
    temp.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)


def align_track(
    whisperx: Any,
    archive: zipfile.ZipFile,
    archive_names: dict[str, str],
    track: dict[str, Any],
    model_cache: dict[str, tuple[Any, Any]],
    device: str,
    fa_model: str,
    mixed_language: str,
    force: bool,
) -> dict[str, Any]:
    track_id = str(track.get("id", "unknown"))
    audio_name = Path(str(track.get("audio_file", ""))).name
    if audio_name not in archive_names:
        raise FileNotFoundError(f"Audio not found in ZIP: {audio_name}")

    lines = track.get("lyrics") or []
    if not lines:
        raise ValueError("Track has no lyric lines in catalog.json")

    old_words = sum(len(line.get("words") or []) for line in lines if isinstance(line, dict))
    old_timed = sum(
        1 for line in lines if isinstance(line, dict)
        for word in (line.get("words") or [])
        if isinstance(word, dict) and isinstance(word.get("start"), (int, float))
        and isinstance(word.get("end"), (int, float))
    )
    if not force and old_words > 0 and old_timed / max(1, old_words) >= 0.97 and track.get("lyrics_timing") == "forced":
        return {
            "id": track_id, "status": "skipped", "reason": "already has verified word timings",
            "coverage": round(old_timed / max(1, old_words), 4),
        }

    language = str(track.get("language", "fa")).lower()
    align_language = "en" if language == "en" else ("fa" if language == "fa" else mixed_language)
    if align_language not in model_cache:
        kwargs: dict[str, Any] = {"language_code": align_language, "device": device}
        if align_language == "fa" and fa_model:
            kwargs["model_name"] = fa_model
        try:
            model_cache[align_language] = whisperx.load_align_model(**kwargs)
        except TypeError:
            # Compatibility with WhisperX releases that do not expose model_name.
            kwargs.pop("model_name", None)
            model_cache[align_language] = whisperx.load_align_model(**kwargs)

    model_a, metadata = model_cache[align_language]
    transcript_tokens: list[tuple[int, int, str]] = []
    transcript_parts: list[str] = []
    for line_index, line in enumerate(lines):
        if not isinstance(line, dict):
            continue
        text = str(line.get("text", "")).strip()
        if not text:
            continue
        transcript_parts.append(text)
        for word_index, match in enumerate(TOKEN_RE.finditer(text)):
            transcript_tokens.append((line_index, word_index, match.group(0)))

    transcript = " ".join(transcript_parts)
    if not transcript_tokens:
        raise ValueError("No usable lyric words were found")

    with tempfile.TemporaryDirectory(prefix=f"shavix_{track_id}_") as temp:
        audio_path = Path(temp) / audio_name
        with archive.open(archive_names[audio_name], "r") as src, audio_path.open("wb") as dst:
            while True:
                chunk = src.read(1024 * 1024)
                if not chunk:
                    break
                dst.write(chunk)

        audio = whisperx.load_audio(str(audio_path))
        duration = float(track.get("duration") or 0.0)
        if duration <= 0:
            duration = len(audio) / 16000.0
        segment = [{"start": 0.0, "end": duration, "text": transcript}]
        aligned = whisperx.align(
            segment,
            model_a,
            metadata,
            audio,
            device,
            return_char_alignments=False,
        )

    aligned_words = get_words_from_alignment(aligned)
    usable: list[dict[str, Any]] = []
    for item in aligned_words:
        token = str(item.get("word", "")).strip()
        start, end = item.get("start"), item.get("end")
        if not token or not isinstance(start, (int, float)) or not isinstance(end, (int, float)):
            continue
        if float(end) <= float(start):
            continue
        usable.append({
            "word": token,
            "norm": normalize_token(token),
            "start": max(0.0, float(start)),
            "end": max(0.0, float(end)),
            "confidence": float(item["score"]) if isinstance(item.get("score"), (int, float)) else None,
        })

    original_norm = [normalize_token(item[2]) for item in transcript_tokens]
    aligned_norm = [item["norm"] for item in usable]
    matcher = difflib.SequenceMatcher(a=original_norm, b=aligned_norm, autojunk=False)
    mapping: dict[int, dict[str, Any]] = {}
    for block in matcher.get_matching_blocks():
        for offset in range(block.size):
            mapping[block.a + offset] = usable[block.b + offset]

    line_word_arrays: dict[int, list[dict[str, Any]]] = {}
    matched = 0
    low_confidence: list[str] = []
    for flat_index, (line_index, word_index, original_word) in enumerate(transcript_tokens):
        aligned_word = mapping.get(flat_index)
        item: dict[str, Any] = {"text": original_word}
        if aligned_word is not None:
            if aligned_word["confidence"] is not None:
                item["confidence"] = round(aligned_word["confidence"], 4)
            if aligned_word["confidence"] is None or aligned_word["confidence"] >= 0.55:
                item["start"] = round(aligned_word["start"], 3)
                item["end"] = round(aligned_word["end"], 3)
                matched += 1
            else:
                low_confidence.append(original_word)
        line_word_arrays.setdefault(line_index, []).append(item)

    for line_index, line in enumerate(lines):
        if not isinstance(line, dict):
            continue
        words = line_word_arrays.get(line_index, [])
        line["words"] = words
        timed = [
            word for word in words
            if isinstance(word.get("start"), (int, float)) and isinstance(word.get("end"), (int, float))
        ]
        if timed and len(timed) / max(1, len(words)) >= 0.90:
            line["start"] = round(min(float(w["start"]) for w in timed), 3)
            aligned_end = max(float(w["end"]) for w in timed)
            # Keep the final lyric row active through the end of the full
            # recording, preserving the existing player/test contract.
            line["end"] = round(max(aligned_end, float(track.get("duration") or aligned_end)), 3) if line_index == len(lines) - 1 else round(aligned_end, 3)

    coverage = matched / max(1, len(transcript_tokens))
    track["alignment_engine"] = "whisperx-forced-alignment"
    track["alignment_language"] = align_language
    track["alignment_coverage"] = round(coverage, 4)
    track["lyrics_timing"] = "forced" if coverage >= 0.97 else "partial"

    unmatched = [
        token for i, (_, _, token) in enumerate(transcript_tokens)
        if i not in mapping
    ]
    return {
        "id": track_id,
        "status": "forced" if coverage >= 0.97 else "partial",
        "language": align_language,
        "aligned_words": matched,
        "total_words": len(transcript_tokens),
        "coverage": round(coverage, 4),
        "unmatched_sample": unmatched[:30],
        "low_confidence_sample": low_confidence[:30],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Shavix word-level lyric forced alignment")
    parser.add_argument("--audio-zip", required=True, type=Path, help="Path to the supplied musics.zip")
    parser.add_argument("--catalog", type=Path, default=Path("assets/music/catalog.json"))
    parser.add_argument("--report", type=Path, default=Path("assets/music/alignment_report.json"))
    parser.add_argument("--track", action="append", default=[], help="Track id; may be supplied more than once")
    parser.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    parser.add_argument("--fa-model", default="jonatasgrosman/wav2vec2-large-xlsr-53-persian")
    parser.add_argument("--mixed-language", choices=["fa", "en"], default="fa")
    parser.add_argument("--force", action="store_true", help="Re-align tracks that already have word timings")
    args = parser.parse_args()

    if not args.audio_zip.exists():
        print(f"Audio ZIP not found: {args.audio_zip}", file=sys.stderr)
        return 2
    if not args.catalog.exists():
        print(f"Catalog not found: {args.catalog}", file=sys.stderr)
        return 2

    try:
        whisperx = load_whisperx()
        import torch  # type: ignore
    except Exception as exc:
        print(str(exc), file=sys.stderr)
        return 2

    device = args.device
    if device == "auto":
        device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"Alignment device: {device}")

    catalog = json.loads(args.catalog.read_text(encoding="utf-8"))
    tracks = catalog.get("tracks", [])
    if args.track:
        wanted = set(args.track)
        tracks = [track for track in tracks if str(track.get("id")) in wanted]
        missing = wanted - {str(track.get("id")) for track in tracks}
        if missing:
            print("Unknown track ids: " + ", ".join(sorted(missing)), file=sys.stderr)
            return 2

    report: list[dict[str, Any]] = []
    model_cache: dict[str, tuple[Any, Any]] = {}
    with zipfile.ZipFile(args.audio_zip) as archive:
        archive_names = {
            Path(name).name: name
            for name in archive.namelist()
            if not name.endswith("/") and Path(name).suffix.lower() in {".mp3", ".wav", ".m4a", ".flac"}
        }
        for track in tracks:
            track_id = str(track.get("id", "unknown"))
            print(f"\n[{track_id}] aligning…")
            try:
                result = align_track(
                    whisperx, archive, archive_names, track, model_cache,
                    device, args.fa_model, args.mixed_language, args.force,
                )
                report.append(result)
                print(f"  {result['status']} • {result.get('aligned_words', 0)}/{result.get('total_words', 0)} words • {result.get('coverage', 0):.1%}")
            except Exception as exc:
                result = {"id": track_id, "status": "error", "error": str(exc)}
                report.append(result)
                print(f"  ERROR: {exc}", file=sys.stderr)
            save_json(args.catalog, catalog)
            save_json(args.report, {"engine": "whisperx-forced-alignment", "results": report})

    forced = sum(1 for row in report if row.get("status") == "forced")
    partial = sum(1 for row in report if row.get("status") == "partial")
    errors = sum(1 for row in report if row.get("status") == "error")
    print(f"\nDone: {forced} verified, {partial} partial/review, {errors} errors.")
    print("Only tracks with >=97% word alignment are marked `forced`.")
    return 0 if errors == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())

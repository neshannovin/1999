#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Verify that every catalog track has a matching full recording in the ZIP."""
import argparse
import json
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path


def duration_seconds(path: Path) -> float:
    result = subprocess.run(
        [
            "ffprobe", "-v", "error",
            "-show_entries", "format=duration",
            "-of", "default=noprint_wrappers=1:nokey=1",
            str(path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    return float(result.stdout.strip())


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--audio-zip", required=True, type=Path)
    parser.add_argument("--catalog", type=Path, default=Path("assets/music/catalog.json"))
    parser.add_argument("--tolerance", type=float, default=0.25)
    args = parser.parse_args()

    catalog = json.loads(args.catalog.read_text(encoding="utf-8"))
    failures = []
    with zipfile.ZipFile(args.audio_zip) as archive:
        names = {
            Path(name).name: name
            for name in archive.namelist()
            if not name.endswith("/") and Path(name).suffix.lower() in {".mp3", ".wav", ".m4a", ".flac"}
        }
        with tempfile.TemporaryDirectory(prefix="shavix_audio_check_") as temp:
            for track in catalog.get("tracks", []):
                track_id = str(track.get("id", "?"))
                filename = Path(str(track.get("audio_file", ""))).name
                if filename not in names:
                    failures.append(f"{track_id}: missing {filename}")
                    continue
                target = Path(temp) / filename
                with archive.open(names[filename]) as source, target.open("wb") as dest:
                    while True:
                        chunk = source.read(1024 * 1024)
                        if not chunk:
                            break
                        dest.write(chunk)
                try:
                    actual = duration_seconds(target)
                except Exception as exc:
                    failures.append(f"{track_id}: ffprobe failed: {exc}")
                    continue
                expected = float(track.get("duration") or 0)
                delta = abs(actual - expected)
                print(f"{track_id:24} expected={expected:8.2f}s actual={actual:8.2f}s delta={delta:.3f}s")
                if delta > args.tolerance:
                    failures.append(f"{track_id}: duration delta {delta:.3f}s > {args.tolerance:.3f}s")

    print(f"\nChecked {len(catalog.get('tracks', []))} tracks; failures={len(failures)}")
    for failure in failures:
        print("FAIL:", failure, file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())

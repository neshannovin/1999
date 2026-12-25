#!/usr/bin/env python3
"""Optional offline import for the 37 full music files supplied with Shavix.

Usage:
    python tools/import_music.py /path/to/musics.zip

The default app streams the complete recordings from the URLs in catalog.json.
Run this importer only if you want the MP3s bundled locally for offline playback.
"""
from __future__ import annotations
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "music" / "audio"
MANIFEST = OUT / "manifest.json"


def main() -> None:
    parser = argparse.ArgumentParser(description="Import complete MP3 files into the Flutter assets folder.")
    parser.add_argument("archive", type=Path, help="Path to the supplied musics.zip archive")
    args = parser.parse_args()
    if not args.archive.is_file():
        raise SystemExit(f"Archive not found: {args.archive}")

    OUT.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(args.archive) as archive:
        files = [info for info in archive.infolist() if not info.is_dir() and info.filename.lower().endswith(".mp3")]
        if len(files) != 37:
            raise SystemExit(f"Expected 37 MP3 files, found {len(files)}. Nothing was imported.")
        imported = []
        for info in files:
            name = Path(info.filename).name
            destination = OUT / name
            with archive.open(info) as src, destination.open("wb") as dst:
                dst.write(src.read())
            imported.append(name)

    MANIFEST.write_text(json.dumps(sorted(imported), ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Imported {len(imported)} complete tracks to {OUT}")
    print("Run flutter pub get, then rebuild the app to bundle the local MP3 assets.")
    print("For GitHub, remember that local audio assets increase repository size; the default remote-streaming setup is lighter.")


if __name__ == "__main__":
    main()

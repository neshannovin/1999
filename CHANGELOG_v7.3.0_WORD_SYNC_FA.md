# Shavix 7.3.0 · Word-Sync Music & Planet Landing

## Music learning rebuilt around real word timing

- Added `MusicLyricWord` with nullable start/end and confidence fields.
- Added per-word karaoke highlighting; words without trusted timestamps are not falsely highlighted.
- Added tappable words with context-aware word cards, source-language pronunciation, translation cache and seek-to-word action.
- Added manual per-word timing correction alongside existing line synchronization.
- Kept line translation visible while karaoke mode is enabled.
- Added correct Persian → English and English → Persian translation direction; mixed-language tracks choose direction per line.
- Added a lyric-aware timeline with word markers and direct seek.
- Reduced parent-page rebuilds: the learning surface updates when the active line/word changes rather than on every playback position event.
- Added language-aware TTS. Android selects `fa-IR` for Persian; Windows uses an installed OneCore voice for the requested locale and does not silently read Persian with an English SAPI voice; Persian audio requires a Persian Windows speech pack.

## Forced-alignment tool

- Added `tools/music_alignment/align_music.py` using WhisperX forced alignment against the 37 source recordings in `musics.zip`. The supplied archive was checked: all 37 catalog files are present and their actual durations match metadata within 0.04 seconds.
- The tool updates `assets/music/catalog.json` with independent word start/end timestamps and confidence.
- Only >=97% transcript-to-audio word coverage is marked `forced`; partial or unmatched words remain explicitly untrusted.
- Added alignment report output and Persian/English setup instructions.
- No word timestamps were invented in this source update: run the alignment tool with the supplied audio archive to populate them. Words below alignment confidence 0.55 are not highlighted; the verified coverage threshold is 97%.

## Planet landing UI

- Replaced the old draggable bottom-sheet planet page with an immersive SliverAppBar hero, interactive planet render, mission console, data cards, daily discovery, lore and language station.

## Windows CI

- Pinned Windows CI to `windows-2022` / Visual Studio 2022 toolchain instead of `windows-latest`, which produced a VS 18 / v180 build path in the supplied failure.
- Added C++ toolchain diagnostics and extraction of the first actionable errors while excluding the generic `MSB8066` wrapper.
- Full verbose log remains available as `Shavix-Windows-Build-Logs`.

## Validation limits

- Flutter/Dart SDK and WhisperX model weights are not installed in this environment; Flutter builds and real forced alignment were not executed here.
- The Python alignment tool is syntax-checked only. A local run with `musics.zip` is required to generate word timestamps; the resulting report must be reviewed before calling the sync exact.
- The Windows runner change is a targeted compatibility mitigation based on the observed Visual Studio 18 path, not a verified build success. If it still fails, upload the `Shavix-Windows-Build-Logs` artifact from the same failed Actions run.

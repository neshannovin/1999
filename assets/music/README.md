# Music Universe · Word-Sync Edition

- `catalog.json` contains 37 complete tracks, bilingual metadata and source-language lyric lines.
- Full recordings are streamed from the configured `audio_url`; the player never splits songs into clips.
- Each lyric row can contain a `words` array with independent `start`, `end` and alignment `confidence`.
- A word is highlighted only when it has a real timestamp. Missing/uncertain words remain untimed rather than receiving guessed values.
- `lyrics_timing: forced` is reserved for tracks whose forced-alignment coverage reaches at least 97%; partial alignment is labelled `partial`.
- Run `tools/music_alignment/align_music.py` with the supplied `musics.zip` to generate per-word timings. See `tools/music_alignment/README_FA.md`.
- Manual line and word synchronization is saved locally per track.
- Persian songs translate Persian → English; English songs translate English → Persian. Mixed-language songs choose the direction per lyric line.
- Automatic translations are cached and editable; lyric translation should be reviewed for idiom, metaphor and poetic context.
- Word cards show the source word, its context, target-language meaning, language-aware pronunciation, and a seek-to-word action when a timestamp exists.
- `audio/manifest.json` is empty by default. To bundle MP3 files for offline playback, run `python tools/import_music.py /path/to/musics.zip`. This makes the app bundle very large; remote streaming is the default.

Only bundle or publicly host recordings and lyrics when you have the necessary distribution rights. The default remote links are the exact URLs supplied with the project files.

- `source_validation.json` records the completed 37/37 filename and duration check; it does not claim word-level alignment.

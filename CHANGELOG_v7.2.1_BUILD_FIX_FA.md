# Shavix 7.2.1 · Build Fixes

## Dart compile errors reported by GitHub Actions

1. `lib/cosmos/galaxy_map.dart`
   - Added a direct import of `../music/music_data.dart`.
   - Dart imports are not transitive: importing `music_ui.dart` does not expose `MusicCatalog` to `galaxy_map.dart`.

2. `lib/music/music_ui.dart` — FilePicker API
   - Migrated from `FilePicker.platform.pickFiles()` to the v12/v13 static API `FilePicker.pickFiles()`.
   - The current API returns `List<PlatformFile>` directly, not a nullable `FilePickerResult`.
   - Removed the deleted `withData` argument and reads the chosen file through `PlatformFile.readAsBytes()`.

3. `lib/music/music_ui.dart` — constant evaluation
   - Removed the duplicate `'they'` entry from the compile-time constant vocabulary stop-word set.
   - Reformatted the set to make duplicate entries easier to spot.

## CI diagnostics

- Android workflow now runs Dart analysis as a diagnostic step before building.
- Android release and debug attempts are verbose and preserve separate logs.
- If both Android builds fail, the full logs are uploaded as `Shavix-Android-Build-Logs`.
- Windows release build now captures verbose Flutter/compiler output and uploads `Shavix-Windows-Build-Logs`.

## Android failure note

The supplied Android message only contained the final Gradle task failure and exit code; it did not include the first `FAILURE:` / `What went wrong:` section. The shared Dart compile issues above are fixed, but if Android still fails for a Gradle/plugin/SDK reason, the new CI artifact will expose the first actionable error instead of only the final exit code.

## Validation limits

- This environment does not have Flutter or Dart installed, so `flutter analyze`, Android Gradle builds and Windows builds could not be executed here.
- The source edits and workflow YAML were checked structurally; a GitHub Actions run is still required to confirm the platform builds.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shavix/core/store.dart';
import 'package:shavix/music/music_data.dart';
import 'package:shavix/music/music_service.dart';
import 'package:shavix/music/music_ui.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  test('music catalog has 37 complete tracks with lyric data', () async {
    final tracks = await MusicCatalog.load(refresh: true);
    expect(tracks.length, MusicCatalog.expectedTrackCount);
    expect(tracks.map((e) => e.id).toSet().length, tracks.length);
    for (final track in tracks) {
      expect(track.duration, greaterThan(60), reason: track.id);
      expect(track.audioUrl, startsWith('https://media.shavix.xyz/music/'), reason: track.id);
      expect(track.audioFile.toLowerCase(), endsWith('.mp3'), reason: track.id);
      expect(track.lyrics, isNotEmpty, reason: track.id);
      expect(track.lyrics.last.end, closeTo(track.duration, 0.03), reason: track.id);
      for (var i = 1; i < track.lyrics.length; i++) {
        expect(track.lyrics[i].start, greaterThanOrEqualTo(track.lyrics[i - 1].start), reason: '${track.id}:$i');
      }
    }
  });

  test('word-level lyric timing parses exact nullable boundaries', () {
    final line = MusicLyricLine.fromJson({
      'text': 'Hello world',
      'section': 'Verse',
      'start': 1.0,
      'end': 3.0,
      'words': [
        {'text': 'Hello', 'start': 1.12, 'end': 1.54, 'confidence': 0.98},
        {'text': 'world', 'start': 1.62, 'end': 2.12, 'confidence': 0.95},
        {'text': 'untrusted', 'start': 2.2, 'end': 2.4, 'confidence': 0.32},
      ],
    });
    expect(line.words, hasLength(3));
    expect(line.words[0].hasTiming, isTrue);
    expect(line.words[0].start, closeTo(1.12, 0.001));
    expect(line.words[1].end, closeTo(2.12, 0.001));
    expect(line.words[2].hasTiming, isFalse);
    expect(line.timedWordCount, 2);
  });

  test('manual word synchronization is persisted per track', () async {
    final tracks = await MusicCatalog.load(refresh: true);
    final track = tracks.first;
    await MusicProgress.saveWordSync(track, 0, 1, 12.345);
    final saved = MusicProgress.wordSyncs(track);
    expect(saved['0:1'], closeTo(12.345, 0.001));
  });

  testWidgets('music library renders the full-track universe', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: MusicHubPage())));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('جهان موسیقی'), findsOneWidget);
    expect(find.textContaining('۳۷ آهنگ کامل'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    tester.view.reset();
  });
}

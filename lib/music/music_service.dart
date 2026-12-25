import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/store.dart';
import 'music_data.dart';

class MusicProgress {
  static String _key(String type, String id) => (type == 'translation' || type == 'sync') ? 'cloud_music_${type}_$id' : 'music_${type}_$id';

  static List<String> translations(MusicTrack track) {
    final raw = Store.p.getString(_key('translation', track.id));
    if (raw == null || raw.isEmpty) return List<String>.filled(track.lyrics.length, '');
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return List<String>.generate(track.lyrics.length, (i) => i < decoded.length ? '${decoded[i] ?? ''}' : '');
      }
    } catch (_) {}
    return List<String>.filled(track.lyrics.length, '');
  }

  static Future<void> saveTranslations(MusicTrack track, List<String> lines) async {
    await Store.p.setString(_key('translation', track.id), jsonEncode(lines));
  }

  static List<double> syncStarts(MusicTrack track) {
    final defaults = [for (final line in track.lyrics) line.start];
    final raw = Store.p.getString(_key('sync', track.id));
    if (raw == null || raw.isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final i = int.tryParse('${entry.key}');
          final v = entry.value;
          if (i != null && i >= 0 && i < defaults.length && v is num) {
            defaults[i] = v.toDouble().clamp(0, track.duration).toDouble();
          }
        }
      }
    } catch (_) {}
    for (var i = 1; i < defaults.length; i++) {
      if (defaults[i] < defaults[i - 1]) defaults[i] = defaults[i - 1];
    }
    return defaults;
  }

  static Future<void> saveSyncStarts(MusicTrack track, List<double> starts) async {
    final map = <String, double>{};
    for (var i = 0; i < starts.length; i++) {
      if (i < track.lyrics.length && (starts[i] - track.lyrics[i].start).abs() > 0.08) {
        map['$i'] = starts[i].clamp(0, track.duration).toDouble();
      }
    }
    await Store.p.setString(_key('sync', track.id), jsonEncode(map));
  }

  static String _wordSyncKey(MusicTrack track) => 'music_word_sync_${track.id}';

  static Map<String, double> wordSyncs(MusicTrack track) {
    try {
      final raw = Store.p.getString(_wordSyncKey(track));
      if (raw == null || raw.isEmpty) return <String, double>{};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, double>{};
      return decoded.map((key, value) {
        final parsed = value is num ? value.toDouble() : double.tryParse('$value');
        return MapEntry('$key', parsed ?? 0.0);
      });
    } catch (_) {
      return <String, double>{};
    }
  }

  static Future<void> saveWordSync(
    MusicTrack track,
    int lineIndex,
    int wordIndex,
    double seconds,
  ) async {
    final values = wordSyncs(track);
    values['$lineIndex:$wordIndex'] = seconds.clamp(0, track.duration).toDouble();
    await Store.p.setString(_wordSyncKey(track), jsonEncode(values));
  }

  static Set<String> favorites() {
    final raw = Store.p.getString('music_favorites');
    if (raw == null) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded.map((e) => '$e').toSet() : <String>{};
    } catch (_) {
      return <String>{};
    }
  }

  static Future<bool> toggleFavorite(String id) async {
    final values = favorites();
    final added = !values.contains(id);
    if (added) {
      values.add(id);
    } else {
      values.remove(id);
    }
    await Store.p.setString('music_favorites', jsonEncode(values.toList()));
    return added;
  }

  static Set<String> completedTracks() {
    final raw = Store.p.getString('music_completed_tracks');
    if (raw == null) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded.map((e) => '$e').toSet() : <String>{};
    } catch (_) {
      return <String>{};
    }
  }

  static int get completedCount => completedTracks().length;

  /// Returns true only the first time a complete recording is finished.
  static Future<bool> markCompleted(String id) async {
    final values = completedTracks();
    if (values.contains(id)) return false;
    values.add(id);
    await Store.p.setString('music_completed_tracks', jsonEncode(values.toList()));
    await Store.addXp(12, skill: 'listening');
    Store.bump('music_full_plays');
    return true;
  }

  static String? get lastTrackId => Store.p.getString('music_last_track');
  static Future<void> setLastTrack(String id) async {
    await Store.p.setString('music_last_track', id);
  }

  static Map<String, String> savedWords() {
    final raw = Store.p.getString('music_word_chest');
    if (raw == null) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', '$v'));
    } catch (_) {}
    return <String, String>{};
  }

  static Future<void> saveWord(String word, String meaning) async {
    final values = savedWords();
    values[word.toLowerCase()] = meaning;
    await Store.p.setString('music_word_chest', jsonEncode(values));
    Store.bump('music_words_saved');
  }

  static String _wordMeaningKey(String trackId) => 'music_word_meanings_$trackId';

  static String? wordMeaning(MusicTrack track, String word, {required String sourceLanguage}) {
    try {
      final raw = Store.p.getString(_wordMeaningKey(track.id));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final key = '${sourceLanguage.toLowerCase()}:${word.trim().toLowerCase()}';
      final value = decoded[key];
      return value == null || '$value'.trim().isEmpty ? null : '$value';
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveWordMeaning(
    MusicTrack track,
    String word,
    String meaning, {
    required String sourceLanguage,
  }) async {
    final values = <String, String>{};
    try {
      final raw = Store.p.getString(_wordMeaningKey(track.id));
      final decoded = raw == null ? null : jsonDecode(raw);
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          values['${entry.key}'] = '${entry.value}';
        }
      }
    } catch (_) {}
    final key = '${sourceLanguage.toLowerCase()}:${word.trim().toLowerCase()}';
    values[key] = meaning;
    await Store.p.setString(_wordMeaningKey(track.id), jsonEncode(values));
  }
}

class MusicTranslationService {
  static const String _host = 'translate.googleapis.com';

  static Future<String> translateText(String text, {required String source, required String target}) async {
    final value = text.trim();
    if (value.isEmpty) return '';
    final uri = Uri.https(_host, '/translate_a/single', {
      'client': 'gtx',
      'sl': source,
      'tl': target,
      'dt': 't',
      'q': value,
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 18));
    if (response.statusCode != 200) throw Exception('Translation service returned ${response.statusCode}');
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is List && decoded.isNotEmpty && decoded[0] is List) {
      final pieces = decoded[0] as List;
      return pieces.map((part) => part is List && part.isNotEmpty ? '${part[0] ?? ''}' : '').join().trim();
    }
    throw const FormatException('Unexpected translation response');
  }

  /// Mixed-language recordings may switch between Persian and English.
  /// Translate each line in the opposite direction based on its script rather
  /// than applying one language pair to the whole song.
  static Future<List<String>> translateMixedLines(
    List<String> lines, {
    List<String>? existing,
    void Function(int done, int total)? onProgress,
  }) async {
    final out = List<String>.generate(lines.length, (i) {
      final old = existing != null && i < existing.length ? existing[i] : '';
      final isPersian = RegExp(r'[\u0600-\u06FF]').hasMatch(lines[i]);
      // Older mixed-track builds translated every row to English. If an
      // English source row was cached unchanged, regenerate it as Persian.
      if (!isPersian && old.trim().toLowerCase() == lines[i].trim().toLowerCase()) return '';
      return old;
    });
    var done = out.where((value) => value.trim().isNotEmpty).length;
    onProgress?.call(done, lines.length);
    for (var i = 0; i < lines.length; i++) {
      if (out[i].trim().isNotEmpty || lines[i].trim().isEmpty) continue;
      final hasPersian = RegExp(r'[\u0600-\u06FF]').hasMatch(lines[i]);
      final source = hasPersian ? 'fa' : 'en';
      final target = hasPersian ? 'en' : 'fa';
      try {
        out[i] = await translateText(lines[i], source: source, target: target);
      } catch (_) {
        out[i] = '';
      }
      done++;
      onProgress?.call(done, lines.length);
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
    return out;
  }

  /// Translate all lyric lines in small batches. If a provider merges line
  /// breaks, the service retries that batch line-by-line so alignment remains
  /// one translation per original line.
  static Future<List<String>> translateLines(
    List<String> lines, {
    required String source,
    required String target,
    List<String>? existing,
    void Function(int done, int total)? onProgress,
  }) async {
    final out = List<String>.generate(lines.length, (i) {
      if (existing != null && i < existing.length) return existing[i];
      return '';
    });
    final pending = [for (var i = 0; i < lines.length; i++) if (out[i].trim().isEmpty && lines[i].trim().isNotEmpty) i];
    var done = lines.length - pending.length;
    onProgress?.call(done, lines.length);

    for (var offset = 0; offset < pending.length; offset += 10) {
      final indexes = pending.skip(offset).take(10).toList();
      final batch = [for (final i in indexes) lines[i]];
      try {
        final joined = await translateText(batch.join('\n'), source: source, target: target);
        final split = joined.split(RegExp(r'\r?\n'));
        if (split.length == batch.length) {
          for (var j = 0; j < indexes.length; j++) {
            out[indexes[j]] = split[j].trim();
          }
        } else {
          for (var j = 0; j < indexes.length; j++) {
            out[indexes[j]] = await translateText(batch[j], source: source, target: target);
          }
        }
      } catch (_) {
        // A batch may contain a provider-hostile line. Retry independently.
        for (var j = 0; j < indexes.length; j++) {
          try {
            out[indexes[j]] = await translateText(batch[j], source: source, target: target);
          } catch (_) {
            out[indexes[j]] = '';
          }
        }
      }
      done += indexes.length;
      onProgress?.call(done, lines.length);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return out;
  }
}

class MusicPlaybackController extends ChangeNotifier {
  final List<MusicTrack> tracks;
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<void>? _completeSub;

  int currentIndex;
  int _requestToken = 0;
  bool playing = false;
  bool loading = false;
  bool repeatOne = false;
  String? error;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  double speed = 1.0;
  bool _disposed = false;

  MusicPlaybackController({required this.tracks, required this.currentIndex}) {
    _positionSub = _player.onPositionChanged.listen((value) {
      position = value;
      notifyListeners();
    });
    _durationSub = _player.onDurationChanged.listen((value) {
      duration = value;
      notifyListeners();
    });
    _stateSub = _player.onPlayerStateChanged.listen((value) {
      playing = value == PlayerState.playing;
      if (value != PlayerState.playing) loading = false;
      notifyListeners();
    });
    _completeSub = _player.onPlayerComplete.listen((_) => _onComplete());
  }

  MusicTrack get current => tracks[currentIndex.clamp(0, tracks.length - 1).toInt()];

  Future<void> playAt(int index) async {
    if (tracks.isEmpty || index < 0 || index >= tracks.length || _disposed) return;
    final token = ++_requestToken;
    currentIndex = index;
    position = Duration.zero;
    duration = Duration(milliseconds: (current.duration * 1000).round());
    playing = false;
    loading = true;
    error = null;
    await MusicProgress.setLastTrack(current.id);
    notifyListeners();
    try {
      await _player.stop();
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setPlaybackRate(speed);
      if (token != _requestToken || _disposed) return;
      final local = await MusicCatalog.localFiles();
      if (local.contains(current.audioFile)) {
        try {
          await _player.play(AssetSource('music/audio/${current.audioFile}'));
        } catch (_) {
          if (token != _requestToken || _disposed) return;
          await _player.play(UrlSource(current.audioUrl));
        }
      } else {
        await _player.play(UrlSource(current.audioUrl));
      }
      if (token == _requestToken && !_disposed) {
        loading = false;
        notifyListeners();
      }
    } catch (e) {
      if (token != _requestToken || _disposed) return;
      loading = false;
      playing = false;
      error = 'پخش آهنگ ممکن نشد. اتصال اینترنت یا لینک فایل را بررسی کن.';
      debugPrint('music playback error: $e');
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    if (loading) return;
    try {
      if (playing) {
        await _player.pause();
      } else if (position > Duration.zero) {
        await _player.resume();
      } else {
        await playAt(currentIndex);
      }
    } catch (e) {
      error = 'کنترل پخش با خطا روبه‌رو شد.';
      notifyListeners();
    }
  }

  Future<void> seek(Duration value) async {
    final maxValue = duration > Duration.zero ? duration : Duration(milliseconds: (current.duration * 1000).round());
    final clamped = Duration(milliseconds: value.inMilliseconds.clamp(0, maxValue.inMilliseconds).toInt());
    position = clamped;
    notifyListeners();
    try {
      await _player.seek(clamped);
    } catch (_) {}
  }

  Future<void> setSpeed(double value) async {
    speed = value.clamp(0.65, 1.35).toDouble();
    try {
      await _player.setPlaybackRate(speed);
    } catch (_) {}
    notifyListeners();
  }

  void toggleRepeat() {
    repeatOne = !repeatOne;
    notifyListeners();
  }

  Future<void> next() => playAt((currentIndex + 1) % tracks.length);
  Future<void> previous() {
    if (position > const Duration(seconds: 4)) return seek(Duration.zero);
    return playAt((currentIndex - 1 + tracks.length) % tracks.length);
  }

  Future<void> _onComplete() async {
    if (_disposed || tracks.isEmpty) return;
    await MusicProgress.markCompleted(current.id);
    if (repeatOne) {
      await seek(Duration.zero);
      try {
        await _player.resume();
      } catch (_) {}
      return;
    }
    if (currentIndex + 1 < tracks.length) {
      await playAt(currentIndex + 1);
    } else {
      playing = false;
      loading = false;
      position = duration;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _requestToken++;
    _positionSub?.cancel();
    _durationSub?.cancel();
    _stateSub?.cancel();
    _completeSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}

import 'dart:convert';
import 'package:flutter/services.dart';

String _string(dynamic value, [String fallback = '']) => value == null ? fallback : '$value';
double _number(dynamic value, [double fallback = 0]) => value is num ? value.toDouble() : (double.tryParse('$value') ?? fallback);

/// One source-language word in a lyric line. Timestamps are nullable on
/// purpose: an unaligned word must never receive a fabricated timestamp.
class MusicLyricWord {
  final String text;
  final double? start;
  final double? end;
  final double? confidence;

  const MusicLyricWord({
    required this.text,
    this.start,
    this.end,
    this.confidence,
  });

  bool get hasTiming => start != null && end != null && end! > start! && (confidence == null || confidence! >= 0.55);

  factory MusicLyricWord.fromJson(Map<String, dynamic> json) {
    final start = json['start'] is num ? (json['start'] as num).toDouble() : null;
    final end = json['end'] is num ? (json['end'] as num).toDouble() : null;
    final score = json['confidence'] is num ? (json['confidence'] as num).toDouble() : null;
    return MusicLyricWord(
      text: _string(json['text']),
      start: start,
      end: end,
      confidence: score,
    );
  }
}

class MusicLyricLine {
  final String text;
  final String section;
  final double start;
  final double end;
  final List<MusicLyricWord> words;

  const MusicLyricLine({
    required this.text,
    this.section = '',
    required this.start,
    required this.end,
    this.words = const [],
  });

  int get timedWordCount => words.where((word) => word.hasTiming).length;
  bool get hasWordTiming => timedWordCount > 0;

  factory MusicLyricLine.fromJson(Map<String, dynamic> json) => MusicLyricLine(
        text: _string(json['text']),
        section: _string(json['section']),
        start: _number(json['start']),
        end: _number(json['end']),
        words: [
          for (final item in (json['words'] is List ? json['words'] as List : const []))
            if (item is Map) MusicLyricWord.fromJson(Map<String, dynamic>.from(item)),
        ],
      );
}

class MusicTrack {
  final String id;
  final String titleFa;
  final String titleEn;
  final String artist;
  final String language; // fa | en | mixed
  final String genre;
  final String mood;
  final String audioFile;
  final String audioUrl;
  final String descriptionFa;
  final double duration;
  final int colorSeed;
  final String timingSource;
  final List<MusicLyricLine> lyrics;

  const MusicTrack({
    required this.id,
    required this.titleFa,
    required this.titleEn,
    required this.artist,
    required this.language,
    required this.genre,
    required this.mood,
    required this.audioFile,
    required this.audioUrl,
    required this.descriptionFa,
    required this.duration,
    required this.colorSeed,
    required this.timingSource,
    required this.lyrics,
  });

  factory MusicTrack.fromJson(Map<String, dynamic> json) => MusicTrack(
        id: _string(json['id']),
        titleFa: _string(json['title_fa']),
        titleEn: _string(json['title_en']),
        artist: _string(json['artist']),
        language: _string(json['language'], 'fa'),
        genre: _string(json['genre']),
        mood: _string(json['mood']),
        audioFile: _string(json['audio_file']),
        audioUrl: _string(json['audio_url']),
        descriptionFa: _string(json['description_fa']),
        duration: _number(json['duration']),
        colorSeed: (json['color_seed'] as num?)?.toInt() ?? 1,
        timingSource: _string(json['lyrics_timing'], 'estimated'),
        lyrics: [
          for (final item in (json['lyrics'] is List ? json['lyrics'] as List : const []))
            if (item is Map) MusicLyricLine.fromJson(Map<String, dynamic>.from(item)),
        ],
      );

  bool get isEnglish => language == 'en';
  bool get isPersian => language == 'fa';
  String get translationTarget => isEnglish ? 'fa' : 'en';
  String get translationLabel => isEnglish ? 'ترجمه فارسی' : 'English translation';
  String get languageLabel => isEnglish ? 'English' : (language == 'mixed' ? 'دو زبانه' : 'فارسی');
  String get displayTitle => titleFa.isNotEmpty ? titleFa : titleEn;
  int get totalWords => lyrics.fold<int>(0, (sum, line) => sum + line.words.length);
  int get timedWords => lyrics.fold<int>(0, (sum, line) => sum + line.timedWordCount);
  double get wordTimingCoverage => totalWords == 0 ? 0 : timedWords / totalWords;
  bool get hasVerifiedWordTiming => timingSource == 'forced' && wordTimingCoverage >= 0.97;
}

class MusicCatalog {
  static const int expectedTrackCount = 37;
  static const String catalogAsset = 'assets/music/catalog.json';
  static const String localManifestAsset = 'assets/music/audio/manifest.json';

  static List<MusicTrack>? _tracks;
  static Set<String>? _localFiles;

  static Future<List<MusicTrack>> load({bool refresh = false}) async {
    if (!refresh && _tracks != null) return _tracks!;
    final raw = await rootBundle.loadString(catalogAsset);
    final decoded = jsonDecode(raw);
    final items = decoded is Map && decoded['tracks'] is List ? decoded['tracks'] as List : const [];
    final tracks = [
      for (final item in items)
        if (item is Map) MusicTrack.fromJson(Map<String, dynamic>.from(item)),
    ];
    _tracks = List<MusicTrack>.unmodifiable(tracks);
    return _tracks!;
  }

  /// The optional importer writes the names of local MP3 assets here. The
  /// default app streams the same complete recordings from the supplied host.
  static Future<Set<String>> localFiles({bool refresh = false}) async {
    if (!refresh && _localFiles != null) return _localFiles!;
    try {
      final raw = await rootBundle.loadString(localManifestAsset);
      final decoded = jsonDecode(raw);
      _localFiles = decoded is List ? decoded.map((e) => '$e').toSet() : <String>{};
    } catch (_) {
      _localFiles = <String>{};
    }
    return _localFiles!;
  }
}

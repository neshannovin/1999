import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import '../core/store.dart';
import '../core/voice.dart';
import '../data/vocab.dart';
import '../ui/common.dart';
import 'music_data.dart';
import 'music_service.dart';

const _musicBg = Color(0xFF050713);
const _musicInk = Color(0xFFF4F5FF);
const _musicSoft = Color(0xFFADB7D6);
const _musicColors = <Color>[
  Color(0xFF8B5CF6),
  Color(0xFF22D3EE),
  Color(0xFFFF6B9A),
  Color(0xFFFFB454),
  Color(0xFF62D6A8),
  Color(0xFF7198FF),
];

Color _accentFor(int seed) => _musicColors[(seed.abs() - 1) % _musicColors.length];

String _formatTime(Duration d) {
  final total = max(0, d.inSeconds);
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

class _LrcEntry {
  final double seconds;
  final String text;
  const _LrcEntry(this.seconds, this.text);
}

List<_LrcEntry> _parseLrc(String source) {
  final tag = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  final entries = <_LrcEntry>[];
  for (final raw in source.split(RegExp(r'\r?\n'))) {
    final matches = tag.allMatches(raw).toList();
    if (matches.isEmpty) continue;
    final text = raw.replaceAll(tag, '').trim();
    if (text.isEmpty) continue;
    final match = matches.first;
    final minutes = int.tryParse(match.group(1) ?? '') ?? 0;
    final seconds = int.tryParse(match.group(2) ?? '') ?? 0;
    final fractionText = match.group(3) ?? '0';
    final fraction = (int.tryParse(fractionText) ?? 0) / (fractionText.length == 1 ? 10 : (fractionText.length == 2 ? 100 : 1000));
    entries.add(_LrcEntry((minutes * 60 + seconds + fraction).toDouble(), text));
  }
  entries.sort((a, b) => a.seconds.compareTo(b.seconds));
  return entries;
}

String _normalizeLyric(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]'), '');

class MusicHubPage extends StatefulWidget with FullWidthPage {
  const MusicHubPage({super.key});

  @override
  State<MusicHubPage> createState() => _MusicHubPageState();
}

class _MusicHubPageState extends State<MusicHubPage> {
  late Future<List<MusicTrack>> _future = MusicCatalog.load();
  String _query = '';
  String _filter = 'all';
  bool _favoritesOnly = false;

  void _reload() => setState(() => _future = MusicCatalog.load(refresh: true));

  void _openTrack(List<MusicTrack> tracks, int index) {
    HapticFeedback.selectionClick();
    push(context, MusicPlayerPage(tracks: tracks, initialIndex: index));
  }

  void _showWordChest() {
    final words = MusicProgress.savedWords();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF11172C),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.68,
        child: Column(children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('صندوقچه‌ی واژگان موسیقی', style: TextStyle(color: _musicInk, fontSize: 16, fontWeight: FontWeight.w900))),
          if (words.isEmpty) const Expanded(child: Center(child: Text('هنوز واژه‌ای ذخیره نکرده‌ای.', style: TextStyle(color: _musicSoft)))),
          if (words.isNotEmpty) Expanded(child: ListView(
            children: [for (final entry in words.entries) ListTile(
              title: Text(entry.key, textDirection: TextDirection.ltr, style: const TextStyle(color: _musicInk, fontWeight: FontWeight.w900)),
              subtitle: Text(entry.value, style: const TextStyle(color: _musicSoft)),
              trailing: IconButton(onPressed: () => Voice.sayIn(entry.key, language: 'en'), icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF8DEBFF))),
            )],
          )),
        ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _musicBg,
      body: Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: _MusicSkyPainter(seed: 9))),
        SafeArea(
          child: FutureBuilder<List<MusicTrack>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator(color: Color(0xFF8B7CFF)));
              }
              if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                return _MusicError(onRetry: _reload);
              }
              final all = snapshot.data!;
              final favorites = MusicProgress.favorites();
              final filtered = all.where((track) {
                final q = _query.trim().toLowerCase();
                final matchesQuery = q.isEmpty || '${track.titleFa} ${track.titleEn} ${track.artist} ${track.genre}'.toLowerCase().contains(q);
                final matchesFilter = _filter == 'all' || (_filter == 'en' && track.isEnglish) || (_filter == 'fa' && !track.isEnglish);
                final matchesFavorite = !_favoritesOnly || favorites.contains(track.id);
                return matchesQuery && matchesFilter && matchesFavorite;
              }).toList();
              final featured = all.firstWhere((t) => t.id == (MusicProgress.lastTrackId ?? ''), orElse: () => all.first);
              final featuredIndex = all.indexWhere((t) => t.id == featured.id);
              final completed = MusicProgress.completedCount;
              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                      child: Row(children: [
                        _RoundGlassButton(icon: Icons.arrow_forward_rounded, tooltip: 'بازگشت به سیاره', onTap: () => Navigator.maybePop(context)),
                        const SizedBox(width: 10),
                        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('MUSIC UNIVERSE', style: TextStyle(color: Color(0xFF8DEBFF), fontSize: 10, letterSpacing: 2.4, fontWeight: FontWeight.w900)),
                          Text('جهان موسیقی', style: TextStyle(color: _musicInk, fontSize: 23, fontWeight: FontWeight.w900)),
                        ])),
                        _RoundGlassButton(icon: Icons.bookmarks_rounded, tooltip: 'صندوقچه واژگان', onTap: _showWordChest),
                        const SizedBox(width: 7),
                        _RoundGlassButton(
                          icon: _favoritesOnly ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          tooltip: 'علاقه‌مندی‌ها',
                          color: _favoritesOnly ? const Color(0xFFFF7AA8) : _musicSoft,
                          onTap: () => setState(() => _favoritesOnly = !_favoritesOnly),
                        ),
                      ]),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      child: _MusicHero(
                        track: featured,
                        completed: completed,
                        total: all.length,
                        onPlay: () => _openTrack(all, featuredIndex < 0 ? 0 : featuredIndex),
                        onRandom: () => _openTrack(all, Random().nextInt(all.length)),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        style: const TextStyle(color: _musicInk, fontWeight: FontWeight.w600),
                        cursorColor: const Color(0xFF8DEBFF),
                        decoration: InputDecoration(
                          hintText: 'جستجوی آهنگ، خواننده یا سبک…',
                          hintStyle: const TextStyle(color: _musicSoft, fontSize: 13),
                          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF8DEBFF)),
                          filled: true,
                          fillColor: Colors.white.withAlpha(12),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Color(0xFF8DEBFF), width: 1.3)),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 46,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        children: [
                          _MusicFilter(label: 'همه • ${all.length}', selected: _filter == 'all', onTap: () => setState(() => _filter = 'all')),
                          _MusicFilter(label: 'فارسی', selected: _filter == 'fa', onTap: () => setState(() => _filter = 'fa')),
                          _MusicFilter(label: 'English', selected: _filter == 'en', onTap: () => setState(() => _filter = 'en')),
                          _MusicFilter(label: 'علاقه‌مندی‌ها', selected: _favoritesOnly, onTap: () => setState(() => _favoritesOnly = !_favoritesOnly)),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Row(children: [
                        const Expanded(child: Text('کتابخانه‌ی کامل', style: TextStyle(color: _musicInk, fontSize: 17, fontWeight: FontWeight.w900))),
                        Text('${filtered.length} آهنگ', style: const TextStyle(color: _musicSoft, fontSize: 11.5, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                  if (filtered.isEmpty)
                    const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(28), child: Center(child: Text('چیزی پیدا نشد؛ فیلتر یا عبارت جستجو را تغییر بده.', style: TextStyle(color: _musicSoft))))),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 28),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: _MusicTrackTile(
                            track: filtered[index],
                            completed: MusicProgress.completedTracks().contains(filtered[index].id),
                            favorite: favorites.contains(filtered[index].id),
                            onTap: () => _openTrack(filtered, index),
                            onFavorite: () async {
                              await MusicProgress.toggleFavorite(filtered[index].id);
                              if (mounted) setState(() {});
                            },
                          ),
                        ),
                        childCount: filtered.length,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _MusicError extends StatelessWidget {
  final VoidCallback onRetry;
  const _MusicError({required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.graphic_eq_rounded, color: Color(0xFF8DEBFF), size: 52),
            const SizedBox(height: 12),
            const Text('کتابخانه‌ی موسیقی بارگذاری نشد', style: TextStyle(color: _musicInk, fontWeight: FontWeight.w900, fontSize: 17)),
            const SizedBox(height: 8),
            const Text('فایل catalog.json را در assets/music بررسی کن.', textAlign: TextAlign.center, style: TextStyle(color: _musicSoft, height: 1.6)),
            const SizedBox(height: 14),
            FilledButton.tonal(onPressed: onRetry, child: const Text('تلاش دوباره')),
          ]),
        ),
      );
}

class _MusicHero extends StatelessWidget {
  final MusicTrack track;
  final int completed, total;
  final VoidCallback onPlay, onRandom;
  const _MusicHero({required this.track, required this.completed, required this.total, required this.onPlay, required this.onRandom});

  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(track.colorSeed);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(colors: [Color(0xFF151A3B), Color(0xFF0C1930), Color(0xFF101127)], begin: Alignment.topRight, end: Alignment.bottomLeft),
        border: Border.all(color: accent.withAlpha(100)),
        boxShadow: [BoxShadow(color: accent.withAlpha(38), blurRadius: 32, spreadRadius: -7, offset: const Offset(0, 12))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(children: [
          Positioned(right: -28, top: -42, child: Container(width: 190, height: 190, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [accent.withAlpha(45), accent.withAlpha(0)])))),
          Positioned(left: -40, bottom: -65, child: Container(width: 190, height: 190, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [const Color(0xFF5D69FF).withAlpha(34), Colors.transparent])))),
          Padding(
            padding: const EdgeInsets.all(17),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: accent.withAlpha(24), borderRadius: BorderRadius.circular(20), border: Border.all(color: accent.withAlpha(80))), child: Text('۳۷ آهنگ کامل • Full tracks', style: TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.w900))),
                const Spacer(),
                const Icon(Icons.auto_awesome_rounded, color: Color(0xFFFFD58B), size: 18),
              ]),
              const SizedBox(height: 15),
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                MusicArtwork(track: track, size: 112),
                const SizedBox(width: 15),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('ادامه‌ی سفر شنیداری', style: TextStyle(color: _musicSoft, fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(track.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _musicInk, fontSize: 20, fontWeight: FontWeight.w900, height: 1.25)),
                  const SizedBox(height: 4),
                  Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 7),
                  Wrap(spacing: 6, runSpacing: 5, children: [
                    _TinyTag(track.languageLabel),
                    _TinyTag(track.genre),
                    _TinyTag(_formatTime(Duration(seconds: track.duration.round()))),
                  ]),
                ])),
              ]),
              const SizedBox(height: 15),
              Row(children: [
                Expanded(child: _HeroButton(icon: Icons.play_arrow_rounded, label: 'پخش کامل آهنگ', primary: true, onTap: onPlay, accent: accent)),
                const SizedBox(width: 8),
                _HeroButton(icon: Icons.shuffle_rounded, label: 'تصادفی', primary: false, onTap: onRandom, accent: accent),
              ]),
              const SizedBox(height: 13),
              Row(children: [
                const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD58B), size: 16),
                const SizedBox(width: 6),
                Expanded(child: Text('پیشرفت تو: $completed از $total آهنگ کامل شده', style: const TextStyle(color: _musicSoft, fontSize: 11.5, fontWeight: FontWeight.w700))),
                Text('${(completed * 100 / max(1, total)).round()}٪', style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (completed / max(1, total)).toDouble(), minHeight: 5, backgroundColor: Colors.white.withAlpha(16), color: accent)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _HeroButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;
  final Color accent;
  const _HeroButton({required this.icon, required this.label, required this.primary, required this.onTap, required this.accent});
  @override
  Widget build(BuildContext context) => Material(
        color: primary ? accent : Colors.white.withAlpha(13),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: primary ? const Color(0xFF07101D) : _musicInk, size: 19),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(color: primary ? const Color(0xFF07101D) : _musicInk, fontSize: 11.5, fontWeight: FontWeight.w900)),
            ]),
          ),
        ),
      );
}

class _MusicFilter extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _MusicFilter({required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 7),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onTap(),
          labelStyle: TextStyle(color: selected ? const Color(0xFF07101D) : _musicSoft, fontWeight: FontWeight.w800, fontSize: 11.5),
          selectedColor: const Color(0xFF8DEBFF),
          backgroundColor: Colors.white.withAlpha(12),
          side: BorderSide(color: selected ? const Color(0xFF8DEBFF) : Colors.white.withAlpha(24)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          showCheckmark: false,
        ),
      );
}

class _MusicTrackTile extends StatelessWidget {
  final MusicTrack track;
  final bool completed, favorite;
  final VoidCallback onTap, onFavorite;
  const _MusicTrackTile({required this.track, required this.completed, required this.favorite, required this.onTap, required this.onFavorite});
  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(track.colorSeed);
    return Material(
      color: Colors.white.withAlpha(10),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: accent.withAlpha(42))),
          child: Row(children: [
            MusicArtwork(track: track, size: 62),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(track.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _musicInk, fontSize: 13.5, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: accent, fontSize: 11.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Wrap(spacing: 5, runSpacing: 4, children: [
                _TinyTag(track.languageLabel),
                _TinyTag(track.genre),
                _TinyTag(_formatTime(Duration(seconds: track.duration.round()))),
                if (completed) const _TinyTag('✓ کامل شد', color: Color(0xFF70E3B4)),
              ]),
            ])),
            IconButton(onPressed: onFavorite, tooltip: 'علاقه‌مندی', icon: Icon(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: favorite ? const Color(0xFFFF7AA8) : _musicSoft, size: 20)),
            const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF8DEBFF), size: 28),
          ]),
        ),
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  final String text;
  final Color color;
  const _TinyTag(this.text, {this.color = _musicSoft});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: color.withAlpha(18), borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withAlpha(40))),
        child: Text(text, style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w800)),
      );
}

class _RoundGlassButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;
  const _RoundGlassButton({required this.icon, required this.tooltip, required this.onTap, this.color = _musicInk});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white.withAlpha(12),
          shape: CircleBorder(side: BorderSide(color: Colors.white.withAlpha(25))),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 42, height: 42, child: Icon(icon, color: color, size: 20)),
          ),
        ),
      );
}

class MusicArtwork extends StatelessWidget {
  final MusicTrack track;
  final double size;
  const MusicArtwork({super.key, required this.track, this.size = 160});
  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(track.colorSeed);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.rectangle, borderRadius: BorderRadius.circular(size * 0.19), boxShadow: [BoxShadow(color: accent.withAlpha(65), blurRadius: size * 0.25, spreadRadius: -size * 0.1)]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.19),
        child: CustomPaint(
          painter: _MusicArtworkPainter(seed: track.colorSeed, accent: accent),
          child: Stack(children: [
            Positioned(right: size * 0.11, top: size * 0.1, child: Icon(Icons.graphic_eq_rounded, color: Colors.white.withAlpha(190), size: size * 0.22)),
            Positioned(left: size * 0.11, bottom: size * 0.1, child: Icon(Icons.music_note_rounded, color: Colors.white.withAlpha(210), size: size * 0.25)),
            Center(child: Container(width: size * 0.39, height: size * 0.39, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withAlpha(115), width: 1.2), gradient: RadialGradient(colors: [Colors.white.withAlpha(55), accent.withAlpha(75), Colors.black.withAlpha(90)])), child: Icon(Icons.equalizer_rounded, color: Colors.white, size: size * 0.2))),
          ]),
        ),
      ),
    );
  }
}

class _MusicArtworkPainter extends CustomPainter {
  final int seed;
  final Color accent;
  _MusicArtworkPainter({required this.seed, required this.accent});
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, size.height), [accent.withAlpha(230), const Color(0xFF111735), const Color(0xFF080B1B)], const [0, 0.52, 1]));
    final c = Offset(size.width * (0.48 + (seed % 3) * 0.035), size.height * 0.5);
    final r = min(size.width, size.height).toDouble();
    for (var i = 0; i < 5; i++) {
      final radius = r * (0.18 + i * 0.095);
      canvas.drawCircle(c, radius, Paint()..style = PaintingStyle.stroke..strokeWidth = max(0.7, r * 0.008).toDouble()..color = Colors.white.withAlpha(22 + i * 5));
    }
    final random = Random(seed * 37);
    for (var i = 0; i < 28; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final rad = r * (0.004 + random.nextDouble() * 0.009);
      canvas.drawCircle(Offset(x, y), rad, Paint()..color = Colors.white.withAlpha(70 + random.nextInt(150)));
    }
    final wave = Paint()..style = PaintingStyle.stroke..strokeWidth = max(1.2, r * 0.012).toDouble()..strokeCap = StrokeCap.round..color = Colors.white.withAlpha(125);
    final path = Path();
    for (var i = 0; i <= 42; i++) {
      final x = size.width * i / 42;
      final y = size.height * 0.74 + sin(i * 0.57 + seed) * size.height * 0.045 + cos(i * 0.22) * size.height * 0.018;
      if (i == 0) path.moveTo(x, y); else path.lineTo(x, y);
    }
    canvas.drawPath(path, wave);
  }

  @override
  bool shouldRepaint(covariant _MusicArtworkPainter old) => old.seed != seed || old.accent != accent;
}

class MusicPlayerPage extends StatefulWidget with FullWidthPage {
  final List<MusicTrack> tracks;
  final int initialIndex;
  const MusicPlayerPage({super.key, required this.tracks, required this.initialIndex});

  @override
  State<MusicPlayerPage> createState() => _MusicPlayerPageState();
}

class _MusicPlayerPageState extends State<MusicPlayerPage> with TickerProviderStateMixin {
  late final MusicPlaybackController player;
  late final TabController tabs;
  late List<String> translations;
  late List<double> syncStarts;
  late Map<String, double> wordSyncStarts;
  bool showTranslation = true;
  bool karaoke = false;
  bool syncMode = false;
  bool translationBusy = false;
  int translationDone = 0;
  String? translationError;
  String? _pendingTranslationTrackId;
  int _lastTrackIndex = -1;
  int _lastActiveLine = -2;
  int _lastActiveWord = -2;

  MusicTrack get track => player.current;

  @override
  void initState() {
    super.initState();
    player = MusicPlaybackController(tracks: widget.tracks, currentIndex: widget.initialIndex.clamp(0, widget.tracks.length - 1).toInt());
    tabs = TabController(length: 5, vsync: this);
    translations = MusicProgress.translations(track);
    syncStarts = MusicProgress.syncStarts(track);
    wordSyncStarts = MusicProgress.wordSyncs(track);
    _lastTrackIndex = player.currentIndex;
    player.addListener(_playerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      player.playAt(player.currentIndex);
      if (translations.every((value) => value.trim().isEmpty)) {
        unawaited(_translateAll());
      }
    });
  }

  @override
  void dispose() {
    player.removeListener(_playerChanged);
    player.dispose();
    tabs.dispose();
    super.dispose();
  }

  void _playerChanged() {
    if (!mounted) return;
    final trackChanged = _lastTrackIndex != player.currentIndex;
    if (trackChanged) {
      _lastTrackIndex = player.currentIndex;
      translations = MusicProgress.translations(track);
      syncStarts = MusicProgress.syncStarts(track);
      wordSyncStarts = MusicProgress.wordSyncs(track);
      translationError = null;
    }
    final lineNow = activeLine;
    final wordNow = activeWord;
    // The transport emits frequent position events. Rebuild the learning
    // surface only when the active lyric line/word changes, not on every tick.
    if (trackChanged || lineNow != _lastActiveLine || wordNow != _lastActiveWord) {
      _lastActiveLine = lineNow;
      _lastActiveWord = wordNow;
      setState(() {});
    }
    if (trackChanged && translations.every((value) => value.trim().isEmpty)) {
      final trackId = track.id;
      if (translationBusy) {
        _pendingTranslationTrackId = trackId;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && track.id == trackId && !translationBusy) {
            unawaited(_translateAll());
          }
        });
      }
    }
  }

  int get activeLine {
    final seconds = player.position.inMilliseconds / 1000;
    for (var i = 0; i < track.lyrics.length; i++) {
      final start = i < syncStarts.length ? syncStarts[i] : track.lyrics[i].start;
      final end = i + 1 < syncStarts.length ? syncStarts[i + 1] : track.lyrics[i].end;
      if (seconds >= start && (seconds < end || i == track.lyrics.length - 1)) return i;
    }
    return -1;
  }

  int get activeWord {
    final lineIndex = activeLine;
    if (lineIndex < 0 || lineIndex >= track.lyrics.length) return -1;
    final line = track.lyrics[lineIndex];
    final words = line.words.isNotEmpty
        ? line.words
        : [
            for (final match in RegExp(r'\S+').allMatches(line.text))
              MusicLyricWord(text: match.group(0)!),
          ];
    final seconds = player.position.inMilliseconds / 1000;
    for (var i = 0; i < words.length; i++) {
      final key = '$lineIndex:$i';
      final manualStart = wordSyncStarts[key];
      final start = manualStart ?? (words[i].hasTiming ? words[i].start : null);
      final nextKey = '$lineIndex:${i + 1}';
      var end = words[i].hasTiming ? words[i].end : null;
      if (start != null && (end == null || end <= start)) {
        final nextWordStart = i + 1 < words.length
            ? wordSyncStarts[nextKey] ?? (words[i + 1].hasTiming ? words[i + 1].start : null)
            : null;
        end = nextWordStart ?? (i == words.length - 1 ? line.end : null);
      }
      if (start != null && end != null && end > start && seconds >= start && seconds < end) return i;
    }
    return -1;
  }

  Future<void> _tapWord(int lineIndex, int wordIndex, String word, double? start) async {
    if (lineIndex < 0 || lineIndex >= track.lyrics.length || wordIndex < 0) return;
    final line = track.lyrics[lineIndex];
    if (syncMode) {
      final seconds = player.position.inMilliseconds / 1000;
      await MusicProgress.saveWordSync(track, lineIndex, wordIndex, seconds);
      if (mounted) {
        setState(() { wordSyncStarts['$lineIndex:$wordIndex'] = seconds; });
        toast(context, 'زمان شروع «$word» ثبت شد.');
      }
      return;
    }
    final effectiveStart = wordSyncStarts['$lineIndex:$wordIndex'] ?? start;
    final isPersianToken = RegExp(r'[\u0600-\u06FF]').hasMatch(word);
    final source = track.language == 'mixed'
        ? (isPersianToken ? 'fa' : 'en')
        : (track.isEnglish ? 'en' : 'fa');
    final target = source == 'en' ? 'fa' : 'en';
    final cached = MusicProgress.wordMeaning(track, word, sourceLanguage: source) ?? '';
    await _showMusicWord(
      context,
      word,
      cached,
      track: track,
      sourceLanguage: source,
      targetLanguage: target,
      contextLine: line.text,
      startAt: effectiveStart,
      onPlay: effectiveStart == null
          ? null
          : () async {
              await player.seek(Duration(milliseconds: (effectiveStart * 1000).round()));
              if (!player.playing) await player.toggle();
            },
    );
  }

  Future<void> _translateAll() async {
    if (translationBusy) return;
    final targetTrack = track;
    final existing = List<String>.from(translations);
    setState(() {
      translationBusy = true;
      translationDone = 0;
      translationError = null;
    });
    try {
      final sourceLines = [for (final line in targetTrack.lyrics) line.text];
      final onProgress = (done, total) {
        if (mounted && track.id == targetTrack.id) setState(() => translationDone = done);
      };
      final result = targetTrack.language == 'mixed'
          ? await MusicTranslationService.translateMixedLines(
              sourceLines,
              existing: existing,
              onProgress: onProgress,
            )
          : await MusicTranslationService.translateLines(
              sourceLines,
              source: targetTrack.isEnglish ? 'en' : 'fa',
              target: targetTrack.translationTarget,
              existing: existing,
              onProgress: onProgress,
            );
      await MusicProgress.saveTranslations(targetTrack, result);
      if (mounted && track.id == targetTrack.id) setState(() {
        translations = result;
        showTranslation = true;
      });
      if (result.every((e) => e.trim().isEmpty)) throw Exception('empty translation');
    } catch (_) {
      if (mounted && track.id == targetTrack.id) setState(() => translationError = 'ترجمه آنلاین در دسترس نبود. اتصال را بررسی کن یا ترجمه را دستی ویرایش کن.');
    } finally {
      if (mounted) {
        setState(() => translationBusy = false);
        final pendingTrackId = _pendingTranslationTrackId;
        if (pendingTrackId != null && track.id == pendingTrackId) {
          _pendingTranslationTrackId = null;
          if (translations.every((value) => value.trim().isEmpty)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !translationBusy && track.id == pendingTrackId) {
                unawaited(_translateAll());
              }
            });
          }
        }
      }
    }
  }

  Future<void> _editTranslation(int index) async {
    final ctl = TextEditingController(text: translations[index]);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151B32),
        title: Text('ترجمه‌ی خط ${index + 1}', style: const TextStyle(color: _musicInk, fontWeight: FontWeight.w900)),
        content: TextField(
          controller: ctl,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          style: const TextStyle(color: _musicInk, height: 1.6),
          decoration: InputDecoration(hintText: 'ترجمه‌ی دقیق این خط…', hintStyle: const TextStyle(color: _musicSoft), filled: true, fillColor: Colors.white.withAlpha(10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('لغو')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('ذخیره')),
        ],
      ),
    );
    ctl.dispose();
    if (value == null) return;
    translations[index] = value;
    await MusicProgress.saveTranslations(track, translations);
    if (mounted) setState(() {});
  }

  Future<void> _syncLine(int index) async {
    final now = player.position.inMilliseconds / 1000;
    final minimum = index == 0 ? 0.0 : syncStarts[index - 1] + 0.08;
    syncStarts[index] = now.clamp(minimum, track.duration).toDouble();
    for (var i = index + 1; i < syncStarts.length; i++) {
      if (syncStarts[i] <= syncStarts[i - 1]) syncStarts[i] = min(track.duration, syncStarts[i - 1] + 0.08).toDouble();
    }
    await MusicProgress.saveSyncStarts(track, syncStarts);
    if (mounted) {
      setState(() {});
      toast(context, 'زمان شروع خط ثبت شد؛ برای دقت بیشتر خط‌های بعدی را هم تنظیم کن.');
    }
  }

  Future<void> _tapLine(int index) async {
    if (syncMode) {
      await _syncLine(index);
      return;
    }
    await player.seek(Duration(milliseconds: (syncStarts[index] * 1000).round()));
    if (!player.playing) await player.toggle();
  }

  Future<void> _importLrc() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['lrc'],
      );
      if (files.isEmpty) return;
      final bytes = await files.single.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);
      final entries = _parseLrc(content);
      if (entries.length < 3) {
        toast(context, 'فایل LRC زمان‌بندی قابل استفاده‌ای ندارد.');
        return;
      }
      final next = List<double>.from(syncStarts);
      var mapped = 0;
      if (entries.length == track.lyrics.length) {
        for (var i = 0; i < next.length; i++) {
          next[i] = entries[i].seconds;
          mapped++;
        }
      } else {
        var cursor = 0;
        for (var i = 0; i < track.lyrics.length; i++) {
          final target = _normalizeLyric(track.lyrics[i].text);
          var found = -1;
          for (var j = cursor; j < min(entries.length, cursor + 5); j++) {
            final candidate = _normalizeLyric(entries[j].text);
            if (target.length >= 7 && candidate.length >= 7 && (candidate.contains(target) || target.contains(candidate))) {
              found = j;
              break;
            }
          }
          if (found >= 0) {
            next[i] = entries[found].seconds;
            cursor = found + 1;
            mapped++;
          }
        }
      }
      if (mapped < max(3, (track.lyrics.length * 0.55).round())) {
        toast(context, 'تعداد خط‌های LRC با متن این آهنگ هم‌خوانی کافی ندارد.');
        return;
      }
      for (var i = 1; i < next.length; i++) {
        if (next[i] < next[i - 1]) next[i] = next[i - 1];
      }
      await MusicProgress.saveSyncStarts(track, next);
      if (mounted) setState(() => syncStarts = next);
      toast(context, 'زمان‌بندی $mapped خط از فایل LRC وارد شد.');
    } catch (_) {
      if (mounted) toast(context, 'خواندن فایل LRC ممکن نشد. فایل را دوباره بررسی کن.');
    }
  }

  Future<void> _toggleFavorite() async {
    final added = await MusicProgress.toggleFavorite(track.id);
    if (mounted) {
      setState(() {});
      toast(context, added ? 'به علاقه‌مندی‌ها اضافه شد ♥' : 'از علاقه‌مندی‌ها حذف شد');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(track.colorSeed);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final isFavorite = MusicProgress.favorites().contains(track.id);
    final playerPanel = _PlayerPanel(player: player, accent: accent, favorite: isFavorite, onFavorite: _toggleFavorite, wordSyncStarts: wordSyncStarts);
    final learningPanel = Column(children: [
      Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        decoration: BoxDecoration(color: Colors.white.withAlpha(8), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withAlpha(20))),
        child: TabBar(
          controller: tabs,
          isScrollable: true,
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(color: accent.withAlpha(50), borderRadius: BorderRadius.circular(14), border: Border.all(color: accent.withAlpha(110))),
          labelColor: _musicInk,
          unselectedLabelColor: _musicSoft,
          labelStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900),
          tabs: const [
            Tab(icon: Icon(Icons.subtitles_rounded, size: 17), text: 'متن و ترجمه'),
            Tab(icon: Icon(Icons.auto_stories_rounded, size: 17), text: 'واژگان'),
            Tab(icon: Icon(Icons.forum_rounded, size: 17), text: 'عبارت‌ها'),
            Tab(icon: Icon(Icons.school_rounded, size: 17), text: 'گرامر'),
            Tab(icon: Icon(Icons.bolt_rounded, size: 17), text: 'تمرین'),
          ],
        ),
      ),
      Expanded(
        child: TabBarView(controller: tabs, children: [
          _MusicLyricsTab(
            track: track,
            translations: translations,
            syncStarts: syncStarts,
            activeLine: activeLine,
            activeWord: activeWord,
            manualWordSyncCount: wordSyncStarts.length,
            showTranslation: showTranslation,
            karaoke: karaoke,
            syncMode: syncMode,
            translationBusy: translationBusy,
            translationDone: translationDone,
            translationError: translationError,
            onToggleTranslation: () => setState(() => showTranslation = !showTranslation),
            onToggleKaraoke: () => setState(() => karaoke = !karaoke),
            onToggleSync: () => setState(() => syncMode = !syncMode),
            onTranslate: _translateAll,
            onImportLrc: _importLrc,
            onTapLine: _tapLine,
            onTapWord: _tapWord,
            onEditTranslation: _editTranslation,
          ),
          _MusicVocabularyTab(track: track, translations: translations, onTranslate: _translateAll),
          _MusicPhrasesTab(track: track, translations: translations),
          _MusicGrammarTab(track: track, translations: translations),
          _MusicPracticeTab(track: track, translations: translations, onTranslate: _translateAll, onPauseMusic: () { if (player.playing) player.toggle(); }),
        ]),
      ),
    ]);

    return Scaffold(
      backgroundColor: _musicBg,
      body: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _MusicSkyPainter(seed: track.colorSeed))),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Row(children: [
                _RoundGlassButton(icon: Icons.arrow_forward_rounded, tooltip: 'بازگشت به کتابخانه', onTap: () => Navigator.maybePop(context)),
                const SizedBox(width: 9),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('FULL TRACK EXPERIENCE', style: TextStyle(color: Color(0xFF8DEBFF), fontSize: 9.5, letterSpacing: 2.0, fontWeight: FontWeight.w900)),
                  Text(track.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _musicInk, fontSize: 16, fontWeight: FontWeight.w900)),
                ])),
                _RoundGlassButton(icon: Icons.queue_music_rounded, tooltip: 'فهرست آهنگ‌ها', onTap: () => _showQueue(context)),
              ]),
            ),
            if (wide)
              Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(width: 360, child: playerPanel),
                Expanded(child: learningPanel),
              ]))
            else ...[
              SizedBox(height: 315, child: playerPanel),
              Expanded(child: learningPanel),
            ],
          ]),
        ),
      ]),
    );
  }

  void _showQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF11172C),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.72,
          child: Column(children: [
            const Padding(padding: EdgeInsets.all(16), child: Text('صف پخش • آهنگ‌های کامل', style: TextStyle(color: _musicInk, fontWeight: FontWeight.w900, fontSize: 16))),
            Expanded(child: ListView.builder(
              itemCount: widget.tracks.length,
              itemBuilder: (_, i) {
                final t = widget.tracks[i];
                final selected = i == player.currentIndex;
                return ListTile(
                  leading: MusicArtwork(track: t, size: 42),
                  title: Text(t.displayTitle, style: TextStyle(color: selected ? const Color(0xFF8DEBFF) : _musicInk, fontWeight: FontWeight.w800)),
                  subtitle: Text(t.artist, style: const TextStyle(color: _musicSoft, fontSize: 11)),
                  trailing: Text(_formatTime(Duration(seconds: t.duration.round())), style: const TextStyle(color: _musicSoft, fontSize: 11)),
                  onTap: () {
                    Navigator.pop(ctx);
                    player.playAt(i);
                  },
                );
              },
            )),
          ]),
        ),
      ),
    );
  }
}

class _MusicWordTimeline extends StatelessWidget {
  final MusicTrack track;
  final Duration position;
  final Duration total;
  final Color accent;
  final ValueChanged<Duration> onSeek;
  final Map<String, double> wordSyncStarts;

  const _MusicWordTimeline({
    required this.track,
    required this.position,
    required this.total,
    required this.accent,
    required this.onSeek,
    required this.wordSyncStarts,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          void seekAt(double dx) {
            if (width <= 0 || total.inMilliseconds <= 0) return;
            final fraction = (dx / width).clamp(0.0, 1.0).toDouble();
            onSeek(Duration(milliseconds: (fraction * total.inMilliseconds).round()));
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => seekAt(details.localPosition.dx),
            onHorizontalDragUpdate: (details) => seekAt(details.localPosition.dx),
            child: CustomPaint(
              size: const Size(double.infinity, 34),
              painter: _MusicWordTimelinePainter(
                track: track,
                position: position.inMilliseconds / 1000,
                total: total.inMilliseconds / 1000,
                accent: accent,
                wordSyncStarts: wordSyncStarts,
              ),
            ),
          );
        },
      );
}

class _MusicWordTimelinePainter extends CustomPainter {
  final MusicTrack track;
  final double position;
  final double total;
  final Color accent;
  final Map<String, double> wordSyncStarts;

  const _MusicWordTimelinePainter({
    required this.track,
    required this.position,
    required this.total,
    required this.accent,
    required this.wordSyncStarts,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || total <= 0) return;
    final y = size.height / 2;
    final base = Paint()
      ..color = Colors.white.withAlpha(28)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), base);

    final hasWords = track.lyrics.any((line) => line.words.any((word) => word.hasTiming)) || wordSyncStarts.isNotEmpty;
    if (hasWords) {
      for (var lineIndex = 0; lineIndex < track.lyrics.length; lineIndex++) {
        final line = track.lyrics[lineIndex];
        if (line.words.isNotEmpty) {
          for (var wordIndex = 0; wordIndex < line.words.length; wordIndex++) {
            final word = line.words[wordIndex];
            final start = wordSyncStarts['$lineIndex:$wordIndex'] ?? (word.hasTiming ? word.start : null);
            if (start == null) continue;
            final x = (start / total).clamp(0.0, 1.0) * size.width;
            final passed = start <= position;
            final paint = Paint()
              ..color = passed ? accent.withAlpha(190) : Colors.white.withAlpha(55)
              ..strokeWidth = 1.5
              ..strokeCap = StrokeCap.round;
            canvas.drawLine(Offset(x, y - 5), Offset(x, y + 5), paint);
          }
        } else {
          for (final entry in wordSyncStarts.entries.where((entry) => entry.key.startsWith('$lineIndex:'))) {
            final start = entry.value;
            final x = (start / total).clamp(0.0, 1.0) * size.width;
            final paint = Paint()
              ..color = start <= position ? accent.withAlpha(190) : Colors.white.withAlpha(55)
              ..strokeWidth = 1.5
              ..strokeCap = StrokeCap.round;
            canvas.drawLine(Offset(x, y - 5), Offset(x, y + 5), paint);
          }
        }
      }
    } else {
      for (final line in track.lyrics) {
        final x = (line.start / total).clamp(0.0, 1.0) * size.width;
        final paint = Paint()
          ..color = line.start <= position ? accent.withAlpha(180) : Colors.white.withAlpha(50)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(x, y - 7), Offset(x, y + 7), paint);
      }
    }

    final progressX = (position / total).clamp(0.0, 1.0) * size.width;
    final progressPaint = Paint()
      ..color = accent
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, y), Offset(progressX, y), progressPaint);
    canvas.drawCircle(Offset(progressX, y), 5.2, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(progressX, y), 3.1, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _MusicWordTimelinePainter oldDelegate) =>
      oldDelegate.track.id != track.id ||
      oldDelegate.position != position ||
      oldDelegate.total != total ||
      oldDelegate.accent != accent ||
      oldDelegate.wordSyncStarts.length != wordSyncStarts.length ||
      oldDelegate.wordSyncStarts.toString() != wordSyncStarts.toString();
}

class _PlayerPanel extends StatelessWidget {
  final MusicPlaybackController player;
  final Color accent;
  final bool favorite;
  final VoidCallback onFavorite;
  final Map<String, double> wordSyncStarts;
  const _PlayerPanel({
    required this.player,
    required this.accent,
    required this.favorite,
    required this.onFavorite,
    required this.wordSyncStarts,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: player,
        builder: (context, _) {
          final track = player.current;
          final total = player.duration > Duration.zero ? player.duration : Duration(milliseconds: (track.duration * 1000).round());
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 7, 18, 12),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                MusicArtwork(track: track, size: min(MediaQuery.sizeOf(context).width * 0.42, 190).toDouble()),
                const SizedBox(height: 11),
                Text(track.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _musicInk, fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(track.artist, style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 12)),
                const SizedBox(height: 4),
                const Text('پخش یکپارچه‌ی فایل اصلی • بدون برش و کلیپ', style: TextStyle(color: _musicSoft, fontSize: 10.5)),
                const SizedBox(height: 10),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Column(children: [
                    _MusicWordTimeline(
                      track: track,
                      position: player.position,
                      total: total,
                      accent: accent,
                      onSeek: player.seek,
                      wordSyncStarts: wordSyncStarts,
                    ),
                    Row(children: [
                      Text(_formatTime(player.position), style: const TextStyle(color: _musicSoft, fontSize: 10, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text(_formatTime(total), style: const TextStyle(color: _musicSoft, fontSize: 10, fontWeight: FontWeight.w700)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 4),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(onPressed: player.previous, tooltip: 'آهنگ قبلی', icon: const Icon(Icons.skip_previous_rounded, color: _musicInk, size: 28)),
                  IconButton(onPressed: () => player.seek(player.position - const Duration(seconds: 10)), tooltip: '۱۰ ثانیه عقب', icon: const Icon(Icons.replay_10_rounded, color: _musicSoft, size: 24)),
                  const SizedBox(width: 5),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [accent, Color.lerp(accent, Colors.white, 0.3)!]), boxShadow: [BoxShadow(color: accent.withAlpha(85), blurRadius: 22, spreadRadius: -3)]),
                    child: IconButton(
                      onPressed: player.toggle,
                      icon: player.loading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Color(0xFF06101A), strokeWidth: 2.5)) : Icon(player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: const Color(0xFF06101A), size: 33),
                    ),
                  ),
                  const SizedBox(width: 5),
                  IconButton(onPressed: () => player.seek(player.position + const Duration(seconds: 10)), tooltip: '۱۰ ثانیه جلو', icon: const Icon(Icons.forward_10_rounded, color: _musicSoft, size: 24)),
                  IconButton(onPressed: player.next, tooltip: 'آهنگ بعدی', icon: const Icon(Icons.skip_next_rounded, color: _musicInk, size: 28)),
                ]),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _ControlPill(icon: favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, label: 'علاقه‌مندی', active: favorite, onTap: onFavorite),
                  const SizedBox(width: 7),
                  _ControlPill(icon: Icons.repeat_one_rounded, label: 'تکرار', active: player.repeatOne, onTap: player.toggleRepeat),
                  const SizedBox(width: 7),
                  PopupMenuButton<double>(
                    tooltip: 'سرعت پخش',
                    color: const Color(0xFF18213D),
                    onSelected: player.setSpeed,
                    itemBuilder: (_) => [for (final s in const [0.75, 0.85, 1.0, 1.15, 1.25]) PopupMenuItem(value: s, child: Text('${s}x', style: const TextStyle(color: _musicInk))),],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                      decoration: BoxDecoration(color: player.speed != 1 ? const Color(0xFF8DEBFF).withAlpha(30) : Colors.white.withAlpha(9), borderRadius: BorderRadius.circular(14)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.speed_rounded, color: player.speed != 1 ? const Color(0xFF8DEBFF) : _musicSoft, size: 15), const SizedBox(width: 4), Text('${player.speed.toStringAsFixed(2)}x', style: TextStyle(color: player.speed != 1 ? const Color(0xFF8DEBFF) : _musicSoft, fontSize: 10, fontWeight: FontWeight.w800))]),
                    ),
                  ),
                ]),
                if (player.error != null) Padding(padding: const EdgeInsets.only(top: 7), child: Text(player.error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFA0B1), fontSize: 11, height: 1.5))),
              ]),
            ),
          );
        },
      );
}

class _ControlPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _ControlPill({required this.icon, required this.label, required this.active, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: active ? const Color(0xFF8DEBFF).withAlpha(30) : Colors.white.withAlpha(9),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: active ? const Color(0xFF8DEBFF) : _musicSoft, size: 15), const SizedBox(width: 4), Text(label, style: TextStyle(color: active ? const Color(0xFF8DEBFF) : _musicSoft, fontSize: 10, fontWeight: FontWeight.w800))])),
        ),
      );
}

class _MusicLyricsTab extends StatefulWidget {
  final MusicTrack track;
  final List<String> translations;
  final List<double> syncStarts;
  final int activeLine;
  final int activeWord;
  final int manualWordSyncCount;
  final bool showTranslation, karaoke, syncMode, translationBusy;
  final int translationDone;
  final String? translationError;
  final VoidCallback onToggleTranslation, onToggleKaraoke, onToggleSync, onTranslate, onImportLrc;
  final Future<void> Function(int) onTapLine;
  final Future<void> Function(int, int, String, double?) onTapWord;
  final Future<void> Function(int) onEditTranslation;
  const _MusicLyricsTab({
    required this.track,
    required this.translations,
    required this.syncStarts,
    required this.activeLine,
    required this.activeWord,
    required this.manualWordSyncCount,
    required this.showTranslation,
    required this.karaoke,
    required this.syncMode,
    required this.translationBusy,
    required this.translationDone,
    required this.translationError,
    required this.onToggleTranslation,
    required this.onToggleKaraoke,
    required this.onToggleSync,
    required this.onTranslate,
    required this.onImportLrc,
    required this.onTapLine,
    required this.onTapWord,
    required this.onEditTranslation,
  });

  @override
  State<_MusicLyricsTab> createState() => _MusicLyricsTabState();
}

class _MusicLyricsTabState extends State<_MusicLyricsTab> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  int _lastActive = -1;

  @override
  void didUpdateWidget(covariant _MusicLyricsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) _lastActive = -1;
    if (widget.activeLine >= 0 && widget.activeLine != _lastActive) {
      _lastActive = widget.activeLine;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[widget.activeLine]?.currentContext;
        if (ctx != null && mounted) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, alignment: 0.36);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final hasTranslations = widget.translations.any((e) => e.trim().isNotEmpty);
    final accent = _accentFor(track.colorSeed);
    final translationName = track.language == 'mixed' ? 'ترجمه متناسب با زبان هر خط' : track.translationLabel;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 7),
        child: Column(children: [
          Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
            _LyricsAction(
              icon: widget.showTranslation ? Icons.translate_rounded : Icons.translate,
              label: widget.showTranslation ? '$translationName • روشن' : 'نمایش $translationName',
              active: widget.showTranslation,
              onTap: widget.onToggleTranslation,
            ),
            _LyricsAction(icon: Icons.mic_external_on_rounded, label: 'کارائوکه', active: widget.karaoke, onTap: widget.onToggleKaraoke),
            _LyricsAction(icon: Icons.tune_rounded, label: widget.syncMode ? 'ثبت زمان: روشن' : 'تنظیم هم‌زمانی', active: widget.syncMode, onTap: widget.onToggleSync),
            _LyricsAction(
              icon: Icons.auto_awesome_rounded,
              label: widget.translationBusy ? 'در حال ترجمه…' : (hasTranslations ? 'تکمیل $translationName' : 'دریافت $translationName'),
              active: false,
              onTap: widget.translationBusy ? () {} : widget.onTranslate,
            ),
            _LyricsAction(icon: Icons.file_open_rounded, label: 'ورود فایل LRC', active: false, onTap: widget.onImportLrc),
          ]),
          if (widget.translationBusy) ...[
            const SizedBox(height: 7),
            ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: track.lyrics.isEmpty ? null : widget.translationDone / track.lyrics.length, minHeight: 4, backgroundColor: Colors.white.withAlpha(15), color: accent)),
            const SizedBox(height: 3),
            Text('${widget.translationDone} از ${track.lyrics.length} خط', style: const TextStyle(color: _musicSoft, fontSize: 10)),
          ],
          if (widget.translationError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.translationError!, style: const TextStyle(color: Color(0xFFFFB0BD), fontSize: 10.5))),
          if (widget.syncMode) Container(margin: const EdgeInsets.only(top: 7), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: accent.withAlpha(20), borderRadius: BorderRadius.circular(12), border: Border.all(color: accent.withAlpha(65))), child: const Text('برای هم‌زمانی واژه‌ای، هر کلمه را دقیقاً لحظه‌ی شروعش لمس کن؛ برای زمان خط، فضای خالی کارت را لمس کن.', textAlign: TextAlign.center, style: TextStyle(color: _musicInk, fontSize: 10.5, height: 1.5))),
          if (!widget.syncMode)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                track.hasVerifiedWordTiming
                    ? 'همگام‌سازی واژه‌به‌واژه تأیید شده • ${track.timedWords} واژه'
                    : (widget.manualWordSyncCount > 0
                        ? 'اصلاح دستی ذخیره‌شده • ${widget.manualWordSyncCount} واژه'
                        : 'زمان‌بندی واژه‌ای این آهنگ هنوز تأیید نشده؛ تا آماده‌شدن همگام‌سازی، فقط زمان خط‌ها نمایش داده می‌شود.'),
                style: TextStyle(
                  color: track.hasVerifiedWordTiming
                      ? const Color(0xFF62D6A8)
                      : (widget.manualWordSyncCount > 0 ? const Color(0xFFFFD58B) : _musicSoft.withAlpha(210)),
                  fontSize: 9.5,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          if (!hasTranslations) const Padding(padding: EdgeInsets.only(top: 4), child: Text('ترجمه با سرویس آنلاین ساخته می‌شود و هر خط قابل ویرایش است.', style: TextStyle(color: _musicSoft, fontSize: 9.5), textAlign: TextAlign.center)),
        ]),
      ),
      Expanded(
        child: ListView.builder(
          controller: _scroll,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          itemCount: track.lyrics.length,
          itemBuilder: (context, index) {
            final line = track.lyrics[index];
            final active = index == widget.activeLine;
            final previousSection = index > 0 ? track.lyrics[index - 1].section : '';
            final newSection = line.section.isNotEmpty && line.section != previousSection;
            final key = _keys.putIfAbsent(index, () => GlobalKey());
            final lineIsEnglish = track.isEnglish ||
                (track.language == 'mixed' && !RegExp(r'[\u0600-\u06FF]').hasMatch(line.text));
            final direction = lineIsEnglish ? TextDirection.ltr : TextDirection.rtl;
            final translationDirection = lineIsEnglish ? TextDirection.rtl : TextDirection.ltr;
            final translation = index < widget.translations.length ? widget.translations[index] : '';
            final displayWords = line.words.isNotEmpty
                ? line.words
                : [
                    for (final match in RegExp(r'\S+').allMatches(line.text))
                      MusicLyricWord(text: match.group(0)!),
                  ];
            return Column(children: [
              if (newSection) Padding(padding: const EdgeInsets.fromLTRB(5, 14, 5, 7), child: Row(children: [Expanded(child: Divider(color: accent.withAlpha(40))), Padding(padding: const EdgeInsets.symmetric(horizontal: 9), child: Text(line.section, style: TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.w900))), Expanded(child: Divider(color: accent.withAlpha(40)))])),
              Container(
                key: key,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: active ? LinearGradient(colors: [accent.withAlpha(48), accent.withAlpha(15)], begin: Alignment.topRight, end: Alignment.bottomLeft) : null,
                  color: active ? null : Colors.white.withAlpha(7),
                  border: Border.all(color: active ? accent.withAlpha(170) : Colors.white.withAlpha(13), width: active ? 1.2 : 0.8),
                  boxShadow: active ? [BoxShadow(color: accent.withAlpha(35), blurRadius: 16, spreadRadius: -5)] : null,
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => widget.onTapLine(index),
                  onLongPress: () => widget.onEditTranslation(index),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: widget.karaoke && active ? 17 : 11),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(top: 3), child: Icon(active ? Icons.volume_up_rounded : Icons.circle, color: active ? accent : Colors.white.withAlpha(40), size: active ? 17 : 5)),
                      const SizedBox(width: 9),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Directionality(
                          textDirection: direction,
                          child: Wrap(
                            alignment: lineIsEnglish ? WrapAlignment.start : WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (var wordIndex = 0; wordIndex < displayWords.length; wordIndex++)
                                Builder(builder: (context) {
                                  final token = displayWords[wordIndex];
                                  final wordActive = active && widget.activeWord == wordIndex;
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(5),
                                    onTap: () => widget.onTapWord(index, wordIndex, token.text, token.start),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 100),
                                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: wordActive ? accent.withAlpha(70) : Colors.transparent,
                                        borderRadius: BorderRadius.circular(5),
                                        border: wordActive ? Border(bottom: BorderSide(color: accent, width: 2)) : null,
                                      ),
                                      child: Text(
                                        '${token.text} ',
                                        textDirection: direction,
                                        style: TextStyle(
                                          color: wordActive
                                              ? Colors.white
                                              : (active ? const Color(0xFFEAF0FF) : const Color(0xFFDDE3F8)),
                                          fontSize: widget.karaoke && active ? 19 : 14,
                                          height: 1.65,
                                          fontWeight: wordActive || active ? FontWeight.w900 : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                            ],
                          ),
                        ),
                        if (widget.showTranslation && translation.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(translation, textDirection: translationDirection, textAlign: lineIsEnglish ? TextAlign.right : TextAlign.left, style: TextStyle(color: active ? accent.withAlpha(255) : _musicSoft, fontSize: 12, height: 1.55, fontWeight: FontWeight.w600)),
                        ] else if (widget.showTranslation && translation.isEmpty && index == widget.activeLine)
                          const Padding(padding: EdgeInsets.only(top: 4), child: Text('برای دیدن ترجمه، دکمه‌ی «ترجمه کامل» را بزن.', style: TextStyle(color: _musicSoft, fontSize: 10.5))),
                      ])),
                      if (active || translation.isNotEmpty) IconButton(visualDensity: VisualDensity.compact, tooltip: 'ویرایش ترجمه', onPressed: () => widget.onEditTranslation(index), icon: Icon(Icons.edit_note_rounded, size: 17, color: accent.withAlpha(220))),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}

class _LyricsAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _LyricsAction({required this.icon, required this.label, required this.active, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: active ? const Color(0xFF8DEBFF).withAlpha(28) : Colors.white.withAlpha(9),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: active ? const Color(0xFF8DEBFF) : _musicSoft, size: 14), const SizedBox(width: 5), Text(label, style: TextStyle(color: active ? const Color(0xFF8DEBFF) : _musicSoft, fontSize: 10, fontWeight: FontWeight.w800))])),
        ),
      );
}

List<String> _englishWords(MusicTrack track, List<String> translations) {
  final source = track.isEnglish
      ? track.lyrics.map((e) => e.text).join(' ')
      : (track.isPersian
          ? translations.join(' ')
          : '${track.lyrics.map((e) => e.text).join(' ')} ${translations.join(' ')}');
  if (source.trim().isEmpty) return const [];
  const stop = <String>{
    'the', 'and', 'you', 'your', 'youre', "you're", 'for', 'that', 'this',
    'with', 'when', 'what', 'where', 'from', 'have', 'has', 'had', 'are',
    'was', 'were', 'will', 'would', 'could', 'should', 'can', 'but', 'not',
    'all', 'its', "it's", 'into', 'only', 'just', 'like', 'than', 'then',
    'there', 'their', 'they', 'them', 'our', 'out', 'one', 'too', 'now',
    'how', 'why', 'who', 'she', 'her', 'him', 'his', 'been', 'being',
    'did', 'does', 'don', 'dont', "don't", 'isn', "isn't", 'won', "won't",
    'ooh', 'oh', 'yeah', 'mmm',
  };
  final seen = <String>{};
  final words = <String>[];
  for (final match in RegExp(r"[A-Za-z][A-Za-z'-]{2,}").allMatches(source)) {
    final word = match.group(0)!.toLowerCase().replaceAll(RegExp(r"['-]+$"), '');
    if (word.length < 4 || stop.contains(word) || !seen.add(word)) continue;
    words.add(word);
  }
  return words;
}

class _MusicVocabularyTab extends StatelessWidget {
  final MusicTrack track;
  final List<String> translations;
  final VoidCallback onTranslate;
  const _MusicVocabularyTab({required this.track, required this.translations, required this.onTranslate});

  @override
  Widget build(BuildContext context) {
    final words = _englishWords(track, translations);
    final saved = MusicProgress.savedWords();
    if (words.isEmpty) {
      return _EmptyLearningState(
        icon: Icons.auto_stories_rounded,
        title: 'واژگان این آهنگ',
        message: track.isEnglish ? 'از متن آهنگ هنوز واژه‌ی قابل استخراجی پیدا نشد.' : 'برای استخراج واژگان انگلیسی از آهنگ فارسی، ابتدا ترجمه‌ی انگلیسی متن را دریافت کن.',
        actionLabel: 'دریافت ترجمه',
        onAction: onTranslate,
      );
    }
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(13, 4, 13, 24),
      itemCount: words.length,
      itemBuilder: (context, index) {
        final word = words[index];
        final meaning = saved[word] ?? Vocab.lookup(word) ?? '';
        return Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Material(
            color: Colors.white.withAlpha(8),
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => _showMusicWord(context, word, meaning, sourceLanguage: 'en', targetLanguage: 'fa'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  Container(width: 32, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFF8DEBFF).withAlpha(22), borderRadius: BorderRadius.circular(10)), child: Text('${index + 1}', style: const TextStyle(color: Color(0xFF8DEBFF), fontWeight: FontWeight.w900, fontSize: 11))),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(word, textDirection: TextDirection.ltr, style: const TextStyle(color: _musicInk, fontSize: 14, fontWeight: FontWeight.w900)),
                    if (meaning.isNotEmpty) Text(meaning, style: const TextStyle(color: _musicSoft, fontSize: 11.5, height: 1.5)) else const Text('برای معنی لمس کن', style: TextStyle(color: _musicSoft, fontSize: 10.5)),
                  ])),
                  IconButton(onPressed: () => Voice.sayIn(word, language: 'en'), tooltip: 'تلفظ', icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF8DEBFF), size: 19)),
                  if (saved.containsKey(word)) const Icon(Icons.bookmark_rounded, color: Color(0xFFFFD58B), size: 17),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> _showMusicWord(
  BuildContext context,
  String word,
  String knownMeaning, {
  MusicTrack? track,
  String sourceLanguage = 'en',
  String targetLanguage = 'fa',
  String contextLine = '',
  double? startAt,
  Future<void> Function()? onPlay,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF11172C),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    isScrollControlled: true,
    builder: (ctx) => _MusicWordSheet(
      word: word,
      initialMeaning: knownMeaning,
      track: track,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      contextLine: contextLine,
      startAt: startAt,
      onPlay: onPlay,
    ),
  );
}

class _MusicWordSheet extends StatefulWidget {
  final String word;
  final String initialMeaning;
  final MusicTrack? track;
  final String sourceLanguage;
  final String targetLanguage;
  final String contextLine;
  final double? startAt;
  final Future<void> Function()? onPlay;

  const _MusicWordSheet({
    required this.word,
    required this.initialMeaning,
    this.track,
    this.sourceLanguage = 'en',
    this.targetLanguage = 'fa',
    this.contextLine = '',
    this.startAt,
    this.onPlay,
  });

  @override
  State<_MusicWordSheet> createState() => _MusicWordSheetState();
}

class _MusicWordSheetState extends State<_MusicWordSheet> {
  late String meaning = widget.initialMeaning;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (meaning.trim().isEmpty) {
      busy = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _translate();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sourceIsEnglish = widget.sourceLanguage.toLowerCase().startsWith('en');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white.withAlpha(55), borderRadius: BorderRadius.circular(4)))),
          const SizedBox(height: 18),
          Text(
            widget.word,
            textDirection: sourceIsEnglish ? TextDirection.ltr : TextDirection.rtl,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _musicInk, fontSize: 26, fontWeight: FontWeight.w900),
          ),
          if (widget.contextLine.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              widget.contextLine,
              textDirection: sourceIsEnglish ? TextDirection.ltr : TextDirection.rtl,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _musicSoft, fontSize: 12, height: 1.7),
            ),
          ],
          if (widget.startAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                'زمان در آهنگ: ${_formatTime(Duration(milliseconds: (widget.startAt! * 1000).round()))}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: _musicSoft, fontSize: 10),
              ),
            ),
          const SizedBox(height: 10),
          if (meaning.isNotEmpty)
            Text(
              meaning,
              textDirection: widget.targetLanguage == 'fa' ? TextDirection.rtl : TextDirection.ltr,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF8DEBFF), fontSize: 17, fontWeight: FontWeight.w800),
            )
          else
            Text(
              busy ? 'در حال دریافت معنی…' : 'معنی این واژه هنوز ذخیره نشده است.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _musicSoft, fontSize: 12),
            ),
          const SizedBox(height: 15),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => Voice.sayIn(widget.word, language: widget.sourceLanguage),
                icon: const Icon(Icons.volume_up_rounded),
                label: const Text('تلفظ واژه'),
              ),
              if (widget.onPlay != null)
                OutlinedButton.icon(
                  onPressed: () async {
                    await widget.onPlay!.call();
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('شنیدن از این واژه'),
                ),
              if (meaning.isEmpty)
                FilledButton.tonal(
                  onPressed: busy ? null : _translate,
                  child: Text(busy ? 'صبر کن…' : 'ترجمه واژه'),
                ),
              if (meaning.isNotEmpty) ...[
                OutlinedButton.icon(
                  onPressed: _editMeaning,
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('اصلاح معنی'),
                ),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.bookmark_add_rounded),
                  label: const Text('ذخیره در صندوقچه'),
                ),
              ],
            ],
          ),
        ]),
      ),
    );
  }

  Future<void> _translate() async {
    setState(() => busy = true);
    try {
      final cached = widget.track == null
          ? null
          : MusicProgress.wordMeaning(widget.track!, widget.word, sourceLanguage: widget.sourceLanguage);
      meaning = cached ??
          await MusicTranslationService.translateText(
            widget.word,
            source: widget.sourceLanguage,
            target: widget.targetLanguage,
          );
      if (widget.track != null && meaning.trim().isNotEmpty) {
        await MusicProgress.saveWordMeaning(
          widget.track!,
          widget.word,
          meaning,
          sourceLanguage: widget.sourceLanguage,
        );
      }
    } catch (_) {
      meaning = '';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _editMeaning() async {
    final controller = TextEditingController(text: meaning);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151B32),
        title: const Text('اصلاح معنی واژه', style: TextStyle(color: _musicInk)),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
          textDirection: widget.targetLanguage == 'fa' ? TextDirection.rtl : TextDirection.ltr,
          textAlign: widget.targetLanguage == 'fa' ? TextAlign.right : TextAlign.left,
          style: const TextStyle(color: _musicInk),
          decoration: const InputDecoration(hintText: 'معنی دقیق‌تر را بنویس…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('لغو')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('ذخیره')),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.isEmpty) return;
    setState(() => meaning = value);
    if (widget.track != null) {
      await MusicProgress.saveWordMeaning(
        widget.track!,
        widget.word,
        meaning,
        sourceLanguage: widget.sourceLanguage,
      );
    }
  }

  Future<void> _save() async {
    await MusicProgress.saveWord(widget.word, meaning);
    if (mounted) {
      toast(context, 'به صندوقچه‌ی واژگان موسیقی اضافه شد.');
      Navigator.pop(context);
    }
  }
}

const _musicPhrases = <(String, String)>[
  ('let go', 'رها کردن؛ دست کشیدن'),
  ('hold on', 'صبر کردن؛ محکم نگه داشتن'),
  ('come home', 'به خانه برگشتن'),
  ('fall in love', 'عاشق شدن'),
  ('lose control', 'کنترل را از دست دادن'),
  ('wake up', 'از خواب بیدار شدن'),
  ('give up', 'تسلیم شدن؛ دست کشیدن'),
  ('turn around', 'اوضاع را برگرداندن؛ چرخیدن'),
  ('used up', 'تمام‌شده؛ مصرف‌شده'),
  ('take control', 'کنترل را به دست گرفتن'),
  ('make it through', 'از پس چیزی برآمدن'),
  ('look after', 'مراقبت کردن'),
  ('look for', 'دنبال چیزی گشتن'),
  ('fade into', 'در چیزی محو شدن'),
  ('come around', 'از راه رسیدن؛ تغییر نظر دادن'),
  ('stay alive', 'زنده ماندن'),
  ('close your eyes', 'چشم‌هایت را بستن'),
  ('keep moving', 'به حرکت ادامه دادن'),
  ('make memories', 'خاطره ساختن'),
  ('take my hand', 'دستم را گرفتن'),
];

class _MusicPhrasesTab extends StatelessWidget {
  final MusicTrack track;
  final List<String> translations;
  const _MusicPhrasesTab({required this.track, required this.translations});
  @override
  Widget build(BuildContext context) {
    final text = '${track.lyrics.map((e) => e.text).join(' ')} ${translations.join(' ')}'.toLowerCase();
    final phrases = _musicPhrases.where((p) => text.contains(p.$1)).toList();
    if (phrases.isEmpty) {
      return const _EmptyLearningState(
        icon: Icons.auto_awesome_rounded,
        title: 'عبارت مستقیمی پیدا نشد',
        message: 'به‌جای نمایش عبارت‌های نامرتبط، فقط عبارت‌هایی را نشان می‌دهیم که واقعاً در متن همین آهنگ وجود دارند. ترجمه‌ی متن را دریافت کن یا آهنگ دیگری را انتخاب کن.',
      );
    }
    return ListView(padding: const EdgeInsets.fromLTRB(13, 6, 13, 24), children: [
      const Text('عبارت‌های طبیعی و کاربردی', style: TextStyle(color: _musicInk, fontSize: 15, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5),
      const Text('عبارت‌هایی که در متن این آهنگ پیدا شده‌اند یا برای تمرین شنیداری پیشنهاد می‌شوند.', style: TextStyle(color: _musicSoft, fontSize: 11, height: 1.5)),
      const SizedBox(height: 12),
      for (var i = 0; i < phrases.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(color: Colors.white.withAlpha(8), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF8DEBFF).withAlpha(28))),
            child: Row(children: [
              const Icon(Icons.auto_awesome_rounded, color: Color(0xFF8DEBFF), size: 17),
              const SizedBox(width: 9),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(phrases[i].$1, textDirection: TextDirection.ltr, style: const TextStyle(color: _musicInk, fontWeight: FontWeight.w900, fontSize: 13)),
                const SizedBox(height: 3),
                Text(phrases[i].$2, style: const TextStyle(color: _musicSoft, fontSize: 11.5)),
              ])),
              IconButton(onPressed: () => Voice.sayIn(phrases[i].$1, language: 'en'), tooltip: 'شنیدن عبارت', icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF8DEBFF), size: 19)),
            ]),
          ),
        ),
    ]);
  }
}

class _MusicGrammarTab extends StatelessWidget {
  final MusicTrack track;
  final List<String> translations;
  const _MusicGrammarTab({required this.track, required this.translations});

  @override
  Widget build(BuildContext context) {
    final text = '${track.lyrics.map((e) => e.text).join(' ')} ${translations.join(' ')}';
    final points = <({String title, String formula, String explanation, RegExp pattern})>[
      (title: 'حال ساده • Present Simple', formula: 'subject + base verb', explanation: 'برای عادت‌ها، واقعیت‌ها و احساساتی که در زمان حال بیان می‌شوند.', pattern: RegExp(r'\b(I|you|we|they)\s+(love|know|need|want|feel|see|keep)\b', caseSensitive: false)),
      (title: 'گذشته ساده • Past Simple', formula: 'subject + past verb', explanation: 'برای اتفاقی که در گذشته رخ داده و تمام شده است.', pattern: RegExp(r'\b(I|we|you|he|she)\s+(found|made|brought|said|went|knew|saw|took|felt)\b', caseSensitive: false)),
      (title: 'حال کامل • Present Perfect', formula: 'have / has + past participle', explanation: 'برای تجربه یا اثری که از گذشته تا اکنون ارتباط دارد.', pattern: RegExp(r"\b(I've|we've|you've|they've|have|has)\s+\w+", caseSensitive: false)),
      (title: 'افعال وجهی • Modal Verbs', formula: 'can / could / will / would + verb', explanation: 'برای توانایی، احتمال، درخواست، قول یا تصمیم استفاده می‌شوند.', pattern: RegExp(r"\b(can|could|will|would|should|must|won't)\s+\w+", caseSensitive: false)),
      (title: 'جمله شرطی • If Clause', formula: 'if + condition, result', explanation: 'برای بیان شرط و نتیجه‌ی وابسته به آن.', pattern: RegExp(r'\bif\s+[^,.!?]+', caseSensitive: false)),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(13, 6, 13, 24), children: [
      const Text('گرامر در متن موسیقی', style: TextStyle(color: _musicInk, fontSize: 15, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5),
      const Text('ساختارهای زیر را در متن آهنگ پیدا کن؛ مثال‌ها از خود متن انتخاب می‌شوند.', style: TextStyle(color: _musicSoft, fontSize: 11, height: 1.5)),
      const SizedBox(height: 12),
      if (!points.any((p) => p.pattern.hasMatch(text)))
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white.withAlpha(7), borderRadius: BorderRadius.circular(15)),
          child: const Text('در متن فعلی نمونه‌ی مطمئنی از الگوهای گرامری آماده پیدا نشد؛ برای جلوگیری از مثال ساختگی، این بخش خالی مانده است.', style: TextStyle(color: _musicSoft, fontSize: 12, height: 1.8)),
        ),
      for (final p in points)
        if (p.pattern.hasMatch(text))
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white.withAlpha(8), borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFF9B8CFF).withAlpha(45))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.title, style: const TextStyle(color: _musicInk, fontWeight: FontWeight.w900, fontSize: 13)),
                const SizedBox(height: 5),
                Text(p.formula, textDirection: TextDirection.ltr, style: const TextStyle(color: Color(0xFFB6A8FF), fontWeight: FontWeight.w800, fontSize: 11)),
                const SizedBox(height: 6),
                Text(p.explanation, style: const TextStyle(color: _musicSoft, fontSize: 11.5, height: 1.6)),
                const SizedBox(height: 6),
                Text('نمونه: ${p.pattern.firstMatch(text)?.group(0) ?? ''}', textDirection: TextDirection.ltr, style: const TextStyle(color: Color(0xFF8DEBFF), fontSize: 11.5, fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
      if (!points.any((p) => p.pattern.hasMatch(text)))
        const _EmptyLearningState(icon: Icons.school_rounded, title: 'گرامر این آهنگ', message: 'برای استخراج ساختارهای انگلیسی، ترجمه‌ی متن را دریافت کن.', actionLabel: null),
    ]);
  }
}

class _MusicPracticeTab extends StatefulWidget {
  final MusicTrack track;
  final List<String> translations;
  final VoidCallback onTranslate;
  final VoidCallback onPauseMusic;
  const _MusicPracticeTab({required this.track, required this.translations, required this.onTranslate, required this.onPauseMusic});
  @override
  State<_MusicPracticeTab> createState() => _MusicPracticeTabState();
}

class _MusicPracticeTabState extends State<_MusicPracticeTab> {
  int round = 0;
  int? selected;
  late List<String> lines;
  late String questionLine;
  late String answer;
  late List<String> options;
  bool finished = false;
  bool listening = false;
  String transcript = '';
  String? speechError;

  @override
  void initState() {
    super.initState();
    _newQuestion();
  }

  @override
  void didUpdateWidget(covariant _MusicPracticeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id || oldWidget.translations != widget.translations) {
      round = 0;
      selected = null;
      finished = false;
      transcript = '';
      speechError = null;
      listening = false;
      _newQuestion();
    }
  }

  void _newQuestion() {
    final source = widget.track.isEnglish ? widget.track.lyrics.map((e) => e.text).toList() : widget.translations.where((e) => e.trim().isNotEmpty).toList();
    lines = source.where((line) => RegExp(r'[A-Za-z]').hasMatch(line) && RegExp(r'\b[A-Za-z]{4,}\b').allMatches(line).length >= 3).toList();
    if (lines.isEmpty) {
      questionLine = '';
      answer = '';
      options = const [];
      return;
    }
    final random = Random(widget.track.colorSeed * 97 + round * 11 + lines.length);
    final line = lines[random.nextInt(lines.length)];
    questionLine = line;
    final words = RegExp(r"[A-Za-z][A-Za-z'-]{3,}").allMatches(line).map((m) => m.group(0)!).toList();
    answer = words[random.nextInt(words.length)];
    final pool = words.where((w) => w.toLowerCase() != answer.toLowerCase()).toSet().toList()..shuffle(random);
    options = [answer, ...pool.take(3)]..shuffle(random);
  }

  void _pick(int index) {
    if (selected != null || finished) return;
    setState(() => selected = index);
    if (options[index].toLowerCase() == answer.toLowerCase()) Store.addXp(3, skill: 'listening');
  }

  void _next() {
    setState(() {
      round++;
      selected = null;
      if (round >= 5) {
        finished = true;
        Store.addXp(5, skill: 'listening');
      } else {
        _newQuestion();
      }
    });
  }

  Future<void> _toggleShadowing() async {
    if (listening) {
      await Voice.stopListening();
      if (mounted) setState(() => listening = false);
      return;
    }
    widget.onPauseMusic();
    setState(() {
      listening = true;
      transcript = '';
      speechError = null;
    });
    final ok = await Voice.listen((words, isFinal) {
      if (!mounted) return;
      setState(() {
        transcript = words;
        if (isFinal) listening = false;
      });
    }, listenFor: const Duration(seconds: 15), pauseFor: const Duration(seconds: 3));
    if (!ok && mounted) {
      setState(() {
        listening = false;
        speechError = Voice.lastError.isEmpty ? 'میکروفون یا تشخیص گفتار در دسترس نیست.' : Voice.lastError;
      });
    }
  }

  int get shadowingScore {
    if (transcript.trim().isEmpty || questionLine.trim().isEmpty) return 0;
    final expected = RegExp(r'[a-z]+').allMatches(questionLine.toLowerCase()).map((m) => m.group(0)!).toSet();
    final heard = RegExp(r'[a-z]+').allMatches(transcript.toLowerCase()).map((m) => m.group(0)!).toSet();
    if (expected.isEmpty) return 0;
    return (expected.intersection(heard).length * 100 / expected.length).round();
  }

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) {
      return _EmptyLearningState(icon: Icons.hearing_rounded, title: 'آزمایش شنیداری', message: widget.track.isEnglish ? 'برای این آهنگ جمله‌ی مناسبی جهت تمرین پیدا نشد.' : 'ابتدا ترجمه‌ی انگلیسی متن آهنگ را دریافت کن تا تمرین شنیداری ساخته شود.', actionLabel: 'دریافت ترجمه', onAction: widget.onTranslate);
    }
    if (finished) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD58B), size: 54),
        const SizedBox(height: 10),
        const Text('مأموریت شنیداری کامل شد!', style: TextStyle(color: _musicInk, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        const Text('۵ سؤال را پشت سر گذاشتی و ۵ XP جایزه گرفتی.', style: TextStyle(color: _musicSoft, fontSize: 12)),
        const SizedBox(height: 14),
        FilledButton.tonal(onPressed: () => setState(() { round = 0; finished = false; selected = null; _newQuestion(); }), child: const Text('شروع دوباره')),
      ])));
    }
    final right = selected != null && options[selected!] == answer;
    final displayLine = questionLine.replaceFirst(RegExp(RegExp.escape(answer), caseSensitive: false), '________');
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Row(children: [
        const Expanded(child: Text('Word Hunt • شکار واژه', style: TextStyle(color: _musicInk, fontWeight: FontWeight.w900, fontSize: 15))),
        Text('مرحله ${round + 1} از ۵', style: const TextStyle(color: _musicSoft, fontSize: 11, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 8),
      ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: (round + (selected == null ? 0 : 1)) / 5, minHeight: 5, backgroundColor: Colors.white.withAlpha(16), color: const Color(0xFF8DEBFF))),
      const SizedBox(height: 20),
      Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: Colors.white.withAlpha(10), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF8DEBFF).withAlpha(55))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('جای خالی را با کلمه‌ی درست پر کن', style: TextStyle(color: _musicSoft, fontSize: 11)),
        const SizedBox(height: 10),
        Text(displayLine, textDirection: TextDirection.ltr, style: const TextStyle(color: _musicInk, fontSize: 16, height: 1.8, fontWeight: FontWeight.w800)),
      ])),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF8B5CF6).withAlpha(18), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF9B8CFF).withAlpha(65))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.mic_rounded, color: Color(0xFFB6A8FF), size: 18),
            const SizedBox(width: 7),
            const Expanded(child: Text('Shadowing Studio • سایه‌خوانی', style: TextStyle(color: _musicInk, fontWeight: FontWeight.w900, fontSize: 12.5))),
            if (transcript.isNotEmpty) Text('$shadowingScore٪', style: const TextStyle(color: Color(0xFF8DEBFF), fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 8),
          Text(questionLine, textDirection: TextDirection.ltr, style: const TextStyle(color: _musicInk, fontSize: 13, height: 1.65, fontWeight: FontWeight.w700)),
          const SizedBox(height: 9),
          Wrap(spacing: 7, runSpacing: 7, children: [
            OutlinedButton.icon(onPressed: () => Voice.sayIn(questionLine, language: 'en'), icon: const Icon(Icons.volume_up_rounded, size: 16), label: const Text('شنیدن جمله')),
            FilledButton.tonalIcon(onPressed: _toggleShadowing, icon: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, size: 16), label: Text(listening ? 'توقف ضبط' : 'تکرار با صدای من')),
          ]),
          if (transcript.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('تشخیص گفتار: $transcript', style: const TextStyle(color: _musicSoft, fontSize: 11, height: 1.5))),
          if (speechError != null) Padding(padding: const EdgeInsets.only(top: 7), child: Text(speechError!, style: const TextStyle(color: Color(0xFFFFB0BD), fontSize: 10.5))),
          const Padding(padding: EdgeInsets.only(top: 5), child: Text('امتیاز بر اساس هم‌پوشانی واژه‌های تشخیص‌داده‌شده است؛ نمره‌ی آوایی تخصصی نیست.', style: TextStyle(color: _musicSoft, fontSize: 9.5, height: 1.4))),
        ]),
      ),
      const SizedBox(height: 16),
      for (var i = 0; i < options.length; i++)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: Material(
          color: selected == null ? Colors.white.withAlpha(9) : (options[i] == answer ? const Color(0xFF1A765E).withAlpha(100) : (selected == i ? const Color(0xFF8E314B).withAlpha(100) : Colors.white.withAlpha(8))),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(borderRadius: BorderRadius.circular(14), onTap: () => _pick(i), child: Padding(padding: const EdgeInsets.all(13), child: Text(options[i], textDirection: TextDirection.ltr, style: const TextStyle(color: _musicInk, fontWeight: FontWeight.w800)))),
        )),
      if (selected != null) ...[
        const SizedBox(height: 5),
        Text(right ? 'درست بود! +۳ XP ✨' : 'پاسخ درست: $answer', textDirection: TextDirection.ltr, style: TextStyle(color: right ? const Color(0xFF70E3B4) : const Color(0xFFFFB0BD), fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _next, icon: const Icon(Icons.arrow_forward_rounded), label: Text(round == 4 ? 'پایان مأموریت' : 'سؤال بعدی')),
      ],
    ]);
  }
}

class _EmptyLearningState extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _EmptyLearningState({required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: const Color(0xFF8DEBFF), size: 42),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(color: _musicInk, fontSize: 15, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _musicSoft, fontSize: 11.5, height: 1.7)),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 12),
          FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ])));
}

class _MusicSkyPainter extends CustomPainter {
  final int seed;
  const _MusicSkyPainter({this.seed = 1});
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(size.width * 0.7, size.height), const [Color(0xFF07091B), Color(0xFF090D21), Color(0xFF03050D)], const [0, 0.55, 1]));
    final random = Random(seed * 71 + 19);
    final nebula = Paint()..blendMode = BlendMode.screen;
    for (var i = 0; i < 8; i++) {
      final c = Offset(random.nextDouble() * size.width, random.nextDouble() * size.height);
      final r = (min(size.width, size.height) * (0.16 + random.nextDouble() * 0.24)).toDouble();
      final color = _musicColors[random.nextInt(_musicColors.length)];
      nebula.shader = ui.Gradient.radial(c, r, [color.withAlpha(22), color.withAlpha(8), color.withAlpha(0)], const [0, 0.55, 1]);
      canvas.drawCircle(c, r, nebula);
    }
    final star = Paint();
    for (var i = 0; i < 240; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final radius = 0.35 + random.nextDouble() * 1.15;
      star.color = Colors.white.withAlpha(45 + random.nextInt(190));
      canvas.drawCircle(Offset(x, y), radius, star);
    }
    final path = Path();
    for (var i = 0; i <= 80; i++) {
      final x = size.width * i / 80;
      final y = size.height * 0.42 + sin(i * 0.14 + seed) * size.height * 0.045 + cos(i * 0.05) * size.height * 0.03;
      if (i == 0) path.moveTo(x, y); else path.lineTo(x, y);
    }
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0xFF8DEBFF).withAlpha(25));
  }

  @override
  bool shouldRepaint(covariant _MusicSkyPainter old) => old.seed != seed;
}

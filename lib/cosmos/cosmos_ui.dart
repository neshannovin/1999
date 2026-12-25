import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/store.dart';
import '../core/voice.dart';
import '../ui/common.dart';
import 'cosmos_data.dart';
import 'cosmos_render.dart';

// =====================================================================
//  Cosmos views – Shavix 4.2
//   CosmosExplorer  «اطلس کیهان»: living orrery of the solar system +
//                   catalogue of stars, moons, nebulae, a galaxy, a black
//                   hole and exoplanets; cosmic passport with stamps
//   BodyPage        immersive 3-D world: drag to spin (with inertia),
//                   pinch / double-tap to zoom, real facts, wonders, the
//                   story of the name, English words (with voice)
//   CosmosHomeCard  tonight's real Moon + an English word from your world
//   The learning galaxy (every app section = a body) is galaxy_map.dart.
// =====================================================================

const _ink = Color(0xFFF1F0FF);
const _soft = Color(0xFFB9B8D8);
const _glassBg = Color(0xC70A0C1C);

/// Warp jump into a world: short (380 ms) and skippable with a tap.
Route<T> warpRoute<T>(Widget page, {Color tint = const Color(0xFFBFD8FF)}) => SkippableRoute<T>(
      duration: const Duration(milliseconds: 380),
      reverse: const Duration(milliseconds: 200),
      page: page,
      transitions: (context, a, child) => AnimatedBuilder(
        animation: a,
        child: child,
        builder: (context, child) {
          final v = a.value;
          final rev = a.status == AnimationStatus.reverse;
          final op = rev ? v : ((v - 0.45) / 0.55).clamp(0.0, 1.0);
          return Stack(fit: StackFit.expand, children: [
            Opacity(opacity: op, child: Transform.scale(scale: 0.94 + 0.06 * op, child: child)),
            if (!rev && v < 1) IgnorePointer(child: CustomPaint(painter: WarpPainter(v, tint: tint))),
          ]);
        },
      ),
    );

void openBody(BuildContext context, Body b) {
  HapticFeedback.lightImpact();
  Navigator.of(context).push(warpRoute(BodyPage(body: b), tint: b.accent));
}

class _Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  const _Glass({required this.child, this.padding = const EdgeInsets.all(16), this.accent});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: padding,
        decoration: BoxDecoration(
          color: _glassBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: (accent ?? Colors.white).withAlpha(accent == null ? 26 : 90), width: 1.2),
          boxShadow: [BoxShadow(color: (accent ?? const Color(0xFF6E7BFF)).withAlpha(50), blurRadius: 26, spreadRadius: -6, offset: const Offset(0, 10))],
        ),
        child: child,
      );
}

class _Title extends StatelessWidget {
  final String emoji, text;
  const _Title(this.emoji, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 16))),
        ]),
      );
}

class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  final VoidCallback? onTap;
  const _Chip(this.text, {this.color = const Color(0xFF8FA8FF), this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: color.withAlpha(40), borderRadius: BorderRadius.circular(30), border: Border.all(color: color.withAlpha(120))),
          child: Text(text, style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ),
      );
}

// ------------------------------------------------------------- live views
class CosmicSky extends StatefulWidget {
  final Color tint;
  const CosmicSky({super.key, this.tint = const Color(0xFF3B4BFF)});
  @override
  State<CosmicSky> createState() => _CosmicSkyState();
}

class _CosmicSkyState extends State<CosmicSky> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();
  final watch = Stopwatch()..start();
  static final stars = Sky.make(300, 91);
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([ctrl, CosmoTex.ready]),
          builder: (_, __) => CustomPaint(painter: _SkyPainter(stars, watch.elapsedMilliseconds / 1000.0, widget.tint), size: Size.infinite),
        ),
      );
}

class _SkyPainter extends CustomPainter {
  final List<SkyStar> stars;
  final double t;
  final Color tint;
  _SkyPainter(this.stars, this.t, this.tint);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF020309));
    final c = Offset(size.width * 0.5, size.height * 0.3);
    canvas.drawCircle(c, size.longestSide * 0.8, Paint()..shader = ui.Gradient.radial(c, size.longestSide * 0.8, [tint.withAlpha(40), tint.withAlpha(0)]));
    Sky.milkyWay(canvas, size, t, opacity: 0.7);
    Sky.paint(canvas, size, stars, t, drift: 0.5);
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => true;
}

/// A live, optionally interactive 3-D view of a body.
class BodyView extends StatefulWidget {
  final Body body;
  final bool interactive;
  final Alignment align;
  final double size; // radius as a fraction of the shortest side
  final bool animate;
  final double? moonPhase;
  const BodyView({super.key, required this.body, this.interactive = false, this.align = Alignment.center, this.size = 0.32, this.animate = true, this.moonPhase});
  @override
  State<BodyView> createState() => _BodyViewState();
}

class _BodyViewState extends State<BodyView> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 30));
  final watch = Stopwatch()..start();
  double spin = 0, vel = 0, zoom = 1, baseZoom = 1;
  int lastMs = 0;

  @override
  void initState() {
    super.initState();
    ctrl.addListener(_tick);
    if (widget.animate) ctrl.repeat();
    CosmoTex.prewarm([widget.body]);
  }

  void _tick() {
    final ms = watch.elapsedMilliseconds;
    final dt = (ms - lastMs) / 1000.0;
    lastMs = ms;
    if (vel.abs() > 0.002 && dt > 0 && dt < 0.5) {
      spin += vel * dt;
      vel *= pow(0.15, dt).toDouble();
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([ctrl, CosmoTex.ready]),
        builder: (_, __) => CustomPaint(
          painter: _BodyPainter(widget.body, widget.animate ? watch.elapsedMilliseconds / 1000.0 : 12.0, spin, zoom, widget.size, widget.align, widget.moonPhase),
          size: Size.infinite,
        ),
      ),
    );
    if (!widget.interactive) return view;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (_) {
        baseZoom = zoom;
        vel = 0;
      },
      onScaleUpdate: (d) {
        if (d.pointerCount > 1) {
          zoom = (baseZoom * d.scale).clamp(0.6, 2.4);
        } else {
          spin += d.focalPointDelta.dx / 110;
        }
      },
      onScaleEnd: (d) => vel = d.velocity.pixelsPerSecond.dx / 110,
      onDoubleTap: () => zoom = zoom > 1.25 ? 1.0 : 1.7,
      child: view,
    );
  }
}

class _BodyPainter extends CustomPainter {
  final Body body;
  final double t, spin, zoom, k;
  final Alignment align;
  final double? phase;
  _BodyPainter(this.body, this.t, this.spin, this.zoom, this.k, this.align, this.phase);

  static double radiusFor(Body b, double m, double k) {
    switch (b.kind) {
      case BodyKind.star:
        return m * k * (b.id == 'sun' ? 0.55 : 0.32);
      case BodyKind.nebula:
        return m * k * 1.5;
      case BodyKind.galaxy:
        return m * k * 1.6;
      case BodyKind.blackHole:
        return m * k * 0.38;
      default:
        return m * k * (b.look.rings ? 0.56 : 1.0);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final m = min(size.width, size.height);
    if (m <= 0) return;
    final c = align.alongSize(size);
    final r = radiusFor(body, m, k) * zoom;
    CosmoPaint.body(canvas, body, c, r, t, spin: spin, moonPhase: phase, detail: r > 40);
  }

  @override
  bool shouldRepaint(covariant _BodyPainter old) => true;
}

/// Cheap, non-animated thumbnail (repaints only when a texture arrives).
class BodyThumb extends StatelessWidget {
  final Body body;
  final double size;
  const BodyThumb(this.body, {super.key, this.size = 84});
  @override
  Widget build(BuildContext context) {
    CosmoTex.prewarm([body]);
    return SizedBox(
      width: size,
      height: size,
      child: ValueListenableBuilder<int>(
        valueListenable: CosmoTex.ready,
        builder: (_, __, ___) => CustomPaint(painter: _BodyPainter(body, 8.0 + body.look.seed, 0, 1, 0.36, Alignment.center, body.id == 'moon' ? Cosmos.moonPhase() : null)),
      ),
    );
  }
}

// ------------------------------------------------------------- explorer
class CosmosExplorer extends StatefulWidget with FullWidthPage {
  const CosmosExplorer({super.key});
  @override
  State<CosmosExplorer> createState() => _CosmosExplorerState();
}

class _CosmosExplorerState extends State<CosmosExplorer> {
  @override
  void initState() {
    super.initState();
    CosmoTex.prewarm(Cosmos.bodies.where((b) => b.orbitAu > 0 || b.id == 'sun'));
  }

  @override
  Widget build(BuildContext context) {
    final groups = <(String, List<Body>)>[
      ('منظومه شمسی', Cosmos.bodies.where((b) => b.orbitAu > 0 || b.id == 'sun').toList()),
      ('قمرها', Cosmos.bodies.where((b) => b.kind == BodyKind.moon).toList()),
      ('ستارگان', Cosmos.bodies.where((b) => b.kind == BodyKind.star && b.id != 'sun').toList()),
      ('ژرفای کیهان', Cosmos.bodies.where((b) => b.kind == BodyKind.nebula || b.kind == BodyKind.galaxy || b.kind == BodyKind.blackHole || b.kind == BodyKind.exoplanet).toList()),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          const Positioned.fill(child: CosmicSky(tint: Color(0xFF2A3BAA))),
          SafeArea(
            child: ValueListenableBuilder<int>(
              valueListenable: Cosmos.changed,
              builder: (context, _, __) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 40), children: [
                    Row(children: [
                      IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_forward_rounded, color: _ink)),
                      const Expanded(child: Text('کاوشگر کیهان', style: TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w900))),
                    ]),
                    _Glass(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          const Text('🛂', style: TextStyle(fontSize: 22)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text('گذرنامه کیهانی: ${Cosmos.faNum(Cosmos.visited.length)} از ${Cosmos.faNum(Cosmos.bodies.length)} جهان',
                                  style: const TextStyle(color: _ink, fontWeight: FontWeight.w900))),
                          if (Cosmos.visited.length >= Cosmos.bodies.length) const Text('🏆 کاشف کیهان', style: TextStyle(color: Color(0xFFFFD166), fontWeight: FontWeight.w900)),
                        ]),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                              value: Cosmos.visited.length / Cosmos.bodies.length, minHeight: 8, backgroundColor: Colors.white12, color: Cosmos.bodyNow.accent),
                        ),
                        const SizedBox(height: 6),
                        const Text('به هر جهان که سفر کنی، مهرش در گذرنامه‌ات می‌خورد.', style: TextStyle(color: _soft, fontSize: 11.5)),
                      ]),
                    ),
                    const _Title('🪐', 'منظومه شمسی زنده (روی هر سیاره بزن)'),
                    SizedBox(height: 300, child: _Orrery(onPick: (b) => openBody(context, b))),
                    for (final g in groups) ...[
                      _Title(g.$1 == 'منظومه شمسی' ? '☀️' : (g.$1 == 'قمرها' ? '🌙' : (g.$1 == 'ستارگان' ? '✨' : '🌌')), g.$1),
                      LayoutBuilder(builder: (context, cons) {
                        final cols = max(2, (cons.maxWidth / 170).floor());
                        return GridView.count(
                          crossAxisCount: cols,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.82,
                          children: [for (final b in g.$2) _BodyCard(b)],
                        );
                      }),
                      const SizedBox(height: 10),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _BodyCard extends StatelessWidget {
  final Body b;
  const _BodyCard(this.b);
  @override
  Widget build(BuildContext context) {
    final seen = Cosmos.visited.contains(b.id);
    final cur = Cosmos.current.value == b.id;
    return GestureDetector(
      onTap: () => openBody(context, b),
      child: Container(
        decoration: BoxDecoration(
          color: _glassBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cur ? b.accent : b.accent.withAlpha(70), width: cur ? 2 : 1),
          boxShadow: [BoxShadow(color: b.accent.withAlpha(cur ? 90 : 30), blurRadius: 20, spreadRadius: -6)],
        ),
        padding: const EdgeInsets.all(10),
        child: Stack(children: [
          Column(children: [
            Expanded(child: Center(child: BodyThumb(b, size: 110))),
            Text(b.fa, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 13.5)),
            Text(b.en, maxLines: 1, textDirection: TextDirection.ltr, style: TextStyle(color: b.accent, fontSize: 11.5)),
            Text(b.kindFa, style: const TextStyle(color: _soft, fontSize: 10.5)),
          ]),
          if (seen) const Positioned(top: 0, left: 0, child: Text('🛂', style: TextStyle(fontSize: 16))),
        ]),
      ),
    );
  }
}

class _Orrery extends StatefulWidget {
  final void Function(Body) onPick;
  const _Orrery({required this.onPick});
  @override
  State<_Orrery> createState() => _OrreryState();
}

class _OrreryState extends State<_Orrery> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  final watch = Stopwatch()..start();
  final hits = <String, (Offset, double)>{};

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapUp: (d) {
          String? best;
          var bd = 1e9;
          hits.forEach((id, v) {
            final dist = (v.$1 - d.localPosition).distance - v.$2;
            if (dist < bd) {
              bd = dist;
              best = id;
            }
          });
          if (best != null && bd < 26) widget.onPick(Cosmos.body(best!));
        },
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([ctrl, CosmoTex.ready]),
            builder: (_, __) => CustomPaint(painter: _OrreryPainter(watch.elapsedMilliseconds / 1000.0, hits), size: Size.infinite),
          ),
        ),
      );
}

class _OrreryPainter extends CustomPainter {
  final double t;
  final Map<String, (Offset, double)> hits;
  _OrreryPainter(this.t, this.hits);

  static const _size = {'mercury': 3.2, 'venus': 5.0, 'earth': 5.3, 'mars': 4.2, 'jupiter': 10.5, 'saturn': 8.8, 'uranus': 6.6, 'neptune': 6.4, 'pluto': 2.8};

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rx = size.width * 0.47, flat = min(0.48, size.height * 0.9 / (2 * rx));
    final planets = Cosmos.bodies.where((b) => b.orbitAu > 0).toList();
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withAlpha(34);
    final items = <(Body, Offset, double)>[];
    for (final b in planets) {
      final q = sqrt(b.orbitAu / 39.5);
      final R = rx * (0.13 + 0.87 * q);
      canvas.drawOval(Rect.fromCenter(center: c, width: R * 2, height: R * 2 * flat), orbit);
      final ang = t * 0.5 / pow(b.yearInEarthYears, 0.55) + b.look.seed;
      final p = c + Offset(cos(ang) * R, sin(ang) * R * flat);
      final pr = (_size[b.id] ?? 4.0) * (size.width / 420).clamp(0.8, 1.8);
      items.add((b, p, pr));
    }
    items.sort((a, b) => a.$2.dy.compareTo(b.$2.dy));
    // the Sun sits in the middle of the draw order by depth
    var sunDrawn = false;
    void drawSun() {
      CosmoPaint.star(canvas, Cosmos.body('sun'), c, rx * 0.05, t, detail: false, spikes: false);
      sunDrawn = true;
    }

    hits.clear();
    hits['sun'] = (c, rx * 0.05);
    for (final it in items) {
      if (!sunDrawn && it.$2.dy > c.dy) drawSun();
      final b = it.$1;
      final light = c - it.$2;
      CosmoPaint.sphere(canvas, b, it.$2, it.$3, t, light: light, detail: false);
      final tp = TextPainter(
        text: TextSpan(text: b.fa.split(' ').first, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 10.5, fontFamily: 'AppFont', fontWeight: FontWeight.w700)),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, it.$2 + Offset(-tp.width / 2, it.$3 + (b.look.rings ? it.$3 * 0.9 : 3)));
      hits[b.id] = (it.$2, it.$3);
    }
    if (!sunDrawn) drawSun();
  }

  @override
  bool shouldRepaint(covariant _OrreryPainter old) => true;
}

// ------------------------------------------------------------- body page
class BodyPage extends StatefulWidget with FullWidthPage {
  final Body body;
  const BodyPage({super.key, required this.body});
  @override
  State<BodyPage> createState() => _BodyPageState();
}

class _BodyPageState extends State<BodyPage> {
  @override
  void initState() {
    super.initState();
    Cosmos.markVisited(widget.body.id);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.body;
    final height = MediaQuery.sizeOf(context).height;
    final contentWidth = min(MediaQuery.sizeOf(context).width, 820.0);
    final heroHeight = (height * 0.52).clamp(360.0, 470.0).toDouble();
    final day = Store.today();
    final fact = b.facts.isEmpty ? null : b.facts[day % b.facts.length];
    final wonder = b.wondersFa.isEmpty ? '' : b.wondersFa[day % b.wondersFa.length];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(child: CosmicSky(tint: b.accent)),
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverAppBar(
                  expandedHeight: heroHeight,
                  pinned: true,
                  stretch: true,
                  elevation: 0,
                  backgroundColor: const Color(0xFF080B18),
                  foregroundColor: _ink,
                  title: Text(b.fa, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  flexibleSpace: FlexibleSpaceBar(
                    stretchModes: const [StretchMode.zoomBackground, StretchMode.fadeTitle],
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          top: 48,
                          left: 0,
                          right: 0,
                          bottom: 66,
                          child: BodyView(
                            body: b,
                            interactive: true,
                            size: 0.43,
                            moonPhase: b.id == 'moon' ? Cosmos.moonPhase() : null,
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x66000000), Color(0x00000000), Color(0xE6000000)],
                              stops: [0, 0.48, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 96,
                          right: 18,
                          child: _PlanetSignalPill(
                            icon: Icons.radar_rounded,
                            label: 'EXPLORATION MODE',
                            accent: b.accent,
                          ),
                        ),
                        Positioned(
                          top: 98,
                          left: 18,
                          child: _PlanetSignalPill(
                            icon: Icons.touch_app_rounded,
                            label: 'لمس و چرخش سیاره',
                            accent: b.accent,
                          ),
                        ),
                        Positioned(
                          bottom: 20,
                          left: 22,
                          right: 22,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.en.toUpperCase(),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  color: b.accent,
                                  fontSize: 11,
                                  letterSpacing: 3.0,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                b.fa,
                                style: const TextStyle(color: _ink, fontSize: 30, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 14)]),
                              ),
                              Text(
                                b.subtitleFa,
                                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.6),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ValueListenableBuilder<int>(
                              valueListenable: Cosmos.changed,
                              builder: (context, _, __) {
                                final isCurrent = Cosmos.current.value == b.id;
                                return _Glass(
                                  accent: b.accent,
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(
                                              color: b.accent.withAlpha(28),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: b.accent.withAlpha(100)),
                                            ),
                                            child: Icon(Icons.explore_rounded, color: b.accent),
                                          ),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                const Text('MISSION CONTROL', style: TextStyle(color: _soft, fontSize: 9, letterSpacing: 2, fontWeight: FontWeight.w900)),
                                                Text(isCurrent ? 'این سیاره پایگاه فعلی توست' : 'آماده‌ی ثبت این سیاره در کهکشان؟', style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w900)),
                                              ],
                                            ),
                                          ),
                                          Icon(isCurrent ? Icons.verified_rounded : Icons.satellite_alt_rounded, color: b.accent, size: 23),
                                        ],
                                      ),
                                      const SizedBox(height: 13),
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: b.accent,
                                          foregroundColor: Colors.black,
                                          minimumSize: const Size.fromHeight(48),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                        ),
                                        onPressed: isCurrent
                                            ? null
                                            : () {
                                                HapticFeedback.mediumImpact();
                                                Cosmos.select(b.id);
                                                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                                  SnackBar(content: Text('${b.fa} به پایگاه پس‌زمینه‌ی کهکشان تبدیل شد ✨')),
                                                );
                                              },
                                        icon: Icon(isCurrent ? Icons.check_circle_rounded : Icons.auto_awesome_rounded),
                                        label: Text(isCurrent ? 'سیاره‌ی فعال انتخاب شده' : 'انتخاب به‌عنوان جهان فعال'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            const _Title('◈', 'داده‌های مأموریت'),
                            Wrap(
                              spacing: 9,
                              runSpacing: 9,
                              children: [
                                for (final f in b.facts.take(6))
                                  SizedBox(
                                    width: (contentWidth - 41) / 2,
                                    child: _Glass(
                                      accent: b.accent,
                                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(f.label, style: const TextStyle(color: _soft, fontSize: 11)),
                                          const SizedBox(height: 3),
                                          Text(f.value, style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w900)),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (b.yearInEarthYears > 0 || b.gravity > 0) ...[
                              const SizedBox(height: 8),
                              _Glass(
                                accent: b.accent,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const _Title('⌁', 'تجربه‌ی زندگی در این جهان'),
                                    if (b.yearInEarthYears > 0 && b.id != 'earth')
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 7),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Icon(Icons.calendar_month_rounded, color: b.accent, size: 19),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              child: Text(
                                                'یک سال این‌جا برابر ${Cosmos.faDec(b.yearInEarthYears, 2)} سال زمینی است.',
                                                style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, height: 1.7),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (b.gravity > 0)
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Icon(Icons.scale_rounded, color: b.accent, size: 19),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Text(
                                              'وزن یک جسم ۱۰ کیلویی در این‌جا معادل ${Cosmos.faDec(10 * b.gravity)} کیلوگرم روی زمین است.',
                                              style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, height: 1.7),
                                            ),
                                          ),
                                        ],
                                      ),
                                    const SizedBox(height: 8),
                                    Text('English signal: gravity • orbit • ${b.en}', textDirection: TextDirection.ltr, style: TextStyle(color: b.accent, fontSize: 11, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                            ],
                            if (fact != null || wonder.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              const _Title('✦', 'کشف امروز'),
                              _Glass(
                                accent: b.accent,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (fact != null) ...[
                                      Text(fact.label, style: TextStyle(color: b.accent, fontSize: 11, fontWeight: FontWeight.w900)),
                                      const SizedBox(height: 4),
                                      Text(fact.value, style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w900, height: 1.7)),
                                    ],
                                    if (wonder.isNotEmpty) ...[
                                      if (fact != null) const Divider(color: Colors.white12, height: 22),
                                      Text(wonder, style: const TextStyle(color: _ink, fontSize: 13.5, height: 1.9)),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            const _Title('⌘', 'روایت کیهانی'),
                            _Glass(
                              accent: b.accent,
                              child: Text(b.mythFa, style: const TextStyle(color: _ink, fontSize: 13.5, height: 1.95)),
                            ),
                            const SizedBox(height: 14),
                            _Title('◉', 'ایستگاه زبان ${b.fa.split(' ').first}'),
                            _Glass(
                              accent: b.accent,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          b.mottoEn,
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(color: _ink, fontSize: 17, fontStyle: FontStyle.italic, fontWeight: FontWeight.w900, height: 1.5),
                                        ),
                                      ),
                                      SpeakButton(b.mottoEn, color: b.accent),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(b.mottoFa, style: const TextStyle(color: _soft, fontSize: 12.5, height: 1.8)),
                                  const Divider(color: Colors.white12, height: 22),
                                  Wrap(
                                    spacing: 7,
                                    runSpacing: 7,
                                    children: [
                                      for (final word in b.words)
                                        _Chip(
                                          '${word.en}  •  ${word.fa}',
                                          color: b.accent,
                                          onTap: () => Voice.say(word.en),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _ink,
                                side: BorderSide(color: b.accent.withAlpha(150)),
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                              ),
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.travel_explore_rounded),
                              label: const Text('بازگشت به نقشه‌ی کهکشان'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanetSignalPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  const _PlanetSignalPill({required this.icon, required this.label, required this.accent});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xB8080C1C),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: accent.withAlpha(115)),
          boxShadow: [BoxShadow(color: accent.withAlpha(35), blurRadius: 18)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: accent, size: 13),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: _ink, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.6)),
        ]),
      );
}

// ------------------------------------------------------------- home card
/// Classic home: tonight's real Moon + an English word from the backdrop world.
class CosmosHomeCard extends StatelessWidget {
  const CosmosHomeCard({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Cosmos.changed,
      builder: (context, _, __) {
        final b = Cosmos.bodyNow;
        final word = Cosmos.wordOfDay(b);
        final ph = Cosmos.moonPhase();
        return GestureDetector(
          onTap: () => push(context, const CosmosExplorer()),
          child: Container(
            height: 140,
            margin: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xCC060816),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: b.accent.withAlpha(110), width: 1.3),
              boxShadow: [BoxShadow(color: b.accent.withAlpha(70), blurRadius: 28, spreadRadius: -6, offset: const Offset(0, 10))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Row(children: [
                SizedBox(width: 130, child: BodyView(body: Cosmos.body('moon'), size: 0.4, moonPhase: ph)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 4, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('ماه امشب: ${Cosmos.moonPhaseFa(ph)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 15.5, fontWeight: FontWeight.w900)),
                      Text(Cosmos.moonPhaseEn(ph), textDirection: TextDirection.ltr, style: const TextStyle(color: _soft, fontSize: 12)),
                      const SizedBox(height: 8),
                      Text('واژه امروز از ${b.fa.split(' ').first}:', style: const TextStyle(color: _soft, fontSize: 11.5)),
                      Text('${word.en} • ${word.fa}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: b.accent, fontSize: 14, fontWeight: FontWeight.w900)),
                    ]),
                  ),
                ),
                const Padding(padding: EdgeInsets.only(left: 10), child: Icon(Icons.chevron_left_rounded, color: _soft)),
              ]),
            ),
          ),
        );
      },
    );
  }
}

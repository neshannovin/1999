import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../core/store.dart';
import '../core/voice.dart';
import '../cosmos/cosmos_data.dart';
import '../cosmos/cosmos_render.dart';
import '../cosmos/cosmos_ui.dart';
import '../cosmos/galaxy_map.dart';
import '../ui/common.dart';
import '../ui/space.dart';
import 'uni_ideas.dart';
import 'uni_social.dart';
import 'uni_state.dart';
import 'world_play.dart';
import 'world_scene.dart';
import 'world_social_ui.dart';

// =====================================================================
//  Shavix 7.2 – entering a world
//   WorldLanding  cinematic dive into the atmosphere (≈2.1 s, tap = skip,
//                 instant when «motion» is off): warp streaks, the world
//                 rushing up, the limb glowing, then the horizon of the
//                 destination surface settles in – so the hand-over to the
//                 surface is seamless.
//   WorldPage     the surface: 6 camps on a glowing footstep path, live
//                 travellers standing at their camps, time capsules, the
//                 rover companion, the governor, 15 wonders, 10 ideas,
//                 rooms, beacon and travel (wormholes / friends / passport)
// =====================================================================

const _ink = Color(0xFFF1F0FF);
const _soft = Color(0xFFB9B8D8);
const _glass = Color(0xD90A0C1C);
const _glassHi = Color(0xE6141830);

/// Opens a world with the landing animation.
Future<void> enterWorld(BuildContext context, String worldId, {required void Function(int tab) goTab, bool replace = false}) async {
  final w = worldById(worldId);
  if (w == null) return;
  HapticFeedback.mediumImpact();
  final route = PageRouteBuilder<void>(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (_, __, ___) => WorldLanding(worldId: worldId, goTab: goTab),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  );
  final nav = Navigator.of(context);
  if (replace) {
    await nav.pushReplacement(route);
  } else {
    await nav.push(route);
  }
}

// ------------------------------------------------------------------ landing
class WorldLanding extends StatefulWidget {
  final String worldId;
  final void Function(int tab) goTab;
  const WorldLanding({super.key, required this.worldId, required this.goTab});
  @override
  State<WorldLanding> createState() => _WorldLandingState();
}

class _WorldLandingState extends State<WorldLanding> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    final w = worldById(widget.worldId)!;
    CosmoTex.prewarm([w.body, ...bodiesOf(packOf(widget.worldId))]);
    if (!Space.animate.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _go());
    } else {
      c.forward().whenComplete(_go);
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _go() {
    if (_gone || !mounted) return;
    _gone = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => WorldPage(worldId: widget.worldId, goTab: widget.goTab),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final w = worldById(widget.worldId)!;
    final theme = packOf(w.id).theme;
    final goal = max(1, Store.dailyGoal);
    final fuel = (Store.todayXp / goal).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _go,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AnimatedBuilder(
          animation: c,
          builder: (context, _) {
            final v = c.value;
            // title: fades in after the warp, out before the surface appears
            final titleA = (min(v / 0.14, (0.62 - v) / 0.10)).clamp(0.0, 1.0);
            // HUD fades away as the atmosphere fills the frame
            final hudA = (1 - (v - 0.62) / 0.16).clamp(0.0, 1.0);
            return Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: _LandingPainter(w, theme, v)),
              Center(
                child: Opacity(
                  opacity: titleA,
                  child: Transform.translate(
                    offset: Offset(0, (1 - titleA) * 14),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(color: Colors.black.withAlpha(70), borderRadius: BorderRadius.circular(30), border: Border.all(color: w.body.accent.withAlpha(150))),
                        child: Text('در حال فرود', style: TextStyle(color: w.body.accent, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                      ),
                      const SizedBox(height: 12),
                      Text('فرود روی ${w.body.en.replaceFirst('The ', '')}',
                          style: const TextStyle(color: _ink, fontSize: 28, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 16), Shadow(blurRadius: 4)])),
                      const SizedBox(height: 2),
                      Text(w.fa, style: TextStyle(color: w.body.accent, fontSize: 20, fontWeight: FontWeight.w800, shadows: const [Shadow(blurRadius: 14)])),
                    ]),
                  ),
                ),
              ),
              // fuel gauge – slim vertical capsule on the leading edge
              Positioned(
                right: 18,
                top: 110,
                bottom: 130,
                child: Opacity(
                  opacity: hudA,
                  child: Column(children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: _glass, border: Border.all(color: const Color(0xFFFFD166).withAlpha(150))),
                      alignment: Alignment.center,
                      child: const Text('⛽', style: TextStyle(fontSize: 15)),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Container(
                        width: 12,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(color: Colors.white.withAlpha(22), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white24)),
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(value: fuel, minHeight: 8, backgroundColor: Colors.transparent, color: const Color(0xFFFFD166)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('${(fuel * 100).round()}٪', style: const TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    const Text('سوخت', style: TextStyle(color: _soft, fontSize: 10)),
                  ]),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 40,
                child: Opacity(
                  opacity: hudA,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 120,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: _glass, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white24)),
                      child: const Text('رد شدن ›', style: TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 8),
                    const Text('برای رد شدن بزن', textAlign: TextAlign.center, style: TextStyle(color: _soft, fontSize: 11.5)),
                  ]),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _LandingPainter extends CustomPainter {
  final GalaxyWorld w;
  final WorldTheme theme;
  final double v;
  _LandingPainter(this.w, this.theme, this.v);

  static final List<(double, double, double)> _streaks = () {
    final r = Random(9);
    return List.generate(150, (_) => (r.nextDouble() * 2 * pi, 0.04 + r.nextDouble() * 0.9, 0.3 + r.nextDouble()));
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c = size.center(Offset.zero);
    final m = min(size.width, size.height);
    final sky = theme.sky;

    // deep-space backdrop
    canvas.drawRect(rect, Paint()..color = const Color(0xFF02030A));
    // faint nebular tint behind everything
    canvas.drawCircle(c, m * 0.9, Paint()..shader = ui.Gradient.radial(c, m * 0.9, [sky[1].withAlpha(50), Colors.transparent])..blendMode = BlendMode.screen);

    // ---- phase 1: warp streaks (0 → 0.34)
    final warp = (v / 0.34).clamp(0.0, 1.0);
    if (warp > 0 && warp < 1) {
      final k = Curves.easeInCubic.transform(warp);
      final fade = warp < 0.7 ? 1.0 : 1 - (warp - 0.7) / 0.3;
      final s = Paint()..strokeCap = StrokeCap.round..blendMode = BlendMode.screen;
      for (final st in _streaks) {
        final dir = Offset(cos(st.$1), sin(st.$1));
        final d0 = st.$2 * m * (0.25 + k * 0.55);
        final len = m * k * k * 0.75 * st.$3;
        final a = c + dir * d0;
        final b = c + dir * (d0 + len + 1);
        s
          ..strokeWidth = 1 + st.$3 * 1.5 * k
          ..shader = ui.Gradient.linear(a, b, [w.body.accent.withAlpha(0), Colors.white.withAlpha((230 * fade).round())]);
        canvas.drawLine(a, b, s);
      }
    }

    // ---- phase 2: the world rushes up (0.16 → 0.86)
    final dive = ((v - 0.16) / 0.70).clamp(0.0, 1.0);
    if (dive > 0) {
      final e = Curves.easeInCubic.transform(dive);
      final rad = m * (0.10 + e * e * 1.25 + e * 0.55);
      final cy = c.dy + rad * 0.55 * e; // planet slides down as we fall toward it
      // atmospheric halo behind the planet
      final halo = w.body.look.atmosphere.withAlpha(255);
      final haloCol = w.body.kind == BodyKind.star || w.body.kind == BodyKind.nebula || w.body.kind == BodyKind.galaxy || w.body.kind == BodyKind.blackHole ? w.body.accent : halo;
      if (haloCol.alpha > 0) {
        canvas.drawCircle(Offset(c.dx, cy), rad * 1.32, Paint()..shader = ui.Gradient.radial(Offset(c.dx, cy), rad * 1.32, [haloCol.withAlpha(0), haloCol.withAlpha((80 * (1 - e * 0.5)).round()), haloCol.withAlpha(0)], const [0.72, 0.82, 1])..blendMode = BlendMode.screen);
      }
      // motion arcs around the limb – sense of speed
      if (dive < 0.85) {
        final arcP = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.screen;
        for (var i = 0; i < 14; i++) {
          final a0 = i * 0.449 + v * 1.4;
          arcP
            ..strokeWidth = 1 + (i % 3) * 0.8
            ..color = Colors.white.withAlpha((60 * (1 - e) * (0.4 + 0.6 * (i % 5) / 4)).round());
          final r = rad + 14 + (i % 4) * 12;
          canvas.drawArc(Rect.fromCircle(center: Offset(c.dx, cy), radius: r), a0, 0.22 + (i % 3) * 0.1, false, arcP);
        }
      }
      CosmoPaint.body(canvas, w.body, Offset(c.dx, cy), rad, v * 3, light: const Offset(-1, -0.6), detail: rad < 950);
    }

    // ---- phase 3: atmosphere floods in, then the surface horizon rises (0.72 → 1)
    final atm = ((v - 0.72) / 0.28).clamp(0.0, 1.0);
    if (atm > 0) {
      final a = Curves.easeInOutCubic.transform(atm);
      // the sky of the destination fades over the planet's limb
      canvas.drawRect(rect, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [sky[0].withAlpha((255 * a).round()), sky[1].withAlpha((255 * a).round()), sky[2].withAlpha((255 * a).round())], const [0, 0.55, 1]));
      // the ground of the destination rises from below the frame
      final hzY = size.height * (1.06 - 0.52 * Curves.easeOutCubic.transform(((v - 0.80) / 0.20).clamp(0.0, 1.0)));
      final ground = theme.ground;
      canvas.drawRect(Rect.fromLTWH(0, hzY, size.width, size.height - hzY + 1), Paint()..shader = ui.Gradient.linear(Offset(0, hzY), Offset(0, size.height), [ground[0].withAlpha((235 * a).round()), ground[1].withAlpha((255 * a).round()), ground[2].withAlpha((255 * a).round())], const [0, 0.45, 1]));
      // horizon glow
      canvas.drawRect(Rect.fromLTWH(0, hzY - 1.5, size.width, 3), Paint()..color = Colors.white.withAlpha((70 * a).round()));
      canvas.drawCircle(Offset(size.width * 0.5, hzY), size.width * 0.55, Paint()..shader = ui.Gradient.radial(Offset(size.width * 0.5, hzY), size.width * 0.55, [theme.glow.withAlpha((70 * a).round()), theme.glow.withAlpha(0)])..blendMode = BlendMode.screen);
    }

    // white flash at the moment of entry
    final flash = (1 - ((v - 0.78).abs() / 0.07)).clamp(0.0, 1.0);
    if (flash > 0) canvas.drawRect(rect, Paint()..color = Colors.white.withAlpha((150 * flash * flash).round()));
  }

  @override
  bool shouldRepaint(covariant _LandingPainter old) => old.v != v || old.w.id != w.id;
}

// ------------------------------------------------------------------ the world
class WorldPage extends StatefulWidget with FullWidthPage {
  final String worldId;
  final void Function(int tab) goTab;
  const WorldPage({super.key, required this.worldId, required this.goTab});
  @override
  State<WorldPage> createState() => _WorldPageState();
}

class _WorldPageState extends State<WorldPage> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<double> clock = ValueNotifier<double>(0);
  /// clock + texture readiness: the surface repaints when a texture lands
  late final Listenable _scene = Listenable.merge([clock, CosmoTex.ready]);
  Duration _last = Duration.zero;
  late WorldPack pack = packOf(widget.worldId);
  late GalaxyWorld world = worldById(widget.worldId)!;
  WorldStat stat = const WorldStat(0, 1, '');
  List<Traveller> travellers = const [];
  int notesCount = 0;
  String? spotlight;
  Timer? _spotTimer, _poll;
  int mySpot = 0;
  String tip = '';
  String? socialErr;
  // cached per change (not per frame)
  Set<String> fx = const {};
  int flagsN = 0, learned = 0, mastered = 0;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    stat = computeWorldStats()[world.id] ?? const WorldStat(0, 1, '');
    _cache();
    CosmoTex.prewarm([world.body, ...bodiesOf(pack)]);
    _ticker.start();
    Space.animate.addListener(_motion);
    Uni.changed.addListener(_refreshLocal);
    Store.tick.addListener(_refreshLocal);
    tip = _tips()[Random().nextInt(_tips().length)];
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrive());
  }

  Future<void> _arrive() async {
    if (mounted) setState(() => _ready = true);
    final first = await Uni.stamp(world.id);
    if (first && mounted) toast(context, '🛂 مهر ${world.fa} در گذرنامه‌ات خورد! (${Uni.passport.length} جهان)');
    Social.enter(world.id, spot: mySpot);
    _loadSocial();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _loadSocial());
  }

  Future<void> _loadSocial() async {
    if (!Social.online || !Social.serverReady) return;
    try {
      final l = await Social.here(world.id);
      var n = 0;
      try {
        n = (await Social.notes(world.id)).length;
      } catch (_) {}
      if (mounted) {
        setState(() {
          travellers = l;
          notesCount = n;
          socialErr = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => socialErr = Social.errorFa(e));
    }
  }

  void _refreshLocal() {
    if (!mounted) return;
    setState(() {
      stat = computeWorldStats()[world.id] ?? stat;
      _cache();
    });
  }

  void _cache() {
    fx = activeFx;
    flagsN = Uni.flags(world.id).length;
    learned = Store.learnedCount;
    mastered = Store.masteredCount;
  }

  void _motion() {
    if (Space.animate.value && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    Social.leave();
    _poll?.cancel();
    _spotTimer?.cancel();
    Space.animate.removeListener(_motion);
    Uni.changed.removeListener(_refreshLocal);
    Store.tick.removeListener(_refreshLocal);
    _ticker.dispose();
    clock.dispose();
    _sheetTab.dispose();
    _sheetCtl.dispose();
    _sheetAmt.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 0.016 : ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    clock.value += dt;
    if (!Space.animate.value) _ticker.stop();
  }

  // ------------------------------------------------------------ wonders
  Set<String> get activeFx {
    final s = <String>{};
    final b = pack.beauties;
    for (var i = 0; i < min(5, b.length); i++) {
      s.add(b[i].fx);
    }
    // two more rotate every day
    final d = Store.today();
    if (b.length > 5) {
      s.add(b[5 + d % (b.length - 5)].fx);
      s.add(b[5 + (d * 3 + 1) % (b.length - 5)].fx);
    }
    s.addAll(Uni.pins(world.id));
    // learning weather
    if (Uni.stormy(world.id, {world.id: stat})) s.add('storm');
    if (world.id == 'review' && stat.value >= 1) s.add('rainbow');
    if (world.id == 'vocab' || world.id == 'review') {
      if (Store.dueIds().isNotEmpty) s.add('rain');
    }
    if (Uni.flags(world.id).isNotEmpty) s.add('flags');
    s.add('footprints');
    return s;
  }

  void summon(Beauty b) {
    HapticFeedback.selectionClick();
    setState(() => spotlight = b.fx);
    _spotTimer?.cancel();
    _spotTimer = Timer(const Duration(seconds: 14), () {
      if (mounted) setState(() => spotlight = null);
    });
    toast(context, '${b.emoji} ${b.fa} – ${b.desc}');
    Voice.say(b.en);
  }

  // ------------------------------------------------------------ actions
  void _openSection() => openGalaxySection(context, world.id, (i) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        widget.goTab(i);
      });

  void _travel(String id) {
    if (id == world.id) return;
    enterWorld(context, id, goTab: widget.goTab, replace: true);
  }

  Future<void> _idea(WorldIdea idea, {int spot = 0}) async {
    if (spot != mySpot) {
      setState(() => mySpot = spot);
      Social.move(spot, status: idea.fa);
    }
    await runIdea(context, pack, idea, openSection: _openSection, travel: _travel, spot: spot);
    if (mounted) _refreshLocal();
  }

  List<String> _tips() => [
        '${Uni.roverName}: سلام! من همراه تو هستم. روی کمپ‌ها بزن تا شروع کنیم 🤖',
        '${Uni.roverName}: «${pack.greetingEn}»',
        '${Uni.roverName}: ${pack.greetingFa}',
        '${Uni.roverName}: واژه‌ی امروز این جهان: ${pack.words[Store.today() % pack.words.length].en} = ${pack.words[Store.today() % pack.words.length].fa}',
        '${Uni.roverName}: روی «شگفتی‌ها» بزن تا آسمان این‌جا را عوض کنی ✨',
        '${Uni.roverName}: یک کپسول زمان بگذار؛ مسافر بعدی ممنونت می‌شود 💌',
        '${Uni.roverName}: ${pack.theme.ambientFa}',
      ];

  @override
  Widget build(BuildContext context) {
    final spots = campSpots(pack.theme.terrain);
    final acc = pack.theme.glow;
    final gov = Social.governors.value[world.id];
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, cons) {
        final w = cons.maxWidth, h = cons.maxHeight;
        // Camps and travellers share one painter's-order list: everything is
        // sorted by depth, so a near astronaut covers a far dome and the
        // whole surface reads with a real sense of distance.
        final actors = <(double, Widget)>[];
        for (var i = 0; i < min(6, pack.ideas.length); i++) {
          final idea = pack.ideas[i];
          final sp = spots[i];
          final sc = depthScale(sp.dy);
          final here = travellers.where((t) => t.spot == i).length;
          final cw = 104 * sc + 12;
          actors.add((
            sp.dy,
            Positioned(
              key: ValueKey('camp$i'),
              left: sp.dx * w - cw / 2,
              top: sp.dy * h - 56 * sc,
              width: cw,
              // far camps fade a touch into the haze, like the terrain does
              child: Opacity(
                opacity: 0.80 + 0.20 * sc,
                child: _Camp(idea: idea, scale: sc, accent: acc, people: here, main: i == 0, mine: mySpot == i, onTap: () => _idea(idea, spot: i)),
              ),
            ),
          ));
        }
        // travellers stand next to their camp
        for (var k = 0; k < min(24, travellers.length); k++) {
          final t = travellers[k];
          final sp = spots[t.spot.clamp(0, spots.length - 1)];
          final sc = depthScale(sp.dy);
          final hsh = t.user.hashCode;
          final dx = ((hsh % 7) - 3) * 15.0 * sc + (hsh.isEven ? 66 : -66) * sc;
          actors.add((
            sp.dy + 0.004,
            Positioned(
              key: ValueKey('p_${t.user}'),
              // anchored by the feet on the camp's ground line, then pulled
              // back by half its own width so the body sits on the camp's x
              left: sp.dx * w + dx,
              bottom: h - (sp.dy * h - 2 * sc + 2),
              child: FractionalTranslation(
                translation: const Offset(-0.5, 0),
                child: Opacity(
                  opacity: 0.84 + 0.16 * sc,
                  child: _Astronaut(t: t, scale: sc, accent: acc, onTap: () => showTravellerCard(context, t, pack)),
                ),
              ),
            ),
          ));
        }
        actors.sort((a, b) => a.$1.compareTo(b.$1));
        final props = [for (final a in actors) a.$2];
        return Stack(children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _scene,
                builder: (_, __) => CustomPaint(
                  painter: WorldScenePainter(pack: pack, t: clock.value, fx: fx, spotlight: spotlight, progress: stat.value, flags: flagsN, learned: learned, mastered: mastered),
                ),
              ),
            ),
          ),
          ...props,
          // the surface settles in after the landing hands over
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: _ready ? 1 : 0),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (_, a, __) => ColoredBox(color: Colors.black.withAlpha(((1 - a) * 255).round())),
              ),
            ),
          ),

          // quick dock – appears while the sheet is closed
          Positioned(
            right: 10,
            bottom: h * 0.3,
            child: ValueListenableBuilder<double>(
              valueListenable: _sheetAmt,
              builder: (_, amt, __) {
                final a = (1 - (amt - 0.18) / 0.18).clamp(0.0, 1.0).toDouble();
                if (a <= 0) return const SizedBox.shrink();
                return Opacity(
                  opacity: a,
                  child: IgnorePointer(
                    ignoring: a < 0.4,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      _DockBtn(Icons.science_rounded, 'ایده‌ها', acc, () => _sheet(0)),
                      const SizedBox(height: 9),
                      _DockBtn(Icons.auto_awesome_rounded, 'شگفتی‌ها', acc, () => _sheet(1)),
                      const SizedBox(height: 9),
                      _DockBtn(Icons.people_alt_rounded, 'هم‌سفرها', acc, () => _sheet(2)),
                      const SizedBox(height: 9),
                      _DockBtn(Icons.rocket_launch_rounded, 'سفر', acc, () => _sheet(3)),
                    ]),
                  ),
                );
              },
            ),
          ),
          // rover companion with a tip
          Positioned(
            left: 12,
            bottom: 166,
            right: w * 0.26,
            child: ValueListenableBuilder<double>(
              valueListenable: _sheetAmt,
              builder: (_, amt, __) {
                final a = (1 - (amt - 0.18) / 0.18).clamp(0.0, 1.0).toDouble();
                if (a <= 0) return const SizedBox.shrink();
                return Opacity(opacity: a, child: _RoverBubble(tip: tip, accent: acc, onTap: () => setState(() => tip = _tips()[Random().nextInt(_tips().length)])));
              },
            ),
          ),
          // HUD – one glass capsule at the top, a dock of actions on the
          // lower end of the leading edge, and quiet status pills beneath
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: _glass,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: acc.withAlpha(80)),
                      boxShadow: [BoxShadow(color: Colors.black.withAlpha(90), blurRadius: 22, offset: const Offset(0, 8)), BoxShadow(color: acc.withAlpha(34), blurRadius: 26, spreadRadius: -8)],
                    ),
                    child: Row(children: [
                      _HudIcon(Icons.arrow_back_rounded, 'بازگشت به کهکشان', () => Navigator.maybePop(context)),
                      const SizedBox(width: 2),
                      // planet badge with its progress ring
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox(width: 42, height: 42, child: CircularProgressIndicator(value: stat.value.clamp(0.0, 1.0).toDouble(), strokeWidth: 2.4, backgroundColor: Colors.white12, color: acc)),
                          SizedBox(width: 32, height: 32, child: BodyThumb(world.body, size: 32)),
                        ]),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(world.fa, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 16.5, height: 1.2)),
                          Text('${world.body.en} • سطح ${stat.level} • ${stat.text}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: acc, fontSize: 11, fontWeight: FontWeight.w700, height: 1.3)),
                        ]),
                      ),
                      ValueListenableBuilder<List<WorldReq>>(
                        valueListenable: Social.inbox,
                        builder: (_, l, __) => Badge(
                          isLabelVisible: l.isNotEmpty,
                          label: Text('${l.length}'),
                          child: _HudIcon(Icons.mail_rounded, 'پیام‌ها', () => push(context, const InboxPage())),
                        ),
                      ),
                      _HudIcon(Icons.track_changes_rounded, 'مأموریت‌ها', () => showMissionsSheet(context)),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      _Pill(Social.online ? '🟢 ${travellers.length} هم‌سفر' : '👤 مهمان', onTap: () => _sheet(2), accent: acc),
                      if (gov != null) _Pill('👑 ${gov.name} • ${gov.wxp} XP', onTap: () => toast(context, 'فرماندار این هفته‌ی ${world.fa}: ${gov.name} با ${gov.wxp} XP. تو: ${Uni.worldXp(world.id)} XP'), accent: const Color(0xFFFFD166)),
                      _Pill('🏳️ ${Uni.flags(world.id).length} پرچم', onTap: () => showFlagSheet(context, pack), accent: acc),
                      _Pill('💌 ${notesCount + Uni.localCapsules(world.id).length} کپسول', onTap: () => push(context, CapsulePage(pack: pack, spot: mySpot)), accent: acc),
                      if (Uni.nextEvent.worldId == world.id) _Pill(Uni.nextEvent.live ? '🌠 رویداد زنده!' : '🌠 رویداد امشب ۲۱:۰۰', onTap: _event, accent: const Color(0xFFB78CFF)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          // A compact command deck makes every landing feel like a distinct
          // destination instead of a bare scene with a generic menu.
          Positioned(
            left: 12,
            right: 72,
            top: 126,
            child: ValueListenableBuilder<double>(
              valueListenable: _sheetAmt,
              builder: (_, amt, __) {
                final a = (1 - (amt - 0.18) / 0.18).clamp(0.0, 1.0).toDouble();
                if (a <= 0) return const SizedBox.shrink();
                final word = pack.words[Store.today() % pack.words.length];
                return Opacity(
                  opacity: a,
                  child: IgnorePointer(
                    ignoring: a < 0.35,
                    child: _WorldWelcomeCard(
                      world: world,
                      pack: pack,
                      stat: stat,
                      word: word,
                      accent: acc,
                      onStart: () => _idea(pack.ideas.first),
                      onWord: () => Voice.say(word.en),
                    ),
                  ),
                );
              },
            ),
          ),
          // bottom sheet
          NotificationListener<DraggableScrollableNotification>(
            onNotification: (n) {
              _sheetAmt.value = n.extent;
              return false;
            },
            child: DraggableScrollableSheet(
              controller: _sheetCtl,
              initialChildSize: 0.18,
              minChildSize: 0.16,
              maxChildSize: 0.86,
              snap: true,
              snapSizes: const [0.18, 0.62, 0.86],
              builder: (context, sc) => _WorldSheet(state: this, controller: sc),
            ),
          ),
        ]);
      }),
    );
  }

  final _sheetTab = ValueNotifier<int>(0);
  final _sheetCtl = DraggableScrollableController();
  final _sheetAmt = ValueNotifier<double>(0.18);
  void _sheet(int tab, {bool open = true}) {
    HapticFeedback.selectionClick();
    _sheetTab.value = tab;
    if (open && _sheetCtl.isAttached && _sheetCtl.size < 0.5) {
      _sheetCtl.animateTo(0.62, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    }
  }

  Future<void> _event() async {
    final e = Uni.nextEvent;
    if (!e.live) {
      toast(context, 'رویداد ساعت ۲۱:۰۰ شروع می‌شود؛ آن موقع این‌جا آزمونک با XP دوبرابر داریم 🌠');
      return;
    }
    await push(context, QuizPage(pack: pack, mode: 'event', title: '🌠 بارش شهابی ${world.fa}', xpFactor: 2));
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color? accent;
  const _Pill(this.text, {this.onTap, this.accent});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: Material(
          color: _glass,
          shape: StadiumBorder(side: BorderSide(color: (accent ?? Colors.white).withAlpha(accent == null ? 40 : 90))),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Text(text, style: const TextStyle(color: _ink, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
}

/// A small glass square button for the top HUD.
class _HudIcon extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const _HudIcon(this.icon, this.tip, this.onTap);
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Semantics(
          button: true,
          label: tip,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 40, height: 40, child: Icon(icon, color: _ink, size: 21)),
            ),
          ),
        ),
      );
}

/// Circular glass button in the quick dock, with a label underneath.
class _DockBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;
  const _DockBtn(this.icon, this.label, this.accent, this.onTap);
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Pressable(
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [_glassHi, Colors.black.withAlpha(150)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                border: Border.all(color: accent.withAlpha(140)),
                boxShadow: [BoxShadow(color: accent.withAlpha(46), blurRadius: 16, spreadRadius: -4), BoxShadow(color: Colors.black.withAlpha(80), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Icon(icon, color: _ink, size: 21),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(color: Colors.black.withAlpha(120), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white.withAlpha(18))),
              child: Text(label, style: const TextStyle(color: _soft, fontSize: 9.5, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      );
}

/// The rover's speech bubble: a little robot with a soft glowing tail.
class _RoverBubble extends StatelessWidget {
  final String tip;
  final Color accent;
  final VoidCallback onTap;
  const _RoverBubble({required this.tip, required this.accent, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [accent.withAlpha(90), const Color(0xFF1B2138)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              border: Border.all(color: accent.withAlpha(170)),
              boxShadow: [BoxShadow(color: accent.withAlpha(70), blurRadius: 18, spreadRadius: -2)],
            ),
            alignment: Alignment.center,
            child: const Text('🤖', style: TextStyle(fontSize: 22)),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              decoration: BoxDecoration(
                color: _glassHi,
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16), bottomRight: Radius.circular(16), bottomLeft: Radius.circular(4)),
                border: Border.all(color: accent.withAlpha(90)),
                boxShadow: [BoxShadow(color: Colors.black.withAlpha(80), blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Text(tip, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 11.5, height: 1.55)),
            ),
          ),
        ]),
      );
}

/// A camp on the surface: a glowing geodesic dome; the main camp (the one
/// you are standing at) glows brightest and wears a small flag.
class _Camp extends StatefulWidget {
  final WorldIdea idea;
  final double scale;
  final Color accent;
  final int people;
  final bool main, mine;
  final VoidCallback onTap;
  const _Camp({required this.idea, required this.scale, required this.accent, required this.people, required this.main, required this.mine, required this.onTap});
  @override
  State<_Camp> createState() => _CampState();
}

class _CampState extends State<_Camp> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final s = widget.scale;
    final acc = widget.accent;
    final d = 64 * s;
    return Semantics(
      button: true,
      label: '${widget.idea.fa} – ${widget.idea.desc}',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: const Duration(milliseconds: 110),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // dome: gradient cap, meridian lines, bright rim
            SizedBox(
              width: d + 14,
              height: 54 * s + 12,
              child: Stack(alignment: Alignment.bottomCenter, children: [
                // ground halo, sitting on the dome's base line
                Positioned(
                  bottom: 10 - 13 * s, // centre the glow on the base ellipse
                  child: Container(
                    width: d * 1.7,
                    height: 26 * s,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [acc.withAlpha(widget.main ? 110 : 62), Colors.transparent])),
                  ),
                ),
                CustomPaint(size: Size(d + 14, 54 * s + 12), painter: _DomePainter(acc, widget.main || widget.mine, s)),
                Positioned(
                  bottom: 12 * s,
                  child: Text(widget.idea.emoji, style: TextStyle(fontSize: 20 * s, shadows: const [Shadow(blurRadius: 10, color: Colors.black54)])),
                ),
                if (widget.main)
                  Positioned(
                    left: 6 * s,
                    top: 2 * s,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 5 * s, vertical: 1.5 * s),
                      decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(6)),
                      child: Text('اینجا', style: TextStyle(color: Colors.black, fontSize: max(8, 9 * s), fontWeight: FontWeight.w900)),
                    ),
                  ),
                if (widget.people > 0)
                  Positioned(
                    right: 2,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(color: _glass, borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white24)),
                      child: Text('👤${widget.people}', style: TextStyle(color: _ink, fontSize: max(8, 9.5 * s), fontWeight: FontWeight.w800)),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 2),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 3.5 * s),
              decoration: BoxDecoration(
                color: _glass,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: widget.mine ? Colors.white.withAlpha(180) : acc.withAlpha(70)),
              ),
              child: Text(
                widget.idea.fa,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: _ink, fontSize: max(9.5, 11.5 * s), fontWeight: widget.main ? FontWeight.w900 : FontWeight.w700, height: 1.35),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Draws a glass dome: elliptical base, gradient glass, meridian ribs,
/// a lit rim and a beacon on top.
class _DomePainter extends CustomPainter {
  final Color accent;
  final bool hot;
  final double s;
  _DomePainter(this.accent, this.hot, this.s);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final baseY = h - 10;
    final r = w / 2 - 3;
    final dome = Path()
      ..moveTo(w / 2 - r, baseY)
      ..cubicTo(w / 2 - r, baseY - r * 1.15, w / 2 + r, baseY - r * 1.15, w / 2 + r, baseY)
      ..close();
    // body
    canvas.drawPath(
        dome,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, baseY - r), Offset(0, baseY), [Colors.white.withAlpha(hot ? 120 : 70), accent.withAlpha(hot ? 90 : 50), accent.withAlpha(24)], const [0, 0.6, 1]));
    // meridian ribs
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 * s + 0.3
      ..color = Colors.white.withAlpha(hot ? 90 : 55);
    for (var i = -2; i <= 2; i++) {
      final x = w / 2 + i * r * 0.32;
      canvas.drawPath(
          Path()
            ..moveTo(x, baseY)
            ..quadraticBezierTo(x + i * r * 0.05, baseY - r * 1.02, w / 2 + i * r * 0.02, baseY - r * 1.06),
          rib);
    }
    // latitude arc
    canvas.drawPath(
        Path()
          ..moveTo(w / 2 - r * 0.78, baseY - r * 0.38)
          ..quadraticBezierTo(w / 2, baseY - r * 0.62, w / 2 + r * 0.78, baseY - r * 0.38),
        rib);
    // lit rim
    canvas.drawPath(
        dome,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = hot ? 2 : 1.3
          ..color = accent.withAlpha(hot ? 240 : 170));
    // base ellipse
    canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, baseY), width: r * 2, height: r * 0.34),
        Paint()..shader = ui.Gradient.linear(Offset(w / 2 - r, baseY), Offset(w / 2 + r, baseY), [accent.withAlpha(60), accent.withAlpha(190), accent.withAlpha(60)]));
    // beacon
    final top = Offset(w / 2, baseY - r * 1.08);
    canvas.drawCircle(top, 9 * s, Paint()..shader = ui.Gradient.radial(top, 9 * s, [accent.withAlpha(hot ? 170 : 110), accent.withAlpha(0)]));
    canvas.drawCircle(top, 2.2 * s, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _DomePainter old) => old.hot != hot || old.accent != accent || old.s != s;
}

class _Astronaut extends StatelessWidget {
  final Traveller t;
  final double scale;
  final Color accent;
  final VoidCallback onTap;
  const _Astronaut({required this.t, required this.scale, required this.accent, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = scale;
    final w = 34 * s + 10;
    return Semantics(
      button: true,
      label: '${t.name} – سطح ${t.levelName}',
      child: GestureDetector(
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // name tag, with a mentor ring when they teach
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _glass,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: t.mentor ? const Color(0xFFFFD166).withAlpha(170) : Colors.white.withAlpha(30)),
            ),
            child: Text('${t.avatar} ${t.name.length > 9 ? '${t.name.substring(0, 9)}…' : t.name}${t.mentor ? ' 🎓' : ''}',
                maxLines: 1, style: TextStyle(color: _ink, fontSize: max(9.0, 10.0 * s), fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 1),
          SizedBox(width: w, height: w * 1.25, child: CustomPaint(painter: _SuitPainter(accent, s, t.user.hashCode))),
        ]),
      ),
    );
  }
}

/// A small suited traveller: helmet with a lit visor, backpack, soft ground
/// shadow and a breathing light. Drawn procedurally so it stays crisp.
class _SuitPainter extends CustomPainter {
  final Color accent;
  final double s;
  final int seed;
  _SuitPainter(this.accent, this.s, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cx = w / 2;
    final headR = w * 0.24;
    final headY = h * 0.30;
    // ground shadow
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h - 3 * s), width: w * 0.66, height: w * 0.16),
        Paint()..color = Colors.black.withAlpha(90)..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * s));
    // legs
    for (final d in [-1.0, 1.0]) {
      final hip = Offset(cx + d * headR * 0.45, h * 0.64);
      final foot = Offset(cx + d * headR * 0.62, h * 0.93);
      canvas.drawLine(hip, foot, Paint()
        ..strokeWidth = 4.2 * s
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFD8DCE8));
      canvas.drawLine(hip, foot, Paint()
        ..strokeWidth = 1.4 * s
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withAlpha(160));
      canvas.drawCircle(foot, 2.2 * s, Paint()..color = const Color(0xFF9AA0B4));
    }
    // backpack
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx + headR * 1.1, h * 0.5), width: w * 0.3, height: h * 0.3), Radius.circular(w * 0.08)),
        Paint()..shader = ui.Gradient.linear(Offset(cx, h * 0.35), Offset(cx, h * 0.65), [const Color(0xFF6E7590), const Color(0xFF3C4157)]));
    // torso
    final torso = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.53), width: w * 0.52, height: h * 0.32), Radius.circular(w * 0.16));
    canvas.drawRRect(torso, Paint()..shader = ui.Gradient.linear(Offset(cx - w * 0.26, 0), Offset(cx + w * 0.26, 0), [const Color(0xFFFFFFFF), const Color(0xFFCBD0DF), const Color(0xFF8A90A6)], const [0, 0.55, 1]));
    // chest panel + breathing light
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, h * 0.53), width: w * 0.24, height: h * 0.12), Radius.circular(w * 0.04)),
        Paint()..color = const Color(0xFF2C3149));
    canvas.drawCircle(Offset(cx, h * 0.53), w * 0.045, Paint()..color = accent.withAlpha(220));
    canvas.drawCircle(Offset(cx, h * 0.53), w * 0.09, Paint()..shader = ui.Gradient.radial(Offset(cx, h * 0.53), w * 0.09, [accent.withAlpha(120), accent.withAlpha(0)]));
    // arms
    for (final d in [-1.0, 1.0]) {
      final sh = Offset(cx + d * w * 0.24, h * 0.44);
      final hand = Offset(cx + d * w * 0.31, h * 0.60);
      canvas.drawLine(sh, hand, Paint()
        ..strokeWidth = 4.0 * s
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFE4E8F4));
      canvas.drawCircle(hand, 2.4 * s, Paint()..color = accent.withAlpha(230));
    }
    // helmet
    final head = Offset(cx, headY);
    canvas.drawCircle(head, headR * 1.16, Paint()..color = Colors.white.withAlpha(40));
    canvas.drawCircle(head, headR, Paint()..shader = ui.Gradient.radial(head - Offset(headR * 0.3, headR * 0.3), headR * 1.4, [Colors.white, const Color(0xFFDDE2F0), const Color(0xFF9BA2B8)], const [0, 0.6, 1]));
    // visor
    final visor = Rect.fromCenter(center: head + Offset(0, headR * 0.08), width: headR * 1.3, height: headR * 1.05);
    canvas.drawOval(visor, Paint()..shader = ui.Gradient.linear(visor.topLeft, visor.bottomRight, [const Color(0xFF20304F), Color.lerp(const Color(0xFF20304F), accent, 0.55)!, const Color(0xFF0C1224)], const [0, 0.5, 1]));
    // visor reflection
    canvas.drawArc(Rect.fromCenter(center: head + Offset(0, headR * 0.08), width: headR * 1.15, height: headR * 0.9), pi * 1.05, pi * 0.55, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * s
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withAlpha(170));
    // helmet rim
    canvas.drawCircle(head, headR, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * s
      ..color = accent.withAlpha(190));
    // rank dot
    if (seed.isEven) canvas.drawCircle(head + Offset(headR * 0.72, -headR * 1.0), 2.2 * s, Paint()..color = const Color(0xFFFFD166));
  }

  @override
  bool shouldRepaint(covariant _SuitPainter old) => old.accent != accent || old.s != s || old.seed != seed;
}

class _WorldWelcomeCard extends StatelessWidget {
  final GalaxyWorld world;
  final WorldPack pack;
  final WorldStat stat;
  final WWord word;
  final Color accent;
  final VoidCallback onStart, onWord;
  const _WorldWelcomeCard({required this.world, required this.pack, required this.stat, required this.word, required this.accent, required this.onStart, required this.onWord});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            decoration: BoxDecoration(
              color: const Color(0xD90A0D20),
              borderRadius: BorderRadius.circular(21),
              border: Border.all(color: accent.withAlpha(105)),
              boxShadow: [BoxShadow(color: accent.withAlpha(28), blurRadius: 24, spreadRadius: -7)],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(pack.theme.ambientFa, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: accent, fontSize: 9.5, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text('به ${world.fa} خوش آمدی', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w900)),
                  Text(pack.greetingFa, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _soft, fontSize: 10.5, height: 1.45)),
                ])),
                const SizedBox(width: 8),
                SizedBox(width: 44, height: 44, child: Stack(alignment: Alignment.center, children: [
                  SizedBox(width: 42, height: 42, child: CircularProgressIndicator(value: stat.value.clamp(0.0, 1.0).toDouble(), strokeWidth: 3, backgroundColor: Colors.white12, color: accent)),
                  BodyThumb(world.body, size: 30),
                ])),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: Material(
                  color: accent.withAlpha(18),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onWord, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7), child: Row(children: [
                    Icon(Icons.volume_up_rounded, color: accent, size: 15),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${word.en}  •  ${word.fa}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.w800))),
                  ]))),
                )),
                const SizedBox(width: 7),
                Material(
                  color: accent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onStart, child: const Padding(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.rocket_launch_rounded, color: Color(0xFF08101D), size: 14), SizedBox(width: 5), Text('شروع', style: TextStyle(color: Color(0xFF08101D), fontWeight: FontWeight.w900, fontSize: 10.5))]))),
                ),
              ]),
            ]),
          ),
        ),
      );
}

class _IdeaTile extends StatelessWidget {
  final WorldIdea idea;
  final int index;
  final Color accent;
  final bool active;
  final VoidCallback onTap;
  const _IdeaTile({required this.idea, required this.index, required this.accent, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: active ? accent.withAlpha(42) : const Color(0xD9111428),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            height: 124,
            padding: const EdgeInsets.fromLTRB(11, 10, 10, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: active ? accent.withAlpha(175) : Colors.white.withAlpha(22)),
              gradient: active ? LinearGradient(colors: [accent.withAlpha(34), Colors.transparent], begin: Alignment.topRight, end: Alignment.bottomLeft) : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 35, height: 35, alignment: Alignment.center, decoration: BoxDecoration(color: accent.withAlpha(32), borderRadius: BorderRadius.circular(12), border: Border.all(color: accent.withAlpha(70))), child: Text(idea.emoji, style: const TextStyle(fontSize: 18))),
                const Spacer(),
                Text('${(index + 1).toString().padLeft(2, '0')}', style: TextStyle(color: accent.withAlpha(190), fontSize: 10, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 8),
              Text(idea.fa, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 12.5)),
              const SizedBox(height: 3),
              Expanded(child: Text(idea.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _soft, fontSize: 10.5, height: 1.45))),
              Align(alignment: AlignmentDirectional.centerEnd, child: Icon(Icons.arrow_back_rounded, color: accent, size: 16)),
            ]),
          ),
        ),
      );
}

// ------------------------------------------------------------------ bottom sheet
const _sheetTabs = [
  (Icons.science_rounded, 'ایده‌ها', '🧪'),
  (Icons.auto_awesome_rounded, 'شگفتی‌ها', '✨'),
  (Icons.people_alt_rounded, 'هم‌سفرها', '👥'),
  (Icons.rocket_launch_rounded, 'سفر', '🚀'),
];

class _WorldSheet extends StatelessWidget {
  final _WorldPageState state;
  final ScrollController controller;
  const _WorldSheet({required this.state, required this.controller});

  @override
  Widget build(BuildContext context) {
    final pack = state.pack;
    final acc = pack.theme.glow;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xF2141830), Color(0xF70A0C1C)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border.all(color: acc.withAlpha(80)),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(150), blurRadius: 40, offset: const Offset(0, -6)), BoxShadow(color: acc.withAlpha(54), blurRadius: 36, spreadRadius: -6)],
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: state._sheetTab,
        builder: (context, tab, _) => ListView(controller: controller, padding: const EdgeInsets.fromLTRB(16, 8, 16, 34), children: [
          Center(child: Container(width: 46, height: 4.5, decoration: BoxDecoration(color: Colors.white.withAlpha(82), borderRadius: BorderRadius.circular(4)))),
          const SizedBox(height: 11),
          Row(children: [
            SizedBox(width: 36, height: 36, child: BodyThumb(state.world.body, size: 36)),
            const SizedBox(width: 9),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${state.world.fa} • مرکز فرماندهی', style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 13)),
              Text('${state.pack.ideas.length} مأموریت  •  ${state.pack.beauties.length} شگفتی  •  سطح ${state.stat.level}', style: TextStyle(color: acc, fontSize: 10, fontWeight: FontWeight.w800)),
            ])),
            Icon(Icons.auto_awesome_rounded, color: acc, size: 18),
          ]),
          const SizedBox(height: 11),
          // the sheet's heading, while collapsed, is just the tabs
          Row(children: [
            for (var i = 0; i < _sheetTabs.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 5),
                  child: _SheetTab(
                    icon: _sheetTabs[i].$1,
                    label: _sheetTabs[i].$2,
                    active: tab == i,
                    accent: acc,
                    badge: i == 1
                        ? '${state.fx.length}'
                        : (i == 2 && state.travellers.isNotEmpty ? '${state.travellers.length}' : null),
                    onTap: () => state._sheet(i, open: false),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            child: Column(
              key: ValueKey(tab),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (tab == 0) ..._ideas(context),
                if (tab == 1) ..._wonders(context),
                if (tab == 2) ..._people(context),
                if (tab == 3) ..._travel(context),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _leadBox(String emoji, Color accent) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: [accent.withAlpha(110), accent.withAlpha(30)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          border: Border.all(color: accent.withAlpha(140)),
        ),
        alignment: Alignment.center,
        child: Text(emoji, style: const TextStyle(fontSize: 19)),
      );

  List<Widget> _ideas(BuildContext context) {
    final pack = state.pack;
    final acc = pack.theme.glow;
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 920 ? 3 : 2;
    final tileWidth = (width - 44 - (columns - 1) * 9) / columns;
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [acc.withAlpha(52), acc.withAlpha(12), const Color(0x14101830)], begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: acc.withAlpha(90)),
          boxShadow: [BoxShadow(color: acc.withAlpha(22), blurRadius: 22, spreadRadius: -8)],
        ),
        child: Row(children: [
          _leadBox('🗣️', acc),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('«${pack.greetingEn}»', textDirection: TextDirection.ltr, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 14, height: 1.35)),
            const SizedBox(height: 3),
            Text(pack.greetingFa, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _soft, fontSize: 11.5, height: 1.5)),
          ])),
          IconButton(tooltip: 'شنیدن جمله', onPressed: () => Voice.say(pack.greetingEn), icon: Icon(Icons.volume_up_rounded, color: acc)),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        const Expanded(child: _SheetHeading('🚀', 'مأموریت‌های این سیاره')),
        Text('${pack.ideas.length} فعالیت', style: TextStyle(color: acc, fontSize: 10.5, fontWeight: FontWeight.w800)),
      ]),
      Wrap(
        spacing: 9,
        runSpacing: 9,
        children: [
          for (var i = 0; i < pack.ideas.length; i++)
            SizedBox(
              width: tileWidth.toDouble(),
              child: _IdeaTile(
                idea: pack.ideas[i],
                index: i,
                accent: acc,
                active: state.mySpot == i,
                onTap: () => state._idea(pack.ideas[i], spot: i < 6 ? i : state.mySpot),
              ),
            ),
        ],
      ),
    ];
  }

  List<Widget> _wonders(BuildContext context) {
    final pack = state.pack;
    final acc = pack.theme.glow;
    final pins = Uni.pins(state.world.id);
    final on = state.fx;
    return [
      Text('روی هر شگفتی بزن تا در آسمان ظاهر شود؛ نگه دار = سنجاق همیشگی 📌', style: const TextStyle(color: _soft, fontSize: 12, height: 1.6)),
      const SizedBox(height: 8),
      for (final b in pack.beauties)
        _PanelCard(
          accent: acc,
          active: on.contains(b.fx) || state.spotlight == b.fx,
          onTap: () => state.summon(b),
          onLongPress: () async {
            await Uni.togglePin(state.world.id, b.fx);
            if (context.mounted) toast(context, pins.contains(b.fx) ? 'سنجاق برداشته شد' : '📌 «${b.fa}» همیشه در این جهان دیده می‌شود');
          },
          child: Row(children: [
            _leadBox(b.emoji, acc),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.fa, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text('${b.en} – ${b.desc}', style: const TextStyle(color: _soft, fontSize: 11.5, height: 1.45)),
              ]),
            ),
            if (pins.contains(b.fx))
              Icon(Icons.push_pin_rounded, color: acc, size: 17)
            else
              Icon(on.contains(b.fx) ? Icons.visibility_rounded : Icons.visibility_outlined, color: on.contains(b.fx) ? acc : _soft.withAlpha(140), size: 18),
          ]),
        ),
    ];
  }

  List<Widget> _people(BuildContext context) {
    final pack = state.pack;
    final acc = pack.theme.glow;
    final l = state.travellers;
    return [
      if (!Social.online) loginNotice(context),
      if (state.socialErr != null) InfoBox(state.socialErr!, color: kOrange),
      if (Social.online) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: Colors.white.withAlpha(12), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: Uni.invisible,
            onChanged: (v) async {
              await Uni.setInvisible(v);
              Social.enter(state.world.id, spot: state.mySpot);
              if (context.mounted) toast(context, v ? 'حالت نامرئی: دیگران تو را نمی‌بینند 🫥' : 'دیگران تو را در جهان‌ها می‌بینند 🟢');
            },
            title: const Text('حالت نامرئی', style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
            subtitle: const Text('وقتی روشن است، در فهرست هم‌سفرها دیده نمی‌شوی', style: TextStyle(color: _soft, fontSize: 11.5)),
          ),
        ),
        Row(children: [
          Expanded(child: _ActionBtn(icon: Icons.meeting_room_rounded, label: 'اتاق‌ها', accent: acc, onTap: () => showRoomsSheet(context, pack, kind: pack.id == 'series' ? 'watch' : 'pod'))),
          const SizedBox(width: 8),
          Expanded(child: _ActionBtn(emoji: '🏮', label: 'فانوس سؤال', accent: acc, onTap: () => openBeacon(context, pack))),
        ]),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(l.isEmpty ? 'الان کس دیگری در ${state.world.fa} نیست. یک اتاق بساز تا بقیه بیایند!' : '${l.length} هم‌سفر در ${state.world.fa}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 13.5)),
        ),
        for (final t in l)
          _PanelCard(
            accent: acc,
            onTap: () => showTravellerCard(context, t, pack),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(shape: BoxShape.circle, color: acc.withAlpha(50), border: Border.all(color: acc.withAlpha(150))),
                alignment: Alignment.center,
                child: Text(t.avatar, style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t.name}${t.mentor ? ' 🎓' : ''}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text('سطح ${t.levelName} • ${t.spot < pack.ideas.length ? pack.ideas[t.spot].fa : ''}', style: const TextStyle(color: _soft, fontSize: 12)),
                ]),
              ),
              const Icon(Icons.more_horiz_rounded, color: _soft),
            ]),
          ),
      ],
    ];
  }

  List<Widget> _travel(BuildContext context) {
    final here = state.world.id;
    final acc = state.pack.theme.glow;
    final links = state.pack.ideas.where((i) => i.action == 'travel').map((i) => i.arg).toSet();
    return [
      Row(children: [
        Expanded(child: _ActionBtn(emoji: '✨', label: 'صورت فلکی دوستان', accent: acc, onTap: () => showFriendsSheet(context, onJump: state._travel))),
        const SizedBox(width: 8),
        Expanded(child: _ActionBtn(emoji: '🛂', label: 'گذرنامه (${Uni.passport.length})', accent: acc, onTap: () => showPassport(context))),
      ]),
      const SizedBox(height: 16),
      if (links.isNotEmpty) ...[
        const _SheetHeading('🌀', 'کرم‌چاله‌های این جهان'),
        for (final id in links)
          if (worldById(id) != null)
            _PanelCard(
              accent: acc,
              onTap: () => state._travel(id),
              child: Row(children: [
                SizedBox(width: 38, height: 38, child: BodyThumb(worldById(id)!.body, size: 38)),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(worldById(id)!.fa, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text(worldById(id)!.blurb, style: const TextStyle(color: _soft, fontSize: 11.5, height: 1.4)),
                  ]),
                ),
                Icon(Icons.rocket_launch_rounded, color: acc, size: 18),
              ]),
            ),
        const SizedBox(height: 8),
      ],
      const _SheetHeading('🪐', 'پرش به هر جهان'),
      Wrap(spacing: 7, runSpacing: 7, children: [
        for (final w in kWorlds)
          if (w.id != here)
            Material(
              color: Colors.white.withAlpha(14),
              shape: StadiumBorder(side: BorderSide(color: w.body.accent.withAlpha(Uni.stamped(w.id) ? 130 : 50))),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => state._travel(w.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(width: 20, height: 20, child: BodyThumb(w.body, size: 20)),
                    const SizedBox(width: 6),
                    Text(w.fa, style: const TextStyle(color: _ink, fontSize: 12.5, fontWeight: FontWeight.w700)),
                    if (!Uni.stamped(w.id)) ...[const SizedBox(width: 4), Container(width: 5, height: 5, decoration: BoxDecoration(color: w.body.accent, shape: BoxShape.circle))],
                  ]),
                ),
              ),
            ),
      ]),
      const SizedBox(height: 8),
      const Text('• یعنی هنوز به آن جهان سفر نکرده‌ای', style: TextStyle(color: _soft, fontSize: 11)),
    ];
  }
}

/// A premium card for rows inside the bottom sheet: accent gradient when
/// active, hairline border, soft press feedback.
class _PanelCard extends StatelessWidget {
  final Widget child;
  final Color accent;
  final bool active;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const _PanelCard({required this.child, required this.accent, this.active = false, this.onTap, this.onLongPress});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: active ? accent.withAlpha(46) : Colors.white.withAlpha(13),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: active ? accent.withAlpha(170) : Colors.white.withAlpha(20))),
              child: child,
            ),
          ),
        ),
      );
}

class _SheetHeading extends StatelessWidget {
  final String emoji, text;
  const _SheetHeading(this.emoji, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 2),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 7),
          Text(text, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 13.5)),
        ]),
      );
}

/// One of the four sheet tabs: icon + label in a glass pill.
class _SheetTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color accent;
  final String? badge;
  final VoidCallback onTap;
  const _SheetTab({required this.icon, required this.label, required this.active, required this.accent, this.badge, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: active,
        label: label,
        child: Material(
          color: active ? accent.withAlpha(70) : Colors.white.withAlpha(16),
          shape: StadiumBorder(side: BorderSide(color: active ? accent.withAlpha(220) : Colors.white.withAlpha(22))),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 16, color: active ? Colors.white : _soft),
                const SizedBox(width: 5),
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: active ? Colors.white : _soft, fontSize: 11.5, fontWeight: FontWeight.w800))),
                if (badge != null) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                    decoration: BoxDecoration(color: active ? Colors.white24 : Colors.white12, borderRadius: BorderRadius.circular(7)),
                    child: Text(badge!, style: TextStyle(color: active ? Colors.white : _soft, fontSize: 9, fontWeight: FontWeight.w800)),
                  ),
                ],
              ]),
            ),
          ),
        ),
      );
}

/// Full-width tonal action button used inside the sheet.
class _ActionBtn extends StatelessWidget {
  final IconData? icon;
  final String? emoji;
  final String label;
  final Color accent;
  final VoidCallback onTap;
  const _ActionBtn({this.icon, this.emoji, required this.label, required this.accent, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: accent.withAlpha(34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: accent.withAlpha(90))),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (emoji != null) Text(emoji!, style: const TextStyle(fontSize: 16)) else Icon(icon, color: accent, size: 18),
              const SizedBox(width: 7),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 12.5))),
            ]),
          ),
        ),
      );
}

/// «گذرنامه‌ی کیهانی» – stamps of the worlds you visited.
Future<void> showPassport(BuildContext context) async {
  final p = Uni.passport;
  final stamped = p.length;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      height: MediaQuery.of(ctx).size.height * 0.78,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xF2141830), Color(0xF7070916)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(children: [
        const SizedBox(height: 10),
        Container(width: 42, height: 4.5, decoration: BoxDecoration(color: Colors.white.withAlpha(70), borderRadius: BorderRadius.circular(4))),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFFFFD166), Color(0xFFB8862A)]), border: Border.all(color: Colors.white.withAlpha(70))),
              alignment: Alignment.center,
              child: const Text('🛂', style: TextStyle(fontSize: 19)),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('گذرنامه‌ی کیهانی', style: TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 16)),
                Text('$stamped از ${kWorlds.length} جهان مهر خورده', style: const TextStyle(color: _soft, fontSize: 11.5)),
              ]),
            ),
            Text('${(100 * stamped / max(1, kWorlds.length)).round()}٪', style: const TextStyle(color: Color(0xFFFFD166), fontWeight: FontWeight.w900, fontSize: 15)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: stamped / max(1, kWorlds.length), minHeight: 5, backgroundColor: Colors.white.withAlpha(22), color: const Color(0xFFFFD166)),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.82),
            itemCount: kWorlds.length,
            itemBuilder: (_, i) {
              final w = kWorlds[i];
              final has = p.containsKey(w.id);
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: has ? LinearGradient(colors: [w.body.accent.withAlpha(60), w.body.accent.withAlpha(14)], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
                  color: has ? null : Colors.white.withAlpha(10),
                  border: Border.all(color: has ? w.body.accent.withAlpha(190) : Colors.white.withAlpha(22), width: has ? 1.6 : 1),
                ),
                padding: const EdgeInsets.all(6),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Opacity(opacity: has ? 1 : 0.28, child: SizedBox(width: 44, height: 44, child: BodyThumb(w.body, size: 44))),
                  const SizedBox(height: 5),
                  Text(w.fa, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: has ? _ink : _soft, fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(height: 1),
                  Text(has ? '✓ مهر خورده' : '🔒', style: TextStyle(fontSize: 10, color: has ? const Color(0xFF5BE49B) : _soft)),
                ]),
              );
            },
          ),
        ),
      ]),
    ),
  );
}

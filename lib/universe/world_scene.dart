import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../cosmos/cosmos_data.dart';
import '../cosmos/cosmos_render.dart';
import 'uni_ideas.dart';

// =====================================================================
//  Shavix 7.2 – the surface of a world (procedural, no image assets)
//   sky gradient · real spectral star field · Milky Way over the horizon ·
//   atmospheric scattering · bodies in the sky (the cosmos renderer) ·
//   layered terrain (dunes, craters, ocean, clouds, lava, ice, lakes,
//   station, nebula) with ridge light + distance haze · a glowing path
//   between the 6 camps · and the living wonders («fx»): every Beauty of
//   uni_packs_*.dart has a painter here.
// =====================================================================

/// Normalised camp positions (bottom = near, top = far).
List<Offset> campSpots(String terrain) {
  if (terrain == 'ocean') {
    return const [Offset(0.27, 0.90), Offset(0.73, 0.84), Offset(0.32, 0.77), Offset(0.70, 0.71), Offset(0.40, 0.665), Offset(0.62, 0.625)];
  }
  return const [Offset(0.28, 0.88), Offset(0.72, 0.80), Offset(0.34, 0.715), Offset(0.68, 0.64), Offset(0.40, 0.575), Offset(0.61, 0.525)];
}

/// Perspective scale of a point on the ground (1 = nearest).
double depthScale(double ny) => (0.35 + (ny - 0.45) / 0.45 * 0.65).clamp(0.3, 1.0);

double horizonOf(String terrain) => terrain == 'ocean' ? 0.47 : (terrain == 'clouds' || terrain == 'nebula' ? 0.50 : 0.45);

class _P {
  final double x, y, s, p;
  const _P(this.x, this.y, this.s, this.p);
}

List<_P> _rand(int n, int seed) {
  final r = Random(seed);
  return List.generate(n, (_) => _P(r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextDouble() * 6.283));
}

final _stars = _rand(260, 11);

/// Real spectral stars (blue O/B … red M) for the sky above the horizon.
final List<SkyStar> _skyStars = Sky.make(300, 21);

final _motes = _rand(70, 23);
final _flakes = _rand(110, 37);
final _drops = _rand(120, 41);
final _meteors = _rand(6, 53);
final _crat = _rand(14, 61);
final _blobs = _rand(26, 71);
final _trees = _rand(18, 83);
final _city = _rand(90, 97);

class WorldScenePainter extends CustomPainter {
  final WorldPack pack;
  final double t;
  final Set<String> fx;
  final String? spotlight; // the wonder that was just summoned
  final double progress; // 0..1 of this world
  final int flags;
  final int learned, mastered;
  final bool calm; // focus mode: only sky + a few quiet effects
  WorldScenePainter({
    required this.pack,
    required this.t,
    required this.fx,
    this.spotlight,
    this.progress = 0,
    this.flags = 0,
    this.learned = 0,
    this.mastered = 0,
    this.calm = false,
    super.repaint,
  });

  WorldTheme get th => pack.theme;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final w = size.width, h = size.height;
    final hz = horizonOf(th.terrain) * h;

    // focus mode: a quiet sky, the ground and the trail – nothing else moves
    if (calm) {
      _skyGradient(canvas, size, hz);
      _starsPaint(canvas, size, hz);
      _horizonHaze(canvas, size, hz);
      _terrain(canvas, size, hz);
      _path(canvas, size);
      if (_on('rain')) _rain(canvas, size);
      if (_on('snow')) _snow(canvas, size);
      _grade(canvas, size, hz);
      return;
    }

    // ---------------------------------------------------------- sky
    _skyGradient(canvas, size, hz);
    _milkyBand(canvas, size, hz);
    _starsPaint(canvas, size, hz);
    if (_on('aurora')) _aurora(canvas, size, hz);
    if (_on('bands')) _bands(canvas, size, hz);
    if (_on('sunset')) _sunset(canvas, size, hz, th.glow);
    if (_on('bluesunset')) _sunset(canvas, size, hz, const Color(0xFF6FB6FF));
    if (_on('glow')) _horizonGlow(canvas, size, hz);
    _skyBodies(canvas, size, hz);
    if (_on('rings')) _skyRings(canvas, size, hz);
    if (_on('hexagon')) _hexagon(canvas, size);
    if (_on('trails')) _trails(canvas, size);
    if (_on('constellation')) _constellation(canvas, size, hz);
    if (_on('twinkle')) _twinkle(canvas, size, hz);
    if (_on('bluedot')) _dot(canvas, Offset(w * 0.18, hz * 0.32), 2.4, const Color(0xFF7FB8FF));
    if (_on('moons')) _moons(canvas, size, hz);
    if (_on('satellites')) _satellite(canvas, size, hz);
    if (_on('meteors')) _meteorsPaint(canvas, size, hz);
    if (_on('comet')) _comet(canvas, size, hz);
    if (_on('clouds')) _skyClouds(canvas, size, hz);
    if (_on('storm')) _storm(canvas, size, hz);
    if (_on('lightning')) _lightning(canvas, size, hz);
    if (_on('islands')) _floatIslands(canvas, size, hz);
    if (_on('screen')) _screen(canvas, size, hz);
    if (_on('rainbow')) _rainbow(canvas, size, hz);
    if (_on('fireworks')) _fireworks(canvas, size, hz);
    if (_on('trophies')) _trophies(canvas, size, hz);
    if (_on('ships')) _ships(canvas, size, hz);
    if (_on('jets')) _jets(canvas, size, hz);
    _horizonHaze(canvas, size, hz);

    // ---------------------------------------------------------- terrain
    _terrain(canvas, size, hz);
    if (_on('cliffs')) _cliffs(canvas, size, hz);
    if (_on('city')) _cityLights(canvas, size, hz);
    if (_on('trees')) _treesPaint(canvas, size, hz);
    if (_on('craters') && th.terrain != 'craters') _craters(canvas, size, hz, 6);
    if (_on('cracks')) _cracks(canvas, size, hz);
    if (_on('ice')) _icePatches(canvas, size, hz);
    if (_on('lava') && th.terrain != 'lava') _lavaPool(canvas, size, hz);
    if (_on('lakes') && th.terrain != 'lakes') _lake(canvas, Offset(w * 0.78, hz + (h - hz) * 0.32), w * 0.2, h * 0.025);
    if (_on('waves')) _waves(canvas, size, hz);
    if (_on('heart')) _heart(canvas, size, hz);
    if (_on('terminator')) _terminatorShade(canvas, size, hz);
    if (_on('dunes') && th.terrain != 'dunes') _duneLayer(canvas, size, hz + (h - hz) * 0.25, th.ground[1].withAlpha(200), 0.9, 3);
    if (_on('geyser')) _geyser(canvas, size, hz);
    if (_on('whale')) _whale(canvas, size, hz);
    if (_on('antennas')) _antennas(canvas, size, hz);
    if (_on('domes')) _farDomes(canvas, size, hz);
    if (_on('tornado')) _tornado(canvas, size, hz);
    if (_on('flags') || flags > 0) _flags(canvas, size, hz);

    // ---------------------------------------------------------- path between camps
    _campPads(canvas, size);
    _path(canvas, size);
    if (_on('lanterns')) _lanterns(canvas, size);
    if (_on('rover')) _rover(canvas, size);
    if (_on('pulse')) _pulse(canvas, size);
    if (_on('bars')) _bars(canvas, size, hz);
    if (_on('capsules')) _capsules(canvas, size, hz);

    // ---------------------------------------------------------- air
    if (_on('fog')) _fog(canvas, size, hz);
    if (_on('smoke')) _smoke(canvas, size, hz);
    if (_on('dust')) _dust(canvas, size, hz);
    if (_on('heat')) _heat(canvas, size, hz);
    if (_on('wind')) _wind(canvas, size, hz);
    if (_on('snow')) _snow(canvas, size);
    if (_on('rain')) _rain(canvas, size);
    if (_on('bubbles')) _bubbles(canvas, size, hz);
    if (_on('fireflies')) _fireflies(canvas, size, hz);
    if (_on('diamond')) _diamonds(canvas, size, hz);
    if (_on('pages')) _pages(canvas, size, hz);
    if (_on('cards')) _cards(canvas, size, hz);
    if (_on('halo')) _halo(canvas, size, hz);
    if (_on('tilt')) _tiltLine(canvas, size, hz);

    // ---------------------------------------------------------- grade
    _grade(canvas, size, hz);
  }

  /// Cinematic grade: gentle warm/cool split, soft vignette, fine grain.
  void _grade(Canvas c, Size s, double hz) {
    final w = s.width, h = s.height;
    // lift the shadows slightly toward the world glow
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, h), [th.glow.withAlpha(10), Colors.transparent, th.ground.last.withAlpha(26)], const [0, 0.55, 1]));
    // vignette
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = ui.Gradient.radial(Offset(w / 2, h * 0.56), max(w, h) * 0.78, [Colors.transparent, Colors.black.withAlpha(52), Colors.black.withAlpha(150)], const [0.42, 0.78, 1]));
    // bottom fade so the sheet sits on a soft edge
    c.drawRect(Rect.fromLTWH(0, h * 0.9, w, h * 0.1), Paint()..shader = ui.Gradient.linear(Offset(0, h * 0.9), Offset(0, h), [Colors.transparent, Colors.black.withAlpha(110)]));
  }

  bool _on(String k) => fx.contains(k) || spotlight == k;
  double _amp(String k) => spotlight == k ? 1.0 : 0.75;

  // ================================================================ sky
  /// Nightness of this world's sky (0 = bright daylight, 1 = deep space).
  double get _night {
    final l = th.sky.first.computeLuminance();
    return ((0.12 - l) / 0.12).clamp(0.0, 1.0);
  }

  bool get _air => th.terrain != 'station' && th.terrain != 'nebula';

  void _skyGradient(Canvas c, Size s, double hz) {
    final n = _night;
    final top = th.sky.first;
    final mid = th.sky.length > 1 ? th.sky[1] : th.sky.first;
    final low = th.sky.last;
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, hz * 1.06), [Color.lerp(top, Colors.black, 0.28 * n)!, mid, low], const [0, 0.58, 1]));
    // zenith shadow for depth
    c.drawRect(Rect.fromLTWH(0, 0, s.width, hz * 0.5), Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, hz * 0.5), [Colors.black.withAlpha((90 * n).round() + 24), Colors.transparent]));
    // atmospheric scattering near the horizon (brighter, desaturated band)
    if (_air) {
      final warm = Color.lerp(low, Colors.white, 0.42)!;
      c.drawRect(
          Rect.fromLTWH(0, hz * 0.58, s.width, hz * 0.46),
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, hz * 0.58), Offset(0, hz * 1.02),
                [warm.withAlpha(0), warm.withAlpha((110 * (1 - 0.5 * n)).round()), warm.withAlpha((170 * (1 - 0.6 * n)).round())], const [0, 0.6, 1]));
    }
  }

  void _milkyBand(Canvas c, Size s, double hz) {
    final n = _night;
    if (n < 0.35 || th.terrain == 'station') return;
    final sky = Rect.fromLTWH(0, 0, s.width, hz);
    c.save();
    c.clipRect(sky);
    // rotate a wide copy of the Milky Way so it arcs diagonally across the sky
    c.save();
    c.translate(s.width * 0.5, hz * 0.5);
    c.rotate(-0.42);
    Sky.milkyWay(c, Size(s.width * 1.5, hz * 1.9), t, opacity: 0.5 * n);
    c.restore();
    // horizon glow so the band sinks into the air
    c.drawRect(Rect.fromLTWH(0, hz * 0.72, s.width, hz * 0.28), Paint()..shader = ui.Gradient.linear(Offset(0, hz * 0.72), Offset(0, hz), [Colors.transparent, th.sky.last.withAlpha(120)]));
    c.restore();
  }

  void _starsPaint(Canvas c, Size s, double hz) {
    final n = _night;
    if (n <= 0.02) return;
    final sky = Rect.fromLTWH(0, 0, s.width, hz);
    c.save();
    c.clipRect(sky);
    final p = Paint();
    final glow = Paint()..blendMode = BlendMode.screen;
    final k = 0.55 + 0.45 * n;
    for (final st in _skyStars) {
      final x = ((st.x + t * 0.0009 * (0.3 + st.depth)) % 1.0) * s.width;
      final y = ((st.y + t * 0.00027 * (0.3 + st.depth)) % 1.0) * hz;
      // dim toward the horizon where the atmosphere is thickest
      final fade = (1 - pow(y / hz, 2.4)).clamp(0.0, 1.0);
      if (fade <= 0.01) continue;
      final tw = 0.78 + 0.22 * sin(t * st.speed + st.phase);
      final a = (255 * tw * fade * k * (0.45 + 0.55 * min(1.0, st.r / 1.2))).round().clamp(0, 255);
      final o = Offset(x, y);
      p.color = st.color.withAlpha(a);
      c.drawCircle(o, st.r, p);
      if (st.r > 1.5) {
        glow.shader = ui.Gradient.radial(o, st.r * 6, [st.color.withAlpha((90 * tw * fade).round()), st.color.withAlpha(0)]);
        c.drawCircle(o, st.r * 6, glow);
        glow.shader = null;
        glow
          ..color = st.color.withAlpha((110 * tw * fade).round())
          ..strokeWidth = 0.7;
        c.drawLine(o - Offset(st.r * 6, 0), o + Offset(st.r * 6, 0), glow);
        c.drawLine(o - Offset(0, st.r * 6), o + Offset(0, st.r * 6), glow);
      }
    }
    c.restore();
  }

  /// Thin luminous haze that ties the sky to the ground.
  void _horizonHaze(Canvas c, Size s, double hz) {
    final col = Color.lerp(th.sky.last, Colors.white, 0.28)!.withAlpha((150 * (1 - 0.45 * _night)).round());
    c.drawRect(Rect.fromLTWH(0, hz - s.height * 0.09, s.width, s.height * 0.09), Paint()..shader = ui.Gradient.linear(Offset(0, hz - s.height * 0.09), Offset(0, hz), [col.withAlpha(0), col]));
    // a hairline of light on the horizon itself
    c.drawRect(Rect.fromLTWH(0, hz - 1.2, s.width, 1.6), Paint()..color = Colors.white.withAlpha(46));
  }

  void _dot(Canvas c, Offset o, double r, Color col) {
    c.drawCircle(o, r * 4, Paint()..shader = ui.Gradient.radial(o, r * 4, [col.withAlpha(120), col.withAlpha(0)]));
    c.drawCircle(o, r, Paint()..color = col);
  }

  Offset _bodyPos(Size s, double hz) {
    if (th.terrain == 'station' && th.skyBodies.isNotEmpty && th.skyBodies.first == 'sun') return Offset(s.width * 0.5, -s.width * 0.05);
    return Offset(s.width * 0.74, hz * 0.34);
  }

  double _bodyR(Size s) {
    final id = th.skyBodies.isEmpty ? '' : th.skyBodies.first;
    final b = Cosmos.body(id);
    final m = s.width;
    if (th.terrain == 'station' && id == 'sun') return m * 0.42;
    if (b.kind == BodyKind.star) return m * 0.07;
    if (b.kind == BodyKind.galaxy || b.kind == BodyKind.nebula) return m * 0.42;
    if (b.kind == BodyKind.blackHole) return m * 0.2;
    if (id == 'sun') return m * (pack.id == 'accent' ? 0.17 : 0.06);
    if (id == 'jupiter' || id == 'saturn') return m * 0.26;
    return m * 0.13;
  }

  void _skyBodies(Canvas c, Size s, double hz) {
    if (th.skyBodies.isEmpty) return;
    final main = Cosmos.body(th.skyBodies.first);
    final p = _bodyPos(s, hz);
    final r = _bodyR(s) * (_on('skygiant') ? 1.0 + 0.03 * sin(t * 0.8) : 1.0);
    final light = Offset(-s.width * 0.9, -hz * 0.2);
    if (main.kind == BodyKind.star) {
      CosmoPaint.star(c, main, p, r, t, detail: true, spikes: th.terrain != 'station');
      if (_on('flare')) _flares(c, p, r);
    } else {
      CosmoPaint.body(c, main, p, r, t, light: light, detail: true, moonPhase: main.id == 'moon' ? Cosmos.moonPhase() : null);
    }
    if (_on('eclipse')) {
      final ex = p.dx + r * 1.6 * cos(t * 0.05);
      c.drawCircle(Offset(ex, p.dy + r * 0.1), r * 0.22, Paint()..color = const Color(0xE6000000));
    }
    // secondary bodies, small
    for (var i = 1; i < th.skyBodies.length; i++) {
      final b = Cosmos.body(th.skyBodies[i]);
      final q = Offset(s.width * (0.18 + 0.16 * i), hz * (0.18 + 0.12 * i));
      CosmoPaint.body(c, b, q, s.width * 0.035, t, light: light, detail: false);
    }
  }

  void _flares(Canvas c, Offset p, double r) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final a = i * 1.26 + t * 0.05;
      final len = r * (0.25 + 0.15 * sin(t * 0.9 + i));
      final a0 = Offset(cos(a), sin(a)) * r * 0.98 + p;
      final a1 = Offset(cos(a + 0.22), sin(a + 0.22)) * r * 0.98 + p;
      final ctrl = Offset(cos(a + 0.11), sin(a + 0.11)) * (r + len * 2) + p;
      paint
        ..strokeWidth = r * 0.035
        ..color = const Color(0xFFFF7A2E).withAlpha((160 * _amp('flare')).round());
      c.drawPath(Path()
        ..moveTo(a0.dx, a0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, a1.dx, a1.dy), paint);
    }
  }

  void _aurora(Canvas c, Size s, double hz) {
    final cols = [const Color(0xFF3CFFB0), const Color(0xFF7A5CFF), const Color(0xFF29D3FF)];
    for (var k = 0; k < 3; k++) {
      final path = Path();
      final base = hz * (0.25 + k * 0.08);
      path.moveTo(0, base);
      for (var x = 0.0; x <= s.width; x += 12) {
        path.lineTo(x, base + sin(x / s.width * 6 + t * 0.4 + k) * hz * 0.05);
      }
      path.lineTo(s.width, base + hz * 0.25);
      path.lineTo(0, base + hz * 0.25);
      path.close();
      c.drawPath(
          path,
          Paint()
            ..blendMode = BlendMode.screen
            ..shader = ui.Gradient.linear(Offset(0, base), Offset(0, base + hz * 0.25), [cols[k].withAlpha((90 * _amp('aurora')).round()), cols[k].withAlpha(0)]));
    }
  }

  void _bands(Canvas c, Size s, double hz) {
    for (var i = 0; i < 6; i++) {
      final y = hz * (0.1 + i * 0.12) + sin(t * 0.2 + i) * 4;
      c.drawRect(Rect.fromLTWH(0, y, s.width, hz * 0.05), Paint()..color = (i.isEven ? const Color(0xFFFFE0B0) : const Color(0xFF8A5A30)).withAlpha(22));
    }
  }

  void _sunset(Canvas c, Size s, double hz, Color col) {
    c.drawRect(Rect.fromLTWH(0, hz * 0.55, s.width, hz * 0.5), Paint()..shader = ui.Gradient.linear(Offset(0, hz * 0.55), Offset(0, hz * 1.02), [col.withAlpha(0), col.withAlpha((150 * _amp('sunset')).round())]));
    final sp = Offset(s.width * 0.3, hz * 0.97);
    c.drawCircle(sp, s.width * 0.25, Paint()..shader = ui.Gradient.radial(sp, s.width * 0.25, [col.withAlpha(180), col.withAlpha(0)]));
  }

  void _horizonGlow(Canvas c, Size s, double hz) {
    final o = Offset(s.width / 2, hz);
    c.drawCircle(o, s.width * 0.7, Paint()..shader = ui.Gradient.radial(o, s.width * 0.7, [th.glow.withAlpha((80 * _amp('glow')).round()), th.glow.withAlpha(0)])..blendMode = BlendMode.screen);
  }

  void _skyRings(Canvas c, Size s, double hz) {
    final rect = Rect.fromCenter(center: Offset(s.width * 0.5, hz * 1.25), width: s.width * 2.6, height: hz * 1.5);
    for (var i = 0; i < 4; i++) {
      c.drawArc(
          rect.deflate(i * 9.0),
          pi * 1.05,
          pi * 0.9,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6.0 - i
            ..color = const Color(0xFFE8D2A0).withAlpha((70 - i * 12) + (spotlight == 'rings' ? 40 : 0)));
    }
  }

  void _hexagon(Canvas c, Size s) {
    final o = Offset(s.width * 0.25, s.height * 0.12);
    final r = s.width * 0.08;
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * pi / 3 + t * 0.03;
      final p = o + Offset(cos(a), sin(a) * 0.55) * r;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFBFE6FF).withAlpha((150 * _amp('hexagon')).round()));
  }

  void _trails(Canvas c, Size s) {
    final o = Offset(s.width * 0.74, s.height * 0.12);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 26; i++) {
      final r = 14.0 + i * 9;
      p.color = Colors.white.withAlpha(30 + (i % 4) * 12);
      c.drawArc(Rect.fromCircle(center: o, radius: r), i * 0.7 + t * 0.05, 0.9 + (i % 3) * 0.4, false, p);
    }
  }

  void _constellation(Canvas c, Size s, double hz) {
    final pts = <Offset>[for (var i = 0; i < 7; i++) Offset(s.width * (0.12 + 0.11 * i), hz * (0.2 + 0.14 * sin(i * 1.7)))];
    final line = Paint()
      ..strokeWidth = 1
      ..color = th.glow.withAlpha((110 * _amp('constellation')).round());
    for (var i = 0; i < pts.length - 1; i++) {
      c.drawLine(pts[i], pts[i + 1], line);
    }
    for (final p in pts) {
      _dot(c, p, 1.8, Colors.white);
    }
  }

  void _twinkle(Canvas c, Size s, double hz) {
    const cols = [Color(0xFFFF8080), Color(0xFF80FF9F), Color(0xFF80B4FF), Color(0xFFFFF080)];
    for (var i = 0; i < 12; i++) {
      final st = _stars[i * 7];
      final k = ((t * 2 + st.p) ~/ 1) % 4;
      _dot(c, Offset(st.x * s.width, st.y * hz * 0.7), 1.4, cols[k.toInt()]);
    }
  }

  void _moons(Canvas c, Size s, double hz) {
    for (var i = 0; i < 3; i++) {
      final a = t * (0.035 + i * 0.022) + i * 2.1;
      final o = Offset(s.width * (0.5 + 0.42 * cos(a)), hz * (0.34 + 0.16 * sin(a)));
      final r = s.width * (0.026 - i * 0.0055);
      // halo
      c.drawCircle(o, r * 5, Paint()..shader = ui.Gradient.radial(o, r * 5, [const Color(0xFFDCE6FF).withAlpha(40), Colors.transparent])..blendMode = BlendMode.screen);
      // disk with a terminator (lit from the upper-left)
      c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o - Offset(r * 0.4, r * 0.4), r * 1.5, [const Color(0xFFF4EEDF), const Color(0xFF9C948A), const Color(0xFF3D3A36)], const [0, 0.6, 1]));
      c.drawCircle(o + Offset(r * 0.35, r * 0.35), r * 1.02, Paint()..shader = ui.Gradient.radial(o + Offset(r * 0.35, r * 0.35), r * 1.02, [Colors.black.withAlpha(210), Colors.transparent], const [0.35, 1]));
    }
  }

  void _satellite(Canvas c, Size s, double hz) {
    final x = (t * 22) % (s.width * 1.4) - s.width * 0.2;
    final o = Offset(x, hz * 0.18 + x * 0.08);
    final blink = (t * 2).floor().isEven;
    c.drawCircle(o, 1.8, Paint()..color = Colors.white);
    if (blink) c.drawCircle(o, 4, Paint()..color = const Color(0x55FF5050));
  }

  void _meteorsPaint(Canvas c, Size s, double hz) {
    for (final m in _meteors) {
      final cycle = 6 + m.s * 5;
      final ph = ((t + m.p * 3) % cycle) / 1.2;
      if (ph > 1) continue;
      final start = Offset(m.x * s.width, m.y * hz * 0.6);
      final dir = const Offset(-1, 0.55);
      final head = start + dir * (ph * s.width * 0.35);
      final tail = head - dir * s.width * 0.12;
      c.drawLine(
          tail,
          head,
          Paint()
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(tail, head, [Colors.white.withAlpha(0), Colors.white.withAlpha((230 * (1 - ph)).round())]));
    }
  }

  void _comet(Canvas c, Size s, double hz) {
    final x = s.width * (1.1 - ((t * 0.02) % 1.3));
    final head = Offset(x, hz * 0.22 + sin(t * 0.1) * 6);
    final tail = head + Offset(s.width * 0.22, -hz * 0.06);
    c.drawLine(
        head,
        tail,
        Paint()
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(head, tail, [const Color(0xEEFFFFFF), const Color(0x0087CEFF)]));
    _dot(c, head, 2.6, Colors.white);
  }

  void _skyClouds(Canvas c, Size s, double hz) {
    final p = Paint();
    for (var i = 0; i < 7; i++) {
      final b = _blobs[i];
      final x = ((b.x * s.width + t * (6 + b.s * 10)) % (s.width * 1.4)) - s.width * 0.2;
      final y = hz * (0.45 + b.y * 0.45);
      final r = s.width * (0.06 + b.s * 0.06);
      p.color = Colors.white.withAlpha((40 * _amp('clouds')).round());
      for (var k = 0; k < 4; k++) {
        c.drawCircle(Offset(x + k * r * 0.7, y + (k.isEven ? 0 : -r * 0.3)), r * (k == 1 || k == 2 ? 0.9 : 0.6), p);
      }
    }
  }

  void _storm(Canvas c, Size s, double hz) {
    final o = Offset(s.width * 0.3, hz * 0.55);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    for (var i = 0; i < 5; i++) {
      p.color = const Color(0xFFFF7A5C).withAlpha((90 - i * 14).clamp(10, 255));
      final r = 10.0 + i * 9;
      c.drawArc(Rect.fromCenter(center: o, width: r * 2.4, height: r), t * (1.2 - i * 0.15), pi * 1.4, false, p);
    }
  }

  void _lightning(Canvas c, Size s, double hz) {
    final k = (t * 0.7).floor();
    final ph = t * 0.7 - k;
    if (ph > 0.12) return;
    final r = Random(k);
    var p = Offset(s.width * (0.2 + r.nextDouble() * 0.6), hz * 0.25);
    final path = Path()..moveTo(p.dx, p.dy);
    for (var i = 0; i < 7; i++) {
      p += Offset((r.nextDouble() - 0.5) * 30, hz * 0.09);
      path.lineTo(p.dx, p.dy);
    }
    c.drawRect(Rect.fromLTWH(0, 0, s.width, hz), Paint()..color = Colors.white.withAlpha(((0.12 - ph) * 300).round().clamp(0, 60)));
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFDDEBFF));
  }

  void _floatIslands(Canvas c, Size s, double hz) {
    for (var i = 0; i < 3; i++) {
      final b = _blobs[i + 9];
      final o = Offset(s.width * (0.15 + i * 0.33), hz * (0.55 + b.y * 0.2) + sin(t * 0.6 + i) * 5);
      final rw = s.width * (0.08 + b.s * 0.05);
      // soft glow beneath, so the rock reads as floating
      c.drawCircle(o + Offset(0, rw * 0.7), rw * 1.5,
          Paint()..shader = ui.Gradient.radial(o + Offset(0, rw * 0.7), rw * 1.5, [th.glow.withAlpha(40), th.glow.withAlpha(0)])..blendMode = BlendMode.screen);
      // turf cap: an ellipse lit from above
      final top = Rect.fromCenter(center: o, width: rw * 2, height: rw * 0.44);
      c.drawOval(top, Paint()..shader = ui.Gradient.linear(top.topCenter, top.bottomCenter, [Color.lerp(th.ground[0], Colors.white, 0.28)!, th.ground[0]]));
      // rock underside: an inverted, stratified cone
      final rock = Path()
        ..moveTo(o.dx - rw, o.dy)
        ..cubicTo(o.dx - rw * 0.5, o.dy + rw * 0.5, o.dx - rw * 0.2, o.dy + rw * 0.95, o.dx, o.dy + rw * 1.05)
        ..cubicTo(o.dx + rw * 0.2, o.dy + rw * 0.95, o.dx + rw * 0.5, o.dy + rw * 0.5, o.dx + rw, o.dy)
        ..close();
      c.drawPath(rock, Paint()
        ..shader = ui.Gradient.linear(Offset(o.dx, o.dy), Offset(o.dx, o.dy + rw * 1.05), [th.ground[1], th.ground[2], Color.lerp(th.ground[2], Colors.black, 0.35)!], const [0, 0.6, 1]));
      // a lit rim where turf meets stone, and a hanging vine-like glint
      c.drawOval(top, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withAlpha(70));
      c.drawLine(Offset(o.dx - rw * 0.35, o.dy + rw * 0.35), Offset(o.dx - rw * 0.3, o.dy + rw * 0.8), Paint()
        ..strokeWidth = 1
        ..color = th.glow.withAlpha(90));
    }
  }

  void _screen(Canvas c, Size s, double hz) {
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width * 0.3, hz * 0.6), width: s.width * 0.36, height: s.width * 0.2), const Radius.circular(6));
    c.drawRRect(r.inflate(8), Paint()..shader = ui.Gradient.radial(r.center, s.width * 0.3, [th.glow.withAlpha(70), th.glow.withAlpha(0)]));
    c.drawRRect(r, Paint()..shader = ui.Gradient.linear(r.outerRect.topLeft, r.outerRect.bottomRight, [const Color(0xFF2A3A6B), Color.lerp(const Color(0xFFFFC870), const Color(0xFF6BD3FF), (sin(t * 0.7) + 1) / 2)!]));
  }

  void _rainbow(Canvas c, Size s, double hz) {
    const cols = [Color(0xFFFF4D4D), Color(0xFFFFA64D), Color(0xFFFFF24D), Color(0xFF5CFF7A), Color(0xFF4DB8FF), Color(0xFF9C6BFF)];
    for (var i = 0; i < cols.length; i++) {
      c.drawArc(
          Rect.fromCircle(center: Offset(s.width * 0.5, hz * 1.05), radius: s.width * 0.55 - i * 6),
          pi,
          pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..color = cols[i].withAlpha((60 * _amp('rainbow')).round()));
    }
  }

  void _fireworks(Canvas c, Size s, double hz) {
    for (var k = 0; k < 2; k++) {
      final cyc = (t * 0.4 + k * 0.5);
      final n = cyc.floor();
      final ph = cyc - n;
      final r = Random(n * 7 + k);
      final o = Offset(s.width * (0.2 + r.nextDouble() * 0.6), hz * (0.2 + r.nextDouble() * 0.35));
      final col = HSVColor.fromAHSV(1, r.nextDouble() * 360, 0.7, 1).toColor();
      for (var i = 0; i < 16; i++) {
        final a = i * pi / 8;
        final p = o + Offset(cos(a), sin(a)) * (ph * s.width * 0.12);
        c.drawCircle(p, 1.8, Paint()..color = col.withAlpha((255 * (1 - ph)).round()));
      }
    }
  }

  void _trophies(Canvas c, Size s, double hz) {
    final tp = TextPainter(text: const TextSpan(text: '🏆', style: TextStyle(fontSize: 18)), textDirection: TextDirection.ltr)..layout();
    for (var i = 0; i < 4; i++) {
      final a = t * 0.3 + i * pi / 2;
      final o = _bodyPos(s, hz) + Offset(cos(a) * s.width * 0.3, sin(a) * hz * 0.12);
      tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _ships(Canvas c, Size s, double hz) {
    for (var i = 0; i < 6; i++) {
      final a = t * 0.12 + i * 1.05;
      final o = Offset(s.width * 0.5 + cos(a) * s.width * 0.6, hz * 0.92 + sin(a) * hz * 0.12);
      if (o.dy > hz) continue;
      c.drawCircle(o, 2.4, Paint()..color = Colors.white);
      c.drawCircle(o, 6, Paint()..color = th.glow.withAlpha(60));
    }
  }

  void _jets(Canvas c, Size s, double hz) {
    final o = _bodyPos(s, hz);
    final len = hz * 0.5;
    for (final d in [-1.0, 1.0]) {
      final end = o + Offset(len * 0.25 * d, -len * d);
      c.drawLine(
          o,
          end,
          Paint()
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(o, end, [const Color(0xCCB3D9FF), const Color(0x00B3D9FF)]));
    }
  }

  // ================================================================ terrain
  void _terrain(Canvas c, Size s, double hz) {
    final w = s.width, h = s.height;
    final g = th.ground;
    final n = _night;
    switch (th.terrain) {
      case 'ocean':
        // water: deep blue at the horizon fading to ink, with specular glints
        c.drawRect(Rect.fromLTWH(0, hz, w, h - hz), Paint()..shader = ui.Gradient.linear(Offset(0, hz), Offset(0, h * 0.66), [Color.lerp(const Color(0xFF3E86D6), th.sky.last, 0.35)!, const Color(0xFF1B5AA6), const Color(0xFF0A2B57)], const [0, 0.45, 1]));
        // reflected sky band just under the horizon
        c.drawRect(Rect.fromLTWH(0, hz, w, (h - hz) * 0.16), Paint()..shader = ui.Gradient.linear(Offset(0, hz), Offset(0, hz + (h - hz) * 0.16), [th.sky.last.withAlpha(140), th.sky.last.withAlpha(0)]));
        // swell lines: thin bright crests that drift slowly
        for (var i = 0; i < 18; i++) {
          final f = i / 18;
          final y = hz + (h * 0.62 - hz) * f * f + 1.5;
          final ph = t * 0.6 + i * 0.9;
          final p = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8 + f * 1.4
            ..color = Colors.white.withAlpha((16 + 34 * f * (0.6 + 0.4 * sin(ph))).round());
          final path = Path()..moveTo(0, y);
          for (var x = 0.0; x <= w + 16; x += 16) {
            path.lineTo(x, y + sin(x / w * (5 + i * 0.4) + ph) * (1.2 + 2.2 * f));
          }
          c.drawPath(path, p);
        }
        // sun glitter path
        final gx = w * 0.72;
        for (var i = 0; i < 22; i++) {
          final f = i / 22;
          final y = hz + 2 + (h * 0.62 - hz) * f * f;
          final half = (2 + 20 * f) * (0.5 + 0.5 * sin(t * 1.7 + i * 2.3));
          c.drawLine(Offset(gx - half + sin(t * 0.4 + i) * 6, y), Offset(gx + half + sin(t * 0.4 + i) * 6, y), Paint()..color = const Color(0xFFFFE9B8).withAlpha((150 * (1 - f * 0.7)).round()));
        }
        // islands: far ridge → mid sand → near shore layers
        _ridgeLayer(c, s, h * 0.6, const Color(0xFFDCC892), 0.55, 2, haze: 0.55);
        _ridgeLayer(c, s, h * 0.7, g[0], 0.75, 3, haze: 0.28);
        _ridgeLayer(c, s, h * 0.84, g[1], 1.0, 4);
        _ridgeLayer(c, s, h * 0.95, g[2], 1.25, 5);
        // wet shoreline highlights
        _shoreGlint(c, s, h * 0.6, 0.5);
        break;
      case 'clouds':
        // sea of clouds seen from above: layers of soft billows
        c.drawRect(Rect.fromLTWH(0, hz, w, h - hz), Paint()..shader = ui.Gradient.linear(Offset(0, hz), Offset(0, h), [Color.lerp(th.sky.last, const Color(0xFFFFE6D0), 0.35)!, g[0], g[2]], const [0, 0.35, 1]));
        final p = Paint();
        for (var k = 0; k < 5; k++) {
          final f = k / 4;
          final y = hz + (h - hz) * (0.05 + k * 0.22);
          final col = Color.lerp(const Color(0xFFFFEBDD), Color.lerp(g[0], g[2], f)!, f)!;
          for (var i = 0; i < 11; i++) {
            final speed = 2.0 + k * 2.4;
            final x = ((i / 10) * w * 1.3 + t * speed) % (w * 1.4) - w * 0.2;
            final rr = w * (0.075 + k * 0.04);
            final cy = y + sin(i * 2.1 + k) * 5;
            // shadow under each billow, then a soft lit crown
            p.shader = ui.Gradient.radial(Offset(x, cy + rr * 0.35), rr * 1.15, [Color.lerp(col, Colors.black, 0.3)!.withAlpha(70), Colors.transparent]);
            c.drawCircle(Offset(x, cy + rr * 0.35), rr * 1.15, p);
            p.shader = ui.Gradient.radial(Offset(x - rr * 0.28, cy - rr * 0.3), rr * 1.1, [col.withAlpha(235), col.withAlpha(0)]);
            c.drawCircle(Offset(x, cy), rr, p);
          }
        }
        p.shader = null;
        // floating platforms for the camps
        for (final sp in campSpots(th.terrain)) {
          final o = Offset(sp.dx * w, sp.dy * h + 10 * depthScale(sp.dy));
          final sc = depthScale(sp.dy);
          c.drawOval(Rect.fromCenter(center: o + Offset(0, 5 * sc), width: 126 * sc, height: 26 * sc), Paint()..color = Colors.black.withAlpha(50)..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * sc));
          c.drawOval(Rect.fromCenter(center: o, width: 120 * sc, height: 26 * sc), Paint()..color = Color.lerp(g[2], Colors.black, 0.25)!);
          c.drawOval(Rect.fromCenter(center: o - Offset(0, 3 * sc), width: 112 * sc, height: 20 * sc), Paint()..shader = ui.Gradient.linear(o - Offset(56 * sc, 12 * sc), o + Offset(56 * sc, 12 * sc), [Color.lerp(g[0], Colors.white, 0.35)!, Color.lerp(g[0], g[1], 0.5)!]));
        }
        break;
      case 'station':
        _stationFloor(c, s, hz);
        break;
      case 'nebula':
        c.drawRect(Rect.fromLTWH(0, hz, w, h - hz), Paint()..shader = ui.Gradient.linear(Offset(0, hz), Offset(0, h), [th.sky.last.withAlpha(110), th.sky.last.withAlpha(60), g[2]], const [0, 0.3, 1]));
        // star-dust field below the horizon so it feels like floating in deep space
        c.save();
        c.clipRect(Rect.fromLTWH(0, hz, w, h - hz));
        c.translate(0, hz);
        Sky.paint(c, Size(w, h - hz), _skyStars, t * 0.5, drift: 0.4);
        c.restore();
        for (var i = 0; i < 7; i++) {
          final b = _blobs[i];
          final o = Offset(b.x * w, hz + (h - hz) * b.y);
          final rr = w * (0.15 + b.s * 0.22);
          c.drawCircle(o, rr, Paint()..shader = ui.Gradient.radial(o, rr, [th.glow.withAlpha(58), th.glow.withAlpha(0)])..blendMode = BlendMode.screen);
        }
        for (final sp in campSpots(th.terrain)) {
          final sc = depthScale(sp.dy);
          final o = Offset(sp.dx * w, sp.dy * h + 8 * sc + sin(t * 0.7 + sp.dx * 9) * 3);
          final rw = 62 * sc;
          // glow under the floating rock, then the rock body with a lit rim
          c.drawOval(Rect.fromCenter(center: o + Offset(0, rw * 0.95), width: rw * 1.3, height: rw * 0.3), Paint()..shader = ui.Gradient.radial(o + Offset(0, rw * 0.95), rw * 0.7, [th.glow.withAlpha(70), th.glow.withAlpha(0)]));
          final rock = Path()
            ..moveTo(o.dx - rw, o.dy)
            ..quadraticBezierTo(o.dx - rw * 0.3, o.dy + rw * 1.1, o.dx, o.dy + rw * 1.3)
            ..quadraticBezierTo(o.dx + rw * 0.3, o.dy + rw * 1.1, o.dx + rw, o.dy)
            ..close();
          c.drawPath(rock, Paint()..shader = ui.Gradient.linear(o, o + Offset(0, rw * 1.3), [g[0], Color.lerp(g[0], g[2], 0.6)!, g[2]], const [0, 0.6, 1]));
          c.drawOval(Rect.fromCenter(center: o, width: rw * 2, height: rw * 0.45), Paint()..color = Color.lerp(g[0], Colors.white, 0.2)!);
          c.drawOval(Rect.fromCenter(center: o, width: rw * 2, height: rw * 0.45), Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = th.glow.withAlpha(150));
        }
        break;
      default:
        // dunes / craters / lava / ice / lakes: layered ground with haze + rim light
        _ridgeLayer(c, s, hz, Color.lerp(g[0], th.sky.last, 0.32)!, 0.3, 1, haze: 0.72);
        _ridgeLayer(c, s, hz + (h - hz) * 0.16, Color.lerp(g[0], th.sky.last, 0.16)!, 0.5, 2, haze: 0.42);
        _ridgeLayer(c, s, hz + (h - hz) * 0.34, Color.lerp(g[0], g[1], 0.45)!, 0.7, 3, haze: 0.2);
        _ridgeLayer(c, s, hz + (h - hz) * 0.56, g[1], 0.95, 4, haze: 0.08);
        _ridgeLayer(c, s, hz + (h - hz) * 0.8, g[2], 1.2, 5);
        if (th.terrain == 'craters') _craters(c, s, hz, 10);
        if (th.terrain == 'lava') _lavaRivers(c, s, hz);
        if (th.terrain == 'ice') _cracks(c, s, hz);
        if (th.terrain == 'lakes') {
          _lake(c, Offset(w * 0.22, hz + (h - hz) * 0.2), w * 0.26, h * 0.022);
          _lake(c, Offset(w * 0.8, hz + (h - hz) * 0.42), w * 0.22, h * 0.03);
        }
    }
    // ground catches some sky light
    c.drawRect(Rect.fromLTWH(0, hz, w, (h - hz) * 0.3), Paint()..shader = ui.Gradient.linear(Offset(0, hz), Offset(0, hz + (h - hz) * 0.3), [th.sky.last.withAlpha((70 * (1 - 0.4 * n)).round()), th.sky.last.withAlpha(0)]));
  }

  /// Glass-and-metal observation deck for the «کلاس‌ها» station.
  void _stationFloor(Canvas c, Size s, double hz) {
    final w = s.width, h = s.height, g = th.ground;
    c.drawRect(Rect.fromLTWH(0, hz, w, h - hz), Paint()..shader = ui.Gradient.linear(Offset(0, hz), Offset(0, h), [Color.lerp(g[0], th.glow, 0.10)!, g[0], g[1], g[2]], const [0, 0.25, 0.62, 1]));
    // glossy floor reflection of the glow
    c.drawRect(Rect.fromLTWH(0, hz, w, (h - hz) * 0.35), Paint()..shader = ui.Gradient.linear(Offset(0, hz), Offset(0, hz + (h - hz) * 0.35), [th.glow.withAlpha(44), Colors.transparent]));
    // perspective grid: converging lines + depth-spaced rungs
    final line = Paint()
      ..strokeWidth = 1
      ..color = th.glow.withAlpha(40);
    for (var i = -10; i <= 10; i++) {
      c.drawLine(Offset(w / 2 + i * w * 0.035, hz), Offset(w / 2 + i * w * 0.34, h), line);
    }
    for (var i = 1; i < 16; i++) {
      final f = pow(i / 16, 2.1).toDouble();
      final y = hz + (h - hz) * f;
      c.drawLine(Offset(0, y), Offset(w, y), Paint()
        ..strokeWidth = 0.6 + f * 1.2
        ..color = th.glow.withAlpha((26 + 40 * f).round()));
    }
    // warm pool of light under each ring of the grid
    final pool = Offset(w * 0.5, hz + (h - hz) * 0.34);
    c.drawCircle(pool, w * 0.5, Paint()..shader = ui.Gradient.radial(pool, w * 0.5, [th.glow.withAlpha(40), th.glow.withAlpha(0)])..blendMode = BlendMode.screen);
    // glass railing on the horizon with posts
    c.drawRect(Rect.fromLTWH(0, hz - 7, w, 7), Paint()..shader = ui.Gradient.linear(Offset(0, hz - 7), Offset(0, hz), [Colors.white.withAlpha(26), th.glow.withAlpha(110)]));
    c.drawRect(Rect.fromLTWH(0, hz - 7, w, 1.4), Paint()..color = Colors.white.withAlpha(120));
    for (var i = 0; i <= 16; i++) {
      final x = w * i / 16;
      c.drawRect(Rect.fromLTWH(x - 1, hz - 7, 2, 11), Paint()..color = Colors.white.withAlpha(50));
    }
  }

  /// One ridge of ground: smooth rolling silhouette, vertical gradient,
  /// a light rim on the crest and atmospheric haze fading it into the sky.
  void _ridgeLayer(Canvas c, Size s, double y, Color col, double amp, int seed, {double haze = 0}) {
    final w = s.width, h = s.height;
    // deterministic undulation: a few octaves of sines with seed-dependent phase
    double wave(double x) {
      final u = x / w;
      return sin(u * (4.2 + seed * 0.37) + seed * 1.7) * 0.52 +
          sin(u * (9.1 + seed * 0.21) + seed * 2.9) * 0.26 +
          sin(u * (17.3 + seed) - seed * 0.6) * 0.12 +
          sin(u * (31.0 + seed * 0.5) + seed * 0.9) * 0.06;
    }

    final a = 14.0 * amp + 3;
    final top = y - a;
    final path = Path()..moveTo(-4, h + 4);
    // start slightly left of the frame so the crest meets the edge naturally
    path.lineTo(-4, y + wave(0) * a);
    for (var x = 0.0; x <= w + 8; x += 6) {
      path.lineTo(x, y + wave(x) * a);
    }
    path.lineTo(w + 8, y + wave(w) * a);
    path.lineTo(w + 8, h + 4);
    path.close();

    final lit = Color.lerp(col, Colors.white, 0.22)!;
    final dark = Color.lerp(col, Colors.black, 0.42)!;
    c.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, h), [lit, Color.lerp(col, Colors.black, 0.14)!, dark], const [0, 0.45, 1]));

    // rim light along the crest
    final rim = Path()..moveTo(0, y + wave(0) * a);
    for (var x = 0.0; x <= w + 8; x += 6) {
      rim.lineTo(x, y + wave(x) * a);
    }
    c.drawPath(
        rim,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * amp + 0.6
          ..color = Colors.white.withAlpha((30 * (1 - haze) * (0.4 + amp * 0.6)).round().clamp(0, 255))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2));

    // atmospheric haze: the far a layer, the more it dissolves into the sky
    if (haze > 0) {
      c.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, top + (h - top) * 0.55), [th.sky.last.withAlpha((215 * haze).round()), th.sky.last.withAlpha((120 * haze).round()), th.sky.last.withAlpha(0)], const [0, 0.3, 1]));
    }
  }

  /// A thin wet highlight where a shore meets water.
  void _shoreGlint(Canvas c, Size s, double y, double strength) {
    final w = s.width;
    c.drawRect(Rect.fromLTWH(0, y - 2, w, 3), Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(w, 0), [Colors.white.withAlpha(0), Colors.white.withAlpha((60 * strength).round()), Colors.white.withAlpha(0)], const [0, 0.5, 1]));
  }

  void _duneLayer(Canvas c, Size s, double y, Color col, double amp, int seed) => _ridgeLayer(c, s, y, col, amp, seed);

  void _craters(Canvas c, Size s, double hz, int n) {
    for (var i = 0; i < min(n, _crat.length); i++) {
      final k = _crat[i];
      final ny = 0.5 + k.y * 0.48;
      final sc = depthScale(ny);
      final o = Offset(k.x * s.width, ny * s.height);
      final r = (18 + k.s * 34) * sc;
      final rect = Rect.fromCenter(center: o, width: r * 2, height: r * 0.55);
      c.drawOval(rect, Paint()..color = Colors.black.withAlpha(60));
      c.drawArc(
          rect,
          pi,
          pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * sc
            ..color = Colors.white.withAlpha(50));
    }
  }

  void _lavaRivers(Canvas c, Size s, double hz) {
    final glow = 0.65 + 0.35 * sin(t * 1.4);
    for (var i = 0; i < 4; i++) {
      final path = Path();
      final x0 = s.width * (0.1 + i * 0.25);
      path.moveTo(x0, hz + 4);
      for (var k = 1; k <= 10; k++) {
        final y = hz + (s.height - hz) * k / 10;
        path.lineTo(x0 + sin(k * 1.3 + i) * 26 * k / 4, y);
      }
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 + i.toDouble()
            ..color = const Color(0xFFFF5A1E).withAlpha((200 * glow).round()));
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 12
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
            ..color = const Color(0xFFFF8A1E).withAlpha((90 * glow).round()));
    }
  }

  void _lavaPool(Canvas c, Size s, double hz) {
    final o = Offset(s.width * 0.82, hz + (s.height - hz) * 0.3);
    c.drawOval(Rect.fromCenter(center: o, width: s.width * 0.25, height: 16), Paint()..color = const Color(0xFFFF5A1E).withAlpha((160 + 60 * sin(t * 2)).round().clamp(0, 255)));
  }

  void _lake(Canvas c, Offset o, double rw, double rh) {
    final rect = Rect.fromCenter(center: o, width: rw * 2, height: rh * 2);
    c.drawOval(rect, Paint()..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [Color.lerp(th.sky.last, Colors.black, 0.3)!, Color.lerp(th.sky.last, Colors.black, 0.7)!]));
    for (var i = 0; i < 3; i++) {
      final y = o.dy - rh * 0.4 + i * rh * 0.4;
      c.drawLine(Offset(o.dx - rw * 0.6 + sin(t + i) * 6, y), Offset(o.dx + rw * 0.5 + sin(t + i) * 6, y), Paint()..color = Colors.white.withAlpha(40));
    }
  }

  void _cracks(Canvas c, Size s, double hz) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFF8A5A3A).withAlpha(140);
    final r = Random(5);
    for (var i = 0; i < 9; i++) {
      var o = Offset(r.nextDouble() * s.width, hz + r.nextDouble() * (s.height - hz));
      final path = Path()..moveTo(o.dx, o.dy);
      for (var k = 0; k < 5; k++) {
        o += Offset((r.nextDouble() - 0.5) * 70, (r.nextDouble() - 0.3) * 24);
        path.lineTo(o.dx, o.dy);
      }
      c.drawPath(path, p);
    }
  }

  void _icePatches(Canvas c, Size s, double hz) {
    for (var i = 0; i < 5; i++) {
      final b = _blobs[i + 3];
      final o = Offset(b.x * s.width, hz + (s.height - hz) * (0.05 + b.y * 0.3));
      c.drawOval(Rect.fromCenter(center: o, width: 60 + b.s * 80, height: 10 + b.s * 8), Paint()..color = Colors.white.withAlpha(110));
    }
  }

  void _waves(Canvas c, Size s, double hz) {
    final y0 = th.terrain == 'ocean' ? s.height * 0.59 : hz + (s.height - hz) * 0.35;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var k = 0; k < 3; k++) {
      final ph = ((t * 0.35 + k / 3) % 1);
      final path = Path();
      final y = y0 - ph * 14;
      path.moveTo(0, y);
      for (var x = 0.0; x <= s.width; x += 10) {
        path.lineTo(x, y + sin(x / 30 + t * 2 + k) * 2.5);
      }
      p.color = Colors.white.withAlpha((120 * (1 - ph)).round());
      c.drawPath(path, p);
    }
  }

  void _heart(Canvas c, Size s, double hz) {
    final o = Offset(s.width * 0.52, hz + (s.height - hz) * 0.12);
    final k = s.width * 0.09 * (1 + 0.04 * sin(t * 3));
    final path = Path()
      ..moveTo(o.dx, o.dy + k * 0.35)
      ..cubicTo(o.dx - k * 1.4, o.dy - k * 0.25, o.dx - k * 0.5, o.dy - k * 0.6, o.dx, o.dy - k * 0.2)
      ..cubicTo(o.dx + k * 0.5, o.dy - k * 0.6, o.dx + k * 1.4, o.dy - k * 0.25, o.dx, o.dy + k * 0.35);
    c.drawPath(path, Paint()..color = const Color(0xFFFFF4E8).withAlpha(200));
  }

  void _terminatorShade(Canvas c, Size s, double hz) {
    c.drawRect(Rect.fromLTWH(0, hz, s.width, s.height - hz), Paint()..shader = ui.Gradient.linear(Offset(0, 0), Offset(s.width, 0), [Colors.black.withAlpha(0), Colors.black.withAlpha(0), Colors.black.withAlpha(140)], const [0, 0.55, 1]));
  }

  void _cliffs(Canvas c, Size s, double hz) {
    final path = Path()..moveTo(0, hz);
    final pts = [0.0, 0.08, 0.16, 0.2, 0.27, 0.36, 0.42, 0.55, 0.63, 0.7, 0.82, 0.9, 1.0];
    for (var i = 0; i < pts.length; i++) {
      final hgt = (i.isEven ? 0.06 : 0.13) * hz * (1 + 0.4 * sin(i * 2.3));
      path.lineTo(pts[i] * s.width, hz - hgt);
    }
    path.lineTo(s.width, hz + 2);
    path.lineTo(0, hz + 2);
    path.close();
    c.drawPath(path, Paint()..color = Color.lerp(th.ground[0], Colors.black, 0.45)!.withAlpha(220));
  }

  void _cityLights(Canvas c, Size s, double hz) {
    final n = (12 + learned / 20).clamp(12, _city.length.toDouble()).toInt();
    for (var i = 0; i < n; i++) {
      final k = _city[i];
      final o = Offset(s.width * (0.05 + k.x * 0.45), hz + 4 + k.y * 10);
      final on = sin(t * 0.8 + k.p) > -0.7;
      if (on) c.drawCircle(o, 1.1 + k.s, Paint()..color = const Color(0xFFFFD98A).withAlpha(200));
    }
  }

  void _treesPaint(Canvas c, Size s, double hz) {
    final n = (4 + mastered / 15).clamp(4, _trees.length.toDouble()).toInt();
    for (var i = 0; i < n; i++) {
      final k = _trees[i];
      final ny = 0.62 + k.y * 0.34;
      final sc = depthScale(ny);
      final o = Offset((k.x < 0.5 ? k.x * 0.25 : 0.75 + k.x * 0.25) * s.width, ny * s.height);
      c.drawRect(Rect.fromCenter(center: o - Offset(0, 6 * sc), width: 3 * sc, height: 12 * sc), Paint()..color = const Color(0xFF5A3A1E));
      c.drawCircle(o - Offset(0, 16 * sc), 10 * sc, Paint()..color = const Color(0xFF2E8B57));
    }
  }

  void _geyser(Canvas c, Size s, double hz) {
    final base = Offset(s.width * 0.86, hz + (s.height - hz) * 0.1);
    final ph = (sin(t * 0.9) + 1) / 2;
    final top = base - Offset(0, hz * (0.2 + 0.25 * ph));
    final path = Path()
      ..moveTo(base.dx - 4, base.dy)
      ..quadraticBezierTo(base.dx - 26, (base.dy + top.dy) / 2, top.dx - 30, top.dy)
      ..lineTo(top.dx + 30, top.dy)
      ..quadraticBezierTo(base.dx + 26, (base.dy + top.dy) / 2, base.dx + 4, base.dy)
      ..close();
    c.drawPath(path, Paint()..shader = ui.Gradient.linear(base, top, [th.glow.withAlpha(200), th.glow.withAlpha(0)]));
  }

  void _whale(Canvas c, Size s, double hz) {
    final ph = (t * 0.12) % 1;
    if (ph > 0.25) return;
    final k = ph / 0.25;
    final o = Offset(s.width * 0.66, s.height * 0.56 - sin(k * pi) * 40);
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(-0.6 + k * 1.2);
    c.drawOval(const Rect.fromLTWH(-24, -8, 48, 16), Paint()..color = const Color(0xFF2D4A6B));
    c.restore();
  }

  void _antennas(Canvas c, Size s, double hz) {
    final p = Paint()
      ..strokeWidth = 2
      ..color = Colors.white.withAlpha(150);
    for (var i = 0; i < 3; i++) {
      final x = s.width * (0.12 + i * 0.07);
      final y = hz + 8 + i * 4.0;
      c.drawLine(Offset(x, y), Offset(x, y - 30), p);
      c.drawArc(Rect.fromCenter(center: Offset(x, y - 30), width: 22, height: 12), pi, pi, false, p..style = PaintingStyle.stroke);
      p.style = PaintingStyle.fill;
      if (sin(t * 3 + i) > 0.5) c.drawCircle(Offset(x, y - 36), 2, Paint()..color = const Color(0xFFFF5050));
    }
  }

  void _farDomes(Canvas c, Size s, double hz) {
    for (var i = 0; i < 4; i++) {
      final o = Offset(s.width * (0.55 + i * 0.1), hz + 10);
      final r = 10.0 + i * 2;
      c.drawArc(Rect.fromCircle(center: o, radius: r), pi, pi, true, Paint()..color = Colors.white.withAlpha(60));
      c.drawCircle(o - Offset(0, r * 0.4), 1.6, Paint()..color = const Color(0xFFFFE6A0));
    }
  }

  void _tornado(Canvas c, Size s, double hz) {
    final base = Offset(s.width * (0.15 + 0.1 * sin(t * 0.2)), hz + (s.height - hz) * 0.2);
    for (var i = 0; i < 10; i++) {
      final y = base.dy - i * 8.0;
      final rx = 4.0 + i * 2.2;
      c.drawOval(
          Rect.fromCenter(center: Offset(base.dx + sin(t * 2 + i * 0.6) * 4, y), width: rx * 2, height: 4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = th.ground[0].withAlpha(150));
    }
  }

  void _flags(Canvas c, Size s, double hz) {
    final n = max(1, min(6, flags));
    for (var i = 0; i < n; i++) {
      final sp = campSpots(th.terrain)[i % 6];
      final sc = depthScale(sp.dy);
      final o = Offset(sp.dx * s.width + 46 * sc, sp.dy * s.height - 4 * sc);
      c.drawLine(o, o - Offset(0, 34 * sc), Paint()..color = Colors.white70..strokeWidth = 1.4 * sc);
      final wave = sin(t * 3 + i) * 2 * sc;
      final f = Path()
        ..moveTo(o.dx, o.dy - 34 * sc)
        ..lineTo(o.dx + 18 * sc, o.dy - 30 * sc + wave)
        ..lineTo(o.dx, o.dy - 24 * sc)
        ..close();
      c.drawPath(f, Paint()..color = flags > i ? th.glow : Colors.white24);
    }
  }

  // ================================================================ path & camps
  /// A shallow lit pad of ground under every camp, so the domes sit on the
  /// terrain instead of hovering above it.
  void _campPads(Canvas c, Size s) {
    // clouds and nebula already draw their own floating platforms, and the
    // station deck has its own lit grid
    if (th.terrain == 'clouds' || th.terrain == 'nebula' || th.terrain == 'station') return;
    final w = s.width, h = s.height;
    final sea = th.terrain == 'ocean';
    for (final sp in campSpots(th.terrain)) {
      final sc = depthScale(sp.dy);
      // matches the dome's baseline in _Camp: top −56·sc, box 54·sc+12,
      // and the painter draws its base ellipse 10 px above the box bottom
      final o = Offset(sp.dx * w, sp.dy * h - 2 * sc + 2);
      final rw = 58 * sc, rh = 16 * sc;
      if (sea) {
        // a small green islet, so the dome stands on land, not on water
        final sand = Color.lerp(th.ground[0], const Color(0xFFE8D6A6), 0.5)!;
        c.drawOval(Rect.fromCenter(center: o + Offset(0, 4 * sc), width: rw * 2.6, height: rh * 1.7),
            Paint()..color = sand.withAlpha(200)..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * sc));
        c.drawOval(Rect.fromCenter(center: o + Offset(0, 2.5 * sc), width: rw * 2.35, height: rh * 1.35),
            Paint()..shader = ui.Gradient.radial(o - Offset(rw * 0.25, rh * 0.5), rw * 1.5, [Color.lerp(sand, Colors.white, 0.28)!, th.ground[1], th.ground[2]], const [0, 0.62, 1]));
        // surf where the islet meets the water
        c.drawOval(Rect.fromCenter(center: o + Offset(0, 4.5 * sc), width: rw * 2.6, height: rh * 1.7),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4 * sc
              ..color = Colors.white.withAlpha(100));
      } else {
        // trampled ground: a darker ellipse with a soft edge
        c.drawOval(Rect.fromCenter(center: o, width: rw * 2.1, height: rh * 2),
            Paint()..shader = ui.Gradient.radial(o, rw, [Colors.black.withAlpha(70), Colors.black.withAlpha(0)], const [0.35, 1]));
      }
      // glow spilling out of the dome door
      c.drawOval(Rect.fromCenter(center: o, width: rw * 1.7, height: rh * 1.3),
          Paint()..shader = ui.Gradient.radial(o, rw * 0.85, [th.glow.withAlpha(52), th.glow.withAlpha(0)])..blendMode = BlendMode.screen);
      // a ring of small stones / lit markers
      for (var i = 0; i < 7; i++) {
        final a = i / 7 * 2 * pi + sp.dx * 3;
        final p = Offset(o.dx + cos(a) * rw * 1.05, o.dy + sin(a) * rh * 0.85);
        c.drawCircle(p, 1.3 * sc, Paint()..color = Colors.white.withAlpha(60));
      }
    }
  }

  Path _campPath(Size s, List<Offset> spots) {
    final pts = [for (final p in spots) Offset(p.dx * s.width, p.dy * s.height)];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final m = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 + 12);
      path.quadraticBezierTo(m.dx, m.dy, b.dx, b.dy);
    }
    return path;
  }

  void _path(Canvas c, Size s) {
    final spots = campSpots(th.terrain);
    final path = _campPath(s, spots);
    // wide soft bed of light under the trail
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16)
          ..color = th.glow.withAlpha(28));
    // the ribbon itself, brighter at the near end
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
          ..color = th.glow.withAlpha(60));
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withAlpha(60));
    // glowing footsteps
    final strength = _on('footprints') ? 1.0 : 0.6;
    final done = (progress * (spots.length - 1)).clamp(0.0, (spots.length - 1).toDouble());
    for (final metric in path.computeMetrics()) {
      final len = metric.length;
      var k = 0;
      for (var d = 8.0; d < len; d += 16) {
        final tg = metric.getTangentForOffset(d);
        if (tg == null) continue;
        final segPos = d / len * (spots.length - 1);
        final lit = segPos <= done + 0.001;
        final sc = depthScale(tg.position.dy / s.height);
        final side = k.isEven ? 1.0 : -1.0;
        final n = Offset(-tg.vector.dy, tg.vector.dx) * 3.5 * sc * side;
        final pulse = 0.6 + 0.4 * sin(t * 2.4 - d / 40);
        final col = lit ? th.glow.withAlpha((230 * pulse * strength).round()) : Colors.white.withAlpha((50 * strength).round());
        c.save();
        c.translate(tg.position.dx + n.dx, tg.position.dy + n.dy);
        c.rotate(atan2(tg.vector.dy, tg.vector.dx));
        if (lit) {
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: 16 * sc, height: 9 * sc), Paint()..shader = ui.Gradient.radial(Offset.zero, 8 * sc, [th.glow.withAlpha((90 * pulse).round()), th.glow.withAlpha(0)]));
        }
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 6 * sc, height: 3.4 * sc), Paint()..color = col);
        c.restore();
        k++;
      }
    }
  }

  void _lanterns(Canvas c, Size s) {
    for (final sp in campSpots(th.terrain)) {
      final sc = depthScale(sp.dy);
      final o = Offset(sp.dx * s.width - 48 * sc, sp.dy * s.height - 18 * sc);
      final fl = 0.75 + 0.25 * sin(t * 5 + sp.dx * 20);
      c.drawCircle(o, 16 * sc, Paint()..shader = ui.Gradient.radial(o, 16 * sc, [const Color(0xFFFFC870).withAlpha((170 * fl).round()), const Color(0x00FFC870)]));
      c.drawCircle(o, 2.6 * sc, Paint()..color = const Color(0xFFFFE6B0));
    }
  }

  void _rover(Canvas c, Size s) {
    final spots = campSpots(th.terrain);
    final k = (t * 0.05) % (spots.length - 1);
    final i = k.floor();
    final f = k - i;
    final a = spots[i], b = spots[i + 1];
    final p = Offset((a.dx + (b.dx - a.dx) * f) * s.width, (a.dy + (b.dy - a.dy) * f) * s.height + 16);
    final sc = depthScale(p.dy / s.height);
    // ground shadow
    c.drawOval(Rect.fromCenter(center: p + Offset(0, 7 * sc), width: 26 * sc, height: 7 * sc), Paint()..color = Colors.black.withAlpha(70)..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * sc));
    // chassis
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: 22 * sc, height: 10 * sc), Radius.circular(3 * sc)),
        Paint()..shader = ui.Gradient.linear(p - Offset(0, 5 * sc), p + Offset(0, 5 * sc), [const Color(0xFFF6F7FB), const Color(0xFFB9BDCB)]));
    // solar panel + antenna
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p - Offset(0, 6 * sc), width: 16 * sc, height: 3 * sc), Radius.circular(1 * sc)), Paint()..color = const Color(0xFF2C3A66));
    for (final dx in [-8.0, 0.0, 8.0]) {
      c.drawCircle(p + Offset(dx * sc, 6 * sc), 3 * sc, Paint()..color = const Color(0xFF2A2A33));
      c.drawCircle(p + Offset(dx * sc, 6 * sc), 1.1 * sc, Paint()..color = const Color(0xFF6A6A78));
    }
    c.drawLine(p - Offset(7 * sc, 5 * sc), p - Offset(7 * sc, 15 * sc), Paint()..color = Colors.white..strokeWidth = 1.2);
    final blink = 0.6 + 0.4 * sin(t * 3);
    c.drawCircle(p - Offset(7 * sc, 16 * sc), 5 * sc, Paint()..shader = ui.Gradient.radial(p - Offset(7 * sc, 16 * sc), 5 * sc, [th.glow.withAlpha((120 * blink).round()), th.glow.withAlpha(0)]));
    c.drawCircle(p - Offset(7 * sc, 16 * sc), 2 * sc, Paint()..color = th.glow);
  }

  void _pulse(Canvas c, Size s) {
    final spots = campSpots(th.terrain);
    final ph = (t * 0.5) % 1;
    for (var i = 0; i < spots.length; i += 2) {
      final sc = depthScale(spots[i].dy);
      final o = Offset(spots[i].dx * s.width, spots[i].dy * s.height);
      c.drawOval(
          Rect.fromCenter(center: o, width: 140 * sc * ph + 20, height: 40 * sc * ph + 6),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = th.glow.withAlpha((160 * (1 - ph)).round()));
    }
  }

  void _bars(Canvas c, Size s, double hz) {
    for (var i = 0; i < 7; i++) {
      final hgt = hz * (0.1 + 0.2 * ((sin(t * 0.6 + i) + 1) / 2));
      final x = s.width * (0.08 + i * 0.12);
      c.drawRect(Rect.fromLTWH(x, hz - hgt, 10, hgt), Paint()..shader = ui.Gradient.linear(Offset(x, hz - hgt), Offset(x, hz), [th.glow.withAlpha(140), th.glow.withAlpha(0)]));
    }
  }

  void _capsules(Canvas c, Size s, double hz) {
    for (var i = 0; i < 5; i++) {
      final b = _motes[i * 3];
      final o = Offset(b.x * s.width, hz * (0.6 + b.y * 0.5) + sin(t + b.p) * 8);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 10, height: 18), const Radius.circular(5)), Paint()..color = th.glow.withAlpha(150));
    }
  }

  // ================================================================ air
  void _fog(Canvas c, Size s, double hz) {
    for (var i = 0; i < 3; i++) {
      final y = hz + (s.height - hz) * (0.1 + i * 0.3);
      final x = (t * (8 + i * 4)) % s.width;
      for (final dx in [x - s.width, x]) {
        c.drawOval(Rect.fromLTWH(dx, y - 30, s.width * 1.1, 60), Paint()..color = Color.lerp(th.sky.last, Colors.white, 0.4)!.withAlpha((34 * _amp('fog')).round()));
      }
    }
  }

  void _smoke(Canvas c, Size s, double hz) {
    for (var i = 0; i < 8; i++) {
      final ph = ((t * 0.15 + i / 8) % 1);
      final o = Offset(s.width * 0.82 + sin(ph * 6 + i) * 14, hz + 20 - ph * hz * 0.6);
      final col = HSVColor.fromAHSV(1, (i * 45.0) % 360, 0.5, 1).toColor();
      c.drawCircle(o, 6 + ph * 22, Paint()..color = col.withAlpha((80 * (1 - ph)).round()));
    }
  }

  void _dust(Canvas c, Size s, double hz) {
    c.drawRect(Rect.fromLTWH(0, 0, s.width, s.height), Paint()..color = th.ground[0].withAlpha((26 + 16 * sin(t * 0.3)).round().clamp(0, 255)));
    for (final m in _motes) {
      final x = (m.x * s.width + t * (20 + m.s * 30)) % s.width;
      final y = hz + (s.height - hz) * m.y;
      c.drawCircle(Offset(x, y), 0.8 + m.s, Paint()..color = th.ground[0].withAlpha(160));
    }
  }

  void _heat(Canvas c, Size s, double hz) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withAlpha(22);
    for (var i = 0; i < 6; i++) {
      final y = hz + 6 + i * 6.0;
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= s.width; x += 8) {
        path.lineTo(x, y + sin(x / 14 + t * 4 + i) * 1.6);
      }
      c.drawPath(path, p);
    }
  }

  void _wind(Canvas c, Size s, double hz) {
    for (var i = 0; i < 14; i++) {
      final m = _motes[i];
      final x = (m.x * s.width + t * (120 + m.s * 160)) % (s.width + 80) - 40;
      final y = s.height * (0.15 + m.y * 0.7);
      c.drawLine(Offset(x, y), Offset(x + 30 + m.s * 30, y), Paint()..color = Colors.white.withAlpha((50 * _amp('wind')).round())..strokeWidth = 1);
    }
  }

  void _snow(Canvas c, Size s) {
    final p = Paint()..color = Colors.white.withAlpha(200);
    for (final f in _flakes) {
      final y = (f.y * s.height + t * (14 + f.s * 26)) % s.height;
      final x = f.x * s.width + sin(t * 0.7 + f.p) * 8;
      c.drawCircle(Offset(x, y), 0.8 + f.s * 1.6, p);
    }
  }

  void _rain(Canvas c, Size s) {
    final p = Paint()
      ..strokeWidth = 1.1
      ..color = Colors.white.withAlpha((90 * _amp('rain')).round());
    for (final d in _drops) {
      final y = (d.y * s.height + t * (260 + d.s * 200)) % s.height;
      final x = d.x * s.width;
      c.drawLine(Offset(x, y), Offset(x - 2, y + 10 + d.s * 8), p);
    }
  }

  void _bubbles(Canvas c, Size s, double hz) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 18; i++) {
      final m = _motes[i + 20];
      final y = s.height - ((m.y * s.height + t * (16 + m.s * 20)) % (s.height - hz * 0.4));
      final x = m.x * s.width + sin(t + m.p) * 6;
      p.color = th.glow.withAlpha(120);
      c.drawCircle(Offset(x, y), 3 + m.s * 7, p);
    }
  }

  void _fireflies(Canvas c, Size s, double hz) {
    for (var i = 0; i < 30; i++) {
      final m = _motes[i];
      final x = m.x * s.width + sin(t * 0.5 + m.p) * 20;
      final y = hz + (s.height - hz) * m.y * 0.9 + cos(t * 0.4 + m.p) * 14;
      final a = (0.4 + 0.6 * ((sin(t * 2 + m.p * 3) + 1) / 2));
      c.drawCircle(Offset(x, y), 5, Paint()..color = th.glow.withAlpha((60 * a).round()));
      c.drawCircle(Offset(x, y), 1.4, Paint()..color = Colors.white.withAlpha((220 * a).round()));
    }
  }

  void _diamonds(Canvas c, Size s, double hz) {
    for (var i = 0; i < 16; i++) {
      final f = _flakes[i * 5];
      final y = (f.y * s.height + t * 30) % s.height;
      final x = f.x * s.width;
      final sp = 2 + 2 * ((sin(t * 4 + f.p) + 1) / 2);
      final p = Paint()
        ..color = Colors.white.withAlpha(220)
        ..strokeWidth = 1;
      c.drawLine(Offset(x - sp, y), Offset(x + sp, y), p);
      c.drawLine(Offset(x, y - sp), Offset(x, y + sp), p);
    }
  }

  void _pages(Canvas c, Size s, double hz) {
    for (var i = 0; i < 7; i++) {
      final m = _motes[i + 40];
      final o = Offset(m.x * s.width + sin(t * 0.4 + m.p) * 20, hz * (0.55 + m.y * 0.6) + cos(t * 0.5 + m.p) * 10);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(sin(t + m.p) * 0.4);
      c.drawRect(const Rect.fromLTWH(-8, -10, 16, 20), Paint()..color = const Color(0xFFFFF6E0).withAlpha(200));
      c.drawLine(const Offset(-5, -4), const Offset(5, -4), Paint()..color = Colors.black26);
      c.drawLine(const Offset(-5, 1), const Offset(5, 1), Paint()..color = Colors.black26);
      c.restore();
    }
  }

  void _cards(Canvas c, Size s, double hz) {
    for (var i = 0; i < 6; i++) {
      final a = t * 0.15 + i * pi / 3;
      final o = Offset(s.width * 0.5 + cos(a) * s.width * 0.42, hz * 0.75 + sin(a) * hz * 0.12);
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 26, height: 36), const Radius.circular(4));
      c.drawRRect(r, Paint()..color = th.glow.withAlpha(110));
      c.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.white54);
    }
  }

  void _halo(Canvas c, Size s, double hz) {
    final o = _bodyPos(s, hz);
    final r = _bodyR(s);
    for (var i = 1; i <= 3; i++) {
      final rr = r * (1.15 + i * 0.18 + 0.03 * sin(t + i));
      c.drawCircle(
          o,
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = th.glow.withAlpha((90 - i * 20) + (spotlight == 'halo' ? 50 : 0)));
    }
  }

  void _tiltLine(Canvas c, Size s, double hz) {
    final o = _bodyPos(s, hz);
    final r = _bodyR(s) * 1.6;
    final a = 1.71 + sin(t * 0.2) * 0.05;
    c.drawLine(o - Offset(cos(a), sin(a)) * r, o + Offset(cos(a), sin(a)) * r, Paint()..color = Colors.white38..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(covariant WorldScenePainter old) =>
      old.t != t || old.fx != fx || old.spotlight != spotlight || old.progress != progress || old.flags != flags || old.calm != calm || old.learned != learned || old.mastered != mastered || old.pack.id != pack.id;
}

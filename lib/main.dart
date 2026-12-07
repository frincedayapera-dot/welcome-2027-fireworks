import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const FireworksApp());
}

class FireworksApp extends StatelessWidget {
  const FireworksApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Welcome 2027',
      home: FireworksScreen(),
    );
  }
}

// ---------------------------------------------------------------------------
// Engine
// ---------------------------------------------------------------------------

/// Where the city meets the lake (fraction of screen height).
const double kWaterLevel = 0.86;

final math.Random _rng = math.Random();
double _rand(double a, double b) => a + _rng.nextDouble() * (b - a);

Color _hsl(double hue, double lightness, double alpha) {
  final h = ((hue % 360) + 360) % 360;
  return HSLColor.fromAHSL(
    alpha.clamp(0.0, 1.0),
    h,
    1.0,
    lightness.clamp(0.0, 1.0),
  ).toColor();
}

class Spark {
  Spark({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.hue,
    required this.life,
    required this.size,
  })  : px = x,
        py = y,
        max = life;

  double x, y, px, py, vx, vy, hue, size, life;
  final double max;
}

class Rocket {
  Rocket({
    required this.x,
    required this.y,
    required this.vy,
    required this.ty,
    required this.hue,
  });

  double x, y, vy, ty, hue;
  final List<Offset> trail = [];
}

class Star {
  Star(this.x, this.y, this.r, this.phase);
  final double x, y, r, phase; // x, y are 0..1
}

class FireworksEngine extends ChangeNotifier {
  FireworksEngine() {
    for (int i = 0; i < 120; i++) {
      stars.add(Star(
        _rng.nextDouble(),
        _rng.nextDouble() * 0.7,
        _rand(0.4, 1.6),
        _rand(0, 6),
      ));
    }
  }

  Size size = Size.zero;
  final List<Rocket> rockets = [];
  final List<Spark> sparks = [];
  final List<Star> stars = [];

  double time = 0;
  double flash = 0;
  double flashHue = 0;

  /// When false, no rockets are launched automatically (start / countdown).
  bool autoShow = false;

  double _autoTimer = 0;
  double _finaleTimer = 0;
  double _finaleGap = 0;
  int _finaleLeft = 0;

  // Scales speeds so the show looks similar on small and large screens.
  double get scale => (size.shortestSide / 420).clamp(0.8, 2.2);

  void launch({double? x, double? y}) {
    if (size.isEmpty) return;
    final sc = scale;
    final tx = x ?? _rand(size.width * 0.1, size.width * 0.9);
    final ty = y ?? _rand(size.height * 0.12, size.height * 0.45);
    final gravity = 0.12 * sc;
    final base = size.height * kWaterLevel;
    final dist = math.max(base - ty, 40);
    // Launch speed chosen so the rocket peaks right at the target height.
    final v = math.sqrt(2 * gravity * dist);
    rockets.add(Rocket(
      x: tx,
      y: base,
      vy: -v,
      ty: ty,
      hue: _rand(0, 360),
    ));
  }

  /// Fires a burst of [count] rockets in quick succession.
  void finale([int count = 8]) {
    _finaleLeft = count;
    _finaleGap = 0;
    _finaleTimer = 0;
  }

  void _explode(double x, double y, double hue) {
    if (sparks.length > 4000) return;
    final sc = scale;
    const shapes = ['circle', 'ring', 'heart', 'star', 'double'];
    final shape = shapes[_rng.nextInt(shapes.length)];
    final n = 90 + _rng.nextInt(60);
    final speed = _rand(3.5, 6.5) * sc;

    void add(double vx, double vy, [double? h]) {
      sparks.add(Spark(
        x: x,
        y: y,
        vx: vx,
        vy: vy,
        hue: (h ?? hue) + _rand(-15, 15),
        life: _rand(55, 95),
        size: _rand(1.6, 2.8) * math.sqrt(sc),
      ));
    }

    for (int i = 0; i < n; i++) {
      final a = (i / n) * math.pi * 2;
      switch (shape) {
        case 'circle':
          final s = speed * _rand(0.3, 1);
          add(math.cos(a) * s, math.sin(a) * s);
          break;
        case 'ring':
          add(math.cos(a) * speed, math.sin(a) * speed);
          break;
        case 'heart':
          final hx = 16 * math.pow(math.sin(a), 3).toDouble();
          final hy = -(13 * math.cos(a) -
              5 * math.cos(2 * a) -
              2 * math.cos(3 * a) -
              math.cos(4 * a));
          add(hx * speed / 14, hy * speed / 14, 340);
          break;
        case 'star':
          final r = (i % 2 == 0) ? speed : speed * 0.45;
          final aa = (i / n) * math.pi * 10;
          add(math.cos(aa) * r * _rand(0.9, 1.1),
              math.sin(aa) * r * _rand(0.9, 1.1));
          break;
        default:
          add(math.cos(a) * speed, math.sin(a) * speed);
          add(math.cos(a) * speed * 0.5, math.sin(a) * speed * 0.5, hue + 140);
      }
    }
    flash = 1;
    flashHue = hue;
  }

  /// Advances the simulation. [k] is the number of 60fps frames elapsed.
  void step(double k) {
    if (size.isEmpty) return;
    final sc = scale;
    time += k;

    // Automatic show (only after the countdown finishes).
    if (autoShow) {
      _autoTimer += k;
      if (_autoTimer >= 28) {
        _autoTimer = 0;
        launch();
      }
      _finaleTimer += k;
      if (_finaleTimer >= 420) {
        finale(8);
      }
    }
    if (_finaleLeft > 0) {
      _finaleGap -= k;
      if (_finaleGap <= 0) {
        launch();
        _finaleLeft--;
        _finaleGap = 9;
      }
    }

    // Rockets.
    for (int i = rockets.length - 1; i >= 0; i--) {
      final r = rockets[i];
      r.trail.add(Offset(r.x, r.y));
      if (r.trail.length > 8) r.trail.removeAt(0);
      r.y += r.vy * k;
      r.vy += 0.12 * sc * k;
      if (r.vy >= -0.5 * sc || r.y <= r.ty) {
        _explode(r.x, r.y, r.hue);
        rockets.removeAt(i);
      }
    }

    // Sparks.
    final drag = math.pow(0.985, k).toDouble();
    for (final s in sparks) {
      s.px = s.x;
      s.py = s.y;
      s.vx *= drag;
      s.vy *= drag;
      s.vy += 0.045 * sc * k;
      s.x += s.vx * k;
      s.y += s.vy * k;
      s.life -= k;
    }
    sparks.removeWhere((s) => s.life <= 0);

    flash = math.max(0, flash - 0.06 * k);
    notifyListeners();
  }
}

// ---------------------------------------------------------------------------
// Painter
// ---------------------------------------------------------------------------

/// Static, pretty background: gradient sky, nebula, Milky Way, moon,
/// mountains, city skyline and a lake with reflections.
/// Painted once (wrapped in a RepaintBoundary) so it costs nothing per frame.
class BackgroundPainter extends CustomPainter {
  const BackgroundPainter();

  void _blob(Canvas c, Offset center, double radius, Color color, double op) {
    c.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withOpacity(op), color.withOpacity(0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  void _skyline(
    Canvas c,
    Size size, {
    required double baseY,
    required int seed,
    required Color color,
    required double minH,
    required double maxH,
    required double minW,
    required double maxW,
    required double windowChance,
    required double windowAlpha,
    required double sc,
  }) {
    final r = math.Random(seed);
    final body = Paint()..color = color;
    final win = Paint();
    double x = -10;
    while (x < size.width) {
      final bw = (minW + r.nextDouble() * (maxW - minW)) * sc;
      final bh = (minH + r.nextDouble() * (maxH - minH)) * size.height;
      final top = baseY - bh;
      c.drawRect(Rect.fromLTWH(x, top, bw, bh + 2), body);

      // Antenna on some buildings.
      if (r.nextDouble() < 0.25) {
        c.drawRect(Rect.fromLTWH(x + bw / 2 - 0.8, top - 14 * sc, 1.6, 14 * sc), body);
      }

      // Lit windows.
      for (double wy = top + 8 * sc; wy < baseY - 6; wy += 9 * sc) {
        for (double wx = x + 4 * sc; wx + 3 * sc < x + bw - 3 * sc; wx += 8 * sc) {
          if (r.nextDouble() < windowChance) {
            final warm = r.nextDouble() < 0.7;
            win.color = (warm ? const Color(0xFFFFD27A) : const Color(0xFF9AD7FF))
                .withOpacity(windowAlpha * (0.5 + 0.5 * r.nextDouble()));
            c.drawRect(Rect.fromLTWH(wx, wy, 3 * sc, 4 * sc), win);
          }
        }
      }
      x += bw + r.nextDouble() * 3 * sc;
    }
  }

  void _mountains(Canvas c, Size size, double baseY) {
    final r = math.Random(77);
    final p1 = r.nextDouble() * 6, p2 = r.nextDouble() * 6;
    final path = Path()..moveTo(0, baseY);
    for (double x = 0; x <= size.width + 8; x += 8) {
      final u = x / size.width;
      final y = baseY -
          size.height *
              (0.10 +
                  0.045 * math.sin(u * 5 + p1) +
                  0.030 * math.sin(u * 13 + p2) +
                  0.012 * math.sin(u * 31 + p1 * 2));
      path.lineTo(x, y);
    }
    path
      ..lineTo(size.width, baseY)
      ..close();
    final rect = Rect.fromLTWH(0, baseY - size.height * 0.2, size.width, size.height * 0.2);
    c.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A2160), Color(0xFF1C0F38)],
        ).createShader(rect),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width, h = size.height;
    final waterY = h * kWaterLevel;
    final sc = (size.shortestSide / 420).clamp(0.8, 2.2);

    // Sky gradient: deep space -> indigo -> purple -> magenta horizon.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF01020A),
            Color(0xFF0A0F2E),
            Color(0xFF26104A),
            Color(0xFF6B1F5C),
            Color(0xFFC2417A),
          ],
          stops: [0.0, 0.30, 0.58, 0.80, kWaterLevel],
        ).createShader(rect),
    );

    // Soft nebula glow.
    _blob(canvas, Offset(w * 0.18, h * 0.25), w * 0.65, const Color(0xFF6A2FBF), 0.30);
    _blob(canvas, Offset(w * 0.88, h * 0.42), w * 0.55, const Color(0xFF1E6BE0), 0.22);
    _blob(canvas, Offset(w * 0.45, h * 0.12), w * 0.50, const Color(0xFF00BFA5), 0.12);
    _blob(canvas, Offset(w * 0.5, waterY), w * 0.9, const Color(0xFFFF4F9A), 0.30);

    // Milky Way: a diagonal band of glow + dust.
    final mwA = Offset(-w * 0.05, h * 0.62);
    final mwB = Offset(w * 1.05, h * 0.12);
    for (int i = 0; i <= 10; i++) {
      final t = i / 10;
      _blob(canvas, Offset.lerp(mwA, mwB, t)!, w * 0.28, const Color(0xFFB9A6FF), 0.07);
    }
    final dust = math.Random(5);
    final dustPaint = Paint();
    final dir = mwB - mwA;
    final len = dir.distance;
    final nrm = Offset(-dir.dy / len, dir.dx / len);
    for (int i = 0; i < 700; i++) {
      final t = dust.nextDouble();
      final spread = (dust.nextDouble() + dust.nextDouble() + dust.nextDouble() - 1.5) * w * 0.28;
      final pt = Offset.lerp(mwA, mwB, t)! + nrm * spread;
      dustPaint.color = Colors.white.withOpacity(0.12 + dust.nextDouble() * 0.45);
      canvas.drawCircle(pt, 0.4 + dust.nextDouble() * 0.9, dustPaint);
    }

    // Wispy clouds near the horizon, tinted by the sunset glow.
    for (final cl in const [
      [0.15, 0.70, 0.40, 0.10],
      [0.62, 0.74, 0.50, 0.08],
      [0.88, 0.66, 0.35, 0.09],
    ]) {
      canvas.save();
      canvas.translate(w * cl[0], h * cl[1]);
      canvas.scale(1.0, 0.16);
      _blob(canvas, Offset.zero, w * cl[2], const Color(0xFFFF8FC8), cl[3] * 2.2);
      canvas.restore();
    }

    // Moon with glow.
    final moonR = (size.shortestSide * 0.055).clamp(16.0, 48.0);
    final moonC = Offset(w * 0.80, h * 0.13);
    _blob(canvas, moonC, moonR * 5, const Color(0xFFBFD8FF), 0.20);
    canvas.drawCircle(
      moonC,
      moonR,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFFFFFF2), Color(0xFFE3E8F5), Color(0xFFB9C3DD)],
        ).createShader(Rect.fromCircle(center: moonC, radius: moonR)),
    );
    final crater = Paint()..color = const Color(0xFF9AA6C4).withOpacity(0.45);
    canvas.drawCircle(moonC + Offset(-moonR * 0.35, -moonR * 0.2), moonR * 0.18, crater);
    canvas.drawCircle(moonC + Offset(moonR * 0.30, moonR * 0.25), moonR * 0.24, crater);
    canvas.drawCircle(moonC + Offset(moonR * 0.05, -moonR * 0.5), moonR * 0.11, crater);

    // Mountains behind the city.
    _mountains(canvas, size, waterY);

    // Far skyline (hazy purple) and near skyline (almost black).
    void far(Canvas c) => _skyline(c, size,
        baseY: waterY,
        seed: 2027,
        color: const Color(0xFF1B0C33),
        minH: 0.06,
        maxH: 0.17,
        minW: 22,
        maxW: 48,
        windowChance: 0.25,
        windowAlpha: 0.35,
        sc: sc);
    void near(Canvas c) => _skyline(c, size,
        baseY: waterY,
        seed: 11,
        color: const Color(0xFF07030F),
        minH: 0.03,
        maxH: 0.11,
        minW: 26,
        maxW: 60,
        windowChance: 0.35,
        windowAlpha: 0.85,
        sc: sc);
    far(canvas);
    near(canvas);

    // ---- Lake -----------------------------------------------------------
    final water = Rect.fromLTWH(0, waterY, w, h - waterY);
    canvas.drawRect(
      water,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5A1D5E), Color(0xFF1A0A33), Color(0xFF05020E)],
        ).createShader(water),
    );

    // Mirrored skyline, faded.
    canvas.save();
    canvas.clipRect(water);
    canvas.saveLayer(water, Paint()..color = Colors.white.withOpacity(0.32));
    canvas.translate(0, 2 * waterY);
    canvas.scale(1, -1);
    far(canvas);
    near(canvas);
    canvas.restore(); // saveLayer
    canvas.restore(); // clip

    // Moon reflection (column of shimmering streaks) + ripples.
    final rip = math.Random(9);
    final streak = Paint()..strokeCap = StrokeCap.round;
    for (double y = waterY + 4; y < h; y += 5) {
      final d = (y - waterY) / (h - waterY);
      final half = (moonR * (0.9 - 0.5 * d)) * (0.5 + rip.nextDouble());
      final off = (rip.nextDouble() - 0.5) * moonR * 0.5;
      streak
        ..color = const Color(0xFFDCE6FF).withOpacity(0.45 * (1 - d))
        ..strokeWidth = 1.4;
      canvas.drawLine(Offset(moonC.dx + off - half, y), Offset(moonC.dx + off + half, y), streak);
    }
    for (int i = 0; i < 90; i++) {
      final y = waterY + rip.nextDouble() * (h - waterY);
      final x = rip.nextDouble() * w;
      final l = (10 + rip.nextDouble() * 40) * sc;
      streak
        ..color = const Color(0xFFFF9AD5).withOpacity(0.05 + rip.nextDouble() * 0.10)
        ..strokeWidth = 1;
      canvas.drawLine(Offset(x, y), Offset(x + l, y), streak);
    }

    // Soft shoreline glow.
    final shore = Rect.fromLTWH(0, waterY - 2, w, 10);
    canvas.drawRect(
      shore,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FF6EC7), Color(0x55FF6EC7), Color(0x00FF6EC7)],
        ).createShader(shore),
    );
  }

  @override
  bool shouldRepaint(covariant BackgroundPainter oldDelegate) => false;
}

/// Animated layer: twinkling stars, shooting stars, flash, rockets, sparks.
/// Transparent, so the BackgroundPainter shows through.
class SkyPainter extends CustomPainter {
  SkyPainter(this.engine) : super(repaint: engine);

  final FireworksEngine engine;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final waterY = size.height * kWaterLevel;

    // Gently waving aurora ribbons.
    _aurora(canvas, size, 0.20, 0.0, const Color(0xFF3DF5B0), const Color(0xFF7C4DFF), 0.20);
    _aurora(canvas, size, 0.27, 2.1, const Color(0xFF4FC3F7), const Color(0xFFFF4FA3), 0.14);

    // Twinkling stars.
    final starPaint = Paint();
    for (final s in engine.stars) {
      final tw = 0.4 + 0.6 * math.sin(engine.time / 55 + s.phase).abs();
      starPaint.color = Colors.white.withOpacity(tw * 0.8);
      canvas.drawCircle(Offset(s.x * size.width, s.y * size.height), s.r / 2 + 0.3, starPaint);
    }

    // Occasional shooting star.
    const cycle = 520.0;
    final idx = (engine.time / cycle).floor();
    final t = (engine.time % cycle) / 38;
    if (t < 1) {
      final r = math.Random(idx * 7 + 3);
      final head = Offset(
        r.nextDouble() * size.width * 0.7 + size.width * 0.28 * t,
        r.nextDouble() * size.height * 0.3 + size.height * 0.12 * t,
      );
      final fade = math.sin(t * math.pi);
      final tail = head - Offset(size.width * 0.09, size.height * 0.036) * fade;
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..color = Colors.white.withOpacity(fade * 0.9)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    // Explosion flash.
    if (engine.flash > 0) {
      canvas.drawRect(
        rect,
        Paint()..color = _hsl(engine.flashHue, 0.8, engine.flash * 0.10),
      );
    }

    // Everything below is clipped to the sky; sparks are mirrored on the lake.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, waterY));

    // Rockets.
    final rocketPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus;
    for (final r in engine.rockets) {
      rocketPaint.color = _hsl(r.hue, 0.75, 1);
      final path = Path();
      if (r.trail.isNotEmpty) {
        path.moveTo(r.trail.first.dx, r.trail.first.dy);
        for (final p in r.trail) {
          path.lineTo(p.dx, p.dy);
        }
        path.lineTo(r.x, r.y);
      } else {
        path.moveTo(r.x, r.y);
        path.lineTo(r.x, r.y);
      }
      canvas.drawPath(path, rocketPaint);
    }

    // Sparks.
    final sparkPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus;
    for (final s in engine.sparks) {
      final a = (s.life / s.max).clamp(0.0, 1.0);
      sparkPaint
        ..color = _hsl(s.hue, 0.55 + 0.25 * a, a)
        ..strokeWidth = s.size * a + 0.6;
      canvas.drawLine(Offset(s.px, s.py), Offset(s.x, s.y), sparkPaint);
    }
    canvas.restore();

    // Reflection of the sparks in the lake.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, waterY, size.width, size.height - waterY));
    for (final s in engine.sparks) {
      if (s.y > waterY) continue;
      final a = (s.life / s.max).clamp(0.0, 1.0);
      sparkPaint
        ..color = _hsl(s.hue, 0.55 + 0.25 * a, a * 0.35)
        ..strokeWidth = s.size * a + 0.6;
      canvas.drawLine(
        Offset(s.px, 2 * waterY - s.py),
        Offset(s.x, 2 * waterY - s.y),
        sparkPaint,
      );
    }
    canvas.restore();
  }

  void _aurora(Canvas canvas, Size size, double yFrac, double phase,
      Color c1, Color c2, double opacity) {
    final t = engine.time / 220 + phase;
    final top = <Offset>[];
    final bottom = <Offset>[];
    const step = 14.0;
    for (double x = 0; x <= size.width + step; x += step) {
      final u = x / size.width;
      final y = size.height * yFrac +
          math.sin(u * 4.2 + t) * size.height * 0.035 +
          math.sin(u * 9.0 - t * 1.4) * size.height * 0.012;
      final hgt = size.height * (0.10 + 0.05 * math.sin(u * 3 + t * 0.8));
      top.add(Offset(x, y));
      bottom.add(Offset(x, y + hgt));
    }
    final path = Path()..moveTo(top.first.dx, top.first.dy);
    for (final p in top) {
      path.lineTo(p.dx, p.dy);
    }
    for (final p in bottom.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    final box = Rect.fromLTWH(0, size.height * (yFrac - 0.05), size.width, size.height * 0.30);
    canvas.drawPath(
      path,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            c1.withOpacity(opacity),
            c2.withOpacity(opacity * 0.5),
            c2.withOpacity(0),
          ],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(covariant SkyPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

enum _Phase { ready, counting, show }

class FireworksScreen extends StatefulWidget {
  const FireworksScreen({super.key});

  @override
  State<FireworksScreen> createState() => _FireworksScreenState();
}

class _FireworksScreenState extends State<FireworksScreen>
    with TickerProviderStateMixin {
  /// Your own song: put it at assets/audio/can_we_kiss_forever.mp3
  /// (see assets/audio/README.txt). If it is missing, the built-in
  /// celebration tune is played instead.
  static const String _userMusic = 'audio/can_we_kiss_forever.mp3';
  static const String _fallbackMusic = 'audio/celebration.mp3';
  static const int _countdownFrom = 10;

  final FireworksEngine _engine = FireworksEngine();
  late final Ticker _ticker;
  late final AnimationController _intro;
  late final AnimationController _glow;
  late final AnimationController _pulse; // 1 second per countdown number
  Duration _last = Duration.zero;

  _Phase _phase = _Phase.ready;
  int _count = _countdownFrom;
  Timer? _timer;
  AudioPlayer? _player; // created lazily, only when the show starts
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
  }

  void _onTick(Duration elapsed) {
    final dtMs = (elapsed - _last).inMicroseconds / 1000.0;
    _last = elapsed;
    final k = (dtMs / 16.667).clamp(0.0, 3.0);
    _engine.step(k);
  }

  // ----- countdown / show flow ------------------------------------------

  Future<void> _haptic(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (_) {}
  }

  // Only a tiny vibration on each number: the fireworks wait until zero.
  void _beat() {
    _haptic(HapticFeedback.selectionClick);
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() {
      _phase = _Phase.counting;
      _count = _countdownFrom;
    });
    _pulse.forward(from: 0);
    _beat();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_count > 1) {
        setState(() => _count--);
        _pulse.forward(from: 0);
        _beat();
      } else {
        t.cancel();
        _startShow();
      }
    });
  }

  void _startShow() {
    setState(() => _phase = _Phase.show);
    _engine.autoShow = true;
    _engine.finale(26); // big fireworks display right at 0
    _intro.forward(from: 0);
    _haptic(HapticFeedback.heavyImpact);
    _playMusic();
  }

  void _reset() {
    _timer?.cancel();
    _engine.autoShow = false;
    _intro.reset();
    _pulse.reset();
    _player?.stop();
    setState(() {
      _phase = _Phase.ready;
      _count = _countdownFrom;
    });
  }

  // ----- music -----------------------------------------------------------

  Future<void> _playMusic() async {
    try {
      final p = _player ??= AudioPlayer();
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setVolume(_muted ? 0 : 1);
      String asset = _fallbackMusic;
      try {
        await rootBundle.load('assets/$_userMusic');
        asset = _userMusic;
      } catch (_) {
        debugPrint('$_userMusic not found, using built-in tune.');
      }
      await p.play(AssetSource(asset));
    } catch (e) {
      debugPrint('Music could not be played: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Music could not be played on this device/browser.'),
          ),
        );
      }
    }
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _player?.setVolume(_muted ? 0 : 1);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ticker.dispose();
    _intro.dispose();
    _glow.dispose();
    _pulse.dispose();
    _player?.dispose();
    _engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          _engine.size = constraints.biggest;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              if (_phase == _Phase.show) {
                _engine.launch(x: d.localPosition.dx, y: d.localPosition.dy);
              }
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RepaintBoundary(
                  child: CustomPaint(painter: BackgroundPainter()),
                ),
                RepaintBoundary(
                  child: CustomPaint(painter: SkyPainter(_engine)),
                ),
                IgnorePointer(
                  child: _Title(
                    intro: _intro,
                    glow: _glow,
                    width: constraints.maxWidth,
                  ),
                ),
                if (_phase == _Phase.ready)
                  _ReadyView(glow: _glow, onStart: _startCountdown),
                if (_phase == _Phase.counting)
                  IgnorePointer(
                    child: _CountdownView(
                      count: _count,
                      pulse: _pulse,
                      width: constraints.maxWidth,
                    ),
                  ),
                if (_phase != _Phase.ready)
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: _muted ? 'Unmute' : 'Mute',
                            color: Colors.white70,
                            icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
                            onPressed: _toggleMute,
                          ),
                          IconButton(
                            tooltip: 'Restart',
                            color: Colors.white70,
                            icon: const Icon(Icons.replay),
                            onPressed: _reset,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Start screen + countdown
// ---------------------------------------------------------------------------

class _ReadyView extends StatelessWidget {
  const _ReadyView({required this.glow, required this.onStart});

  final Animation<double> glow;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: glow,
        builder: (context, _) {
          final g = Curves.easeInOut.transform(glow.value);
          final c = Color.lerp(const Color(0xFFFFB300), const Color(0xFFFF4081), g)!;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'READY FOR',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 18,
                  letterSpacing: 6,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '2027?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 96,
                  fontWeight: FontWeight.w900,
                  shadows: [
                    Shadow(color: c, blurRadius: 12),
                    Shadow(color: c, blurRadius: 40),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFB300), Color(0xFFFF4081), Color(0xFF7C4DFF)],
                  ),
                  boxShadow: [
                    BoxShadow(color: c.withOpacity(0.6), blurRadius: 18 + 14 * g),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(40),
                    onTap: onStart,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 36, vertical: 16),
                      child: Text(
                        'START COUNTDOWN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Turn up your volume',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CountdownView extends StatelessWidget {
  const _CountdownView({
    required this.count,
    required this.pulse,
    required this.width,
  });

  final int count;
  final AnimationController pulse;
  final double width;

  @override
  Widget build(BuildContext context) {
    final ring = math.min(width * 0.75, 320.0);
    final numSize = ring * 0.62;
    final color = _hsl((10 - count) * 32.0 + 20, 0.62, 1);

    return Center(
      child: AnimatedBuilder(
        animation: pulse,
        builder: (context, _) {
          final p = pulse.value;
          final scale = 1.45 - 0.45 * Curves.easeOutCubic.transform(p);
          final opacity = 1 - const Interval(0.8, 1.0).transform(p);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'NEW YEAR IN',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  letterSpacing: 6,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: ring,
                height: ring,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: 1 - p,
                        strokeWidth: 6,
                        color: color,
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: scale,
                        child: Text(
                          '$count',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: numSize,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                            shadows: [
                              Shadow(color: color, blurRadius: 12),
                              Shadow(color: color, blurRadius: 40),
                              Shadow(color: color, blurRadius: 80),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Title text
// ---------------------------------------------------------------------------

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.progress);
  final double progress;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * progress, 0, 0);
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.intro, required this.glow, required this.width});

  final AnimationController intro;
  final AnimationController glow;
  final double width;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([intro, glow]),
      builder: (context, _) {
        final v = intro.value;
        const popCurve = Interval(0.0, 0.5, curve: Curves.easeOutBack);
        const popCurve2 = Interval(0.1, 0.6, curve: Curves.easeOutBack);
        const fade1 = Interval(0.0, 0.35);
        const fade2 = Interval(0.1, 0.45);
        const hintFade = Interval(0.75, 1.0);

        final g = Curves.easeInOut.transform(glow.value);
        final c1 = Color.lerp(const Color(0xFFFFB300), const Color(0xFF4FC3F7), g)!;
        final c2 = Color.lerp(const Color(0xFFFF3D00), const Color(0xFFFF4081), g)!;
        final c3 = Color.lerp(const Color(0xFFFF6F00), const Color(0xFF7C4DFF), g)!;

        final welcomeSize = math.min(width * 0.11, 64.0);
        final yearSize = math.min(width * 0.30, 160.0);

        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: fade1.transform(v),
                  child: Transform.scale(
                    scale: popCurve.transform(v).clamp(0.0, 1.3),
                    child: ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (bounds) => LinearGradient(
                        colors: const [
                          Color(0xFFFFD54F),
                          Color(0xFFFF6EC7),
                          Color(0xFF4FC3F7),
                          Color(0xFFFFD54F),
                        ],
                        tileMode: TileMode.repeated,
                        transform: _SlideGradient(
                          (DateTime.now().millisecondsSinceEpoch % 6000) / 6000,
                        ),
                      ).createShader(bounds),
                      child: Text(
                        'WELCOME',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: welcomeSize,
                          fontWeight: FontWeight.w800,
                          letterSpacing: welcomeSize * 0.25,
                        ),
                      ),
                    ),
                  ),
                ),
                Opacity(
                  opacity: fade2.transform(v),
                  child: Transform.scale(
                    scale: popCurve2.transform(v).clamp(0.0, 1.3),
                    child: Text(
                      '2027',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: yearSize,
                        fontWeight: FontWeight.w900,
                        height: 1.0,
                        shadows: [
                          Shadow(color: c1, blurRadius: 10),
                          Shadow(color: c3, blurRadius: 30),
                          Shadow(color: c2, blurRadius: 60),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Opacity(
                  opacity: hintFade.transform(v),
                  child: const Text(
                    'Happy New Year! Tap anywhere to launch fireworks',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// How "Save your lungs" looks (js/features/games.js crushDraw, drawLungs, drawCig, drawPack, drawDrop):
/// dust drifting up, the breathing lungs that darken with every heart lost, the falling cigarettes, packs
/// and drops, crumbs and smoke, the points won, the combo and the level's banner.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'crush_world.dart';
import 'intro_art.dart' show lobePaths, lungLobes, svgPath;
import 'theme.dart' show displayFamily;

final _lobes = [for (final d in lobePaths) svgPath(d)];
final _bronchi = svgPath('M100 54C97 64 88 74 72 84M100 54C103 64 112 74 128 84M72 84C63 91 55 103 49 117M72 84C68 99 '
    '66 115 66 133M72 84C79 97 83 111 85 127M49 117C43 126 39 138 37 150M49 117C51 130 53 144 55 158M66 133C62 145 62 '
    '157 64 167M128 84C137 91 145 103 151 117M128 84C132 99 134 115 134 133M128 84C121 97 117 111 115 127M151 117C157 '
    '126 161 138 163 150M151 117C149 130 147 144 145 158M134 133C138 145 138 157 136 167');

/// games.js mixC: [a] turned [f] of the way to [b] (0xRRGGBB colours), each channel rounded.
Color _mix(int a, int b, double f) {
  int channel(int shift) {
    final x = (a >> shift) & 255, y = (b >> shift) & 255;
    return (x + (y - x) * f).round();
  }

  return Color.fromARGB(255, channel(16), channel(8), channel(0));
}

/// An alpha written with toFixed(2), as games.js writes some.
double _fixed2(double v) => (v * 100).round() / 100;

Paint _fill(Color color) => Paint()..color = color;

/// The canvas's lines meet round: games.js leaves lineJoin 'round' set after its first frame's texts.
Paint _line(Color color, double width, {StrokeCap cap = StrokeCap.butt}) => Paint()
  ..style = PaintingStyle.stroke
  ..color = color
  ..strokeWidth = width
  ..strokeCap = cap
  ..strokeJoin = StrokeJoin.round;

Paint _shade(ui.Gradient shader) => Paint()..shader = shader;

/// The canvas texts' fonts: Sora, then Figtree and Noto Kufi Arabic for what Sora lacks.
const _canvasFallback = ['Figtree', 'Noto Kufi Arabic'];

class CrushPainter extends CustomPainter {
  CrushPainter(
    this.world, {
    required this.shake,
    required this.comboText,
    required this.levelText,
    this.textDirection = TextDirection.ltr,
    super.repaint,
  });

  final CrushWorld world;

  /// The stage may shake when smoke gets in (not with reduced motion).
  final bool shake;

  /// "Combo ×n" and "Level n" in the app's language.
  final String Function(int n) comboText, levelText;

  /// The page's direction, which orders the words of the canvas texts.
  final TextDirection textDirection;

  static final _jitter = math.Random();

  @override
  void paint(Canvas canvas, Size size) {
    final w = world;
    final speck = _fill(const Color.fromRGBO(190, 240, 228, .18));
    for (final d in w.dust) {
      canvas.drawCircle(Offset(d.x * size.width, d.y * size.height), d.r, speck);
    }
    canvas.save();
    if (shake && w.shake > 0) {
      double rnd() => _jitter.nextDouble() * 2 - 1;
      canvas.translate(rnd() * 14 * w.shake, rnd() * 10 * w.shake);
    }
    _lungs(canvas);
    for (final it in w.items) {
      canvas.save();
      canvas.translate(it.x, it.y);
      switch (it.kind) {
        case 'drop':
          _drop(canvas);
        case 'pack':
          _pack(canvas, it);
        default:
          _cig(canvas, it);
      }
      canvas.restore();
    }
    for (final p in w.parts) {
      final alpha = (p.life * 2).clamp(0.0, 1.0) * (p.smoke ? .4 : 1);
      canvas.drawCircle(Offset(p.x, p.y), p.s, _fill(p.color.withValues(alpha: p.color.a * alpha)));
    }
    canvas.restore();
    for (final x in w.texts) {
      _text(canvas, x.text, Offset(x.x, x.y),
          size: x.big ? 30 : 24,
          fill: x.color,
          stroke: 5,
          line: const Color.fromRGBO(3, 36, 31, .8),
          alpha: math.min(1, x.life * 1.6));
    }
    if (w.running && w.combo >= 3) {
      _text(canvas, comboText(w.combo), Offset(size.width / 2, 70),
          size: 22, fill: const Color(0xFFFFD36B), stroke: 6, line: const Color.fromRGBO(3, 36, 31, .85));
    }
    if (w.running && w.banner > 0) {
      final grow = 1 + (1.4 - math.min(1.4, w.banner)) * .08;
      canvas.save();
      canvas.translate(size.width / 2, size.height * .36);
      canvas.scale(grow);
      // 800 in games.js; Sora's heaviest weight is 700, as in the web app's font.
      _text(canvas, levelText(w.level), Offset.zero,
          size: math.min(46, math.max(30, size.width * .1)).roundToDouble(),
          fill: const Color(0xFF9FE4FF),
          stroke: 8,
          line: const Color.fromRGBO(3, 36, 31, .85),
          alpha: math.min(1, w.banner * 2));
      canvas.restore();
    }
  }

  /// A canvas text centred on [at] (textAlign center, textBaseline middle), outlined in [line] then filled.
  void _text(Canvas canvas, String s, Offset at,
      {required double size, required Color fill, required double stroke, required Color line, double alpha = 1}) {
    TextPainter layout(Paint? foreground, Color? color) => TextPainter(
          text: TextSpan(
            text: s,
            style: TextStyle(
              fontFamily: displayFamily,
              fontFamilyFallback: _canvasFallback,
              fontSize: size,
              fontWeight: FontWeight.w700,
              color: color,
              foreground: foreground,
            ),
          ),
          textDirection: textDirection,
        )..layout();
    final outline = layout(_line(line.withValues(alpha: line.a * alpha), stroke), null);
    final body = layout(null, fill.withValues(alpha: fill.a * alpha));
    // The middle of the em box, by Sora's ascent and descent (970 and 290 of 1000) scaled to 1 em.
    final baseline = at.dy + size * (970 - 290) / (2 * (970 + 290));
    final top = baseline - body.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final origin = Offset(at.dx - body.width / 2, top);
    outline.paint(canvas, origin);
    body.paint(canvas, origin);
    outline.dispose();
    body.dispose();
  }

  void _lungs(Canvas canvas) {
    final w = world, lb = w.lungBox;
    final dmg = 1 - math.max(0, w.hearts) / 3;
    final breath = 1 + .025 * math.sin(w.elapsed * 2 * math.pi / 3.6);
    canvas.save();
    canvas.translate(lb.x + 100 * lb.s, lb.y + 120 * lb.s);
    canvas.scale(lb.s * breath);
    canvas.translate(-100, -120);
    // soft glow behind
    final glow = _fixed2(.22 * (1 - dmg));
    canvas.drawRect(
        const Rect.fromLTWH(-40, -20, 280, 240),
        _shade(ui.Gradient.radial(const Offset(100, 120), 130,
            [Color.fromRGBO(127, 227, 200, glow), const Color.fromRGBO(127, 227, 200, 0)], null, TileMode.clamp,
            null, const Offset(100, 120), 10)));
    // the windpipe with its rings
    final pipe = _mix(0xF1D9D4, 0x9C9490, dmg);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(93, 0, 14, 60), const Radius.circular(6)), _fill(pipe));
    final ring = _line(const Color.fromRGBO(120, 70, 70, .35), 1.6);
    for (var y = 6.0; y < 56; y += 7) {
      canvas.drawPath(
          Path()
            ..moveTo(94, y)
            ..quadraticBezierTo(100, y + 2.5, 106, y),
          ring);
    }
    for (final (k, lobe) in _lobes.indexed) {
      final cx = k == 1 ? 140.0 : 60.0;
      canvas.drawPath(
          lobe,
          _shade(ui.Gradient.radial(
              Offset(cx, 120),
              90,
              [_mix(0xFFC9D4, 0x8C8380, dmg), _mix(0xF2899F, 0x5F5755, dmg), _mix(0xC9566F, 0x3A3433, dmg)],
              const [0, .55, 1],
              TileMode.clamp,
              null,
              Offset(cx - (k == 1 ? -6 : 6), 100),
              8)));
    }
    canvas.save();
    canvas.clipPath(lungLobes);
    for (final s in w.spots) {
      canvas.drawCircle(Offset(s.x, s.y), s.r, _fill(Color.fromRGBO(28, 22, 20, s.a)));
    }
    canvas.drawPath(
        _bronchi, _line(_mix(0xFFE1E7, 0xA39A97, dmg).withValues(alpha: .55), 3.2, cap: StrokeCap.round));
    // a highlight on the upper outer side of each lobe
    for (final (x, turn) in [(44.0, .35), (156.0, -.35)]) {
      canvas.save();
      canvas.translate(x, 100);
      canvas.rotate(turn);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 60),
          _fill(const Color.fromRGBO(255, 255, 255, .16)));
      canvas.restore();
    }
    canvas.restore();
    if (w.hit > 0) {
      final flash = _fill(Color.fromRGBO(255, 90, 70, _fixed2(w.hit * .55)));
      for (final lobe in _lobes) {
        canvas.drawPath(lobe, flash);
      }
    }
    final rim = _line(const Color.fromRGBO(255, 255, 255, .28), 1.5);
    for (final lobe in _lobes) {
      canvas.drawPath(lobe, rim);
    }
    // the main bronchi over the lobes' tops
    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(80, 40, 40, 30));
    canvas.drawPath(_bronchi, _line(pipe, 9, cap: StrokeCap.round));
    canvas.restore();
    canvas.restore();
  }

  void _cig(Canvas canvas, CrushItem it) {
    final l = it.length, t = math.max(11.0, l * .15), x0 = -l / 2, fx = l * .2, tip = x0 + l * .06;
    canvas.rotate(it.r);
    Paint across(List<Color> colors, [List<double>? stops]) =>
        _shade(ui.Gradient.linear(Offset(0, -t / 2), Offset(0, t / 2), colors, stops));
    // paper, shaded like a cylinder
    canvas.drawRect(Rect.fromLTWH(tip, -t / 2, fx - tip, t),
        across(const [Color(0xFFFFFFFF), Color(0xFFECE8DF), Color(0xFFBDB6AA)], const [0, .55, 1]));
    // filter
    canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(fx, -t / 2, l / 2 - fx, t),
            topRight: Radius.circular(t * .3), bottomRight: Radius.circular(t * .3)),
        across(const [Color(0xFFF2B468), Color(0xFFD98B38), Color(0xFFA3601F)], const [0, .55, 1]));
    final dot = _fill(const Color.fromRGBO(120, 60, 15, .35));
    for (var k = 0; k < 5; k++) {
      canvas.drawCircle(Offset(fx + (l / 2 - fx) * (.2 + .16 * k), (k.isOdd ? .22 : -.2) * t), t * .07, dot);
    }
    canvas.drawRect(Rect.fromLTWH(fx - 1.5, -t / 2, 3, t), _fill(const Color(0xFFE6C766)));
    // ash and the burning tip
    canvas.drawRect(
        Rect.fromLTWH(x0, -t / 2, tip - x0, t), across(const [Color(0xFF8D8D8D), Color(0xFF4A4A4A)]));
    final pulse = .75 + .25 * math.sin(world.elapsed * 9 + it.x);
    canvas.drawCircle(
        Offset(x0, 0),
        t * 1.3,
        _shade(ui.Gradient.radial(
            Offset(x0, 0),
            t * 1.3,
            [
              Color.fromRGBO(255, 220, 120, pulse),
              Color.fromRGBO(255, 110, 50, .85 * pulse),
              const Color.fromRGBO(255, 80, 40, 0),
            ],
            const [0, .35, 1])));
  }

  void _pack(Canvas canvas, CrushItem it) {
    final w = it.length * .64, h = it.length * .82;
    canvas.translate(it.wobble > 0 ? math.sin(it.wobble * 40) * 4 * it.wobble : 0, 0);
    canvas.rotate(it.r);
    Paint along(List<Color> colors) =>
        _shade(ui.Gradient.linear(Offset(-w / 2, 0), Offset(w / 2, 0), colors, const [0, .4, 1]));
    canvas.drawRect(Rect.fromLTWH(-w / 2 + 4, -h / 2 + 5, w, h), _fill(const Color.fromRGBO(0, 0, 0, .25)));
    canvas.drawRect(Rect.fromLTWH(-w / 2, -h / 2, w, h),
        along(const [Color(0xFFD9D4C9), Color(0xFFF6F3EC), Color(0xFFC9C2B5)]));
    canvas.drawRect(Rect.fromLTWH(-w / 2, -h / 2, w, h * .42),
        along(const [Color(0xFF9E1F28), Color(0xFFD23B42), Color(0xFF8C1A22)]));
    canvas.drawRect(Rect.fromLTWH(-w / 2, h * .12, w, h * .38), _fill(const Color(0xFF1D1D1D)));
    // a skull on the warning band
    final k = h * .09, cy = h * .28;
    canvas.drawPath(
        Path()
          ..arcTo(Rect.fromCircle(center: Offset(0, cy), radius: k), math.pi, math.pi, true)
          ..lineTo(k * .7, cy + k * .9)
          ..lineTo(-k * .7, cy + k * .9)
          ..close(),
        _fill(const Color(0xFFF4F1EA)));
    final eye = _fill(const Color(0xFF1D1D1D));
    canvas.drawCircle(Offset(-k * .4, cy), k * .26, eye);
    canvas.drawCircle(Offset(k * .4, cy), k * .26, eye);
    // cracks as it takes taps
    final crack = _line(const Color.fromRGBO(40, 20, 20, .75), 2);
    if (it.hp <= 2) {
      canvas.drawPath(
          Path()
            ..moveTo(-w * .3, -h / 2)
            ..lineTo(-w * .08, -h * .2)
            ..lineTo(-w * .22, h * .05),
          crack);
    }
    if (it.hp <= 1) {
      canvas.drawPath(
          Path()
            ..moveTo(w / 2, -h * .1)
            ..lineTo(w * .12, h * .02)
            ..lineTo(w * .26, h * .3),
          crack);
    }
    // the taps it still takes
    for (var n = 0; n < 3; n++) {
      canvas.drawCircle(Offset((n - 1) * 11, -h / 2 - 10), 4,
          _fill(n < it.hp ? const Color(0xFFFF7A5F) : const Color.fromRGBO(255, 255, 255, .25)));
    }
  }

  void _drop(Canvas canvas) {
    const r = 13.0;
    canvas.drawPath(
        Path()
          ..moveTo(0, -r * 1.8)
          ..cubicTo(r * 1.05, -r * .4, r, r, 0, r)
          ..cubicTo(-r, r, -r * 1.05, -r * .4, 0, -r * 1.8),
        _shade(ui.Gradient.linear(
            const Offset(-r, -r * 1.7), const Offset(r, r), const [Color(0xFFD4F1FF), Color(0xFF3BA7E0)])));
    canvas.save();
    canvas.translate(-r * .38, -r * .05);
    canvas.rotate(.3);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * .36, height: r * .64),
        _fill(const Color.fromRGBO(255, 255, 255, .75)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(CrushPainter old) => true;
}

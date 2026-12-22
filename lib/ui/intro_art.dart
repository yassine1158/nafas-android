/// The intro's pictures (index.html #intro), drawn from the web app's own SVG shapes and moving as
/// they did there (css/onboarding.css, css/overlays.css); still when the phone asks for less motion
/// (css/motion.css). Mint is the cobalt theme's (css/theme.css recolours the old green).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

enum IntroArt {
  /// A heart with a pulse line being drawn (20 minutes).
  heart(Size(240, 200), Duration(seconds: 3)),

  /// A dial with ticks and a check (1 year).
  ring(Size(220, 220), null),

  /// An hourglass with falling sand (the life calculator).
  hourglass(Size(80, 100), Duration(milliseconds: 1200)),

  /// A ball breathing in and out (3 minutes).
  breathe(Size(220, 220), Duration(seconds: 9)),

  /// Lungs filling up (day 1).
  lungs(Size(200, 190), Duration(seconds: 4));

  const IntroArt(this.box, this.period);

  /// The SVG's viewBox.
  final Size box;

  /// One turn of its animation, or null when it is still.
  final Duration? period;
}

class IntroPicture extends StatefulWidget {
  const IntroPicture(this.art, {super.key, required this.width});

  final IntroArt art;
  final double width;

  @override
  State<IntroPicture> createState() => _IntroPictureState();
}

class _IntroPictureState extends State<IntroPicture> with SingleTickerProviderStateMixin {
  AnimationController? _turn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final period = widget.art.period;
    final still = MediaQuery.disableAnimationsOf(context);
    if (period == null || still) {
      _turn?.dispose();
      _turn = null;
    } else {
      _turn ??= AnimationController(vsync: this, duration: period)..repeat();
    }
  }

  @override
  void dispose() {
    _turn?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.art.box;
    final size = Size(widget.width, widget.width * box.height / box.width);
    final turn = _turn;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: turn == null
            ? CustomPaint(size: size, painter: _ArtPainter(widget.art, null))
            : AnimatedBuilder(
                animation: turn,
                builder: (context, _) => CustomPaint(size: size, painter: _ArtPainter(widget.art, turn.value)),
              ),
      ),
    );
  }
}

const _mint = Color(0xFF9FE4FF);
const _white = Color(0xFFFFFFFF);
const _cream = Color(0xFFEAFAF6);

class _PathBuilder extends PathProxy {
  final path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}

Path svgPath(String d) {
  final b = _PathBuilder();
  writeSvgPathDataToPath(d, b);
  return b.path;
}

final _heart = svgPath('M120 172C68 136 36 108 36 73c0-22 17-39 39-39 19 0 35 11 45 28 10-17 26-28 45-28 22 0 39 17 39 '
    '39 0 35-32 63-84 99z');
final _pulse = svgPath('M8 106h64l12-28 16 54 15-44 10 18h107');
final _check = svgPath('M86 112l17 17 33-38');
final _glass = svgPath('M21 8c0 22 19 30 19 42S21 72 21 92M59 8c0 22-19 30-19 42s19 20 19 42');
final _sandTop = svgPath('M28 24h24c-3 9-12 13-12 22 0-9-9-13-12-22z');
final _sandBottom = svgPath('M25 88h30c-2-7-9-12-15-13-6 1-13 6-15 13z');
final _caps = svgPath('M14 8h52M14 92h52');
/// The left and right lobes of the lungs (viewBox 200 x 190), as SVG path data.
const lobePaths = [
  'M92 64C88 50 80 44 70 46 44 52 22 88 18 128 15 158 30 178 56 177 78 176 92 162 93 138Z',
  'M108 64C112 50 120 44 130 46 156 52 178 88 182 128 185 158 170 178 144 177 122 176 108 162 107 138Z',
];

/// The two lobes of the lungs in one path, shared with Health's lungs and the game's.
final lungLobes = svgPath(lobePaths.join());
/// The windpipe and the main bronchi, drawn over the lobes.
final lungAirway = svgPath('M100 6V58M100 56C96 66 86 76 70 86M100 56C104 66 114 76 130 86');

Paint _stroke(Color c, double w, {bool round = true}) => Paint()
  ..style = PaintingStyle.stroke
  ..color = c
  ..strokeWidth = w
  ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
  ..strokeJoin = round ? StrokeJoin.round : StrokeJoin.miter;

Paint _fill(Color c) => Paint()..color = c;

/// gAir: a soft glow, radial at (50%, 45%) of the shape's box, radius 55%.
Paint airGlow(Rect box) => Paint()
  ..shader = const RadialGradient(
    center: Alignment(0, -.1),
    radius: .55,
    colors: [Color(0x429FE4FF), Color(0x009FE4FF)],
  ).createShader(box);

/// gArc: white to sky blue, from the box's top left to its bottom right.
Paint arcStroke(Rect box, double width) => _stroke(_white, width)
  ..shader = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), Color(0xFF7FD4FF)],
  ).createShader(box);

/// A CSS keyframe step: [t] from [a] to [b] (0..1 of the turn), eased; 0 before, 1 after.
double _part(double t, double a, double b, Curve curve) => t <= a ? 0 : t >= b ? 1 : curve.transform((t - a) / (b - a));

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.t);

  final IntroArt art;

  /// Where the animation is in its turn (0..1), or null to show its still picture.
  final double? t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / art.box.width);
    switch (art) {
      case IntroArt.heart:
        _paintHeart(canvas);
      case IntroArt.ring:
        _paintRing(canvas);
      case IntroArt.hourglass:
        _paintHourglass(canvas);
      case IntroArt.breathe:
        _paintBreathe(canvas);
      case IntroArt.lungs:
        _paintLungs(canvas);
    }
  }

  void _paintHeart(Canvas canvas) {
    canvas.drawCircle(const Offset(120, 100), 96, airGlow(Rect.fromCircle(center: const Offset(120, 100), radius: 96)));
    canvas.drawPath(_heart, _fill(const Color(0x1F9FE4FF)));
    canvas.drawPath(_heart, _stroke(_mint, 5));
    // The pulse: dash 330 drawn in over 55% of 3 s, held, then faded (@keyframes draw).
    final t = this.t;
    final drawn = t == null ? 330.0 : 330 * _part(t, 0, .55, Curves.easeInOut);
    final opacity = t == null ? 1.0 : 1 - _part(t, .85, 1, Curves.easeInOut);
    if (drawn <= 0 || opacity <= 0) return;
    final line = Path();
    for (final m in _pulse.computeMetrics()) {
      line.addPath(m.extractPath(0, math.min(drawn, m.length)), Offset.zero);
    }
    canvas.drawPath(line, _stroke(_white.withValues(alpha: opacity), 5));
  }

  void _paintRing(Canvas canvas) {
    const c = Offset(110, 110);
    canvas.drawCircle(c, 88, airGlow(Rect.fromCircle(center: c, radius: 88)));
    // 48 ticks, every fifth longer and brighter (base.js ticks).
    for (var i = 0; i < 48; i++) {
      final a = i / 48 * 2 * math.pi - math.pi / 2, long = i % 5 == 0;
      final ri = long ? 70.0 : 74.0;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * ri, c + d * 78,
          _stroke(_white.withValues(alpha: long ? .3 : .14), long ? 2 : 1.2));
    }
    canvas.drawCircle(c, 96, arcStroke(Rect.fromCircle(center: c, radius: 96), 12));
    canvas.drawCircle(c, 52, _fill(_mint.withValues(alpha: .14)));
    canvas.drawPath(_check, _stroke(_white, 9));
  }

  void _paintHourglass(Canvas canvas) {
    canvas.drawPath(_glass, _fill(const Color(0x0FFFFFFF)));
    canvas.drawPath(_glass, _stroke(const Color(0x66FFFFFF), 3, round: false));
    canvas.drawPath(_sandTop, _fill(_mint));
    // Falling sand: dashes 3 on 4 off down x = 40 from y = 50 to 86, moving two dashes a turn.
    final shift = t == null ? 0.0 : (t! * 14) % 7;
    final sand = _stroke(_mint, 2.4, round: false);
    for (var s = shift - 7; s < 36; s += 7) {
      final a = math.max(0.0, s), b = math.min(36.0, s + 3);
      if (b > a) canvas.drawLine(Offset(40, 50 + a), Offset(40, 50 + b), sand);
    }
    canvas.drawPath(_sandBottom, _fill(_mint.withValues(alpha: .85)));
    canvas.drawPath(_caps, _stroke(_cream, 5));
  }

  void _paintBreathe(Canvas canvas) {
    const c = Offset(110, 110);
    final ring = _stroke(const Color(0x3D9FE4FF), 1.5);
    canvas.drawCircle(c, 106, ring);
    canvas.drawCircle(c, 92, ring);
    // @keyframes br: .62 -> 1 by 28.6 %, held to 57.1 %, back to .62.
    final t = this.t;
    final scale = t == null
        ? 1.0
        : t < .286
            ? ui.lerpDouble(.62, 1, _part(t, 0, .286, Curves.easeInOut))!
            : ui.lerpDouble(1, .62, _part(t, .571, 1, Curves.easeInOut))!;
    final r = 78 * scale;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.24, -.36),
          radius: .7,
          colors: [Color(0xFFF2FBFF), Color(0xFF8FD9FF), Color(0xFF2F6FE0)],
          stops: [0, .52, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  void _paintLungs(Canvas canvas) {
    canvas.drawPath(lungLobes, _fill(const Color(0x12FFFFFF)));
    canvas.drawPath(lungLobes, _stroke(const Color(0x4DFFFFFF), 1.5, round: false));
    // The air rises from the bottom of the lobes (@keyframes rise: .04 -> 1 by 70 %, ease-out).
    final t = this.t;
    final rise = t == null ? 1.0 : ui.lerpDouble(.04, 1, _part(t, 0, .7, Curves.easeOut))!;
    canvas.save();
    canvas.clipPath(lungLobes);
    canvas.translate(0, 180);
    canvas.scale(1, rise);
    canvas.translate(0, -180);
    const fill = Rect.fromLTWH(0, 40, 200, 140);
    canvas.drawRect(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFF3AA0FF), Color(0xFFC4F1FF)],
        ).createShader(fill),
    );
    canvas.restore();
    canvas.drawPath(lungAirway, _stroke(_cream, 7));
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art || old.t != t;
}

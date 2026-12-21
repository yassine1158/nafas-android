/// A badge's medal (js/features/progress.js medal()): drawn in a 64 x 64 box.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Badge;

import '../core/core.dart';
import 'intro_art.dart' show svgPath;
import 'theme.dart';

/// The number on a badge's medal: days as they are, cigarettes in thousands from 1000 (1k), cravings
/// beaten with × before.
String medalLabel(Badge b) => switch (b.kind) {
      'days' => '${b.n}',
      'cigs' => b.n >= 1000 ? '${_jsNumber(b.n / 1000)}k' : '${b.n}',
      _ => '×${b.n}',
    };

/// [v] written as JavaScript writes a number: no ".0" on whole ones.
String _jsNumber(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

final _ribbonLeft = svgPath('M20 46 16 64l7-3 5 5 4-18Z');
final _ribbonRight = svgPath('M44 46l4 18-7-3-5 5-4-18Z');

/// Paints the medal of the earned badge [b] in the 64 x 64 box at the canvas origin: two ribbons, a blue
/// disc with a dashed ring, and its number.
void paintEarnedMedal(Canvas canvas, Badge b, NafasColors colors) {
  canvas.drawPath(_ribbonLeft, Paint()..color = colors.coral);
  canvas.drawPath(_ribbonRight, Paint()..color = colors.teal2);
  const centre = Offset(32, 30);
  final disc = Rect.fromCircle(center: centre, radius: 28);
  canvas.drawCircle(
      centre,
      28,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4F86FF), Color(0xFF133AA8)],
        ).createShader(disc));
  // The ring: dashes 2 long, 3 apart, from the right going clockwise (an SVG circle's path).
  const r = 21.0;
  final ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..color = const Color(0x80FFFFFF);
  final around = 2 * math.pi * r;
  for (var at = 0.0; at < around; at += 5) {
    canvas.drawArc(Rect.fromCircle(center: centre, radius: r), at / r, math.min(2, around - at) / r, false, ring);
  }
  _paintLabel(canvas, medalLabel(b), FontWeight.w700, const Color(0xFFFFFFFF));
}

/// The medal's number, centred on x 32 with its baseline at y 35.5 (text-anchor: middle), 13 px when it is
/// longer than 3 characters, else 16.
void _paintLabel(Canvas canvas, String label, FontWeight weight, Color color) {
  final painter = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: displayFallback,
        fontSize: label.length > 3 ? 13 : 16,
        fontWeight: weight,
        color: color,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.paint(canvas, Offset(32 - painter.width / 2, 35.5 - baseline));
  painter.dispose();
}

/// A badge's medal in a 64 x 64 box (progress.js medal()): the earned medal, or a ring on the page colour with
/// the blue arc from the top, clockwise, as far round as the badge has got (from 3 %), and its number in grey.
class MedalPainter extends CustomPainter {
  const MedalPainter(this.badge, this.colors);

  final BadgeState badge;
  final NafasColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (badge.earned) return paintEarnedMedal(canvas, badge.def, colors);
    const centre = Offset(32, 30), r = 26.0;
    Paint ring(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = c;
    canvas.drawCircle(centre, r, Paint()..color = colors.bg);
    canvas.drawCircle(centre, r, ring(colors.line));
    if (badge.progress >= .03) {
      canvas.drawArc(Rect.fromCircle(center: centre, radius: r), -math.pi / 2, 2 * math.pi * badge.progress, false,
          ring(colors.teal2)..strokeCap = StrokeCap.round);
    }
    _paintLabel(canvas, medalLabel(badge.def), FontWeight.w600, colors.muted);
  }

  @override
  bool shouldRepaint(MedalPainter old) =>
      old.badge.id != badge.id ||
      old.badge.earned != badge.earned ||
      old.badge.progress != badge.progress ||
      old.colors != colors;
}

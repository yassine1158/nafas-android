/// Draws the exercise figure (lib/core/rig.dart) as the web app's inline SVG showed it: the 200 x 250
/// box fitted in the painter's size and centred (xMidYMid meet), the shapes in their order.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/rig.dart';
import 'intro_art.dart' show svgPath;

class RigPainter extends CustomPainter {
  RigPainter(this.shapes);

  final List<RigShape> shapes;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / rigWidth, size.height / rigHeight);
    canvas
      ..save()
      ..translate((size.width - rigWidth * k) / 2, (size.height - rigHeight * k) / 2)
      ..scale(k, k);
    for (final s in shapes) {
      switch (s) {
        case RigLine():
          canvas.drawLine(Offset(s.x1, s.y1), Offset(s.x2, s.y2), _stroke(s.color, s.width, cap: StrokeCap.round));
        case RigDot():
          canvas.drawCircle(Offset(s.cx, s.cy), s.r, Paint()..color = rigColor(s.color));
        case RigOval():
          canvas.drawOval(Rect.fromCenter(center: Offset(s.cx, s.cy), width: s.rx * 2, height: s.ry * 2),
              Paint()..color = rigColor(s.color));
        case RigRect():
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.x, s.y, s.w, s.h), Radius.circular(s.rx)),
              Paint()..color = rigColor(s.color));
        case RigPath():
          _path(canvas, s);
      }
    }
    canvas.restore();
  }

  /// A path as SVG paints one: filled (black when it names no fill), then stroked; a dash of
  /// (on, gap) with a gap as long as the path draws only its first `on`.
  void _path(Canvas canvas, RigPath s) {
    var path = svgPath(s.d);
    final fill = s.fill;
    if (fill != 'none') canvas.drawPath(path, Paint()..color = fill == null ? const Color(0xFF000000) : rigColor(fill));
    final stroke = s.stroke;
    if (stroke == null) return;
    if (s.dash case (final on, _)) {
      final dashed = Path();
      for (final m in path.computeMetrics()) {
        dashed.addPath(m.extractPath(0, on), Offset.zero);
        break;
      }
      path = dashed;
    }
    canvas.drawPath(
        path,
        _stroke(stroke, s.width,
            cap: s.roundCap ? StrokeCap.round : StrokeCap.butt,
            join: s.roundJoin ? StrokeJoin.round : StrokeJoin.miter));
  }

  static Paint _stroke(String color, double width, {required StrokeCap cap, StrokeJoin join = StrokeJoin.miter}) =>
      Paint()
        ..style = PaintingStyle.stroke
        ..color = rigColor(color)
        ..strokeWidth = width
        ..strokeCap = cap
        ..strokeJoin = join;

  @override
  bool shouldRepaint(RigPainter old) => !identical(old.shapes, shapes);
}

/// A colour as rig.js and the web's SVG art write it: #rgb, #rrggbb or rgba(r,g,b,a). The old green
/// #7fe3c8 is drawn in the app's mint, as theme.css does (svg [fill|stroke="#7fe3c8"]).
Color rigColor(String css) {
  if (css == '#7fe3c8') return const Color(0xFF9FE4FF);
  if (css.startsWith('rgba(')) {
    final v = css.substring(5, css.length - 1).split(',');
    return Color.fromRGBO(int.parse(v[0]), int.parse(v[1]), int.parse(v[2]), double.parse(v[3]));
  }
  var hex = css.substring(1);
  if (hex.length == 3) hex = [for (final c in hex.split('')) '$c$c'].join();
  return Color(0xFF000000 | int.parse(hex, radix: 16));
}

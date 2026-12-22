// The exercise figure must draw what the web app's rig.js drew: the same shapes, in the same order,
// at the same places. The expected shapes come from tools/gen_rig_vectors.cjs (run on the old rig.js).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/core/rig.dart';
import 'package:nafas/ui/rig_painter.dart';

final List<dynamic> vectors = jsonDecode(File('test/fixtures/rig_vectors.json').readAsStringSync()) as List<dynamic>;

/// A number as JavaScript prints it: 512, not 512.0.
String js(double v) => v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

/// A shape as the SVG element rig.js writes for it.
Map<String, Object> svgOf(RigShape s) => switch (s) {
      RigLine() => {
          'k': 'line',
          'x1': s.x1,
          'y1': s.y1,
          'x2': s.x2,
          'y2': s.y2,
          'stroke': s.color,
          'stroke-width': s.width,
          'stroke-linecap': 'round',
        },
      RigDot() => {'k': 'circle', 'cx': s.cx, 'cy': s.cy, 'r': s.r, 'fill': s.color},
      RigOval() => {'k': 'ellipse', 'cx': s.cx, 'cy': s.cy, 'rx': s.rx, 'ry': s.ry, 'fill': s.color},
      RigRect() => {'k': 'rect', 'x': s.x, 'y': s.y, 'width': s.w, 'height': s.h, 'rx': s.rx, 'fill': s.color},
      RigPath() => {
          'k': 'path',
          'd': s.d,
          if (s.fill != null) 'fill': s.fill!,
          if (s.stroke != null) 'stroke': s.stroke!,
          if (s.stroke != null) 'stroke-width': s.width,
          if (s.roundCap) 'stroke-linecap': 'round',
          if (s.roundJoin) 'stroke-linejoin': 'round',
          if (s.dash case (final on, final gap)) 'stroke-dasharray': '${js(on)} ${js(gap)}',
        },
    };

void main() {
  test('every pose matches rig.js', () {
    expect(vectors, hasLength(105));
    for (final v in vectors.cast<Map<String, dynamic>>()) {
      final ex = v['ex'] as String;
      final t = (v['t'] as num?)?.toDouble();
      final want = (v['shapes'] as List).cast<Map<String, dynamic>>();
      final got = rigShapes(ex, t).map(svgOf).toList();
      final where = '$ex at $t';
      expect(got.length, want.length, reason: '$where: number of shapes');
      for (var i = 0; i < want.length; i++) {
        expect(got[i].keys.toSet(), want[i].keys.toSet(), reason: '$where, shape $i (${want[i]['k']}): attributes');
        for (final k in want[i].keys) {
          final w = want[i][k];
          final g = got[i][k];
          if (w is num) {
            expect(g, isA<num>(), reason: '$where, shape $i: $k');
            expect((g as num) == w, isTrue, reason: '$where, shape $i (${want[i]['k']}): $k is $g, rig.js $w');
          } else {
            expect(g, w, reason: '$where, shape $i (${want[i]['k']}): $k');
          }
        }
      }
    }
  });

  test('rigColor reads the colours rig.js writes', () {
    // theme.css draws the old green #7fe3c8 in the app's mint.
    expect(rigColor('#7fe3c8'), const Color(0xFF9FE4FF));
    expect(rigColor('#fff'), const Color(0xFFFFFFFF));
    expect(rigColor('#2b211c'), const Color(0xFF2B211C));
    expect(rigColor('rgba(0,0,0,.28)'), const Color.fromRGBO(0, 0, 0, .28));
    expect(rigColor('rgba(127,227,200,.07)'), const Color.fromRGBO(127, 227, 200, .07));
  });

  testWidgets('RigPainter fits the figure in its box', (tester) async {
    final shapes = rigShapes('jacks', .5);
    final shadow = shapes.first as RigOval;
    await tester.pumpWidget(Center(
      child: SizedBox(width: 100, height: 100, child: CustomPaint(painter: RigPainter(shapes))),
    ));
    // The 200 x 250 box at 0.4, centred across: 10 px in from the left.
    expect(
      tester.renderObject(find.byType(CustomPaint)),
      paints
        ..translate(x: 10, y: 0)
        ..scale(x: .4, y: .4)
        ..something((method, args) =>
            method == #drawOval &&
            args[0] ==
                Rect.fromCenter(
                    center: Offset(shadow.cx, shadow.cy), width: shadow.rx * 2, height: shadow.ry * 2)),
    );
  });
}

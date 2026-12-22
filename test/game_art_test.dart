// The pictures on the games' cards (lib/ui/game_art.dart, move.js G_ART), drawn at the size of their
// viewBox and checked where a colour matters.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/ui/game_art.dart';

void main() {
  /// [game]'s picture drawn 320 x 168, as the colours of its pixels.
  Future<(ByteData, int)> draw(WidgetTester t, String game) async {
    const key = Key('art');
    await t.pumpWidget(Center(
      child: RepaintBoundary(key: key, child: SizedBox(width: 320, height: 168, child: gameArt(game))),
    ));
    // SvgPicture turns its source into a picture off the frame: wait for it, then draw again.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump();
    final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
    final pixels = (await t.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      final width = image.width;
      image.dispose();
      return (data!, width);
    }))!;
    return pixels;
  }

  Color at((ByteData, int) pixels, int x, int y) {
    final (data, width) = pixels;
    final i = (y * width + x) * 4;
    return Color.fromARGB(data.getUint8(i + 3), data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
  }

  testWidgets('every game has its picture', (t) async {
    for (final g in games) {
      final pixels = await draw(t, g);
      expect(t.takeException(), isNull);
      expect(at(pixels, 4, 4).a, 0, reason: 'the card shows through where $g has nothing');
    }
  });

  testWidgets("the lungs' windpipe keeps its own colour under the lobes' gradient", (t) async {
    final pixels = await draw(t, 'crush');
    // The windpipe: rect x 93-107, y 0-60 in the lungs' group (translate(108 30) scale(.62)).
    expect(at(pixels, 108 + (100 * .62).round(), 30 + (30 * .62).round()), const Color(0xFFF1D9D4));
    // A lobe still has its gradient: pink, not the windpipe's colour.
    final lobe = at(pixels, 108 + (60 * .62).round(), 30 + (120 * .62).round());
    expect(lobe, isNot(const Color(0xFFF1D9D4)));
    expect((lobe.r * 255).round(), greaterThan(200));
  });

  testWidgets("the tick's circle is the theme's mint", (t) async {
    final pixels = await draw(t, 'tf');
    // translate(112 84), a circle of 40 around the tick: just inside its left edge.
    expect(at(pixels, 112 - 34, 84), const Color(0xFF9FE4FF));
  });
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The phone sizes screenshots are taken at, in logical px (2 device pixels each).
const phones = [Size(384, 832), Size(360, 800)];

/// Writes what [tester] shows to `test_screens/out/<name>-<w>x<h>.png` at each of [phones], with real
/// shadows (tests draw them flat). Leaves the view at the first size.
Future<void> snap(WidgetTester tester, String name) async {
  final dir = Directory('test_screens/out')..createSync(recursive: true);
  final view = tester.binding.renderViews.first;
  debugDisableShadows = false;
  try {
    for (final size in phones.reversed) {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      view.reassemble(); // repaint everything, now with shadows
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final layer = view.debugLayer! as OffsetLayer;
      final png = await tester.runAsync(() async {
        final image = await layer.toImage(Offset.zero & (size * 2), pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      File('${dir.path}/$name-${size.width.toInt()}x${size.height.toInt()}.png').writeAsBytesSync(png!);
    }
  } finally {
    debugDisableShadows = true;
    view.reassemble();
    await tester.pump();
  }
}

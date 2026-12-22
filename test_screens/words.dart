import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// No word of the text [f] shows is cut in two: each fits the width its lines were given.
void expectWholeWords(WidgetTester t, Finder f) {
  final p = t.renderObject<RenderParagraph>(find.descendant(of: f, matching: find.byType(RichText)).first);
  for (final word in p.text.toPlainText().split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) {
    final one = TextPainter(
        text: TextSpan(text: word, style: p.text.style), textDirection: p.textDirection, textScaler: p.textScaler)
      ..layout();
    addTearDown(one.dispose);
    expect(one.width, lessThanOrEqualTo(p.size.width + .5), reason: '"$word" whole on its line');
  }
}

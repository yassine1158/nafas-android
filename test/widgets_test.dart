import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/ui/theme.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/fonts.dart';

Widget _host(Widget child, {Brightness b = Brightness.light}) => MaterialApp(
      theme: nafasTheme(b),
      home: Scaffold(body: Center(child: child)),
    );

BoxDecoration _box(WidgetTester tester, Finder of) => tester
    .widget<DecoratedBox>(find.descendant(of: of, matching: find.byType(DecoratedBox)).first)
    .decoration as BoxDecoration;

TextStyle _style(WidgetTester tester, String text) => tester.renderObject<RenderParagraph>(find.text(text)).text.style!;

double _scale(WidgetTester tester, Finder of) =>
    tester.widget<AnimatedScale>(find.descendant(of: of, matching: find.byType(AnimatedScale)).first).scale;

void main() {
  setUpAll(loadAppFonts);
  const light = NafasColors.light;

  test('cssShadow turns a CSS box-shadow into the same blur', () {
    final s = cssShadow(0, 14, 34, -20, const Color(0x47102A78));
    expect(s.blurSigma, closeTo(17, 1e-9));
    expect((s.offset, s.spreadRadius, s.color), (const Offset(0, 14), -20.0, const Color(0x47102A78)));
    expect(cssShadow(0, 0, 0, 0, const Color(0xFF000000)).blurRadius, 0);
  });

  test('CssLinearGradient puts its ends on the corners at the CSS angle', () {
    const g = CssLinearGradient(135, colors: [Color(0xFFF0503F), Color(0xFFD92F4A)]);
    final (a, b) = g.points(const Rect.fromLTWH(0, 0, 200, 100));
    // 135deg points to the bottom right; the line is |200 sin| + |100 cos| long through the centre.
    const h = 150 * .7071067811865476;
    expect(a.dx, closeTo(100 - h * .7071067811865476, 1e-9));
    expect(a.dy, closeTo(50 - h * .7071067811865476, 1e-9));
    expect(b.dx, closeTo(100 + h * .7071067811865476, 1e-9));
    expect(b.dy, closeTo(50 + h * .7071067811865476, 1e-9));
    // The top-left corner is exactly where the gradient starts, the bottom-right where it ends.
    double at(Offset p) => ((p - a).dx * (b - a).dx + (p - a).dy * (b - a).dy) / (b - a).distanceSquared;
    expect(at(Offset.zero), closeTo(0, 1e-12));
    expect(at(const Offset(200, 100)), closeTo(1, 1e-12));
    final (u, v) = const CssLinearGradient(90, colors: [Color(0xFF000000), Color(0xFFFFFFFF)]).points(const Rect.fromLTWH(0, 0, 200, 100));
    for (final (got, want) in [(u.dx, 0.0), (u.dy, 50.0), (v.dx, 200.0), (v.dy, 50.0)]) {
      expect(got, closeTo(want, 1e-9));
    }
  });

  group('NButton', () {
    testWidgets('calls back on tap; one without a callback does nothing', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(Column(children: [
        NButton(label: 'Go', onPressed: () => taps++),
        const NButton(label: 'Off'),
      ])));
      await tester.tap(find.text('Go'));
      await tester.tap(find.text('Off'), warnIfMissed: false);
      expect(taps, 1);
      expect(tester.getSemantics(find.text('Go')), isSemantics(isButton: true, isEnabled: true, hasTapAction: true, label: 'Go'));
      expect(tester.getSemantics(find.text('Off')), isSemantics(isButton: true, isEnabled: false, hasTapAction: false, label: 'Off'));
    });

    testWidgets('shrinks to .96 while held and comes back; a disabled one stays', (tester) async {
      await tester.pumpWidget(_host(Column(children: [
        NButton(label: 'Go', onPressed: () {}),
        const NButton(label: 'Off'),
      ])));
      final go = find.byType(NButton).first, off = find.byType(NButton).last;
      final g = await tester.startGesture(tester.getCenter(go));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_scale(tester, go), .96);
      await g.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_scale(tester, go), 1);
      final g2 = await tester.startGesture(tester.getCenter(off));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_scale(tester, off), 1);
      await g2.up();
    });

    testWidgets('the three kinds have the web colours', (tester) async {
      await tester.pumpWidget(_host(Column(children: [
        NButton(label: 'Main', onPressed: () {}),
        NButton(label: 'Ghost', kind: ButtonKind.ghost, onPressed: () {}),
        NButton(label: 'Danger', kind: ButtonKind.danger, onPressed: () {}),
      ])));
      final main = _box(tester, find.byType(NButton).at(0));
      expect((main.color, main.borderRadius, (main.border! as Border).top.color), (light.teal, BorderRadius.circular(14), light.teal));
      expect(main.boxShadow, [cssShadow(0, 10, 22, -12, light.teal.withValues(alpha: .8))]);
      expect(_style(tester, 'Main').color, light.onTeal);
      expect(_style(tester, 'Main').fontWeight, FontWeight.w600);
      final ghost = _box(tester, find.byType(NButton).at(1));
      expect((ghost.color, (ghost.border! as Border).top.color, ghost.boxShadow), (null, light.line, null));
      expect(_style(tester, 'Ghost').color, light.teal);
      final danger = _box(tester, find.byType(NButton).at(2));
      expect((danger.color, (danger.border! as Border).top.color), (null, light.coral.withValues(alpha: .45)));
      expect(_style(tester, 'Danger').color, light.coral);
      expect(tester.getSize(find.byType(NButton).at(0)).height, greaterThanOrEqualTo(48));
    });

    testWidgets('fits its words, or fills the row in an Expanded (.btn.wide)', (tester) async {
      await tester.pumpWidget(_host(SizedBox(width: 300, child: Row(children: [
        NButton(label: 'A', onPressed: () {}),
      ]))));
      expect(tester.getSize(find.byType(NButton)).width, lessThan(100));
      await tester.pumpWidget(_host(SizedBox(width: 300, child: Row(children: [
        Expanded(child: NButton(label: 'A', onPressed: () {})),
      ]))));
      expect(tester.getSize(find.byType(NButton)).width, 300);
      expect(tester.getSize(find.descendant(of: find.byType(NButton), matching: find.byType(DecoratedBox)).first).width, 300);
      expect(tester.getCenter(find.text('A')).dx, closeTo(tester.getCenter(find.byType(NButton)).dx, .5));
    });
  });

  group('CoralButton', () {
    testWidgets('is the craving button: coral gradient, white words, shrinks to .985', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(CoralButton(title: 'Craving?', subtitle: 'Breathe', onPressed: () => taps++)));
      final box = _box(tester, find.byType(CoralButton));
      expect((box.gradient! as LinearGradient).colors, const [Color(0xFFF0503F), Color(0xFFD92F4A)]);
      expect(box.borderRadius, BorderRadius.circular(24));
      expect(box.boxShadow, [cssShadow(0, 18, 36, -16, const Color.fromRGBO(220, 50, 60, .75))]);
      final title = _style(tester, 'Craving?');
      expect((title.color, title.fontFamily, title.fontSize, title.fontWeight), (const Color(0xFFFFFFFF), 'Sora', 21, FontWeight.w600));
      final sub = _style(tester, 'Breathe');
      expect((sub.fontSize, sub.fontWeight, sub.color), (15, FontWeight.w500, const Color(0xFFFFFFFF).withValues(alpha: .92)));
      expect(tester.getSize(find.byType(CoralButton)).height, greaterThanOrEqualTo(80));
      final g = await tester.startGesture(tester.getCenter(find.byType(CoralButton)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_scale(tester, find.byType(CoralButton)), .985);
      await g.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 1);
    });
  });

  group('Panel', () {
    testWidgets('is a white card with a line, round corners, 18 padding and 14 between children', (tester) async {
      await tester.pumpWidget(_host(const Panel(children: [SizedBox(height: 10), SizedBox(height: 10)])));
      final box = _box(tester, find.byType(Panel));
      expect((box.color, (box.border! as Border).top.color, (box.border! as Border).top.width, box.borderRadius),
          (light.card, light.line, 1.0, BorderRadius.circular(24)));
      expect(box.boxShadow, [
        cssShadow(0, 1, 2, 0, const Color.fromRGBO(16, 36, 94, .05)),
        cssShadow(0, 14, 34, -20, const Color.fromRGBO(16, 42, 120, .28)),
      ]);
      // 1 border + 18 padding on each side, two 10 px children 14 apart.
      expect(tester.getSize(find.byType(Panel)).height, 2 * 19 + 10 + 14 + 10);
    });

    testWidgets('uses the dark card colour at night', (tester) async {
      await tester.pumpWidget(_host(const Panel(children: [Text('x')]), b: Brightness.dark));
      expect(_box(tester, find.byType(Panel)).color, NafasColors.dark.card);
    });
  });

  group('NChip', () {
    testWidgets('a plain chip sits on the page colour; a pressed one is teal', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(Column(children: [
        NChip(label: 'Coffee', onTap: () => taps++),
        NChip(label: 'Stress', selected: true, onTap: () {}),
      ])));
      final plain = _box(tester, find.byType(NChip).first);
      expect((plain.color, (plain.border! as Border).top.color, plain.borderRadius), (light.bg, light.line, BorderRadius.circular(999)));
      expect(_style(tester, 'Coffee').color, light.ink);
      expect((_style(tester, 'Coffee').fontSize, _style(tester, 'Coffee').fontWeight), (15, FontWeight.w500));
      final on = _box(tester, find.byType(NChip).last);
      expect((on.color, (on.border! as Border).top.color), (light.teal, light.teal));
      expect(_style(tester, 'Stress').color, light.onTeal);
      expect(tester.getSize(find.byType(NChip).first).height, greaterThanOrEqualTo(44));
      await tester.tap(find.text('Coffee'));
      expect(taps, 1);
      expect(tester.getSemantics(find.text('Stress')), isSemantics(isButton: true, hasToggledState: true, isToggled: true, hasTapAction: true, label: 'Stress'));
    });

    testWidgets('a chip with a remove button removes, and says what it does', (tester) async {
      var removed = 0;
      await tester.pumpWidget(_host(NChip(label: 'My kids', onRemove: () => removed++, removeLabel: 'Remove')));
      expect(find.text('×'), findsOneWidget);
      await tester.tap(find.text('×'));
      expect(removed, 1);
      expect(find.bySemanticsLabel('Remove'), findsOneWidget);
    });
  });

  group('FitText', () {
    const style = TextStyle(fontFamily: 'Sora', fontSize: 30, fontWeight: FontWeight.w700);
    double natural(String s) =>
        (TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)..layout()).width;
    double sizeOf(WidgetTester tester, String s) => tester.widget<Text>(find.text(s)).style!.fontSize!;

    testWidgets('keeps its size when it fits', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(width: 300, child: FitText('12', style: style))));
      expect(sizeOf(tester, '12'), 30);
    });

    testWidgets('shrinks like the web app to fit the box', (tester) async {
      const s = '1 234 €';
      final w = natural(s);
      final box = w * .8; // needs 80 %: above the 60 % floor
      await tester.pumpWidget(_host(SizedBox(width: box, child: const FitText(s, style: style))));
      expect(sizeOf(tester, s), closeTo(30 * box / w - .25, 1e-6));
      expect(tester.getSize(find.text(s)).width, lessThanOrEqualTo(box));
    });

    testWidgets('stops at 60 % of its size', (tester) async {
      const s = '123 456 789 012,35 €';
      final w = natural(s);
      await tester.pumpWidget(_host(SizedBox(width: w * .3, child: const FitText(s, style: style))));
      expect(sizeOf(tester, s), closeTo(18, 1e-9));
      expect(tester.takeException(), isNull);
    });

    testWidgets('stays on one line', (tester) async {
      const s = '12 345 678';
      await tester.pumpWidget(_host(SizedBox(width: natural(s) * .7, child: const FitText(s, style: style))));
      final p = tester.renderObject<RenderParagraph>(find.text(s));
      expect((p.maxLines, p.softWrap), (1, false));
    });
  });
}

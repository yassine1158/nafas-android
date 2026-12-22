import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/pickers.dart';
import 'package:nafas/ui/theme.dart';
import 'package:nafas/ui/toast.dart';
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
  group('toast', toastTests);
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

    testWidgets('on the blue band: mint with dark words, or a white outline; big ones are 56 high with 17 px words',
        (tester) async {
      await tester.pumpWidget(_host(Column(children: [
        NButton(label: 'Mint', kind: ButtonKind.mint, big: true, onPressed: () {}),
        NButton(label: 'Line', kind: ButtonKind.onBand, onPressed: () {}),
      ])));
      final mint = _box(tester, find.byType(NButton).at(0));
      expect((mint.color, (mint.border! as Border).top.color), (light.mint, light.mint));
      expect(mint.boxShadow, [cssShadow(0, 10, 22, -12, light.teal.withValues(alpha: .8))]);
      expect(_style(tester, 'Mint').color, const Color(0xFF06204A));
      expect(_style(tester, 'Mint').fontSize, 17);
      expect(tester.getSize(find.byType(NButton).at(0)).height, 56);
      final line = _box(tester, find.byType(NButton).at(1));
      expect((line.color, (line.border! as Border).top.color, line.boxShadow), (null, const Color(0x3DFFFFFF), null));
      expect(_style(tester, 'Line').color, const Color(0xFFFFFFFF));
      expect(tester.getSize(find.byType(NButton).at(1)).height, 48);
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

  group('NDialog', () {
    testWidgets("a window taller than the screen scrolls, its padding with it (a dialog's overflow: auto)",
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(NDialog(title: 'Long', children: [
        for (var i = 0; i < 12; i++) SizedBox(key: Key('row$i'), height: 40),
      ])));
      final card = find.descendant(of: find.byType(NDialog), matching: find.byType(DecoratedBox)).first;
      expect(tester.getRect(card), const Rect.fromLTRB(19, 19, 341, 381), reason: 'as high as the screen less 38');
      await tester.drag(find.byKey(const Key('row3')), const Offset(0, -800));
      await tester.pumpAndSettle(); // the overscroll stretch goes back
      expect(tester.getRect(find.byKey(const Key('row11'))).bottom, closeTo(381 - 22, .01));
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

  group('LinkCard', () {
    (Size, BoxDecoration, Svg) icon(WidgetTester tester) {
      final box = find.byKey(const Key('linkIcon'));
      return (
        tester.getSize(box),
        tester.widget<Container>(box).decoration! as BoxDecoration,
        tester.widget<Svg>(find.descendant(of: box, matching: find.byType(Svg))),
      );
    }

    Widget card({bool big = false}) => SizedBox(
        width: 320,
        child: LinkCard(icon: Glyph.gamepad, title: 'Games', subtitle: 'Play', onTap: () {}, big: big));

    testWidgets('has a 40 px teal icon on the soft colour', (tester) async {
      await tester.pumpWidget(_host(card()));
      final (size, box, svg) = icon(tester);
      expect((size, box.color, box.borderRadius, svg.size, svg.color),
          (const Size(40, 40), light.soft, BorderRadius.circular(12), 22.0, light.teal));
    });

    testWidgets('a big one has a 54 px coral icon on a coral tint (.linkCard.big)', (tester) async {
      await tester.pumpWidget(_host(card(big: true)));
      final (size, box, svg) = icon(tester);
      expect((size, box.color, box.borderRadius, svg.size, svg.color),
          (const Size(54, 54), light.coral.withValues(alpha: .14), BorderRadius.circular(16), 28.0, light.coral));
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

  testWidgets("an input is 48 high, as the web app's inputs are", (tester) async {
    await tester.pumpWidget(_host(SizedBox(
      width: 300,
      child: Builder(builder: (context) => TextField(decoration: nInput(context, hint: '15'), style: nInputText(context))),
    )));
    // The decorator can be 48 high while the box it draws (line and fill) is smaller: measure the drawn box.
    final box = find.descendant(
      of: find.byType(InputDecorator),
      matching: find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter != null),
    );
    expect(tester.getSize(box.first).height, 48);
    expect(tester.getCenter(find.text('15')).dy, closeTo(tester.getCenter(box.first).dy, 1), reason: 'text in the middle');
  });

  testWidgets("a field's label and error take the web app's line height (16px/1.55 body)", (tester) async {
    await tester.pumpWidget(_host(const SizedBox(
      width: 300,
      child: NField(label: 'Cigarettes a day', error: 'Between 1 and 200', child: SizedBox(height: 48)),
    )));
    expect(tester.getSize(find.text('Cigarettes a day')).height, closeTo(14 * 1.55, .5));
    expect(tester.getSize(find.text('Between 1 and 200')).height, closeTo(14 * 1.55, .5));
  });

  group('FillColumn', () {
    Future<void> lay(WidgetTester t, {required double min, bool center = false, bool grow = false, Widget? last}) =>
        t.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                child: FillColumn(minHeight: min, gap: 10, centerLast: center, growLast: grow, children: [
                  const SizedBox(key: Key('a'), height: 40),
                  const SizedBox(key: Key('b'), height: 60),
                  last ?? const SizedBox(key: Key('c'), height: 50),
                ]),
              ),
            ),
          ),
        );
    Rect rect(WidgetTester t, String k) => t.getRect(find.byKey(Key(k)));

    testWidgets('puts the room to spare before the last child (margin-top: auto)', (t) async {
      await lay(t, min: 400);
      expect(t.getSize(find.byType(FillColumn)), const Size(300, 400));
      expect([rect(t, 'a').top, rect(t, 'b').top, rect(t, 'c').top], [0, 50, 350]);
      expect(rect(t, 'c').width, 300, reason: 'as wide as the column');
    });

    testWidgets('or around it when centerLast (margin: auto 0)', (t) async {
      await lay(t, min: 400, center: true);
      // 400 - (40 + 60 + 50 + 2 * 10) = 230 to spare, half above the last child (at 120 without).
      expect(rect(t, 'c').top, 120 + 115);
    });

    testWidgets('or to the last child as its least height when growLast (flex: 1)', (t) async {
      await lay(t, min: 400, grow: true, last: const SizedBox(key: Key('c')));
      expect(t.getSize(find.byType(FillColumn)), const Size(300, 400));
      expect(rect(t, 'c'), const Rect.fromLTWH(0, 120, 300, 280));
      // The last child may be taller still: the column grows with it.
      await lay(t, min: 300, grow: true, last: const SizedBox(key: Key('c'), height: 250));
      expect(rect(t, 'c'), const Rect.fromLTWH(0, 120, 300, 250));
      expect(t.getSize(find.byType(FillColumn)).height, 370);
    });

    testWidgets('grows with what is in it when that is taller', (t) async {
      await lay(t, min: 100);
      expect(t.getSize(find.byType(FillColumn)).height, 170);
      expect(rect(t, 'c').top, 120);
    });

    testWidgets('may hold a LayoutBuilder, as a BalancedText', (t) async {
      await lay(t,
          min: 400,
          center: true,
          last: const BalancedText('Workout done!', key: Key('c'), style: TextStyle(fontSize: 20)));
      expect(t.takeException(), isNull);
      expect(rect(t, 'c').top, greaterThan(110));
    });
  });

  group('EvenRow', () {
    /// Three columns, the middle one as tall as [middle]'s lines; the row in a 300 wide box.
    Widget row(ValueNotifier<int> middle) => Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: EvenRow(children: [
                const SizedBox(key: Key('a'), height: 40),
                ValueListenableBuilder<int>(
                  valueListenable: middle,
                  builder: (_, lines, _) => Column(key: const Key('b'), children: [
                    for (var i = 0; i < lines; i++) const SizedBox(height: 30),
                  ]),
                ),
                const SizedBox(key: Key('c'), height: 20),
              ]),
            ),
          ),
        );

    testWidgets('gives every child the same width and the height of the tallest', (t) async {
      final middle = ValueNotifier(2);
      addTearDown(middle.dispose);
      await t.pumpWidget(row(middle));
      expect(t.getSize(find.byType(EvenRow)), const Size(300, 60));
      for (final k in ['a', 'b', 'c']) {
        expect(t.getSize(find.byKey(Key(k))).height, 60, reason: '$k as tall as the tallest');
      }
      expect([for (final k in ['a', 'b', 'c']) t.getRect(find.byKey(Key(k))).left], [0, 100, 200]);
    });

    testWidgets('measures again when a child grows (a new language, a bigger font)', (t) async {
      final middle = ValueNotifier(2);
      addTearDown(middle.dispose);
      await t.pumpWidget(row(middle));
      middle.value = 4;
      await t.pump();
      expect(t.takeException(), isNull, reason: 'the taller child is not cut');
      expect(t.getSize(find.byType(EvenRow)).height, 120);
      expect(t.getSize(find.byKey(const Key('a'))).height, 120, reason: 'the others follow it');
      middle.value = 1;
      await t.pump();
      expect(t.getSize(find.byType(EvenRow)).height, 40, reason: 'and shrinks back');
    });
  });

  group('BalancedText', () {
    const style = TextStyle(fontFamily: 'Figtree', fontSize: 20);
    final shown = find.descendant(of: find.byType(BalancedText), matching: find.byType(RichText));
    TextPainter laidOut(WidgetTester tester) {
      final p = tester.renderObject<RenderParagraph>(shown);
      return TextPainter(text: p.text, textDirection: p.textDirection, textScaler: p.textScaler)
        ..layout(maxWidth: p.size.width);
    }

    List<double> lines(WidgetTester tester) => [for (final l in laidOut(tester).computeLineMetrics()) l.width];
    List<String> lineTexts(WidgetTester tester) {
      final tp = laidOut(tester);
      final s = tp.text!.toPlainText();
      final out = <String>[];
      for (var o = 0; o < s.length;) {
        final r = tp.getLineBoundary(TextPosition(offset: o));
        out.add(s.substring(r.start, r.end).trim());
        o = r.end;
        while (o < s.length && (s[o] == '\n' || s[o] == ' ')) {
          o++;
        }
      }
      return out;
    }

    testWidgets('makes its lines about as long as each other (text-wrap: balance)', (tester) async {
      const s = 'One two three four five six seven eight nine';
      await tester.pumpWidget(_host(const SizedBox(width: 380, child: BalancedText(s, style: style))));
      final w = lines(tester);
      expect(w, hasLength(2), reason: 'as many lines as without balancing');
      expect((w[0] - w[1]).abs(), lessThan(60));
      expect(tester.getCenter(shown).dx, closeTo(400, .5), reason: 'centred in the 800 px screen');
    });

    testWidgets('wholeWords: a word wider than the box gets a smaller font, to fit, down to 60 %', (tester) async {
      const word = 'Schulterkreisen';
      Future<double> font(double width) async {
        await tester.pumpWidget(_host(SizedBox(
            width: width,
            child: const BalancedText('Die $word', style: style, textAlign: TextAlign.start, wholeWords: true))));
        return tester.renderObject<RenderParagraph>(shown).text.style!.fontSize!;
      }

      final one = TextPainter(text: const TextSpan(text: word, style: style), textDirection: TextDirection.ltr)
        ..layout();
      addTearDown(one.dispose);
      expect(await font(one.width + 10), 20, reason: 'it fits: the font stays');
      expect(await font(one.width * .8), closeTo(20 * .8, .5));
      expect(lineTexts(tester), ['Die', word], reason: 'the word whole on its line');
      expect(await font(one.width * .3), 12, reason: '60 % at the least');
    });

    testWidgets('leaves one line alone, and keeps to its widest', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(width: 380, child: BalancedText('Short', style: style))));
      expect(lines(tester), hasLength(1));
      const long = 'One two three four five six seven eight nine ten eleven twelve';
      await tester.pumpWidget(_host(const SizedBox(width: 380, child: BalancedText(long, style: style, maxWidth: 200))));
      expect(tester.getSize(shown).width, lessThanOrEqualTo(200));
    });

    testWidgets("breaks a heading where the web app does, never leaving one word on the last line", (tester) async {
      const s = 'Wann hast du deine letzte Zigarette geraucht?';
      const h1 = TextStyle(fontFamily: 'Sora', fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -.6);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_host(const SizedBox(
        width: 324,
        child: BalancedText(s, style: h1, textAlign: TextAlign.start),
      )));
      expect(lineTexts(tester), ['Wann hast du', 'deine letzte', 'Zigarette geraucht?']);
      expect(find.bySemanticsLabel(s), findsOneWidget, reason: 'a screen reader reads it as one');
      semantics.dispose();
    });

    test("balanceLines breaks where Chromium's text-wrap: balance does (test/fixtures/balance.json)", () {
      final fixture = jsonDecode(File('test/fixtures/balance.json').readAsStringSync()) as Map<String, dynamic>;
      final cases = (fixture['cases'] as List).cast<Map<String, dynamic>>();
      expect(cases.length, greaterThan(200));
      for (final c in cases) {
        final text = c['text'] as String;
        final breaks = [
          for (final b in (c['breaks'] as List).cast<List>()) (end: (b[0] as num).toDouble(), next: (b[1] as num).toDouble())
        ];
        final at = balanceLines(
            breaks, (c['total'] as num).toDouble(), (c['width'] as num).toDouble(), (c['size'] as num).toDouble());
        final spaces = [for (var i = 0; i < text.length; i++) if (text[i] == ' ') i];
        final got = <String>[];
        var from = 0;
        for (final k in at) {
          got.add(text.substring(from, spaces[k]));
          from = spaces[k] + 1;
        }
        got.add(text.substring(from));
        expect(got, c['lines'], reason: '${c['lang']} in ${c['width']} px: $text');
      }
    });

    test('balanceLines leaves one line, and more than six, as they are', () {
      // n words 40 px wide with 10 px between them: two fit on a 95 px line.
      List<({double end, double next})> words(int n) => [for (var i = 1; i < n; i++) (end: i * 50.0 - 10, next: i * 50.0)];
      expect(balanceLines(words(2), 90, 100, 20), isEmpty, reason: 'one line');
      expect(balanceLines(words(11), 540, 95, 20), hasLength(5));
      expect(balanceLines(words(11), 540, 95, 20).last, isNot(9), reason: 'six lines: the lone word is not left last');
      expect(balanceLines(words(15), 740, 95, 20), [1, 3, 5, 7, 9, 11, 13], reason: 'eight lines, as wrapped');
    });
  });
}

void toastTests() {
  Future<BuildContext> host(WidgetTester t, {double keyboard = 0}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.view.padding = const FakeViewPadding(bottom: 48);
    t.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    addTearDown(t.view.reset);
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      theme: nafasTheme(Brightness.light),
      builder: (context, child) => ToastHost(child: child!),
      home: Scaffold(body: Builder(builder: (context) {
        ctx = context;
        return const SizedBox.expand();
      })),
    ));
    return ctx;
  }

  testWidgets('a toast shows over the page above the bottom bar, in the ink colours, and goes after 3.2 s',
      (t) async {
    final ctx = await host(t);
    showToast(ctx, 'Saved');
    await t.pump();
    final box = t.getRect(find.byKey(const Key('toast')));
    expect(box.bottom, 800 - 78 - 24, reason: 'bottom: calc(78px + the safe area)');
    expect(box.center.dx, 180);
    expect(box.height, closeTo(10 + 16 * 1.55 + 10, 1));
    expect(_box(t, find.byKey(const Key('toast'))).color, NafasColors.light.ink);
    expect(_style(t, 'Saved').color, NafasColors.light.bg);
    expect(t.getSemantics(find.byKey(const Key('toast'))), isSemantics(isLiveRegion: true));
    await t.pump(const Duration(milliseconds: 3190));
    expect(find.text('Saved'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 20));
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('a toast with an action stays 6 s; the action closes it; a new toast takes the place of the last',
      (t) async {
    final ctx = await host(t);
    var undone = 0;
    showToast(ctx, 'Deleted', action: (label: 'Undo', onTap: () => undone++));
    await t.pump();
    expect(t.getRect(find.byKey(const Key('toast'))).height, closeTo(10 + 40 + 10, 1), reason: 'the button is 40 high');
    await t.pump(const Duration(milliseconds: 5900));
    await t.tap(find.text('Undo'));
    await t.pump();
    expect((undone, find.text('Deleted').evaluate().length), (1, 0));
    showToast(ctx, 'One');
    await t.pump(const Duration(seconds: 2));
    showToast(ctx, 'Two');
    await t.pump();
    expect((find.text('One').evaluate().length, find.text('Two').evaluate().length), (0, 1));
    await t.pump(const Duration(milliseconds: 3100));
    expect(find.text('Two'), findsOneWidget, reason: 'its own 3.2 s');
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Two'), findsNothing);
  });

  testWidgets('with the keyboard open a toast sits 16 px above it', (t) async {
    final ctx = await host(t, keyboard: 300);
    showToast(ctx, 'Saved');
    await t.pump();
    expect(t.getRect(find.byKey(const Key('toast'))).bottom, 800 - 300 - 16);
  });
}

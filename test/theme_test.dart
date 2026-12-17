import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/ui/theme.dart';

import '../test_screens/fonts.dart';

const _light = {
  'bg': 0xFFF4F7FD, 'ink': 0xFF0B1533, 'muted': 0xFF55617F, 'teal': 0xFF1A4FD6, 'teal2': 0xFF3B74F0,
  'onTeal': 0xFFFFFFFF, 'soft': 0xFFE6EEFF, 'card': 0xFFFFFFFF, 'line': 0xFFDDE5F5, 'coral': 0xFFE8433A,
  'onCoral': 0xFFFFFFFF, 'band': 0xFF1846D1, 'bInk': 0xFFF2F6FF, 'bMuted': 0xFFC3D3FF, 'mint': 0xFF9FE4FF,
};
const _dark = {
  'bg': 0xFF070D1F, 'ink': 0xFFE9EFFF, 'muted': 0xFF9AA8C9, 'teal': 0xFF8FB3FF, 'teal2': 0xFF6B98FF,
  'onTeal': 0xFF061233, 'soft': 0xFF13224A, 'card': 0xFF0E1833, 'line': 0xFF213159, 'coral': 0xFFFF7262,
  'onCoral': 0xFF200604, 'band': 0xFF0F2A7A, 'bInk': 0xFFF2F6FF, 'bMuted': 0xFFC3D3FF, 'mint': 0xFF9FE4FF,
};

Map<String, int> _fields(NafasColors c) => {
  'bg': c.bg.toARGB32(), 'ink': c.ink.toARGB32(), 'muted': c.muted.toARGB32(), 'teal': c.teal.toARGB32(),
  'teal2': c.teal2.toARGB32(), 'onTeal': c.onTeal.toARGB32(), 'soft': c.soft.toARGB32(),
  'card': c.card.toARGB32(), 'line': c.line.toARGB32(), 'coral': c.coral.toARGB32(),
  'onCoral': c.onCoral.toARGB32(), 'band': c.band.toARGB32(), 'bInk': c.bInk.toARGB32(),
  'bMuted': c.bMuted.toARGB32(), 'mint': c.mint.toARGB32(),
};

double _width(String s, TextStyle style) =>
    (TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)..layout()).width;

FontWeight _weight(int w) => FontWeight.values.firstWhere((f) => f.value == w);

/// A context under the given text direction, for the style helpers.
Future<BuildContext> _context(WidgetTester tester, TextDirection dir) async {
  late BuildContext context;
  await tester.pumpWidget(Directionality(
    textDirection: dir,
    child: Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }),
  ));
  return context;
}

void main() {
  setUpAll(loadAppFonts);

  group('colours', () {
    test("light colours are the web app's", () => expect(_fields(NafasColors.light), _light));
    test("dark colours are the web app's", () => expect(_fields(NafasColors.dark), _dark));

    test('each theme carries its colours', () {
      for (final (b, c) in [(Brightness.light, NafasColors.light), (Brightness.dark, NafasColors.dark)]) {
        final t = nafasTheme(b);
        expect(t.brightness, b);
        expect(t.extension<NafasColors>(), c);
        expect(t.scaffoldBackgroundColor, c.bg);
        expect(t.colorScheme.primary, c.teal);
        expect(t.colorScheme.onPrimary, c.onTeal);
        expect(t.colorScheme.surface, c.card);
        expect(t.colorScheme.onSurface, c.ink);
        expect(t.colorScheme.error, c.coral);
        expect(t.colorScheme.outline, c.line);
      }
    });

    test('lerp goes from one set to the other', () {
      expect(NafasColors.light.lerp(NafasColors.dark, 0), NafasColors.light);
      expect(NafasColors.light.lerp(NafasColors.dark, 1), NafasColors.dark);
      expect(NafasColors.light.lerp(null, .5), NafasColors.light);
    });

    testWidgets('NafasColors.of reads the theme', (tester) async {
      late NafasColors got;
      await tester.pumpWidget(Theme(
        data: nafasTheme(Brightness.dark),
        child: Builder(builder: (c) {
          got = NafasColors.of(c);
          return const SizedBox();
        }),
      ));
      expect(got, NafasColors.dark);
    });
  });

  group('fonts', () {
    test("the four families come in the web app's weights", () async {
      final m = await fontManifest();
      expect(m['Figtree']?.keys, unorderedEquals([400, 500, 600, 700]));
      expect(m['Sora']?.keys, unorderedEquals([500, 600, 700]));
      expect(m['Noto Kufi Arabic']?.keys, unorderedEquals([500, 600, 700]));
      expect(m['IBM Plex Sans Arabic']?.keys, unorderedEquals([400, 500, 600, 700]));
    });

    // In tests a family that did not load draws every letter as a box one font size wide.
    test('every weight loads as its own face with real letters', () {
      for (final (family, weights, sample) in [
        ('Figtree', [400, 500, 600, 700], 'Nafas 1234'),
        ('Sora', [500, 600, 700], 'Nafas 1234'),
        ('Noto Kufi Arabic', [500, 600, 700], 'نفسك'),
        ('IBM Plex Sans Arabic', [400, 500, 600, 700], 'نفسك'),
      ]) {
        final widths = [
          for (final w in weights) _width(sample, TextStyle(fontFamily: family, fontSize: 20, fontWeight: _weight(w))),
        ];
        expect(widths, everyElement(isNot(sample.length * 20.0)), reason: '$family draws boxes');
        expect(widths.toSet(), hasLength(weights.length), reason: '$family weights are not distinct: $widths');
      }
    });

    testWidgets('text() is Figtree and display() Sora, with the Arabic fonts behind them', (tester) async {
      final ctx = await _context(tester, TextDirection.rtl);
      const ar = 'نفسك';
      expect(_width(ar, text(ctx, 20)), isNot(ar.length * 20.0), reason: 'real letters, not test boxes');
      expect(_width(ar, text(ctx, 20)), _width(ar, const TextStyle(fontFamily: 'IBM Plex Sans Arabic', fontSize: 20)));
      expect(_width(ar, display(ctx, 20)),
          _width(ar, const TextStyle(fontFamily: 'Noto Kufi Arabic', fontSize: 20, fontWeight: FontWeight.w600)));
      expect(_width('Nafas', text(ctx, 20)), _width('Nafas', const TextStyle(fontFamily: 'Figtree', fontSize: 20)));
      expect(_width('Nafas', display(ctx, 20)),
          _width('Nafas', const TextStyle(fontFamily: 'Sora', fontSize: 20, fontWeight: FontWeight.w600)));
    });

    testWidgets('titles are tracked tighter in Latin script, and Arabic gets taller lines', (tester) async {
      final ltr = await _context(tester, TextDirection.ltr);
      expect(display(ltr, 30).letterSpacing, closeTo(-0.6, 1e-9));
      expect(display(ltr, 30).height, 1.05);
      expect(display(ltr, 30, tracking: -.04, height: 1).letterSpacing, closeTo(-1.2, 1e-9));
      expect(display(ltr, 30, tracking: -.04, height: 1).height, 1);
      expect(text(ltr, 16).height, 1.55);
      expect(text(ltr, 16).letterSpacing, isNull);
      final rtl = await _context(tester, TextDirection.rtl);
      expect(display(rtl, 30).letterSpacing, 0);
      expect(display(rtl, 30).height, 1.6);
      expect(display(rtl, 30, tracking: -.04, height: 1).letterSpacing, 0);
      expect(text(rtl, 16).height, 1.55);
    });

    testWidgets('the helpers take weight and colour, and spread line spacing evenly like CSS', (tester) async {
      final ctx = await _context(tester, TextDirection.ltr);
      final d = display(ctx, 21, weight: FontWeight.w700, color: const Color(0xFF123456));
      expect((d.fontFamily, d.fontSize, d.fontWeight, d.color), ('Sora', 21, FontWeight.w700, const Color(0xFF123456)));
      expect(d.fontFamilyFallback, ['Noto Kufi Arabic']);
      expect(d.leadingDistribution, TextLeadingDistribution.even);
      final t = text(ctx, 15, weight: FontWeight.w500, height: 1.2);
      expect((t.fontFamily, t.fontSize, t.fontWeight, t.height, t.color), ('Figtree', 15, FontWeight.w500, 1.2, null));
      expect(t.fontFamilyFallback, ['IBM Plex Sans Arabic']);
      expect(t.leadingDistribution, TextLeadingDistribution.even);
    });

    test('the theme writes in Figtree, 16 px body text with CSS line spacing', () {
      final t = nafasTheme(Brightness.light);
      final body = t.textTheme.bodyMedium!;
      expect((body.fontFamily, body.fontSize, body.height, body.color), ('Figtree', 16, 1.55, NafasColors.light.ink));
      expect(body.fontFamilyFallback, ['IBM Plex Sans Arabic']);
      expect(body.leadingDistribution, TextLeadingDistribution.even);
      expect(t.textTheme.labelLarge!.fontFamily, 'Figtree');
      // The web app has no letter-spacing outside its titles; Material's text styles do.
      final tt = t.textTheme;
      for (final s in [tt.displayLarge, tt.displayMedium, tt.displaySmall, tt.headlineLarge, tt.headlineMedium,
        tt.headlineSmall, tt.titleLarge, tt.titleMedium, tt.titleSmall, tt.bodyLarge, tt.bodyMedium, tt.bodySmall,
        tt.labelLarge, tt.labelMedium, tt.labelSmall]) {
        expect(s!.letterSpacing, 0);
      }
    });
  });
}

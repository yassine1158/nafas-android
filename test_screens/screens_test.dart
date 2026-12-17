// Screenshots to look at, not to compare: flutter test test_screens, then open test_screens/out.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/core/money_format.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/theme.dart';
import 'package:nafas/ui/widgets.dart';

import 'fonts.dart';
import 'snap.dart';

late I18n i18n;
late MoneyFormats money;

/// The web app's craving icon: two rings (26 x 26, 2 px lines).
class _Rings extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFFFFFFF);
    canvas.drawCircle(const Offset(13, 13), 10.5, p);
    canvas.drawCircle(const Offset(13, 13), 5.5, p);
  }

  @override
  bool shouldRepaint(_Rings old) => false;
}

/// The shared pieces in one page, in [lang].
class _Gallery extends StatelessWidget {
  const _Gallery(this.lang);
  final String lang;

  @override
  Widget build(BuildContext context) {
    String t(String key) => i18n.t(lang, key);
    final c = NafasColors.of(context);
    Widget stat(String value, String key) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FitText(value, style: display(context, 26, weight: FontWeight.w700, tracking: 0)),
            Text(t(key), style: text(context, 14, color: c.muted, height: 1.3)),
          ]),
        );
    return Scaffold(
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 40, 16, 40), children: [
        Text(t('home.today'), style: display(context, 30)),
        const SizedBox(height: 8),
        Text(t('home.lifeNote'), style: text(context, 16, color: c.muted)),
        const SizedBox(height: 16),
        CoralButton(
          title: t('home.sos'),
          subtitle: t('home.sosSub'),
          icon: CustomPaint(size: const Size(26, 26), painter: _Rings()),
          onPressed: () {},
        ),
        const SizedBox(height: 14),
        Panel(children: [
          Text(t('home.saved'), style: text(context, 14, weight: FontWeight.w600, color: c.muted)),
          FitText(money.format(1234567.891, 'EUR', lang), style: display(context, 40, weight: FontWeight.w700)),
          // Counts are grouped with no-break spaces, as the app writes them: they stay one number
          // in right-to-left text.
          Row(spacing: 12, crossAxisAlignment: CrossAxisAlignment.start, children: [
            stat('12\u202f345', 'home.avoided'),
            stat('321', 'home.resisted'),
            stat('1\u202f234', 'home.streak'),
          ]),
          Wrap(spacing: 10, runSpacing: 10, children: [
            NButton(label: t('trig.skip'), kind: ButtonKind.ghost, onPressed: () {}),
            NButton(label: t('home.slip'), kind: ButtonKind.danger, onPressed: () {}),
          ]),
          Row(children: [Expanded(child: NButton(label: t('home.reasons'), onPressed: () {}))]),
        ]),
        const SizedBox(height: 14),
        Panel(children: [
          Text(t('trig.q'), style: display(context, 19)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            NChip(label: t('trig.coffee'), selected: true, onTap: () {}),
            for (final k in ['trig.stress', 'trig.meal', 'trig.morning', 'trig.alcohol'])
              NChip(label: t(k), onTap: () {}),
            NChip(label: t('trig.friends'), onRemove: () {}, removeLabel: t('common.remove')),
          ]),
        ]),
      ]),
    );
  }
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    money = await MoneyFormats.load();
  });

  for (final (lang, b) in [
    ('en', Brightness.light),
    ('ar', Brightness.light),
    ('de', Brightness.light),
    ('aeb', Brightness.dark),
    ('en', Brightness.dark),
  ]) {
    final name = 'gallery-$lang-${b.name}';
    testWidgets(name, (tester) async {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: nafasTheme(b),
        home: Directionality(textDirection: I18n.dir(lang), child: _Gallery(lang)),
      ));
      await snap(tester, name);
      expect(tester.takeException(), isNull);
      tester.view.reset();
    });
  }
}

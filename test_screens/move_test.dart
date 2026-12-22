// Screenshots of the Move tab and the Games page in the web screenshots' states (shots16.py, shots19.py), to
// compare with them side by side, and the boxes of their parts at 360 x 800 (test_screens/out/move-<tag>.txt
// against m16-<tag>.txt, games-<tag>.txt against m19-<tag>.txt).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/move.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';

import 'fonts.dart';
import 'snap.dart';
import 'temp_dir.dart';
import 'today_states.dart';

void main() {
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });

  /// The app on a 360 x 800 phone in [locale], light or [dark], with the 'rich' state and the best scores
  /// [games], on page [id].
  Future<void> launch(WidgetTester t, String lang, Locale locale, bool dark, String id, {String? games}) async {
    if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    t.platformDispatcher.localesTestValue = [locale];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    addTearDown(() {
      t.platformDispatcher.clearPlatformBrightnessTestValue();
      t.platformDispatcher.clearLocalesTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      t.view.reset();
    });
    final dir = Directory.systemTemp.createTempSync('nafas_shot');
    addTearDown(() => deleteTestDir(dir));
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('rich', lang: lang));
      if (games != null) await s.setItem(AppStore.gamesKey, games);
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    NafasScope.read(t.element(find.byType(Shell))).nav.go(id);
    await t.pump();
  }

  /// Shots of the page every 560 px down, as far as it goes (the web shots stop when 400 more is past the end),
  /// and at its end, measuring its parts with [measure] at each; then the boxes to test_screens/out/<name>.txt.
  Future<void> shoot(WidgetTester t, String name, String tag, Finder list, Map<String, Rect> boxes,
      void Function(double y) measure) async {
    ScrollPosition scroll() => t.state<ScrollableState>(list).position;
    for (var y = 0.0; y < 6000; y += 560) {
      t.view.physicalSize = const Size(720, 1600);
      await t.pump();
      if (y > 0 && y > scroll().maxScrollExtent + 400) break;
      scroll().jumpTo(y.clamp(0, scroll().maxScrollExtent));
      await t.pump();
      measure(scroll().pixels);
      await snap(t, '$name-${y.toInt()}-$tag');
    }
    t.view.physicalSize = const Size(720, 1600);
    await t.pump();
    scroll().jumpTo(scroll().maxScrollExtent);
    await t.pump();
    measure(scroll().pixels);
    await snap(t, '$name-end-$tag');
    final out = StringBuffer();
    for (final MapEntry(:key, value: r) in boxes.entries) {
      String f(double v) => v.toStringAsFixed(1);
      out.writeln('$key: ${f(r.left)} ${f(r.top)} ${f(r.width)} ${f(r.height)}');
    }
    // snap() leaves the view at its last size: measure the page's height at 360 x 800 again.
    t.view.physicalSize = const Size(720, 1600);
    await t.pump();
    out.writeln('== height ${(scroll().maxScrollExtent + 800).toStringAsFixed(1)}');
    File('test_screens/out/$name-$tag.txt').writeAsStringSync(out.toString());
  }

  const langs = [
    ('en', Locale('en', 'GB'), false),
    ('ar', Locale('ar', 'TN'), false),
    ('de', Locale('de', 'DE'), false),
    ('en', Locale('en', 'GB'), true),
  ];
  for (final (lang, locale, dark) in langs) {
    final tag = '$lang${dark ? '-dark' : ''}';
    testWidgets('Move, $tag', (t) async {
      await launch(t, lang, locale, dark, 'move');
      await t.runAsync(() => precacheImage(const AssetImage('assets/img/run.jpg'), t.element(find.byType(MovePage))));
      await t.pump(const Duration(milliseconds: 600));
      final list = find.descendant(of: find.byType(MovePage), matching: find.byType(Scrollable)).first;

      // Where each part sits on the whole page, as it scrolls by.
      final boxes = <String, Rect>{};
      void measure(double y) {
        void put(String name, Finder f) {
          if (f.evaluate().isEmpty) return;
          boxes.putIfAbsent(name, () => t.getRect(f.first).shift(Offset(0, y)));
        }

        put('h1', find.text(i18n.t(lang, 'move.title')));
        put('sub', find.text(i18n.t(lang, 'move.sub')));
        put('mvCount', find.byKey(const Key('mvCount')));
        put('h2', find.text(i18n.t(lang, 'move.sport')));
        put('sportSub', find.text(i18n.t(lang, 'move.sportSub')));
        for (final id in ['craving', 'lungs', 'anywhere', 'morning']) {
          final card = find.byKey(Key('routine-$id'));
          put('card $id', card);
          put('  chip', find.descendant(of: card, matching: find.byKey(const Key('cvChip'))));
          put('  h3 $id', find.descendant(of: card, matching: find.text(i18n.t(lang, 'r.$id'))));
          put('  p $id', find.descendant(of: card, matching: find.text(i18n.t(lang, 'r.$id.d'))));
          put('  go $id', find.descendant(of: card, matching: find.text(i18n.t(lang, 'w.start'))));
        }
        put('note', find.text(i18n.t(lang, 'w.safety')));
        put('gamesLink', find.byKey(const Key('gamesLink')));
        put('  mI', find.byKey(const Key('linkIcon')));
        put('  b', find.text(i18n.t(lang, 'move.games')));
        put('  small', find.text(i18n.t(lang, 'move.gamesSub')));
      }

      await shoot(t, 'move', tag, list, boxes, measure);
    });

    // The Games page, with a best score on two of the games.
    testWidgets('Games, $tag', (t) async {
      await launch(t, lang, locale, dark, 'games', games: '{"crush":31,"tf":8}');
      await t.pump(const Duration(milliseconds: 600));
      final list = find.descendant(of: find.byType(GamesPage), matching: find.byType(Scrollable)).first;
      final boxes = <String, Rect>{};
      void measure(double y) {
        void put(String name, Finder f) {
          if (f.evaluate().isEmpty) return;
          boxes.putIfAbsent(name, () => t.getRect(f.first).shift(Offset(0, y)));
        }

        put('h1', find.text(i18n.t(lang, 'move.games')));
        put('sub', find.text(i18n.t(lang, 'move.gamesSub')));
        for (final g in games) {
          final card = find.byKey(Key('game-$g'));
          put('card $g', card);
          put('  chip $g', find.descendant(of: card, matching: find.byKey(const Key('cvChip'))));
          put('  h3 $g', find.descendant(of: card, matching: find.text(i18n.t(lang, 'g.$g'))));
          put('  p $g', find.descendant(of: card, matching: find.text(i18n.t(lang, 'g.$g.d'))));
          put('  go $g', find.descendant(of: card, matching: find.text(i18n.t(lang, 'g.play'))));
        }
      }

      await shoot(t, 'games', tag, list, boxes, measure);
    });
  }
}

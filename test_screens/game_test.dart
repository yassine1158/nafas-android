// Screenshots of the quizzes (#game) to compare with the web app's (shots17.py). Each state is written
// to test_screens/out/game-<name>-<lang>.json, which shots17.py puts in the web app's quiz, and the boxes
// of its parts to game-<name>-<lang>.txt.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/core/quiz.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/game.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/today.dart';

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

  const locales = {'en': Locale('en', 'GB'), 'ar': Locale('ar', 'TN'), 'de': Locale('de', 'DE')};
  bool truth(String id) => myths.firstWhere((m) => m.$1 == id).$2;

  Future<AppStore> start(WidgetTester t, String lang, {String? games}) async {
    t.platformDispatcher.localesTestValue = [locales[lang]!];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    addTearDown(() {
      t.platformDispatcher.clearLocalesTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      t.view.reset();
    });
    final dir = Directory.systemTemp.createTempSync('nafas_shot');
    addTearDown(() => deleteTestDir(dir));
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started', lang: lang));
      if (games != null) await s.setItem(AppStore.gamesKey, games);
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    return NafasScope.read(t.element(find.byType(Shell))).store;
  }

  /// Stops the clocks for the pictures: the app is away, so no time passes on screen.
  Future<void> freeze(WidgetTester t) async {
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    addTearDown(() {
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
    });
    await t.pump();
  }

  for (final (name, lang) in [
    ('chem-q', 'en'),
    ('chem-q', 'ar'),
    ('chem-q', 'de'),
    ('chem-low', 'en'),
    ('chem-right', 'en'),
    ('chem-wrong', 'en'),
    ('chem-wrong', 'de'),
    ('tf-q', 'en'),
    ('tf-q', 'ar'),
    ('tf-ans', 'en'),
    ('tf-ans', 'ar'),
    ('chem-end', 'en'),
    ('chem-end', 'ar'),
  ]) {
    testWidgets('game $name, $lang', (t) async {
      final game = name.split('-').first;
      final end = name == 'chem-end';
      final store = await start(t, lang, games: end ? '{"chem":3}' : null);
      const seed = 11;
      openGame(t.element(find.byType(TodayPage)), game, random: math.Random(seed));
      await t.pump();
      await t.pump(); // the clock's first frame
      final q = Quiz(game, random: math.Random(seed), best0: end ? 3 : 0);
      final list = find.descendant(of: find.byType(GameScreen), matching: find.byType(Scrollable)).first;
      ScrollPosition scroll() => t.state<ScrollableState>(list).position;

      String right() => game == 'chem' ? q.deck[q.index] : '${truth(q.deck[q.index])}';
      String wrong() =>
          game == 'chem' ? q.options.firstWhere((o) => o != q.deck[q.index]) : '${!truth(q.deck[q.index])}';
      Future<void> tap(String k) async {
        await t.ensureVisible(find.byKey(Key(k)));
        await t.pump();
        await t.tap(find.byKey(Key(k)));
        await t.pump();
        await t.pump();
      }

      Future<void> answer(String v) async {
        await tap('opt-$v');
        q.choose(v);
      }

      Future<void> next() async {
        await tap('gmNext');
        q.next();
      }

      Future<void> wait(int ms) async {
        await t.pump(Duration(milliseconds: ms));
        q.tick(ms / 1000);
      }

      switch (name) {
        case 'chem-q' || 'tf-q':
          await wait(4000);
        case 'chem-low':
          await wait(12000);
        case 'chem-right':
          for (var i = 0; i < 2; i++) {
            await answer(right());
            await next();
          }
          await wait(3000);
          await answer(right());
        case 'chem-wrong' || 'tf-ans':
          await wait(2000);
          await answer(wrong());
        case 'chem-end':
          for (var i = 0; i < quizLen; i++) {
            await answer(i == 3 || i == 7 ? wrong() : right());
            await next();
          }
      }
      await freeze(t);
      scroll().jumpTo(0);
      await t.pump();
      File('test_screens/out/game-$name-$lang.json').writeAsStringSync(jsonEncode({
        'game': game,
        'deck': q.deck,
        'i': q.index,
        'opts': q.options,
        'ans': q.answer,
        'score': q.score,
        'streak': q.streak,
        'left': q.left,
        'best0': q.best0,
        'best': store.bests[game],
      }));

      // Where each part sits on the whole layer, at the top and scrolled to the end.
      final boxes = <String, Rect>{};
      void measure() {
        for (final k in ['gmT', 'gmS', 'gmClose', 'qNum', 'qStreakRow', 'qScore', 'qCard', 'qQ', 'qTime',
            for (final o in [...q.options, 'true', 'false']) 'opt-$o',
            'qFb', 'qFbHead', 'qFbLine', 'qFbSrc', 'gmNext', 'qS', 'gmRec', 'gmBest', 'gmAgain', 'gmEndClose']) {
          final f = find.byKey(Key(k));
          if (f.evaluate().isEmpty) continue;
          boxes.putIfAbsent(k, () => t.getRect(f.first).shift(Offset(0, scroll().pixels)));
        }
      }

      measure();
      await snap(t, 'game-$name-$lang');
      if (scroll().maxScrollExtent > 0) {
        t.view.physicalSize = const Size(720, 1600);
        await t.pump();
        scroll().jumpTo(scroll().maxScrollExtent);
        await t.pump();
        measure();
        await snap(t, 'game-$name-end-$lang');
      }
      final out = StringBuffer();
      String f(double v) => v.toStringAsFixed(1);
      for (final MapEntry(:key, value: r) in boxes.entries) {
        out.writeln('$key: ${f(r.left)} ${f(r.top)} ${f(r.width)} ${f(r.height)}');
      }
      t.view.physicalSize = const Size(720, 1600);
      await t.pump();
      out.writeln('== height ${f(scroll().maxScrollExtent + 800)}');
      File('test_screens/out/game-$name-$lang.txt').writeAsStringSync(out.toString());
    });
  }
}

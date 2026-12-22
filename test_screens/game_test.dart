// Screenshots of the game layer (#game) to compare with the web app's: the quizzes (shots17.py) and "Save
// your lungs" (shots18.py). Each state is written to test_screens/out/game-<name>-<lang>.json, which the
// scripts put in the web app's quiz or canvas, and the boxes of its parts to game-<name>-<lang>.txt.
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
import 'package:nafas/ui/crush_world.dart';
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
  String css(Color c) => 'rgba(${(c.r * 255).round()},${(c.g * 255).round()},${(c.b * 255).round()},'
      '${c.a.toStringAsFixed(3)})';

  // "Save your lungs": its two covers, and a game stopped in the middle with a heart lost (tar in the
  // lungs), three crushed in a row (a combo), a pack tapped once, a cigarette and a drop on their way.
  for (final (name, lang) in [
    ('crush-intro', 'en'),
    ('crush-intro', 'ar'),
    ('crush-play', 'en'),
    ('crush-play', 'ar'),
    ('crush-end', 'en'),
    ('crush-end', 'de'),
  ]) {
    testWidgets('game $name, $lang', (t) async {
      final games = switch (name) { 'crush-intro' => '{"crush":40}', 'crush-end' => '{"crush":12}', _ => null };
      final store = await start(t, lang, games: games);
      openGame(t.element(find.byType(TodayPage)), 'crush', random: math.Random(5));
      await t.pump();
      await t.pump();
      final world = t.widget<CrushStage>(find.byType(CrushStage)).world;
      final stage = t.getRect(find.byType(CrushStage));
      Future<void> frames(int n) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 16));
        }
      }

      CrushItem add(String kind, double x, double y, {double v = 0, double r = 0, double vr = 0}) {
        final it = CrushItem(
            kind: kind, x: x, y: y, v: v, r: r, vr: vr, length: world.cigLength, hp: kind == 'pack' ? 3 : 1);
        world.items.add(it);
        return it;
      }

      if (name != 'crush-intro') {
        await t.tap(find.byKey(const Key('gmPlay')));
        await t.pump();
        world.spawnIn = 99; // only what the test drops falls
        await frames(12);
      }
      final w = world.size.width;
      switch (name) {
        case 'crush-play':
          add('cig', w * .7, world.floor, v: 100);
          await frames(2);
          for (final x in [.2, .5, .8]) {
            final it = add('cig', w * x, 190, r: .3);
            await t.tapAt(stage.topLeft + Offset(it.x, it.y));
            await frames(3);
          }
          final pack = add('pack', w * .66, 300, v: 40, r: -.12);
          await t.tapAt(stage.topLeft + Offset(pack.x, pack.y));
          add('cig', w * .3, 250, v: 70, r: .5, vr: .4);
          add('drop', w * .55, 120, v: 90);
          await frames(6);
        case 'crush-end':
          world
            ..score = 31
            ..crushed = 46
            ..level = 3
            ..hearts = 1;
          add('cig', w / 2, world.floor, v: 100);
          add('cig', w * .25, 140, v: 70, r: -.4);
          await frames(3);
      }
      await freeze(t);
      File('test_screens/out/game-$name-$lang.json').writeAsStringSync(jsonEncode({
        'cover': world.running ? null : (name == 'crush-intro' ? 'intro' : 'end'),
        'best': store.bests['crush'],
        'run': world.running,
        'score': world.score,
        'crushed': world.crushed,
        'hearts': world.hearts,
        'lvl': world.level,
        'combo': world.combo,
        'comboT': world.comboTime,
        'hit': world.hit,
        'shake': world.shake,
        'banner': world.banner,
        'el': world.elapsed,
        'best0': world.best0,
        'items': [
          for (final it in world.items)
            {'kind': it.kind, 'x': it.x, 'y': it.y, 'v': it.v, 'r': it.r, 'vr': it.vr, 'L': it.length, 'hp': it.hp,
              'wob': it.wobble},
        ],
        'parts': [
          for (final p in world.parts)
            {'x': p.x, 'y': p.y, 'vx': p.vx, 'vy': p.vy, 'life': p.life, 'color': css(p.color), 'smoke': p.smoke,
              's': p.s},
        ],
        'texts': [
          for (final x in world.texts)
            {'x': x.x, 'y': x.y, 'text': x.text, 'color': css(x.color), 'big': x.big, 'life': x.life},
        ],
        'spots': [for (final s in world.spots) {'x': s.x, 'y': s.y, 'r': s.r, 'a': s.a}],
        'dust': [for (final d in world.dust) {'x': d.x, 'y': d.y, 'r': d.r, 'v': d.v}],
      }));

      final out = StringBuffer();
      String f(double v) => v.toStringAsFixed(1);
      for (final k in ['gmT', 'gmS', 'gmClose', 'hSc', 'hLv', 'hts', 'gmHow', 'gmBest', 'gmPlay', 'gmBig', 'gmRec',
          'gmOver', 'gmEndText', 'gmAgain', 'gmEndClose']) {
        final found = find.byKey(Key(k));
        if (found.evaluate().isEmpty) continue;
        final r = t.getRect(found.first);
        out.writeln('$k: ${f(r.left)} ${f(r.top)} ${f(r.width)} ${f(r.height)}');
      }
      final r = t.getRect(find.byType(CrushStage));
      out.writeln('stage: ${f(r.left)} ${f(r.top)} ${f(r.width)} ${f(r.height)}');
      File('test_screens/out/game-$name-$lang.txt').writeAsStringSync(out.toString());
      await snap(t, 'game-$name-$lang');
    });
  }
}

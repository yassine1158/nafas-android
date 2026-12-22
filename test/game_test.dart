// The game layer with the two quizzes (#game: js/features/games.js openGame, renderQuiz … closeGame,
// css/move.css .q*). The quiz on screen is built from the same seeded Random as a twin made here, so the
// test knows its questions and options.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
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
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/router.dart' show openLayer;
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/today.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';
import '../test_screens/words.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

void main() {
  late Directory dir;
  late LocalStore saved;
  final haptics = <String>[];

  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_game'));
  tearDown(() => deleteTestDir(dir));

  bool truth(String id) => myths.firstWhere((m) => m.$1 == id).$2;

  /// The app on a 360 x 800 phone in [lang], on Today, with [games] saved as the best scores.
  Future<AppStore> start(WidgetTester t, {String lang = 'en', String? games}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    haptics.clear();
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments as String);
      return null;
    });
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started', lang: lang));
      if (games != null) await s.setItem(AppStore.gamesKey, games);
      return (s, await PhotoStore.open(dir, s));
    }))!;
    saved = store;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    return NafasScope.of(t.element(find.byType(Shell))).store;
  }

  Finder key(String k) => find.byKey(Key(k));
  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();

  /// All the words in [k], one after the other (an option's letter and its label).
  String allText(WidgetTester t, String k) => [
        for (final e in find.descendant(of: key(k), matching: find.byType(RichText)).evaluate())
          (e.renderObject! as RenderParagraph).text.toPlainText(),
      ].join();

  /// Opens [game] with a Random seeded [seed], and gives back a twin of its quiz.
  Future<Quiz> open(WidgetTester t, String game, {int seed = 1, num best0 = 0}) async {
    openGame(t.element(find.byType(TodayPage)), game, random: math.Random(seed));
    await t.pump();
    await t.pump();
    await t.pump();
    return Quiz(game, random: math.Random(seed), best0: best0);
  }

  Future<void> tapKey(WidgetTester t, String k) async {
    await t.ensureVisible(key(k));
    await t.pump();
    await t.tap(key(k));
    await t.pump();
    await t.pump();
  }

  /// How much of the 15 s is left, as the bar shows it.
  double bar(WidgetTester t) => t.widget<FractionallySizedBox>(key('qBar')).widthFactor!;
  bool checked(WidgetTester t, String option) =>
      find.descendant(of: key('opt-$option'), matching: find.byType(Svg)).evaluate().isNotEmpty;

  Future<void> leave(WidgetTester t) async {
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
  }

  Future<void> comeBack(WidgetTester t) async {
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
  }

  testWidgets('chem: a right answer, its line and the next question', (t) async {
    await start(t);
    final q = await open(t, 'chem', seed: 3);
    final c = q.deck[0];
    expect(textOf(t, 'gmT').replaceAll('\n', ' '), en('g.chem'), reason: 'balanced on two lines');
    expect(textOf(t, 'gmS'), en('g.chem.d'));
    expect(textOf(t, 'qNum'), '1 / 10');
    expect(textOf(t, 'qScore'), en('g.score', {'n': '0'}));
    expect(find.byKey(const Key('qStreak')), findsNothing);
    expect(textOf(t, 'qQ'), en('g.chem.q', {'chem': en('chem.$c')}));
    for (final (k, o) in q.options.indexed) {
      expect(allText(t, 'opt-$o'), '${'ABCD'[k]}${en('chem.$o.in')}');
    }
    final tops = [for (final o in q.options) t.getRect(key('opt-$o')).top];
    expect(tops, orderedEquals([...tops]..sort()), reason: 'one under the other, in their order');
    expect(bar(t), 1);
    expect(find.byKey(const Key('qFb')), findsNothing);

    await tapKey(t, 'opt-$c');
    expect(textOf(t, 'qFbHead'), en('g.right'));
    expect(textOf(t, 'qFbLine'), capFirst(en('g.chem.a', {'chem': en('chem.$c'), 'thing': en('chem.$c.in')}), 'en'));
    expect(textOf(t, 'qFbSrc'), 'American Lung Association');
    expect(textOf(t, 'qScore'), en('g.score', {'n': '1'}));
    expect(checked(t, c), isTrue);
    expect([for (final o in q.options) if (o != c) checked(t, o)], everyElement(isFalse));
    expect(bar(t), 0, reason: 'once answered the bar is empty');
    expect(haptics, ['HapticFeedbackType.lightImpact']);

    // The other options do nothing now.
    await tapKey(t, 'opt-${q.options.firstWhere((o) => o != c)}');
    expect(textOf(t, 'qScore'), en('g.score', {'n': '1'}));

    await tapKey(t, 'gmNext');
    q.next();
    expect(textOf(t, 'qNum'), '2 / 10');
    expect(textOf(t, 'qQ'), en('g.chem.q', {'chem': en('chem.${q.deck[1]}')}));
    expect([for (final o in q.options) find.byKey(Key('opt-$o')).evaluate().length], everyElement(1));
    expect(find.byKey(const Key('qFb')), findsNothing);
    expect(bar(t), 1);
  });

  testWidgets('tf: a wrong answer marks both', (t) async {
    await start(t);
    final q = await open(t, 'tf', seed: 2);
    final m = q.deck[0];
    final right = '${truth(m)}', wrong = '${!truth(m)}';
    expect(textOf(t, 'qQ'), en('tf.$m'));
    expect(textOf(t, 'opt-true'), en('g.true'));
    expect(textOf(t, 'opt-false'), en('g.false'));
    expect(t.getRect(key('opt-true')).top, t.getRect(key('opt-false')).top, reason: 'side by side');
    expect(t.getSize(key('opt-true')).height, 72);

    await tapKey(t, 'opt-$wrong');
    expect(textOf(t, 'qFbHead'), en('g.wrong'));
    expect(textOf(t, 'qFbLine'), en('tf.$m.a'));
    expect(find.byKey(const Key('qFbSrc')), findsNothing);
    expect((checked(t, right), checked(t, wrong)), (true, false));
    BoxDecoration box(String option) =>
        t.widget<Container>(find.descendant(of: key('opt-$option'), matching: find.byType(Container)).first).decoration!
            as BoxDecoration;
    final chosen = box(wrong);
    expect((chosen.border! as Border).top.color, const Color(0xFFFF7A5F));
    final good = box(right);
    expect((good.border! as Border).top.color, const Color(0xFF9FE4FF));
    expect(haptics, ['HapticFeedbackType.mediumImpact']);
  });

  testWidgets('the timer runs out', (t) async {
    await start(t);
    final q = await open(t, 'chem', seed: 4);
    await t.pump(const Duration(seconds: 5));
    expect(bar(t), closeTo(10 / 15, .01));
    await t.pump(const Duration(milliseconds: 9900));
    expect(find.byKey(const Key('qFb')), findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(textOf(t, 'qFbHead'), en('g.time'));
    expect(checked(t, q.deck[0]), isTrue);
    expect(textOf(t, 'qScore'), en('g.score', {'n': '0'}));
    expect(haptics, ['HapticFeedbackType.mediumImpact']);
  });

  testWidgets('ten questions, then the end with a record', (t) async {
    final store = await start(t, games: '{"crush":40,"chem":3}');
    final q = await open(t, 'chem', seed: 6, best0: 3);
    for (var i = 0; i < quizLen; i++) {
      await tapKey(t, 'opt-${q.deck[q.index]}');
      if (i == 1) expect(textOf(t, 'qStreak'), en('g.streak', {'n': '2'}));
      await tapKey(t, 'gmNext');
      q.next();
    }
    expect(find.byKey(const Key('qQ')), findsNothing);
    expect(textOf(t, 'qS'), '10/10');
    expect(textOf(t, 'gmRec'), en('g.record'));
    expect(find.text(en('g.chem.end')), findsOneWidget);
    expect(textOf(t, 'gmBest'), en('g.best', {'n': '10/10'}));
    // .qEnd p gives the best line the end words' colour, not .gmBest's mint.
    expect(t.widget<Text>(key('gmBest')).style!.color, const Color(0xFFD3DEFA));
    expect(store.bests, {'crush': 40, 'chem': 10});
    expect(jsonDecode(saved.getItem(AppStore.gamesKey)!), {'crush': 40, 'chem': 10});
  });

  testWidgets('again starts a new round', (t) async {
    await start(t, games: '{"tf":9}');
    final q = await open(t, 'tf', seed: 8, best0: 9);
    for (var i = 0; i < quizLen; i++) {
      await tapKey(t, 'opt-${!truth(q.deck[q.index])}');
      await tapKey(t, 'gmNext');
      q.next();
    }
    expect(textOf(t, 'qS'), '0/10');
    expect(find.byKey(const Key('gmRec')), findsNothing);
    expect(textOf(t, 'gmBest'), en('g.best', {'n': '9/10'}));
    await tapKey(t, 'gmAgain');
    expect(textOf(t, 'qNum'), '1 / 10');
    expect(textOf(t, 'qScore'), en('g.score', {'n': '0'}));
    expect(bar(t), 1);
    await t.pump(const Duration(seconds: 3));
    expect(bar(t), closeTo(12 / 15, .01), reason: 'its clock runs');
  });

  testWidgets('close and Back close the quiz', (t) async {
    await start(t);
    await open(t, 'chem');
    await tapKey(t, 'gmClose');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(GameScreen), findsNothing);
    expect(t.binding.transientCallbackCount, 0, reason: 'no clock left running');

    await open(t, 'tf');
    await t.pump(const Duration(seconds: 2));
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(GameScreen), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('the timer stands still while the app is away', (t) async {
    await start(t);
    await open(t, 'chem');
    await t.pump(const Duration(seconds: 5));
    await leave(t);
    await t.pump(const Duration(seconds: 30));
    await comeBack(t);
    await t.pump(const Duration(milliseconds: 16));
    expect(find.byKey(const Key('qFb')), findsNothing);
    expect(bar(t), closeTo(10 / 15, .01));
  });

  testWidgets('Arabic letters on the options', (t) async {
    await start(t, lang: 'ar');
    final q = await open(t, 'chem', seed: 5);
    for (final (k, o) in q.options.indexed) {
      expect(allText(t, 'opt-$o'), '${'أبجد'[k]}${i18n.t('ar', 'chem.$o.in')}');
    }
    expect(textOf(t, 'qNum'), isolateText('ar', '1 / 10'));
  });

  // "Save your lungs" (crushCover, crushStart, crushHud, crushTap).

  Future<void> openCrush(WidgetTester t, {int seed = 3}) async {
    openGame(t.element(find.byType(TodayPage)), 'crush', random: math.Random(seed));
    await t.pump();
    await t.pump();
    await t.pump();
  }

  CrushWorld worldOf(WidgetTester t) => t.widget<CrushStage>(find.byType(CrushStage)).world;
  List<Color> hearts(WidgetTester t) => [
        for (final e in find.descendant(of: key('hts'), matching: find.byType(Svg)).evaluate())
          (e.widget as Svg).color,
      ];
  Future<void> frames(WidgetTester t, int n) async {
    for (var k = 0; k < n; k++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('crush: the intro cover, then play shows the HUD', (t) async {
    await start(t, games: '{"crush":40}');
    await openCrush(t);
    expect(textOf(t, 'gmT').replaceAll('\n', ' '), en('g.crush'));
    expect(textOf(t, 'gmS'), en('g.crush.d'));
    expect(textOf(t, 'gmHow'), en('g.crush.how'));
    expect(textOf(t, 'gmBest'), en('g.best', {'n': '40'}));
    expect(find.byKey(const Key('hSc')), findsNothing, reason: 'no HUD under the cover');
    final world = worldOf(t);
    expect(world.running, isFalse);
    expect(world.size.width, greaterThan(0), reason: 'the stage gave the world its size');

    await tapKey(t, 'gmPlay');
    expect(find.byKey(const Key('gmHow')), findsNothing);
    expect(world.running, isTrue);
    expect(world.best0, 40);
    expect(textOf(t, 'hSc'), '0');
    expect(textOf(t, 'hLv'), en('g.level', {'n': '1'}));
    expect(hearts(t), List.filled(3, const Color(0xFFFF7262)),
        reason: 'the coral of a dark page, which the layer is (color-scheme: dark)');
    await frames(t, 30);
    expect(world.items, isNotEmpty, reason: 'the first cigarette came after 0.4 s');
    // The HUD reads left to right in every language: score, level, hearts.
    expect(t.getCenter(key('hSc')).dx, lessThan(t.getCenter(key('hLv')).dx));
    expect(t.getCenter(key('hLv')).dx, lessThan(t.getCenter(key('hts')).dx));
  });

  testWidgets('the intro has no best before a first game, and the HUD is the same in Arabic', (t) async {
    await start(t, lang: 'ar');
    await openCrush(t);
    expect(find.byKey(const Key('gmBest')), findsNothing);
    await tapKey(t, 'gmPlay');
    expect(t.getCenter(key('hSc')).dx, lessThan(t.getCenter(key('hLv')).dx));
    expect(t.getCenter(key('hLv')).dx, lessThan(t.getCenter(key('hts')).dx));
  });

  testWidgets('the game over cover shows the score, a record, the level and the best', (t) async {
    final store = await start(t, games: '{"crush":3,"tf":4}');
    await openCrush(t);
    await tapKey(t, 'gmPlay');
    final world = worldOf(t)..spawnIn = 99;
    final stage = t.getTopLeft(find.byType(CrushStage));
    // Two real crushes, then the rest of a good game.
    for (final x in [80.0, 200.0]) {
      world.items.add(CrushItem(kind: 'cig', x: x, y: 150, v: 0, length: 70));
      await t.tapAt(stage + Offset(x, 150));
      await t.pump();
    }
    expect(world.score, 2);
    expect(textOf(t, 'hSc'), '2');
    expect(haptics, ['HapticFeedbackType.lightImpact', 'HapticFeedbackType.lightImpact']);
    world
      ..score = 31
      ..crushed = 46
      ..level = 3;
    haptics.clear();
    for (final x in [60.0, 160.0, 260.0]) {
      world.items.add(CrushItem(kind: 'cig', x: x, y: world.floor, v: 0, length: 70));
    }
    await frames(t, 3);
    expect(world.running, isFalse);
    expect(haptics, List.filled(4, 'HapticFeedbackType.heavyImpact'), reason: 'three hurts, then the end');
    expect(textOf(t, 'gmBig'), '31');
    // .gmBig's `font: … !important` sets font-variant-numeric back to normal: its digits are proportional.
    final big = t.widget<Text>(find.descendant(of: find.byKey(const Key('gmBig')), matching: find.byType(Text)));
    expect(big.style!.fontFeatures ?? const [], isNot(contains(const FontFeature.tabularFigures())));
    expect(textOf(t, 'gmRec'), en('g.record'));
    expect(textOf(t, 'gmOver'), en('g.over'));
    expect(textOf(t, 'gmEndText'), en('g.crush.end', {'n': '46'}));
    expect(textOf(t, 'gmBest'), '${en('g.reached', {'n': '3'})}\n${en('g.best', {'n': '31'})}');
    expect(find.byKey(const Key('hSc')), findsNothing);
    expect(store.bests, {'crush': 31, 'tf': 4});
    expect(jsonDecode(saved.getItem(AppStore.gamesKey)!), {'crush': 31, 'tf': 4});

    await tapKey(t, 'gmAgain');
    expect((world.running, world.score, world.hearts, world.best0), (true, 0, 3, 31));
    expect(textOf(t, 'hSc'), '0');
  });

  testWidgets('no record when the best stands', (t) async {
    await start(t, games: '{"crush":50}');
    await openCrush(t);
    await tapKey(t, 'gmPlay');
    final world = worldOf(t)
      ..spawnIn = 99
      ..score = 12
      ..hearts = 1;
    world.items.add(CrushItem(kind: 'cig', x: 100, y: world.floor, v: 0, length: 70));
    await frames(t, 3);
    expect(textOf(t, 'gmBig'), '12');
    expect(find.byKey(const Key('gmRec')), findsNothing);
    expect(textOf(t, 'gmBest'), '${en('g.reached', {'n': '1'})}\n${en('g.best', {'n': '50'})}');
  });

  testWidgets('the world stands still while the app is away', (t) async {
    await start(t);
    await openCrush(t);
    await tapKey(t, 'gmPlay');
    final world = worldOf(t);
    await frames(t, 60);
    final at = world.elapsed;
    expect(at, greaterThan(.5));
    await leave(t);
    await t.pump(const Duration(seconds: 20));
    await comeBack(t);
    await t.pump(const Duration(milliseconds: 16));
    expect(world.elapsed, closeTo(at, .017));
    expect(world.hearts, 3);
  });

  testWidgets('Back closes the game and stops the world', (t) async {
    await start(t);
    await openCrush(t);
    await tapKey(t, 'gmPlay');
    final world = worldOf(t);
    await frames(t, 10);
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(GameScreen), findsNothing);
    expect(world.running, isFalse);
    expect(t.binding.transientCallbackCount, 0, reason: 'no frames asked for any more');
    expect(saved.getItem(AppStore.gamesKey), isNull, reason: 'a game left half way keeps no score');
  });

  for (final lang in ['en', 'ar']) {
    testWidgets('taps reach the item under the finger after a resize, $lang', (t) async {
      await start(t, lang: lang);
      t.view.physicalSize = const Size(1400, 1600);
      await t.pump();
      final world = CrushWorld(random: math.Random(5))
        ..start(best: 0)
        ..spawnIn = 99;
      final box = ValueNotifier(const Size(360, 600));
      addTearDown(box.dispose);
      openLayer<void>(
        t.element(find.byType(TodayPage)),
        ValueListenableBuilder(
          valueListenable: box,
          builder: (context, size, _) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(size: size, child: CrushStage(world: world)),
          ),
        ),
      );
      await t.pump();
      await t.pump();
      expect(Directionality.of(t.element(find.byType(CrushStage))),
          lang == 'ar' ? TextDirection.rtl : TextDirection.ltr);
      expect(world.size, const Size(360, 600));
      final origin = t.getTopLeft(find.byType(CrushStage));

      world.items.add(CrushItem(kind: 'cig', x: 100, y: 200, v: 0, length: 70));
      await t.tapAt(origin + const Offset(260, 200));
      await t.pump();
      expect(world.items, hasLength(1), reason: 'the stage is never mirrored');
      await t.tapAt(origin + const Offset(100, 200));
      await t.pump();
      expect((world.items.length, world.score), (0, 1));

      box.value = const Size(600, 400);
      await t.pump();
      expect(world.size, const Size(600, 400));
      world.items.add(CrushItem(kind: 'cig', x: 500, y: 300, v: 0, length: 70));
      await t.tapAt(origin + const Offset(500, 300));
      await t.pump();
      expect((world.items.length, world.score), (0, 2));
    });
  }

  /// The phone's font made [k] times bigger (Android's font size).
  void bigFont(WidgetTester t, double k) {
    t.platformDispatcher.textScaleFactorTestValue = k;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// [inner] lies inside [outer].
  bool inside(Rect inner, Rect outer) {
    final room = outer.inflate(.5);
    return room.contains(inner.topLeft) && room.contains(inner.bottomRight);
  }

  for (final (lang, k) in [('pt', 1.0), ('de', 1.3), ('en', 2.0)]) {
    testWidgets('true or false keeps the answer, whole, and its tick in the button, $lang at $k x the font',
        (t) async {
      bigFont(t, k);
      await start(t, lang: lang);
      final q = await open(t, 'tf', seed: 2);
      for (var i = 0; i < quizLen; i++) {
        // false: the tick lands on True when the fact is true, on False when it is a myth.
        await tapKey(t, 'opt-false');
        expect(t.takeException(), isNull, reason: 'question ${i + 1}: nothing overflows');
        final right = '${truth(q.deck[q.index])}';
        final tick = find.descendant(of: key('opt-$right'), matching: find.byType(Svg));
        expect(inside(t.getRect(tick), t.getRect(key('opt-$right'))), isTrue, reason: 'the tick of $right');
        for (final v in ['true', 'false']) {
          expectWholeWords(t, key('opt-$v'));
        }
        await tapKey(t, 'gmNext');
        q.next();
      }
    });
  }

  for (final lang in ['de', 'ar']) {
    testWidgets("a big font: the quiz's top line fits with a streak, its words whole, $lang", (t) async {
      bigFont(t, 2);
      await start(t, lang: lang);
      final q = await open(t, 'chem', seed: 6);
      for (var i = 0; i < 3; i++) {
        await tapKey(t, 'opt-${q.deck[q.index]}');
        await tapKey(t, 'gmNext');
        q.next();
      }
      expect(t.takeException(), isNull, reason: 'nothing overflows');
      expect(find.byKey(const Key('qStreak')), findsOneWidget);
      // Across the screen (the layer may have scrolled the line up, out of sight).
      final width = t.view.physicalSize.width / t.view.devicePixelRatio;
      for (final k in ['qNum', 'qStreak', 'qScore']) {
        final r = t.getRect(key(k));
        expect(r.left >= -.5 && r.right <= width + .5, isTrue, reason: '$k within the width: $r');
        expectWholeWords(t, key(k));
      }
    });
  }

  for (final lang in ['de', 'ar']) {
    testWidgets("a big font: the game's title keeps its words whole, $lang", (t) async {
      bigFont(t, 2);
      await start(t, lang: lang);
      await open(t, 'chem', seed: 6);
      expect(t.takeException(), isNull, reason: 'nothing overflows');
      expectWholeWords(t, key('gmT'));
    });
  }

  for (final lang in ['en', 'ar']) {
    testWidgets('a big font: the HUD fits the stage, $lang', (t) async {
      bigFont(t, 2);
      await start(t, lang: lang);
      await openCrush(t);
      await tapKey(t, 'gmPlay');
      await frames(t, 10);
      expect(t.takeException(), isNull, reason: 'nothing overflows');
      final stage = t.getRect(find.byType(CrushStage));
      for (final k in ['hSc', 'hLv', 'hts']) {
        expect(inside(t.getRect(key(k)), stage), isTrue, reason: '$k inside the stage');
      }
    });
  }
}

/// What isolate() makes of [s] in [lang] (base.js iso): numbers kept left to right in Arabic.
String isolateText(String lang, String s) => lang == 'ar' || lang == 'aeb' ? '\u2066$s\u2069' : s;

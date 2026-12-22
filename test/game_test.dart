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
import 'package:nafas/ui/game.dart';
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/today.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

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
}

/// What isolate() makes of [s] in [lang] (base.js iso): numbers kept left to right in Arabic.
String isolateText(String lang, String s) => lang == 'ar' || lang == 'aeb' ? '\u2066$s\u2069' : s;

// The workout player (#work): js/features/move.js openWork … closeWork, css/move.css .wk*. Routine
// 'anywhere' is shoulders 30 s, arms 20 s, side 30 s, knees 20 s and box breathing 20 s, after 3 s to
// get ready.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/core/rig.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/rig_painter.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/today.dart';
import 'package:nafas/ui/workout.dart';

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

  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_work'));
  tearDown(() => deleteTestDir(dir));

  /// Two workouts done before (shots12.py's rich state has the same two).
  final twoMoves = [
    {'id': 'm1', 'type': 'move', 'at': now - day - 5 * hour, 'kind': 'lungs'},
    {'id': 'm2', 'type': 'move', 'at': now - 6 * day - 7 * hour, 'kind': 'morning'},
  ];

  /// The app on a 360 x 800 phone in [lang], on Today; [motion] false is the phone asking for less motion.
  Future<AppStore> start(WidgetTester t, {String lang = 'en', bool motion = true, bool moves = false}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: !motion);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started', lang: lang, eventList: moves ? twoMoves : const []));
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

  Future<void> tapKey(WidgetTester t, String k) async {
    await t.tap(key(k));
    await t.pump();
    await t.pump();
  }

  /// Opens routine [id] and lets its first frame come (the clock starts there).
  Future<void> open(WidgetTester t, [String id = 'anywhere']) async {
    openWorkout(t.element(find.byType(TodayPage)), id);
    await t.pump();
    await t.pump();
    await t.pump();
  }

  Future<void> run(WidgetTester t, int ms) => t.pump(Duration(milliseconds: ms));

  /// Lets the layer fade out (160 ms).
  Future<void> gone(WidgetTester t) => t.pump(const Duration(milliseconds: 300));

  /// The app leaves the screen, and comes back, as Android tells it.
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

  List<Map<String, Object?>> savedEvents() =>
      ((jsonDecode(saved.getItem('nafas.v1')!) as Map)['events'] as List).cast<Map<String, Object?>>();

  testWidgets('starts with 3 s to get ready, then the first move', (t) async {
    await start(t);
    await open(t);
    expect(textOf(t, 'wkT'), en('r.anywhere'));
    expect(textOf(t, 'wkSub'), en('dur.m', {'n': '2'}));
    expect(textOf(t, 'wkName'), en('w.ready'));
    expect(textOf(t, 'wkSec'), '3');
    expect(textOf(t, 'wkTx'), en('w.next', {'name': en('ex.shoulders')}));
    await run(t, 1000);
    expect(textOf(t, 'wkSec'), '2');
    await run(t, 2100);
    expect(textOf(t, 'wkName'), en('ex.shoulders'));
    expect(textOf(t, 'wkTx'), en('ex.shoulders.t'));
    expect(textOf(t, 'wkSec'), '0:30');
    expect(textOf(t, 'wkNext'), en('w.next', {'name': en('ex.arms')}));
  });

  testWidgets('pause stops the clock and resume goes on', (t) async {
    await start(t);
    await open(t);
    await run(t, 3100);
    await run(t, 2000);
    expect(textOf(t, 'wkSec'), '0:28');
    expect(textOf(t, 'wkPause'), en('w.pause'));
    await tapKey(t, 'wkPause');
    expect(textOf(t, 'wkPause'), en('w.resume'));
    await run(t, 5000);
    expect(textOf(t, 'wkSec'), '0:28');
    await tapKey(t, 'wkPause');
    expect(textOf(t, 'wkPause'), en('w.pause'));
    await run(t, 1000);
    expect(textOf(t, 'wkSec'), '0:27');
  });

  testWidgets('skip goes to the next move at once', (t) async {
    await start(t);
    await open(t);
    await tapKey(t, 'wkSkip');
    expect(textOf(t, 'wkName'), en('ex.shoulders'));
    expect(textOf(t, 'wkSec'), '0:30');
    await tapKey(t, 'wkSkip');
    expect(textOf(t, 'wkName'), en('ex.arms'));
    expect(textOf(t, 'wkSec'), '0:20');
    expect(textOf(t, 'wkNext'), en('w.next', {'name': en('ex.side')}));
  });

  testWidgets('box breathing names the phase every 4 s', (t) async {
    await start(t);
    await open(t);
    for (var i = 0; i < 5; i++) {
      await tapKey(t, 'wkSkip');
    }
    expect(textOf(t, 'wkName'), en('ex.box'));
    // The last move: no next line.
    expect(find.descendant(of: key('wkNext'), matching: find.byType(RichText)), findsNothing);
    await run(t, 100);
    expect(textOf(t, 'wkPh'), en('sos.in'));
    await run(t, 4000);
    expect(textOf(t, 'wkPh'), en('sos.hold'));
    await run(t, 4000);
    expect(textOf(t, 'wkPh'), en('sos.out'));
    await run(t, 4000);
    expect(textOf(t, 'wkPh'), en('sos.hold'));
  });

  testWidgets('other moves have no phase line', (t) async {
    await start(t);
    await open(t);
    await tapKey(t, 'wkSkip');
    await run(t, 500);
    expect(find.descendant(of: key('wkPh'), matching: find.byType(RichText)), findsNothing);
  });

  testWidgets('the end saves the workout and shows the count', (t) async {
    final store = await start(t, moves: true);
    await open(t);
    expect(store.events.where((e) => e.type == 'move'), hasLength(2));
    await run(t, 3100);
    for (final sec in [30, 20, 30, 20, 20]) {
      await run(t, sec * 1000 + 100);
    }
    await t.pump();
    final moves = store.events.where((e) => e.type == 'move').toList();
    expect(moves, hasLength(3));
    expect(moves.last.kind, 'anywhere');
    expect(moves.last.at, now);
    expect(savedEvents().where((e) => e['type'] == 'move' && e['kind'] == 'anywhere'), hasLength(1));
    expect(find.text(en('w.done')), findsOneWidget);
    expect(find.text(en('w.doneSub')), findsOneWidget);
    expect(textOf(t, 'wkCount'), en('move.count', {'n': '3'}));
    expect(find.byKey(const Key('wkName')), findsNothing);
  });

  testWidgets('the done button closes the layer', (t) async {
    await start(t);
    await open(t);
    for (var i = 0; i < 6; i++) {
      await tapKey(t, 'wkSkip');
    }
    expect(find.text(en('w.done')), findsOneWidget);
    expect(textOf(t, 'wkFinish'), en('party.go'));
    await tapKey(t, 'wkFinish');
    await gone(t);
    expect(find.byType(WorkoutScreen), findsNothing);
  });

  testWidgets('closing before the end saves nothing', (t) async {
    final store = await start(t);
    await open(t);
    await run(t, 10000);
    await tapKey(t, 'wkClose');
    await gone(t);
    expect(find.byType(WorkoutScreen), findsNothing);
    await open(t);
    await run(t, 10000);
    await t.binding.handlePopRoute();
    await t.pump();
    await gone(t);
    expect(find.byType(WorkoutScreen), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
    await run(t, 60000);
    expect(store.events.where((e) => e.type == 'move'), isEmpty);
  });

  testWidgets('time stands still while the app is away', (t) async {
    await start(t);
    await open(t);
    await run(t, 3100);
    expect(textOf(t, 'wkSec'), '0:30');
    await leave(t);
    await run(t, 20000);
    await comeBack(t);
    await run(t, 16);
    expect(textOf(t, 'wkSec'), '0:30');
    expect(textOf(t, 'wkName'), en('ex.shoulders'));
    await run(t, 1000);
    expect(textOf(t, 'wkSec'), '0:29');
  });

  testWidgets('the figure moves with the clock, and stands still for reduced motion', (t) async {
    RigPainter man(WidgetTester t) => t.widget<CustomPaint>(key('man')).painter! as RigPainter;
    List<Map<String, Object>> drawn(List<RigShape> s) => [for (final x in s) if (x is RigDot) {'x': x.cx, 'y': x.cy}];

    await start(t);
    await open(t);
    // Getting ready: the first move's still pose.
    expect(drawn(man(t).shapes), drawn(rigShapes('shoulders', null)));
    await run(t, 3100);
    await run(t, 1000);
    expect(drawn(man(t).shapes), drawn(rigShapes('shoulders', 1)));
    await t.pumpWidget(const SizedBox());

    await start(t, motion: false);
    await open(t);
    await run(t, 3100);
    await run(t, 1000);
    expect(drawn(man(t).shapes), drawn(rigShapes('shoulders', null)));
  });

  testWidgets('seconds stay left to right in Arabic', (t) async {
    await start(t, lang: 'ar');
    await open(t);
    await run(t, 3100);
    final sec = t.widget<Text>(key('wkSec'));
    expect(sec.textDirection, TextDirection.ltr);
    expect(Directionality.of(t.element(key('wkName'))), TextDirection.rtl);
  });

  /// The phone's font made [k] times bigger (Android's font size).
  void bigFont(WidgetTester t, double k) {
    t.platformDispatcher.textScaleFactorTestValue = k;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  // "Schulterkreisen", the first move: a long word, and Android's Large font is 1.15.
  for (final k in [1.15, 1.3, 2.0]) {
    testWidgets("with a big font the move's words stay whole, in German at $k x the font", (t) async {
      bigFont(t, k);
      await start(t, lang: 'de');
      await open(t);
      await run(t, 3100);
      expect(t.takeException(), isNull, reason: 'nothing overflows');
      expectWholeWords(t, key('wkName'));
    });
  }

  for (final (lang, k) in [('en', 1.0), ('de', 1.0), ('de', 1.5)]) {
    testWidgets('held sideways, the move has room beside its clock, $lang at $k x the font', (t) async {
      bigFont(t, k);
      await start(t, lang: lang);
      t.view.physicalSize = const Size(1600, 720);
      t.view.padding = const FakeViewPadding(top: 48);
      t.view.viewPadding = const FakeViewPadding(top: 48);
      await t.pump();
      await open(t, 'craving');
      await run(t, 3100);
      expect(t.takeException(), isNull, reason: 'nothing overflows');
      final name = t.getRect(key('wkName')), sec = t.getRect(key('wkSec'));
      expect(name.right <= sec.left + .5 || sec.right <= name.left + .5, isTrue, reason: 'side by side: $name $sec');
      expectWholeWords(t, key('wkName'));
    });
  }

  testWidgets('fmtMinutes rounds to whole minutes, at least one', (t) async {
    await start(t);
    final c = t.element(find.byType(TodayPage));
    expect(fmtMinutes(c, 180), en('dur.m', {'n': '3'}));
    expect(fmtMinutes(c, 20), en('dur.m', {'n': '1'}));
    expect(fmtMinutes(c, 150), en('dur.m', {'n': '3'}));
  });
}
